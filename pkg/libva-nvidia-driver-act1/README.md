# libva-nvidia-driver-act1 — VA-API on NVDEC, the version LibreELEC × CB1 ships

Kodi decodes video through VA-API; on NVIDIA this driver (`nvidia_drv_video.so`) turns VA-API
into NVDEC and exports the pictures as dma-bufs that CB1's renderer imports. Installed only on
NVIDIA PCs, with `nvidia-open-act1-dv`, `egl-gbm-act1` and Arch's `nvidia-utils` 620.73.04.

## What it is
- `elFarto/nvidia-vaapi-driver` at the commit CB1 R2.2.0 pins
  (`443050726fdb30888a2ced1cea1c5d036ea3b15c`, same sha256 as CB1's
  `packages/multimedia/nvidia-vaapi-driver/package.mk`): 0.0.18 plus, as CB1's recipe lists,
  PR #461 (allocation ABI of drivers 545+), #456 (context, surface and dma-buf lifetimes with two
  decoders, as Dolby Vision FEL uses), the get_device_uuid fix, #465 (the decoded-picture queue
  grows instead of overwriting), #460, #469-#473 (AV1, VP8, VC-1, picture indices, image
  pitches, 12-bit export) and #479; reviewed by Hades/CB1.
- CB1's two patches (unchanged, fuzz 0): `0001-propagate-picture-resolve-failures` (a failed
  picture resolve reaches the caller instead of passing as a good frame) and
  `0002-allocate-compact-main10-decoders` (Main10 decode slots allocated on demand on low-VRAM
  cards).
- Same build as Arch's `libva-nvidia-driver` (meson, `ffnvcodec-headers`, GStreamer's codec
  parsers); MIT.

## Why not Arch's libva-nvidia-driver
Arch has 0.0.19 (released 2026-12-10). It is not a superset of CB1's commit: each has changes
the other lacks, in the code that sizes and exports the decoded surfaces (CB1's has per-plane
block heights for multi-object exports and keeps a second file descriptor of each allocation;
0.0.19 has a reclaimable cache of detached surfaces, P012 re-import, a full HEVC inter-RPS
fix and multi-GPU device selection). CB1's Dolby Vision, FEL (two decoders), 10/12-bit and HDR
paths were qualified on CB1's version, so Act I ships that one. `provides=libva-nvidia-driver`,
`conflicts=libva-nvidia-driver`. Revisit when CB1 moves to a newer upstream release.

## Building (devtools clean chroot `~/Documents/Claude/acti-chroot`)
    cp -a pkg/libva-nvidia-driver-act1 "<Act I>/lab/build/"
    cd "<Act I>/lab/build/libva-nvidia-driver-act1" && MAKEFLAGS="-j16" makechrootpkg -c -r ~/Documents/Claude/acti-chroot -- --log
