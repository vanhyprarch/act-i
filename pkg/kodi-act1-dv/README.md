# kodi-act1-dv — Kodi 22 with LibreELEC × CB1's native Dolby Vision

Act I's Dolby Vision support (Settings → Device Settings → Experimental Features). Installs in
`/opt/kodi-act1-dv`, next to Act I's `kodi-gles`, and changes nothing outside that folder (its
licences go to `/usr/share/licenses/kodi-act1-dv`). Part of Act I's package list: every box has it; Jellyfin, Plex and Kodi use it while the Dolby Vision kernel runs.

## What it builds (one package, in this order)
Everything follows libreelec-CB1 tag `R2.1.0` (commit `a18faa24d972d471d4f38923fc494e918af0447c`),
`Generic` / x86_64 / GBM; every archive has the sha256 that CB1's recipes pin.

| Part | Source | On top |
| --- | --- | --- |
| LightGBM 4.7.0 (HDR10 AI estimator) | PyPI sdist | — |
| FFmpeg 9.0.2 | `CroqueMr/FFmpeg` @ `7b8d24a` (CB1's Generic series inside) | LibreELEC's configure set + VAAPI, libdrm, dav1d; no programs |
| libplacebo 7.387.0 | `CroqueMr/libplacebo` @ `5f00846` | CB1's 7 overlays (`libplacebo-cb1-*.patch`), OpenGL/GLES, no Vulkan |
| libbluray 1.5.1 | `CroqueMr/libbluray-cb1` @ `3ecc836` + libudfread `139a219` (its submodule) | **no BD-J** (no Java): Act I does not need Blu-ray Java menus |
| libdisplay-info 0.4.0 | freedesktop release (CB1's version; Arch has 0.3.0, without `cta-vic.h`) | — |
| Kodi 22.0 RC2 | `CroqueMr/xbmc` @ `15a6f81` (CB1's GBM series inside) | CB1's 68 overlays (`kodi-*.patch`, "cb1-v2") |
| CB1 Dolby Vision engine 2.0 | `CroqueMr/CB1` @ `5c84149` | CB1's 23 patches (`cb1-engine-*.patch`); compiled into Kodi (`dvbridge_core`) |

Kodi's internal libraries (libdvdcss/nav/read, crossguid, fstrcmp, flatbuffers 23.3.3, udfread
1.2.0) come from Kodi's own pins (mirrors.kodi.tv); the rest are Arch's packages.

## Changes of this package (not in CB1)
- Prefix `/opt/kodi-act1-dv` with an RPATH to its `lib`: the private FFmpeg, libplacebo,
  libbluray, libdisplay-info and LightGBM never meet Arch's. CB1's hard-coded `/usr/share/cb1` (L1/L3 model,
  external upscalers) is rewritten to `/opt/kodi-act1-dv/share/cb1`.
- libbluray without BD-J; the LibreELEC-only parts (appliance settings, DRM hand-off units,
  kodi.sh, secure updater) are not packaged; CB1 NScale is not included (not free software).
- Arch's CA bundle linked as Kodi's `cacert.pem` (as Arch's kodi does).

## Licences
Kodi as built here is GPL-3.0-only (the combined executable, as CB1's LICENSING.md states;
FFmpeg with `--enable-gpl --enable-version3` is GPL-3.0-or-later); the CB1 engine GPL-2.0-or-later (its additions);
libplacebo LGPL-2.1-or-later; libbluray LGPL-2.1-or-later; LightGBM MIT; the L1/L3 model
GPL-2.0-or-later (CB1's grant). Licence texts are installed with the package.

## Building (devtools clean chroot `~/Documents/Claude/acti-chroot`)
    cp -a pkg/kodi-act1-dv "<Act I>/lab/build/"
    # put the archives of lab/distfiles (all but the kernel) next to the PKGBUILD
    cd "<Act I>/lab/build/kodi-act1-dv" && MAKEFLAGS="-j16" makechrootpkg -c -r ~/Documents/Claude/acti-chroot -- --log
