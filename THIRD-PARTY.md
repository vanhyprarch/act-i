# Third-party components

The Act I code in this repository is licensed under the GNU General Public License v2.0 only
(see [LICENSE](LICENSE)). The components below were made by others and keep their own
licenses.

## Files in this repository

| Path | What | Origin | License |
|---|---|---|---|
| `pkg/kodi/PKGBUILD`, `pkg/kodi/LICENSE` | build recipe of Act I's former `kodi-gles` (not shipped since 2026.12-beta) | Arch Linux's `kodi` package (gitlab.archlinux.org/archlinux/packaging/packages/kodi), changed by Act I | 0BSD (`pkg/kodi/LICENSE`) |
| `pkg/kodi/kodi-21.3-pcre2.patch` | Kodi: port to PCRE2 | Debian (Yavor Doganov), as carried by Arch Linux | GPL-2.0-or-later (Kodi) |
| `pkg/kodi/kodi-21.3-gbm-atomic-modeset.patch` | Kodi: atomic modeset on GBM | Kodi upstream (xbmc/xbmc#28246), as carried by Arch Linux | GPL-2.0-or-later (Kodi) |
| `pkg/kodi/kodi-python-threadstate.patch` | Kodi: Python thread state fixes | Kodi upstream (xbmc/xbmc#27320, #27365), backported by Flathub tv.kodi.Kodi | GPL-2.0-or-later (Kodi) |
| `pkg/kodi/kodi-alsa-unknown-chmap.patch` | Kodi: standard channel layout when ALSA reports an all-unknown channel map | Act I | GPL-2.0-or-later (it modifies Kodi) |
| `pkg/linux-act1-dv/PKGBUILD`, `pkg/linux-act1-dv/config.x86_64` | build recipe and configuration of the Dolby Vision kernel (`linux-act1-dv`) | Arch Linux's `linux` package (Jan Alexander Steffens), changed by Act I | 0BSD (Arch packaging, as `pkg/kodi/LICENSE`) |
| `pkg/linux-act1-dv/*.patch` (58) | Intel/AMD display, HDMI, Dolby Vision, HDR10+ and 3D patches | LibreELEC × CB1 R2.2.0 (github.com/CroqueMr/libreelec-CB1, commit 93e1396a), unchanged | GPL-2.0-only (Linux; CB1's changes keep the MIT/GPL-2.0-compatible notices of the files they touch) |
| `pkg/kodi-act1-dv/PKGBUILD` | build recipe of the Dolby Vision Kodi (`kodi-act1-dv`) and its private libraries | Act I, based on `pkg/kodi` (Arch's kodi) and LibreELEC × CB1 R2.2.0's package files | 0BSD (as `pkg/kodi/LICENSE`) |
| `pkg/kodi-act1-dv/kodi-*.patch` (170), `libplacebo-cb1-*.patch` (14) | CB1's patches to its Kodi fork and to libplacebo | LibreELEC × CB1 R2.2.0, unchanged | GPL-2.0-or-later (Kodi); libplacebo additions GPL-2.0-or-later / LGPL-2.1-or-later per file |
| `pkg/nvidia-open-act1-dv/PKGBUILD` | build recipe of the NVIDIA open kernel modules for Act I's kernel (`nvidia-open-act1-dv`) | Act I, based on Arch Linux's `nvidia-open` package and LibreELEC × CB1 R2.2.0's package file | 0BSD (as `pkg/kodi/LICENSE`) |
| `pkg/nvidia-open-act1-dv/nvidia-open-kernel-modules-*.patch` (22) | CB1's patches to NVIDIA's open kernel modules: deep colour, Dolby Vision, HDR10+, LLDV, 4:2:2 12-bit | LibreELEC × CB1 R2.2.0, unchanged | MIT OR GPL-2.0-only (NVIDIA's open kernel modules) |
| `pkg/egl-gbm-act1/PKGBUILD`, `15_nvidia_gbm.json`, `egl-gbm-9000-hook-safety.patch` | build recipe of NVIDIA's GBM EGL platform library with CB1's patch | Act I, based on Arch Linux's `egl-gbm` package (recipe, JSON); patch: LibreELEC × CB1 R2.2.0 (Hades), unchanged | recipe 0BSD; JSON and patch MIT (egl-gbm) |
| `pkg/libva-nvidia-driver-act1/PKGBUILD`, `*.patch` (2) | build recipe of CB1's VA-API driver for NVIDIA and CB1's two patches to it | Act I, based on Arch Linux's `libva-nvidia-driver` package; patches: LibreELEC × CB1 R2.2.0, unchanged | recipe 0BSD; patches MIT (nvidia-vaapi-driver) |
| `extras/makemkv/ffmpeg9.patch` | MakeMKV's open-source part: build with FFmpeg 9 (used only by the optional recipe the user runs; MakeMKV itself is not in this repository) | AUR package `makemkv` (Fabio Loli) | LGPL-2.1-or-later (makemkv-oss) |
| `kodi/addons33-schema.sql` | schema of Kodi's add-on database | Kodi | GPL-2.0-or-later |
| `kodi/skins/skin.act1`, `kodi/skins/skin.act1.jellyfin` | Act I's Kodi skins, built as overrides of Estuary (tools/kodi-act1-skin) | Kodi's Estuary skin, changed by Act I | GPL-2.0-or-later (Estuary) |
| `config/quickshell/act1/logos/jellyfin.svg` | Jellyfin logo | jellyfin/jellyfin-ux | CC BY-SA 4.0, © Jellyfin contributors |
| `config/quickshell/act1/logos/plex.svg` | Plex logo (recoloured) | Wikimedia Commons | public domain (below the threshold of originality) |
| `config/quickshell/act1/logos/youtube.svg` | YouTube logo | Wikimedia Commons | public domain (below the threshold of originality) |
| `config/quickshell/act1/logos/kodi.svg` | Kodi logo (lettering recoloured white for a dark tile) | Wikimedia Commons (`Kodi-side-by-side.svg`) | public domain (trademark of the XBMC Foundation) |
| `config/quickshell/act1/logos/nowtv.svg` | NOW logo | Wikimedia Commons (`Now_logo.svg`) | public domain (trademark of Sky Group) |
| `config/quickshell/act1/logos/netflix.svg` | Netflix logo | Wikimedia Commons (`Netflix_2015_logo.svg`) | public domain (trademark of Netflix) |
| `config/quickshell/act1/logos/primevideo.svg` | Prime Video logo (its blue square removed: the tile is blue) | Wikimedia Commons (`Amazon_Prime_Video_logo_(2024).svg`) | public domain (trademark of Amazon) |
| `config/quickshell/act1/logos/disneyplus.svg` | Disney+ logo (lettering recoloured white for a dark tile) | Wikimedia Commons (`Disney+_logo.svg`) | public domain (trademark of Disney) |
| `config/quickshell/act1/logos/moonlight.svg` | Moonlight logo | the `moonlight-qt` package | GPL-3.0-or-later (Moonlight) |
| `install/flathub.flatpakrepo` | Flathub repository description | Flathub | — (data file) |

Jellyfin, Plex, Kodi, YouTube, Moonlight, NOW, Netflix, Prime Video and Disney+ are trademarks of their respective owners; their logos
are used only to identify the apps that Act I launches. Details of the logos:
`config/quickshell/act1/logos/README.md`.

## Software in the Act I ISO and on installed systems

Act I is built from these projects; none of them is part of this repository's code.

| Component | License |
|---|---|
| Arch Linux packages (Linux, systemd, Mesa, PipeWire, Hyprland, Quickshell, Qt, …) | each package's own; installed in `/usr/share/licenses/<package>/` |
| Linux kernel, Arch's (`linux`: the rescue kernel) | GPL-2.0-only |
| Moonlight (`moonlight-qt`) | GPL-3.0-or-later |
| bscpylgtv (`python-bscpylgtv`, built by Act I from the PyPI release) | MIT |
| Dolby Vision kernel (`linux-act1-dv`, built by Act I): Linux 7.4-rc4 with LibreELEC × CB1's patches | GPL-2.0-only |
| Dolby Vision Kodi (`kodi-act1-dv`, built by Act I, in `/opt/kodi-act1-dv`): LibreELEC × CB1's Kodi 22 fork with the CB1 Dolby Vision engine | GPL-3.0-only for the combined Kodi executable (as CB1 states for this build); CB1 engine GPL-2.0-or-later |
| …its private libraries: FFmpeg 9.0.2 (CB1 fork, `--enable-gpl --enable-version3`), libplacebo (CB1 fork), libbluray 1.5.2 (CB1 fork) with its BD-J jars (Blu-ray Java menus; the jar bundles the core of ASM 5.0.4), libdisplay-info 0.4.0, LightGBM 4.7.0, CB1's L1/L3 metadata model | FFmpeg GPL-3.0-or-later; libplacebo, libbluray and its jars LGPL-2.1-or-later; ASM BSD-3-Clause; libdisplay-info MIT; LightGBM MIT; L1/L3 model GPL-2.0-or-later (its author's grant of 2026-10-22); the engine's third-party notices are installed with the package |
| NVIDIA open kernel modules (`nvidia-open-act1-dv`, built by Act I for `linux-act1-dv`, NVIDIA PCs only): NVIDIA open-gpu-kernel-modules 620.73.04 with LibreELEC × CB1's patches | MIT OR GPL-2.0-only |
| VA-API driver for NVIDIA (`libva-nvidia-driver-act1`, built by Act I, NVIDIA PCs only): nvidia-vaapi-driver (elFarto) at CB1's commit with CB1's patches | MIT |
| GBM EGL platform library for NVIDIA (`egl-gbm-act1`, built by Act I, NVIDIA PCs only): egl-gbm 1.1.4 with CB1's patch | MIT |
| NVIDIA open kernel modules for the rescue kernel (Arch's `nvidia-open` 620.73.04, NVIDIA PCs only) | MIT OR GPL-2.0-only |
| NVIDIA's userspace driver (Arch's `nvidia-utils` 620.73.04: OpenGL/EGL, GBM backend, NVDEC/CUDA, GSP firmware, nvidia-smi), installed only on NVIDIA PCs, with Arch's `eglexternalplatform` | `nvidia-utils`: proprietary (NVIDIA Software License); `eglexternalplatform`: MIT |
| Java runtime (Arch's `jre21-openjdk`, for Blu-ray Java menus) | GPL-2.0-only with the Classpath Exception |
| JellyCon (Kodi add-on for Jellyfin) | GPL-2.0-only |
| PlexMod for Kodi (`script.plexmod`) | GPL-2.0-only |
| Kodi Python modules bundled with JellyCon / PlexMod: requests, urllib3, idna, certifi, chardet, six, kodi-six, dateutil, websocket, addon.signals | Apache-2.0, MIT, BSD-3-Clause, MPL-2.0, LGPL-2.1, GPL-3.0 (see each add-on's `addon.xml`) |
| VacuumTube (YouTube, Flathub `rocks.shy.VacuumTube`) and its Flatpak runtime | MIT; runtime: freedesktop.org components, each with its own license |

Source code: Arch Linux packages are built from the Arch Linux package sources
(gitlab.archlinux.org/archlinux/packaging), Kodi add-ons and VacuumTube by their projects.
Act I's own builds (`python-bscpylgtv`, `linux-act1-dv`, `kodi-act1-dv`, `nvidia-open-act1-dv`,
`libva-nvidia-driver-act1`, `egl-gbm-act1`) are built from the recipes and patches in `pkg/` of this
repository; they fetch their sources at the fixed versions and checksums of LibreELEC × CB1
R2.2.0 (kernel.org / GitHub tarballs of CroqueMr/xbmc, CroqueMr/CB1, CroqueMr/FFmpeg,
CroqueMr/libplacebo, CroqueMr/libbluray-cb1, NVIDIA/open-gpu-kernel-modules,
elFarto/nvidia-vaapi-driver, NVIDIA/egl-gbm). Each release also carries the source archive of the packages
Act I builds itself (`act1-sources-VERSION.tar`: those archives, the recipes and a MANIFEST).
CB1 NScale (CB1's separately licensed upscaler) is not included, nor is any NVIDIA proprietary
file (Act I installs Arch's `nvidia-utils` package as it is).

Dolby, Dolby Vision and the double-D symbol are trademarks of Dolby Laboratories; HDR10+ is a
trademark of HDR10+ Technologies. They are named in Act I only as video formats. Act I's
Dolby Vision support is LibreELEC × CB1's independent implementation (no Dolby SDK); neither
Act I nor CB1 is certified by, affiliated with or endorsed by Dolby or HDR10+ Technologies.
