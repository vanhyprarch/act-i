# linux-act1-dv — experimental kernel for native Dolby Vision

Act I's Dolby Vision support (Settings → Device Settings → Experimental Features).
It installs next to Arch's kernel as its own package (no boot entry: `act1-kernel use dv`
writes one when Settings → Device Settings → Experimental Features turns the switch on).
Part of Act I's package list: every box has it, used only while that switch is on.

## What it is
- **Linux 7.4-rc4**: the kernel of LibreELEC × CB1 R2.2.0 (unchanged since R2.1.0), from the same
  GitHub tag tarball and with the same sha256 as CB1's `packages/linux/package.mk`.
- **Arch's configuration** (`config.x86_64` of Arch's `linux` 7.3.9.arch1, then
  `make olddefconfig`). CB1's patches add no Kconfig symbol, so nothing else is needed.
- **58 patches of CB1**, copied unchanged from libreelec-CB1 tag `R2.2.0`
  (commit `93e1396a0bb801f5b39be2d640ef6bcce97b564b`) and applied in LibreELEC's order:
  - `packages/linux/patches/default/9900-i915-10bit-hack.patch` (Intel HDMI at 10 bits, for
    4K 23.976 with HD audio passthrough);
  - every patch of `projects/Generic/patches/linux/` but two: Intel and AMD Dolby Vision output
    (TV-led and Low-Latency), HDR10+, HDMI InfoFrames and compatibility, Intel GMBUS fixes,
    Intel HDMI audio pin restore, AMD 3D, half-SBS stereo modes in the EDID parser; since R2.2.0
    (9987-9994) packed 12-bit 4:2:2 LLDV and HDR10, exact SDR HDMI encodings and depths on Intel
    and AMD, HDR10 on external DisplayPort (AMD, Intel depth floor); since 7.4rc4-4 also 9995,
    the kernel half of CB1's RTX 5090 flip-deadlock fix (it acts only with nvidia-drm on that GPU;
    its module half is patch 9019 of `nvidia-open-act1-dv`), added with Act I's NVIDIA support.
- Left out (not about the display): `0062-imon-pad-ignore-diagonal` (an IR receiver),
  `9901-pm-disable-async-suspend-resume-by-default` (a LibreELEC policy) and
  `0104-wifi-mt76-mt7925-track-join-roc-ownership` (MediaTek Wi-Fi).
- Left out on purpose: `linux-9982-amd-frl-opt-in` turns AMD's HDMI FRL off by default (CB1
  qualified its AMD Dolby Vision on TMDS only). Without FRL there is no 4K 120 Hz (nor 10-bit
  4K120) on HDMI 2.1, which Act I needs on the UM870 (Moonlight 4K120 VRR). Dropping it keeps
  Linux 7.4's default, FRL on, as the CachyOS 7.4 kernel Act I already uses there. Open point:
  Dolby Vision on AMD with FRL on is not tested by CB1 (check on an AMD box with a DV TV).
  CB1's VRR guards stay: they turn VRR off only while a Dolby Vision stream is on. None of
  R2.2.0's new patches touches the FRL default (`amdgpu_drv.c`); their AMD checks act only when
  CB1's Kodi sets its `CB1_*` connector properties, and 9993 reads FRL bandwidth only for
  DisplayPort-to-HDMI converters.

## Licence
GPL-2.0-only, as the kernel. CB1's kernel patches keep the notices of the files they change
(its `docs/cb1/LICENSING.md`: "Intel/AMD display-driver and HDMI 3D changes: existing
MIT/GPL-2.0-compatible file notices; Linux remains GPL-2.0-only").

## Building (devtools clean chroot `~/Documents/Claude/acti-chroot`)
Neither the kernel nor devtools work from a path with spaces ("Act I"): the kernel builds in
the chroot's `/build`, and the chroot itself lives in `~/Documents/Claude/acti-chroot`. The
build folder may keep the space; use a copy of this folder in `lab/build` (keeps git clean):

    cp -a pkg/linux-act1-dv "<Act I>/lab/build/"
    cp "<Act I>/lab/distfiles/linux-7.4-rc4.tar.gz" "<Act I>/lab/build/linux-act1-dv/"
    cd "<Act I>/lab/build/linux-act1-dv" && MAKEFLAGS="-j16" makechrootpkg -c -r ~/Documents/Claude/acti-chroot -- --log

makechrootpkg replaces the chroot's MAKEFLAGS with the caller's (empty here, so one job):
pass it in the environment.

`makechrootpkg` asks for sudo itself. Result: `linux-act1-dv` and `linux-act1-dv-headers`
packages, kernel release `7.4.0-rc4-4-act1-dv`. Every new kernel needs a rebuild of
`nvidia-open-act1-dv` against its headers.
