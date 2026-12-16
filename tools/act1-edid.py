#!/usr/bin/env python3
"""Act I — what a TV offers over HDMI, and EDIDs that steer the colour format.

    act1-edid.py info EDID SOURCE        JSON: TV name, HDMI limits, and the video modes
                                         with the colour formats that fit in each
    act1-edid.py caps EDID               JSON: the TV's HDR capabilities (Dolby Vision, HDR10+,
                                         HDR static metadata with any luminance it declares)
    act1-edid.py build EDID OUT PROFILE SOURCE
                                         write an EDID derived from the TV's one:
        auto    per mode, the best format that fits: RGB 10-bit, else YCbCr 4:2:0
                10-bit, else RGB 8-bit (4:2:0 is forced only where RGB 10-bit does
                not fit and 4:2:0 10-bit does)
        y420    YCbCr 4:2:0 wherever the TV accepts it
        rgb10   RGB, deep colour kept (no 4:2:0)
        rgb8    RGB 8-bit only (no 4:2:0, no deep colour)

SOURCE (the GPU's HDMI limits): intel | amd. Only capabilities the TV declares are
ever kept or removed, never added. The driver picks the format from the EDID it is
given: a mode listed as "4:2:0 only" goes out as YCbCr 4:2:0; otherwise RGB at the
highest bit depth that fits (and that the EDID says the TV accepts).

Formats: rgb10 = RGB 10-bit, y420 = YCbCr 4:2:0 10-bit, rgb8 = RGB 8-bit.
"""
import json, re, subprocess, sys

FORMATS = ["rgb10", "y420", "rgb8"]          # Automatic's order of preference
EXT, VDB, VSDB = 7, 2, 3
Y420VDB, Y420CMDB, HF_SCDB = 0x0E, 0x0F, 0x79
VSVDB, HDR_STATIC = 0x01, 0x06                       # extended tags
OUI_DOLBY, OUI_HDR10PLUS = (0x46, 0xD0, 0x00), (0x8B, 0x84, 0x90)   # LSB first, as in the EDID
DV_INTERFACES = {0: "Low-Latency", 1: "Low-Latency + Low-Latency-HDMI",
                 2: "Standard + Low-Latency", 3: "Standard + Low-Latency + Low-Latency-HDMI"}
OUI_HDMI, OUI_HF = (0x03, 0x0C, 0x00), (0xD8, 0x5D, 0xC4)
FRL = {1: (3, 3), 2: (3, 6), 3: (4, 6), 4: (4, 8), 5: (4, 10), 6: (4, 12)}   # lanes, Gbit/s

# HDMI limits of the GPU's own output. Intel: HDMI 2.0 (594 MHz TMDS) since gen 10,
# no native FRL. AMD: 600 MHz TMDS, FRL as far as the TV goes (Radeon 7x0M / RDNA:
# measured 4K120 RGB 10-bit on the UM870).
SOURCES = {"intel": {"tmds": 594.0, "frl": False}, "amd": {"tmds": 600.0, "frl": True}}

SIZES = [(3840, 2160), (2560, 1440), (1920, 1080), (1280, 720)]   # shown to the user


def cta_blocks(cta):
    """Yield (offset, tag, length) of the CTA data blocks."""
    end, i = cta[2], 4
    while i < end:
        tag, ln = cta[i] >> 5, cta[i] & 0x1F
        yield i, tag, ln
        i += 1 + ln


