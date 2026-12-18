# egl-gbm-act1 — NVIDIA's GBM EGL platform library, as LibreELEC × CB1 builds it

On NVIDIA, EGL on GBM (Kodi, the menu) goes through NVIDIA's external platform library
`libnvidia-egl-gbm`. Installed only on NVIDIA PCs, with `nvidia-open-act1-dv`, Arch's
`nvidia-utils` 620.73.04 and Arch's `eglexternalplatform` 1.2.1 (CB1 builds the same 1.2.1 tag,
unpatched).

## What it is
- NVIDIA's egl-gbm **1.1.4** (the archive CB1 and Arch both use, sha256 `9738d796…`); the tag
  still builds the library file name 1.1.3, checked in prepare() as CB1 does.
- **CB1's patch** `nvidia_egl-gbm-9000-hook-safety` (by Hades; unchanged, fuzz 0, sha256 = CB1's
  source lock): eglChooseConfig with EGL_NATIVE_VISUAL_ID allocated the caller's count instead of
  the matching count (a heap overflow) and read a NULL attribute list; eglCreatePbufferSurface
  read the display before checking it and leaked a reference. Kodi does not reach these today
  (the patch says so; in Kodi only RetroPlayer creates pbuffers), but Act I follows CB1.
- Arch's `15_nvidia_gbm.json` (the same content as upstream's `src/15_nvidia_gbm.json`, which
  CB1 installs). `provides=egl-gbm, libnvidia-egl-gbm.so=1`, `conflicts=egl-gbm`: nvidia-utils'
  dependency on egl-gbm is met by it. MIT.

## Building (devtools clean chroot `~/Documents/Claude/acti-chroot`)
    cp -a pkg/egl-gbm-act1 "<Act I>/lab/build/"
    cd "<Act I>/lab/build/egl-gbm-act1" && MAKEFLAGS="-j16" makechrootpkg -c -r ~/Documents/Claude/acti-chroot -- --log
