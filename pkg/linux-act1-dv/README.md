# linux-act1-dv — experimental kernel for native Dolby Vision

Act I's Dolby Vision support (Settings → Device Settings → Experimental Features).
It installs next to Arch's kernel as its own package (no boot entry: `act1-kernel use dv`
writes one when Settings → Device Settings → Experimental Features turns the switch on).
Part of Act I's package list: every box has it, used only while that switch is on.

## What it is
- **Linux 7.4-rc4**: the kernel of LibreELEC × CB1 R2.2.1 (unchanged since R2.1.0), from the same
  GitHub tag tarball and with the same sha256 as CB1's `packages/linux/package.mk`.
- **Arch's configuration** (`config.x86_64` of Arch's `linux` 7.3.9.arch1, then
  `make olddefconfig`). CB1's patches add no Kconfig symbol, so nothing else is needed.
- **63 patches of CB1, all but one** (since 7.4rc4-5, the user's decision of 2026-12-22: follow
  CB1), copied unchanged from libreelec-CB1 tag `R2.2.1`
  (commit `8819e4392c307b2fd9c960e08f3342736565f716`) and applied in LibreELEC's order:
  - `packages/linux/patches/default/`: `0062-imon-pad-ignore-diagonal` (iMON IR pad),
    `9900-i915-10bit-hack` (Intel HDMI at 10 bits, for 4K 23.976 with HD audio passthrough),
    `9901-pm-disable-async-suspend-resume-by-default` (LibreELEC's policy: devices suspend and
    resume one after the other; it changes Act I's Sleep, which was tested without it: retest);
  - every patch of `projects/Generic/patches/linux/` but `linux-9982`: Intel and AMD Dolby Vision
    output (TV-led and Low-Latency), HDR10+, HDMI InfoFrames and compatibility, Intel GMBUS
    fixes, Intel HDMI audio pin restore, AMD 3D, half-SBS stereo modes in the EDID parser,
    packed 12-bit 4:2:2 LLDV and HDR10, exact SDR HDMI encodings and depths, HDR10 on external
    DisplayPort, the MediaTek MT7925 Wi-Fi association fix (`0104`), and since R2.2.1:
    `0105-drm-i915-dip-write-header-last` (Intel writes an InfoFrame's header last),
    `linux-9996-hdr10-native-ycbcr` (Kodi's new "HDR10 Native" YCbCr output on Intel and AMD),
    `linux-9995-nvidia-blackwell-fbdev-flip-deadlock` (replaces the RTX 5090-only version: every
    Blackwell GPU; it adds `include/drm/drm_cb1_nvidia.h`, which `nvidia-open-act1-dv`'s patch
    9019 includes, so those modules need this kernel's headers), and changed `9986` (LLDV
    timings, all GPUs) and `9970`-`9972` (AMD Polaris RX 550 / RX 540X only).
  - Until 7.4rc4-4 `0062`, `9901` and `0104` were left out as not about the display.
- Left out on purpose: `linux-9982-amd-frl-opt-in` turns AMD's HDMI FRL off by default (CB1
  qualified its AMD Dolby Vision on TMDS only). Without FRL there is no 4K 120 Hz (nor 10-bit
  4K120) on HDMI 2.1, which Act I needs on the UM870 (Moonlight 4K120 VRR). Dropping it keeps
  Linux 7.4's default, FRL on, as the CachyOS 7.4 kernel Act I already uses there. Open point:
  Dolby Vision on AMD with FRL on is not tested by CB1 (check on an AMD box with a DV TV).
  CB1's VRR guards stay: they turn VRR off only while a Dolby Vision stream is on. None of
  R2.2.0's or R2.2.1's new or changed patches touches VRR or the FRL default (`amdgpu_drv.c`;
  checked for every update); their AMD checks act only when CB1's Kodi sets its `CB1_*`
  connector properties, and 9993 reads FRL bandwidth only for DisplayPort-to-HDMI converters.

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
packages, kernel release `7.4.0-rc4-5-act1-dv`. Every new kernel needs a rebuild of
`nvidia-open-act1-dv` against its headers.
