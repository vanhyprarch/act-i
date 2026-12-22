# nvidia-open-act1-dv — NVIDIA open kernel modules for Act I's kernel (experimental)

Act I's NVIDIA support: GeForce GTX 16 and RTX 20 and newer (Turing and later, the GPUs NVIDIA's
open kernel modules support). No Pascal or older (CB1 drives those with a separate R580 stack
that Act I does not carry). PCs with two GPUs (Optimus laptops) are not supported.

## What it is
- NVIDIA's **open-gpu-kernel-modules 620.73.04**, from the commit LibreELEC × CB1 R2.2.1 pins (as R2.2.0)
  (`a4b95f6a2db0bba10ccaccef79190a3c18dcf14a`, same sha256 as CB1's
  `packages/graphics/nvidia-open-kernel-modules/package.mk`), built entirely from source: the
  OS-agnostic cores (`src/nvidia`, `src/nvidia-modeset`) too, not NVIDIA's prebuilt objects.
- **23 patches of CB1** (`nvidia-open-kernel-modules-9000…9023`, copied unchanged from tag
  `R2.2.1`, LC_ALL=C order, fuzz 0; same sha256 as CB1's `config/cb1-source-lock.json`): deep
  colour (max bpc), Dolby Vision V1/V2 signalling, HDR10+ packets, Low-Latency DV formats,
  4:2:2 12-bit HDR10, native SDR YCbCr, DisplayPort HDR10 link checks, integer-rate timing
  twins, the Blackwell content-protection flip deadlock (9019; R2.2.0's version covered the
  RTX 5090 only; it includes the kernel's `drm/drm_cb1_nvidia.h`, added by linux-act1-dv's
  9995 from 7.4rc4-5), TV-led fixed refresh and underscan, and since R2.2.1 9023 (native
  HDR10 YCbCr output verified at ten bits, with Kodi's "HDR10 Native" setting). CB1's
  `patches/615.78.08/0001-drm-fbdev-helper-header.patch` is for driver 615.78.08 only and is not
  applied to 620.73.04 (as in CB1).
- As CB1's recipe: `nvkms-kapi.h` and CB1's `nvkms-cb1-hdr.h`, `nvkms-dv-vsif.h`,
  `nvkms-lldv-formats.h` are copied into `kernel-open/common/inc`; built with the kernel's own
  compiler and flags (makepkg's CFLAGS/LDFLAGS unset); debug info stripped.
- Built only for **linux-act1-dv 7.4rc4-5** (`7.4.0-rc4-5-act1-dv`, which carries the kernel half
  of the Blackwell fix, CB1's 9995): the four modules (nvidia,
  nvidia-modeset, nvidia-drm, nvidia-uvm) go to `/usr/lib/modules/7.4.0-rc4-5-act1-dv/extramodules`,
  zstd-compressed like the kernel's own. Every new linux-act1-dv needs a rebuild of this package.

## Dependencies and other packages
- `depends`: `linux-act1-dv=7.4rc4-5` and `nvidia-utils=620.73.04`. The userspace must be
  exactly the modules' version; Arch's `nvidia-utils` is NVIDIA's proprietary userspace (GL/EGL,
  GBM backend, NVDEC/CUDA, firmware, nvidia-smi), installed only on NVIDIA PCs (337 MB download,
  ~1 GB installed). Arch has already moved past 620.73.04 (620.85.02 on 2026-12-15): Act I must
  keep `nvidia-utils` at 620.73.04 (the release's package set, IgnorePkg) until CB1 moves.
- `provides=NVIDIA-MODULE`: it installs next to Arch's `nvidia-open` (that one is for Arch's own
  kernel, other folder) and refuses `nvidia-open-dkms`, which would build a second, unpatched
  copy for this kernel too.
- Licence: MIT OR GPL-2.0-only (NVIDIA's `COPYING`; CB1's patches keep the files' notices).
  Unsigned out-of-tree modules: the kernel loads them (signatures are not enforced) and marks
  itself tainted (O, E), as with Arch's own NVIDIA modules.

## Building (devtools clean chroot `~/Documents/Claude/acti-chroot`)
    cp -a pkg/nvidia-open-act1-dv "<Act I>/lab/build/"
    # the source archive (or let makepkg download it) and the built kernel headers:
    cp "<Act I>/lab/build/linux-act1-dv/linux-act1-dv-headers-7.4rc4-5-x86_64.pkg.tar.zst" "<Act I>/lab/build/nvidia-open-act1-dv/"
    cd "<Act I>/lab/build/nvidia-open-act1-dv" && MAKEFLAGS="-j16" makechrootpkg -c -r ~/Documents/Claude/acti-chroot -I linux-act1-dv-headers-7.4rc4-5-x86_64.pkg.tar.zst -- --log

## After a new driver version (or a new Moonlight / Hyprland)

Moonlight on NVIDIA is a special case: it runs inside Hyprland and turns on Hyprland's automatic
HDR switch while it runs. Do the checks of TECHNICAL.md, "Moonlight on NVIDIA", on an NVIDIA box.
Arch's `nvidia-open` (the rescue kernel's modules) and `nvidia-utils` must stay at the same version
as these modules (install/packages-nvidia.txt, IgnorePkg in config/pacman/README.md).
