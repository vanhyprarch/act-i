# Third-party components

The Act I code in this repository is licensed under the GNU General Public License v2.0 only
(see [LICENSE](LICENSE)). The components below were made by others and keep their own
licenses.

## Files in this repository

| Path | What | Origin | License |
|---|---|---|---|
| `pkg/kodi/PKGBUILD`, `pkg/kodi/LICENSE` | build recipe of Act I's `kodi-gles` | Arch Linux's `kodi` package (gitlab.archlinux.org/archlinux/packaging/packages/kodi), changed by Act I | 0BSD (`pkg/kodi/LICENSE`) |
| `pkg/kodi/kodi-21.3-pcre2.patch` | Kodi: port to PCRE2 | Debian (Yavor Doganov), as carried by Arch Linux | GPL-2.0-or-later (Kodi) |
| `pkg/kodi/kodi-21.3-gbm-atomic-modeset.patch` | Kodi: atomic modeset on GBM | Kodi upstream (xbmc/xbmc#28246), as carried by Arch Linux | GPL-2.0-or-later (Kodi) |
| `pkg/kodi/kodi-python-threadstate.patch` | Kodi: Python thread state fixes | Kodi upstream (xbmc/xbmc#27320, #27365), backported by Flathub tv.kodi.Kodi | GPL-2.0-or-later (Kodi) |
| `pkg/kodi/kodi-alsa-unknown-chmap.patch` | Kodi: standard channel layout when ALSA reports an all-unknown channel map | Act I | GPL-2.0-or-later (it modifies Kodi) |
| `pkg/linux-act1-dv/PKGBUILD`, `pkg/linux-act1-dv/config.x86_64` | build recipe and configuration of the Dolby Vision kernel (`linux-act1-dv`) | Arch Linux's `linux` package (Jan Alexander Steffens), changed by Act I | 0BSD (Arch packaging, as `pkg/kodi/LICENSE`) |
| `pkg/linux-act1-dv/*.patch` (49) | Intel/AMD display, HDMI, Dolby Vision, HDR10+ and 3D patches | LibreELEC × CB1 R2.1.0 (github.com/CroqueMr/libreelec-CB1, commit a18faa24), unchanged | GPL-2.0-only (Linux; CB1's changes keep the MIT/GPL-2.0-compatible notices of the files they touch) |
| `pkg/kodi-act1-dv/PKGBUILD` | build recipe of the Dolby Vision Kodi (`kodi-act1-dv`) and its private libraries | Act I, based on `pkg/kodi` (Arch's kodi) and LibreELEC × CB1 R2.1.0's package files | 0BSD (as `pkg/kodi/LICENSE`) |
| `pkg/kodi-act1-dv/kodi-*.patch` (68), `cb1-engine-*.patch` (23), `libplacebo-cb1-*.patch` (7) | CB1's patches to its Kodi fork, its Dolby Vision engine and libplacebo | LibreELEC × CB1 R2.1.0, unchanged | GPL-2.0-or-later (Kodi, CB1 engine); libplacebo additions GPL-2.0-or-later / LGPL-2.1-or-later per file |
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
| Linux kernel, Arch (`linux`) and CachyOS (`linux-cachyos-rc`, Experimental Kernel) | GPL-2.0-only |
| Kodi (`kodi-gles`, built by Act I with the patches above), inputstream.adaptive | GPL-2.0-or-later |
| Moonlight (`moonlight-qt`) | GPL-3.0-or-later |
| bscpylgtv (`python-bscpylgtv`, built by Act I from the PyPI release) | MIT |
| Dolby Vision kernel (`linux-act1-dv`, built by Act I): Linux 7.4-rc4 with LibreELEC × CB1's patches | GPL-2.0-only |
| Dolby Vision Kodi (`kodi-act1-dv`, built by Act I, in `/opt/kodi-act1-dv`): LibreELEC × CB1's Kodi 22 fork with the CB1 Dolby Vision engine | GPL-3.0-only for the combined Kodi executable (as CB1 states for this build); CB1 engine GPL-2.0-or-later |
| …its private libraries: FFmpeg 9.0.2 (CB1 fork, `--enable-gpl --enable-version3`), libplacebo (CB1 fork), libbluray (CB1 fork, no BD-J), libdisplay-info 0.4.0, LightGBM 4.7.0, CB1's L1/L3 metadata model | FFmpeg GPL-3.0-or-later; libplacebo, libbluray LGPL-2.1-or-later; libdisplay-info MIT; LightGBM MIT; L1/L3 model GPL-2.0-or-later (its author's grant of 2026-10-22) |
| JellyCon (Kodi add-on for Jellyfin) | GPL-2.0-only |
| PlexMod for Kodi (`script.plexmod`) | GPL-2.0-only |
| Kodi Python modules bundled with JellyCon / PlexMod: requests, urllib3, idna, certifi, chardet, six, kodi-six, dateutil, websocket, addon.signals | Apache-2.0, MIT, BSD-3-Clause, MPL-2.0, LGPL-2.1, GPL-3.0 (see each add-on's `addon.xml`) |
| VacuumTube (YouTube, Flathub `rocks.shy.VacuumTube`) and its Flatpak runtime | MIT; runtime: freedesktop.org components, each with its own license |

Source code: Arch Linux packages are built from the Arch Linux package sources
(gitlab.archlinux.org/archlinux/packaging), CachyOS kernel sources are published by CachyOS,
Kodi add-ons and VacuumTube by their projects. Act I's own builds (`kodi-gles`,
`python-bscpylgtv`, `linux-act1-dv`, `kodi-act1-dv`) are built from the recipes and patches in
`pkg/` of this repository; the Dolby Vision kernel and Kodi fetch their sources at the fixed
versions and checksums of LibreELEC × CB1 R2.1.0 (kernel.org / GitHub tarballs of
CroqueMr/xbmc, CroqueMr/CB1, CroqueMr/FFmpeg, CroqueMr/libplacebo, CroqueMr/libbluray-cb1).
CB1 NScale (CB1's separately licensed upscaler) is not included.

Dolby, Dolby Vision and the double-D symbol are trademarks of Dolby Laboratories; HDR10+ is a
trademark of HDR10+ Technologies. They are named in Act I only as video formats. Act I's
Dolby Vision support is LibreELEC × CB1's independent implementation (no Dolby SDK); neither
Act I nor CB1 is certified by, affiliated with or endorsed by Dolby or HDR10+ Technologies.