def parse(edid):
    e = {"name": "", "dc30": False, "dc36": False, "tmds": 165.0, "hf_tmds": 0.0, "frl": 0,
         "dc420_30": False, "svds": [], "y420cap": set(), "y420only": set()}
    for d in range(54, 126, 18):                          # display product name
        if edid[d:d + 3] == b"\0\0\0" and edid[d + 3] == 0xFC:
            e["name"] = edid[d + 5:d + 18].split(b"\n")[0].decode("ascii", "replace").strip()
    if len(edid) < 256 or edid[128] != 0x02:
        return e
    cta = edid[128:256]
    capmap = None
    for off, tag, ln in cta_blocks(cta):
        p = cta[off + 1: off + 1 + ln]
        if tag == VDB:
            e["svds"] = [b & 0x7F if (b & 0x7F) <= 64 and b & 0x80 else b for b in p]
        elif tag == VSDB and tuple(p[:3]) == OUI_HDMI:
            if len(p) >= 6:
                e["dc30"], e["dc36"] = bool(p[5] & 0x10), bool(p[5] & 0x20)
            if len(p) >= 7 and p[6]:
                e["tmds"] = p[6] * 5.0
        elif (tag == VSDB and tuple(p[:3]) == OUI_HF) or (tag == EXT and p[:1] == bytes([HF_SCDB])):
            q = p[3:] if tag == VSDB else p[3:]           # HF-VSDB: OUI; HF-SCDB: ext tag + 2 reserved
            if len(q) >= 4:
                e["hf_tmds"] = q[1] * 5.0
                e["frl"] = q[3] >> 4
                e["dc420_30"] = bool(q[3] & 0x01)
        elif tag == EXT and p[:1] == bytes([Y420VDB]):
            e["y420only"].update(p[1:])
        elif tag == EXT and p[:1] == bytes([Y420CMDB]):
            capmap = p[1:]
    if capmap is not None:
        svds = e["svds"]
        e["y420cap"] = set(svds) if not capmap else \
            {svds[i] for i in range(len(svds)) if i // 8 < len(capmap) and capmap[i // 8] >> (i % 8) & 1}
    e["y420cap"] |= e["y420only"]
    return e


def pq_nits(code):
    """12-bit PQ code value (SMPTE ST 2084) -> cd/m2."""
    m1, m2, c1, c2, c3 = 0.1593017578125, 78.84375, 0.8359375, 18.8515625, 18.6875
    n = max(0.0, min(1.0, code / 4095)) ** (1 / m2)
    return 10000 * (max(n - c1, 0) / (c2 - c3 * n)) ** (1 / m1)


def caps(edid):
    """HDR capabilities from the CTA extension: Dolby Vision (VSVDB, OUI 00-D0-46), HDR10+
    (VSVDB, OUI 90-84-8B), HDR static metadata (EOTFs, desired luminance if declared)."""
    c = {"name": parse(edid)["name"], "dv": None, "hdr10plus": False,
         "hdr": {"pq": False, "hlg": False, "max_nits": None, "max_fall_nits": None, "min_nits": None}}
    if len(edid) < 256 or edid[128] != 0x02:
        return c
    cta = edid[128:256]
    for off, tag, ln in cta_blocks(cta):
        p = cta[off + 1: off + 1 + ln]
        if tag != EXT or not p:
            continue
        if p[0] == VSVDB and tuple(p[1:4]) == OUI_DOLBY and len(p) >= 5:
            x = p[4:]
            dv = {"version": x[0] >> 5, "standard": True, "low_latency": False,
                  "interface": "Standard", "target_max_nits": None, "target_min_nits": None}
            if dv["version"] == 2 and len(x) >= 3:
                i = x[2] & 3
                dv.update(interface=DV_INTERFACES[i], standard=i >= 2, low_latency=True,
                          target_max_nits=round(pq_nits(2055 + 65 * (x[2] >> 3))),
                          target_min_nits=round(pq_nits(20 * (x[1] >> 3)), 4))
            c["dv"] = dv
        elif p[0] == VSVDB and tuple(p[1:4]) == OUI_HDR10PLUS:
            c["hdr10plus"] = True
        elif p[0] == HDR_STATIC and len(p) >= 2:
            h = c["hdr"]
            h["pq"], h["hlg"] = bool(p[1] & 0x04), bool(p[1] & 0x08)
            if len(p) >= 4 and p[3]:
                h["max_nits"] = round(50 * 2 ** (p[3] / 32))
            if len(p) >= 5 and p[4]:
                h["max_fall_nits"] = round(50 * 2 ** (p[4] / 32))
            if len(p) >= 6 and h["max_nits"]:
                h["min_nits"] = round(h["max_nits"] * (p[5] / 255) ** 2 / 100, 4)
    return c


def timings(path):
    """Progressive modes from edid-decode: [(w, h, hz, pixel MHz, line kHz, vic)]."""
    out = subprocess.run(["edid-decode", path], capture_output=True, text=True).stdout
    res = []
    pat = re.compile(r":\s+(\d+)x(\d+)(i?)\s+([\d.]+) Hz.*?([\d.]+) kHz\s+([\d.]+) MHz")
    for line in out.splitlines():
        m = pat.search(line)
        if not m or m.group(3) == "i" or "HDMI VIC" in line:
            continue
        v = re.match(r"\s*VIC\s+(\d+):", line)
        res.append((int(m.group(1)), int(m.group(2)), float(m.group(4)), float(m.group(6)),
                    float(m.group(5)), int(v.group(1)) if v else None))
    return res


def fits(e, src, mhz, khz, w, fmt):
    """Does this mode fit the HDMI link in this format (TV and GPU limits)?"""
    bpc = 8 if fmt == "rgb8" else 10
    div = 2 if fmt == "y420" else 1                       # 4:2:0 halves the TMDS clock
    tmds_needed = mhz / div * bpc / 8
    tmds_max = min(src["tmds"], e["hf_tmds"] or e["tmds"])
    if tmds_needed <= tmds_max + 0.5:
        return "tmds"
    if src["frl"] and e["frl"] in FRL:
        lanes, gbps = FRL[e["frl"]]
        # FRL carries the active pixels of every line (blanking is mostly dropped),
        # 16b/18b coded, with a few % of packet overhead.
        bits = w * khz * 1e3 * bpc * (3 if fmt != "y420" else 1.5)
        if bits <= lanes * gbps * 1e9 * 16 / 18 * 0.97:
            return "frl"
    return None


def allowed(e, fmt, vic):
    """Does the TV accept this format for this mode at all?"""
    if fmt == "rgb10":
        return e["dc30"] and vic not in e["y420only"]
    if fmt == "y420":
        return vic is not None and vic in e["y420cap"] and e["dc420_30"]
    return vic not in e["y420only"]


def info(path, source):
    edid = open(path, "rb").read()
    e, src = parse(edid), SOURCES[source]
    seen, modes = {}, []
    for w, h, hz, mhz, khz, vic in timings(path):
        if (w, h) not in SIZES:
            continue
        rate = round(hz)
        key = (w, h, rate)
        fmts = [f for f in FORMATS if allowed(e, f, vic) and fits(e, src, mhz, khz, w, f)]
        if not fmts:
            continue
        if key in seen and len(seen[key]["formats"]) >= len(fmts):
            continue
        m = {"w": w, "h": h, "hz": rate, "mhz": mhz, "vic": vic, "formats": fmts, "auto": fmts[0],
             "id": f"{w}x{h}@{rate}"}
        if key in seen:
            modes[modes.index(seen[key])] = m
        else:
            modes.append(m)
        seen[key] = m
    modes.sort(key=lambda m: (-m["w"] * m["h"], -m["hz"]))
    return {"name": e["name"], "dc30": e["dc30"], "dc420_30": e["dc420_30"],
            "tmds": e["hf_tmds"] or e["tmds"], "frl": e["frl"], "y420": sorted(e["y420cap"]),
            "modes": modes}


def build(path, out, profile, source):
    edid = bytearray(open(path, "rb").read())
    if len(edid) < 256 or edid[128] != 0x02:
        sys.exit("no CTA-861 extension: nothing to change")
    e, src = parse(bytes(edid)), SOURCES[source]
    cta = edid[128:256]
    if profile in ("rgb10", "rgb8"):
        # drop the 4:2:0 blocks (Capability Map and 4:2:0-only list)
        for off, tag, ln in sorted(cta_blocks(cta), reverse=True):
            if tag == EXT and cta[off + 1] in (Y420VDB, Y420CMDB):
                d = cta[2]
                cta[off:127] = cta[off + 1 + ln:127] + bytes(1 + ln)
                cta[2] = d - 1 - ln
    if profile == "rgb8":
        for off, tag, ln in cta_blocks(cta):
            p = off + 1
            if tag == VSDB and tuple(cta[p:p + 3]) == OUI_HDMI and ln >= 6:
                cta[p + 5] &= ~0x78 & 0xFF                # DC_48/36/30bit, DC_Y444
            if tag == VSDB and tuple(cta[p:p + 3]) == OUI_HF and ln >= 7:
                cta[p + 6] &= 0xF8                        # DC_48/36/30bit_420
            if tag == EXT and cta[p] == HF_SCDB and ln >= 7:
                cta[p + 6] &= 0xF8
    if profile in ("auto", "y420"):
        bymode = {}
        for w, h, hz, mhz, khz, vic in timings(path):
            if vic is not None:
                bymode[vic] = (mhz, khz, w)
        want = []
        for vic in sorted(e["y420cap"] - e["y420only"]):
            if vic not in bymode or not allowed(e, "y420", vic):
                continue
            mhz, khz, w = bymode[vic]
            if not fits(e, src, mhz, khz, w, "y420"):
                continue
            if profile == "y420" or not (allowed(e, "rgb10", vic) and fits(e, src, mhz, khz, w, "rgb10")):
                want.append(vic)
        if want:
            new = bytes([(EXT << 5) | (1 + len(want)), Y420VDB] + want)
            d = cta[2]
            dtd_end = d
            while dtd_end + 18 <= 127 and any(cta[dtd_end:dtd_end + 2]):
                dtd_end += 18
            if 127 - dtd_end < len(new):
                sys.exit("not enough room in the CTA block")
            cta[d:127] = (new + cta[d:dtd_end] + bytes(127 - dtd_end - len(new)))[:127 - d]
            cta[2] = d + len(new)
        print(f"4:2:0 only: VIC {want}" if want else "no mode needs 4:2:0")
    cta[127] = (-sum(cta[:127])) & 0xFF
    edid[128:256] = cta
    open(out, "wb").write(edid)


def main(a):
    if len(a) == 3 and a[1] == "caps":
        print(json.dumps(caps(open(a[2], "rb").read())))
    elif len(a) == 4 and a[1] == "info" and a[3] in SOURCES:
        print(json.dumps(info(a[2], a[3])))
    elif len(a) == 6 and a[1] == "build" and a[4] in ("auto", "y420", "rgb10", "rgb8") and a[5] in SOURCES:
        build(a[2], a[3], a[4], a[5])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
