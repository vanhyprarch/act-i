#!/usr/bin/env python3
"""Act I — read a TV's EDID straight from the HDMI cable (DDC, I2C address 0x50).

The kernel's copy (/sys/class/drm/*/edid) is replaced while an EDID override is
active; this reads the TV's own one. Runs as root (needs the i2c-dev module).

usage: act1-ddc-edid.py /dev/i2c-N OUT.edid
"""
import ctypes, fcntl, sys

I2C_RDWR, I2C_M_RD = 0x0707, 0x0001
EDID_ADDR, SEGMENT_ADDR = 0x50, 0x30


class Msg(ctypes.Structure):
    _fields_ = [("addr", ctypes.c_uint16), ("flags", ctypes.c_uint16),
                ("len", ctypes.c_uint16), ("buf", ctypes.POINTER(ctypes.c_uint8))]


class RdwrData(ctypes.Structure):
    _fields_ = [("msgs", ctypes.POINTER(Msg)), ("nmsgs", ctypes.c_uint32)]


def read_block(fd, n):
    """EDID block n (128 bytes): E-DDC segment pointer, offset, read."""
    seg = (ctypes.c_uint8 * 1)(n // 2)
    off = (ctypes.c_uint8 * 1)((n % 2) * 128)
    buf = (ctypes.c_uint8 * 128)()
    msgs = []
    if n >= 2:
        msgs.append(Msg(SEGMENT_ADDR, 0, 1, seg))
    msgs += [Msg(EDID_ADDR, 0, 1, off), Msg(EDID_ADDR, I2C_M_RD, 128, buf)]
    arr = (Msg * len(msgs))(*msgs)
    fcntl.ioctl(fd, I2C_RDWR, RdwrData(arr, len(msgs)))
    return bytes(buf)


def main():
    dev, out = sys.argv[1], sys.argv[2]
    with open(dev, "rb", buffering=0) as f:
        fd = f.fileno()
        for attempt in range(3):
            try:
                base = read_block(fd, 0)
                if base[:8] != b"\x00\xff\xff\xff\xff\xff\xff\x00" or sum(base) % 256:
                    raise OSError("bad base block")
                data = base
                for n in range(1, base[126] + 1):
                    blk = read_block(fd, n)
                    if sum(blk) % 256:
                        raise OSError(f"bad checksum in block {n}")
                    data += blk
                break
            except OSError as e:
                err = e
        else:
            sys.exit(f"cannot read the EDID: {err}")
    with open(out, "wb") as f:
        f.write(data)


if __name__ == "__main__":
    main()
