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
| `kodi/addons33-schema.sql` | schema of Kodi's add-on database | Kodi | GPL-2.0-or-later |
| `kodi/skins/skin.act1`, `kodi/skins/skin.act1.jellyfin` | Act I's Kodi skins, built as overrides of Estuary (tools/kodi-act1-skin) | Kodi's Estuary skin, changed by Act I | GPL-2.0-or-later (Estuary) |
| `config/quickshell/act1/logos/jellyfin.svg` | Jellyfin logo | jellyfin/jellyfin-ux | CC BY-SA 4.0, © Jellyfin contributors |
| `config/quickshell/act1/logos/plex.svg` | Plex logo (recoloured) | Wikimedia Commons | public domain (below the threshold of originality) |
| `config/quickshell/act1/logos/youtube.svg` | YouTube logo | Wikimedia Commons | public domain (below the threshold of originality) |
| `config/quickshell/act1/logos/nowtv.svg` | NOW logo | Wikimedia Commons (`Now_logo.svg`) | public domain (trademark of Sky Group) |
| `config/quickshell/act1/logos/netflix.svg` | Netflix logo | Wikimedia Commons (`Netflix_2015_logo.svg`) | public domain (trademark of Netflix) |
| `config/quickshell/act1/logos/primevideo.svg` | Prime Video logo (its blue square removed: the tile is blue) | Wikimedia Commons (`Amazon_Prime_Video_logo_(2024).svg`) | public domain (trademark of Amazon) |
| `config/quickshell/act1/logos/disneyplus.svg` | Disney+ logo (lettering recoloured white for a dark tile) | Wikimedia Commons (`Disney+_logo.svg`) | public domain (trademark of Disney) |
| `config/quickshell/act1/logos/moonlight.svg` | Moonlight logo | the `moonlight-qt` package | GPL-3.0-or-later (Moonlight) |
| `install/flathub.flatpakrepo` | Flathub repository description | Flathub | — (data file) |

Jellyfin, Plex, YouTube, Moonlight, NOW, Netflix, Prime Video and Disney+ are trademarks of their respective owners; their logos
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
| JellyCon (Kodi add-on for Jellyfin) | GPL-2.0-only |
| PlexMod for Kodi (`script.plexmod`) | GPL-2.0-only |
| Kodi Python modules bundled with JellyCon / PlexMod: requests, urllib3, idna, certifi, chardet, six, kodi-six, dateutil, websocket, addon.signals | Apache-2.0, MIT, BSD-3-Clause, MPL-2.0, LGPL-2.1, GPL-3.0 (see each add-on's `addon.xml`) |
| VacuumTube (YouTube, Flathub `rocks.shy.VacuumTube`) and its Flatpak runtime | MIT; runtime: freedesktop.org components, each with its own license |

Source code: Arch Linux packages are built from the Arch Linux package sources
(gitlab.archlinux.org/archlinux/packaging), CachyOS kernel sources are published by CachyOS,
Kodi add-ons and VacuumTube by their projects. Act I's own builds (`kodi-gles`,
`python-bscpylgtv`) are built from the recipes and patches in `pkg/` of this repository.
