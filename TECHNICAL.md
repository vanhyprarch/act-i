# Act I — technical overview

How Act I is built: the session, the files in this repository, what an installed box has
outside it, the ISO, updates and logs. For what Act I is and how to install it, see the
[README](README.md).

## Architecture

```
tty1 autologin ─▶ ~/.bash_profile ─▶ bin/act1-session (loop)
                                       │
       ┌───────────────────────────────┼───────────────────────────────┐
       ▼                               ▼                               ▼
  Menu: Hyprland + Quickshell     Kodi on bare KMS (GBM)        Moonlight on bare KMS
  (home / Settings)               CB1's Kodi 22, ALSA passthr.  EGLFS UI + DRM renderer
       │  act1-ctl kodi [jellyfin|plex]|moonlight ─▶ Hyprland exits ─▶ app runs ─▶ back to the menu
```

**Kodi apps.** One Kodi — LibreELEC × CB1's Kodi 22 (`/opt/kodi-act1-dv`, package `kodi-act1-dv`) — one data folder per menu entry (`KODI_DATA`, see
`kodi_app` in `bin/act1-session`): Jellyfin = `~/.kodi-jellyfin`, Plex = `~/.kodi-plex`, Kodi as it
is (its own Estuary, sources and add-ons; Playback / Audio / Subtitles of Multimedia Servers apply) = `~/.kodi-kodi`. An app
entry (`ACT1_KODI_LAUNCH`, e.g. `script.plexmod`) runs with `skin.act1` — Estuary with
a black home screen (`tools/kodi-act1-skin`), no splash — and `service.act1` opens the
app at start and quits Kodi when the user leaves it.
Act I's skins are built on CB1's Estuary; CB1's Kodi quits on SIGTERM (act1-session). Before
2026.12-beta Act I also had Arch's Kodi 21 (`kodi-gles`) and "-dv" folders for CB1's Kodi while the Dolby
Vision kernel ran; the beta's migration (`install/migrations/2026.12-beta.sh`) kept one folder per app.

Kodi and Moonlight each own the display (DRM master) while they run; there is no
compositor in between (zero-copy, HDR metadata set directly, no explicit-sync issues).

Before the menu, Kodi or Moonlight starts, `act1-video session` installs a runtime EDID
override (`act1-edid`) that steers the HDMI colour format: by default the best that fits
each mode (RGB 10-bit, else YCbCr 4:2:0 10-bit, else RGB 8-bit), so e.g. Intel outputs
4K50/60 as **YCbCr 4:2:0 10-bit** instead of RGB 8-bit. Settings → Device Settings → Video.

## Layout

| Path | What |
|---|---|
| `bin/act1-session` | session loop: menu ⇄ Kodi ⇄ Moonlight; display/audio handover, Kodi shutdown watchdog, logs |
| `bin/act1-ctl` | called by the menu: `kodi [jellyfin\|plex]`, `moonlight`, `shell`, `poweroff`, `reboot` |
| `bin/act1-gaming` | Moonlight tile: hands the display to act1-session (Moonlight on KMS); on NVIDIA Moonlight stays a fullscreen window inside Hyprland |
| `bin/act1-moonlight` | Moonlight launcher: `--kms` (Intel / AMD: DRM renderer, UI scale, VRR) or `--hyprland` (NVIDIA: Vulkan renderer in a fullscreen Hyprland window, automatic HDR switch while it runs); audio channels, logs |
| `bin/act1-video` | Settings → Device Settings → Video: modes and formats of the TV, try-and-revert changes, profile before each start (`session menu\|media`) |
| `bin/act1-edid` | (root) the TV's own EDID (from the cable while overridden), install an EDID profile (`auto`/`y420`/`rgb10`/`rgb8`/`off`), bits per colour now |
| `bin/act1-keymap`, `act1-keymap-sync` | follow the system keyboard (localectl) in Hyprland and Kodi |
| `bin/act1-bt-agent` | BlueZ agent (NoInputNoOutput, auto-accept) for pairing from the menu |
| `bin/act1-pad` | controllers drive the menu (D-pad/left stick = arrows, bottom = Enter, right = Esc, uinput, only while the menu has the focus); Home held 2 s closes an app. `--kodi` (started by act1-session next to Kodi): any controller drives Jellyfin/Plex with arrows, bottom = Enter (select), right = Esc (back); other buttons do nothing |
| `bin/act1-keyboard` | Settings → Device Settings → Keyboard: the system keyboard layout (localectl; act1-keymap.path carries it to Hyprland/Kodi) |
| `bin/act1-bt-iface` | Settings → Bluetooth → Bluetooth Interfaces: list USB Bluetooth adapters (also turned-off ones), turn one on/off now and at boot (USB de-authorize + udev rule) |
| `bin/act1-bt-power` | Settings → Bluetooth → Bluetooth Power Saving: on (Linux default) or off (adapters refuse devices' sniff mode: for devices that drop a few seconds after connecting); kept in `/etc/act1/bluetooth.conf`, re-applied by `act1-bt-power.service` whenever an adapter comes on |
| `bin/act1-bt-connect` | after pairing, connects the pad's HID channels on the link still up (no 8 s reconnect) |
| `~/.cache/act1/menu-background.png` | dithered menu background for this screen (made by `tools/act1-menu-background`, not in git) |
| `~/.config/act1/settings.conf` | settings chosen in the menu (not in git), e.g. `AUDIO_CHANNELS`, `MEDIA_*` |
| `config/act1/act1.conf` | Act I settings (`MOONLIGHT_UI_SCALE`, `MOONLIGHT_VRR`) |
| `config/hypr/hyprland.lua` | Hyprland (menu host) |
| `config/quickshell/act1/` | menu: Home = Apple TV-style grid of app tiles (Jellyfin, Plex, YouTube, Moonlight, added apps, Add App; 5 columns, logos in `logos/`, + settings / power), Settings → Apps (reorder / hide pre-installed / remove / update added apps, App Optional HDR), Device Settings (Bluetooth controllers, Video, Audio output, Network, System Time), Multimedia Servers (with Dolby Vision Settings) |
| `config/systemd/user/` | bt agent, keymap watcher, TV volume keys |
| `config/systemd/system/act1-hdmi-hbr.service` | root service running a copy of `bin/act1-hdmi-hbr` from `/usr/local/lib/act1/` |
| `config/systemd/system/act1-bt-power.service` | root service running a copy of `bin/act1-bt-power watch` from `/usr/local/lib/act1/` |
| `config/udev/` | controller hidraw/IMU access (gyro), uinput for act1-pad |
| `config/modules-load/` | modules loaded at boot (installed by `install/act1-setup`): `uinput` (act1-pad), `sg` (`/dev/sgX` for optical drives, used by a decryption program the user installs, see `extras/makemkv`) |
| `config/modprobe/act1-nvidia.conf`, `bin/act1-nvidia-kms`, `config/systemd/system/act1-nvidia-kms.service` | NVIDIA (experimental, Turing and newer): LibreELEC × CB1's module options (12-bit HDMI, KMS) and `nvidia-drm` loaded before the menu and Kodi (as CB1's nvidia-kms.service); installed by `install/act1-setup`, inert without such a GPU; on the rescue kernel it loads Arch's `nvidia-open` modules (no CB1 patches) |
| `extras/makemkv/` | optional, not part of Act I: recipe the user runs on a box (`makepkg -si`, explicit EULA acceptance) to build MakeMKV (commercial) from its official sources, without GUI; Kodi's libbluray then uses its `libmmbd` for encrypted Blu-ray discs (libaacs must not be installed) |
| `config/wireplumber/` | prefer HDMI audio over the internal USB jack |
| `config/limits/` | thread priority for group `audio` (Moonlight, PipeWire) |
| `config/pacman/README.md` | pinned packages and how to update them |
| `kodi/service.act1/` | Kodi add-on: app mode (open the app, quit Kodi when it closes); data and navigation of the Jellyfin home (`jellyfin_home.py`) |
| `kodi/skins/` | Act I Kodi skins (overrides of Estuary): `skin.act1` (Plex, black home), `skin.act1.jellyfin` (Jellyfin home) |
| `kodi/keymaps/act1.xml` | Esc = Back on the home screen |
| `tools/kodi-act1-addon` | link + enable service.act1 (and `skin.act1`) (run before every Kodi start) |
| `tools/kodi-act1-skin` | build an Act I skin (`kodi/skins/<id>` over Estuary symlinks) in `$KODI_DATA`, splash off |
| `install/act1-boot-splash` | boot without text: Plymouth theme `config/plymouth/act1` (logo `branding/act-i-logo.svg` + "Act I" on the menu background, images by `tools/act1-splash-images`), quiet kernel, boot menu hidden (hold Space at power on), splash kept until the menu |
| `tools/act1-menu-background` | menu background gradient dithered at the screen's resolution (no 8-bit banding) |
| `tools/kodi-settings.py` | Kodi baseline (passthrough, JSON-RPC, no add-on updates); `--set id=value`; `--audio pcm`; `--full-volume` |
| `tools/kodi-install-addon` | install an add-on (+ optional third-party repository zip) into the running Kodi |
| `tools/kodi-install-jellycon` | install JellyCon from the official Jellyfin repo |
| `tools/kodi-playtest` | play a file via JSON-RPC and report HDMI mode / HDR infoframe |
| `tools/act1-edid.py` | EDID analysis (modes, HDMI limits, which formats fit) and the profile builder used by `act1-edid` / `act1-video` |
| `tools/act1-ddc-edid.py` | read the TV's EDID over DDC (I2C 0x50), used while an override hides it |
| `tools/sdl-gyro-test.py` | check controller gyro/accel through SDL3 |
| `tools/act1-monitor.py`, `act1-monitor-report.py` | resource sampling (CPU/GPU/RAM/temp/net) |
| `tools/setup-moonlight` | install Moonlight (official Arch package) |
| `bin/act1-audio` | the one audio output of Act I (Settings → Audio): HDMI (capabilities from the ELD), S/PDIF (Dolby Digital / DTS set in the menu), analog / USB (PCM); channel setting; applied to PipeWire, Moonlight and Kodi (device, channels, passthrough); Volume Control: system volume, Keep System / Kodi Volume at 100% |
| `bin/act1-tv-volume` | Settings → Audio → Control TV Volume with Volume Keys: service (`act1-tv-volume.service`) sending the volume / mute keys of any keyboard or remote to an LG webOS TV over the network (`pkg/python-bscpylgtv`); TV address + pairing from the menu, pairing keys in `~/.config/act1/lgtv-keys.json` |
| `bin/act1-hdmi-hbr` | keeps Intel HDMI audio in HBR mode while TrueHD / DTS-HD plays (i915 drops it on the HDR modeset after audio start) |
| `bin/act1-time` | Settings → System Time: time zones by region, current zone / NTP state, set the zone (timedated) |
| `bin/act1-kernel` | boot entries: Act I's kernel (`linux-act1-dv`, LibreELEC × CB1; `act1-dv.conf`, the default) and Arch's `linux` as the rescue entry ("Act I rescue (standard Linux kernel)"); `setup` (installer, 2026.12-beta migration), `status` (the Home shows a notice while the rescue kernel runs). Hidden boot menu: hold Space at power on |
| `bin/act1-youtube` | YouTube tile: VacuumTube (Flathub `rocks.shy.VacuumTube`, YouTube's TV interface) fullscreen in the menu's Hyprland; sets a few of its settings at every start |
| `bin/act1-setting` | get / set one menu setting in `~/.config/act1/settings.conf` |
| `bin/act1-dv` | Settings → Multimedia Servers → Dolby Vision Settings (`DvSettingsPage.qml`): CB1's playback circuits (Automatic by the TV's EDID: Dolby Vision / HDR10+ / HDR10, or Manual) and the TV's figures; act1-session writes them as `dvbridge.*` into the apps' guisettings.xml before each start. TV capabilities: `tools/act1-edid.py caps` |
| `bin/act1-content-type` | HDMI content type sent to the TV: Cinema for Jellyfin / Plex (set before each Kodi start) and for web apps (window rule in `hyprland.lua`), Game for Moonlight (its own), Graphics for everything else |
| `bin/act1-webapps` | web apps (Settings → Apps → Web Apps): streaming services in Google Chrome, kiosk; Chrome installed into Act I's own Flatpak installation (`config/flatpak/act1-webapps.conf`, `/var/lib/act1/flatpak`) only while a web app is on, a profile per web app in `~/.local/share/act1/webapps/<id>` (erased when turned off), daily update by `act1-webapps-update.timer` |
| `bin/act1-apps` | apps: home grid (pre-installed shown/hidden + apps added from Flathub, tile colours from the icon), Flathub suggestions/search, install / remove / update (system-wide), launch fullscreen |
| `bin/act1-close-app` | close the app on screen (Esc held 2 s, Hyprland timer) — close, then kill after 3 s |
| `bin/act1-network` | Settings → Network: interfaces, SSH server on/off (`ssh status|on|off`), Wi-Fi (networks, join with password on stdin through NetworkManager's D-Bus, forget, on/off) and IPv4 (DHCP / manual) through NetworkManager; restores the previous settings if the gateway doesn't answer after a change |
| `bin/act1-hdr-auto` | on/off Hyprland's automatic HDR switch (off by default; on only while an app whose Settings → App HDR switch is on runs; repairs a colour space stuck at BT2020) |
| `bin/act1-media` | Settings → Multimedia Servers (frame rate/resolution matching, delay, passthrough, streaming quality, direct play HEVC/AV1, GPU decoders via VA-API), applied at every Kodi start to Kodi and JellyCon/PlexMod |
| `bin/act1-hw` | hardware detection (GPU driver/vendor, TV connector, 4K, Kodi HDMI audio device, `NVIDIA`: none / turing / old, from the PCI bus) |
| `install/packages-nvidia.txt` | the NVIDIA set (nvidia-open-act1-dv, egl-gbm-act1, libva-nvidia-driver-act1, Arch's nvidia-utils held at CB1's 620.73.04, Arch's nvidia-open of the same version for the rescue kernel): installed by the installer and by `act1-update` (release manifest `install_nvidia`) only when `act1-hw NVIDIA` = turing |
| `install/act1-install` | installer: wipes a disk (2 GiB EFI + btrfs root: subvolumes `@` = / with /home, `@log`, `@pkg`; zstd), installs Arch + Act I from the offline repo |
| `install/build-repo` | offline repository: `packages*.txt` + deps at the versions installed here |
| `install/build-iso` | installer ISO (archiso releng + Act I + offline repo), Ventoy-friendly |
| `bin/act1-update`, `tools/act1-release` | Settings → Update: check, install and roll back releases; make a release from this machine |
| `website/` | the home page of vanhyprarch.it/acti (static; see `website/README.md`) |
| `assets/readme/` | banner and screenshots of the README (WebP, 1600×900) |
| `tools/act1-dv-settings-check` | at a CB1 update: compares two kodi-act1-dv builds' definitions of the `dvbridge.*` settings `bin/act1-dv` writes (and lists new ones); decisions in `pkg/kodi-act1-dv/README.md` |
| `tools/act1-publish` | publishes this repository on GitHub as one summary commit per publication (branch `public`, without the private notes `docs/` and `CLAUDE.md`; privacy check first) |
| `install/act1-initramfs-combine` | used by build-iso: one live initramfs with the modules of both kernels, so Ventoy's normal mode boots every entry |
| `tools/act1-sources-tar` | for a release: the GPL source archive of the packages Act I builds itself (recipes from a commit, the exact source archives, MANIFEST, README; reproducible); `tools/act1-release --sources` attaches it (not downloaded by boxes) |
| `pkg/nvidia-open-act1-dv`, `pkg/libva-nvidia-driver-act1`, `pkg/egl-gbm-act1` | NVIDIA PCs (Turing+, experimental), as CB1: patched open kernel modules for linux-act1-dv, CB1's VA-API driver, egl-gbm with CB1's patch (with Arch's `nvidia-utils` 620.73.04) |

## Installed outside the repo (for future packaging)

- Packages: `kodi-act1-dv kodi-eventclients hyprland quickshell
  xdg-desktop-portal-hyprland moonlight-qt intel-media-driver vulkan-intel pipewire
  wireplumber pipewire-pulse pipewire-alsa alsa-utils sof-firmware bluez bluez-utils
  python-dbus rtkit foot grim wtype noto-fonts inter-font ttf-material-symbols-variable
  ffmpeg edid-decode(v4l-utils) drm-info intel-gpu-tools lm_sensors unzip`
- `/etc/sudoers.d/10-<user>-nopasswd`, `/etc/systemd/system/getty@tty1.service.d/autologin.conf`
- `/usr/local/lib/act1/act1-hdmi-hbr` + `/etc/systemd/system/act1-hdmi-hbr.service` (enabled)
- `/usr/local/lib/act1/act1-bt-power` + `/etc/systemd/system/act1-bt-power.service` (enabled); `/etc/act1/bluetooth.conf` only when Bluetooth Power Saving is off
- `/etc/sysctl.d/90-act1-console.conf` (only critical kernel messages on the text console)
- `/etc/modules-load.d/act1-uinput.conf`, `/etc/modules-load.d/act1-sg.conf`
- `/etc/modprobe.d/act1-nvidia.conf`, `/usr/local/lib/act1/act1-nvidia-kms` + `/etc/systemd/system/act1-nvidia-kms.service` (enabled; does nothing without an NVIDIA GPU)
- `/etc/polkit-1/rules.d/50-act1-{timezone,keyboard}.rules` (menu may set the time zone and the keyboard layout)
- boot splash (`install/act1-boot-splash`): `/usr/share/plymouth/themes/act1`, `/etc/plymouth/plymouthd.conf`, `plymouth` hook in `/etc/mkinitcpio.conf`, `quiet splash …` in the boot entries, `timeout 0` in loader.conf, `plymouth-quit.service.d/act1.conf`, getty `--noissue --skip-login`, `~/.hushlogin`
- `/etc/udev/rules.d/71-act1-game-controllers.rules`; `80-act1-bluetooth-off.rules` only when a Bluetooth interface was turned off in the menu (bin/act1-bt-iface)
- `/etc/security/limits.d/90-act1-priority.conf`, `IgnorePkg` line in `/etc/pacman.conf`
- user groups: `video render input audio`; `bluetooth.service` enabled
- Flatpak: `org.videolan.VLC` from Flathub (system-wide), used to test XDG portals.
- symlinks: `~/.config/{hypr,quickshell/act1,act1/act1.conf,systemd/user/act1-*,wireplumber/...}`
- Kodi: `~/.kodi-jellyfin` = Jellyfin (guisettings via `tools/kodi-settings.py`, JellyCon, JSON-RPC kodi/act1);
  `~/.kodi-plex` = Plex (PlexMod 1.17.x from the author's "Don't Panic" repository
  `https://pm4k.eu`, `addons.updatemode=1`, skin.act1, signed in to the user's Plex account)
- Moonlight: `~/.config/Moonlight Game Streaming Project/Moonlight.conf` (paired host)

## Installing on another machine

```sh
~/act1/install/build-iso            # -> ~/act1-build/act1-YYYY.MM.DD-x86_64.iso (~4.2 GB)
```

Copy the ISO to a Ventoy stick (normal or GRUB2 mode) or write it to a USB stick, and boot it (UEFI). Boot menu:
**Try Act I** (default: Act I runs from the stick on Act I's kernel, LibreELEC × CB1's, with the
NVIDIA driver on a Turing-or-newer NVIDIA GPU: the test of a PC before installing; nothing is
written to the disks, changes last until power off), **Try Act I (standard kernel)** (Arch's,
the rescue kernel), **Install Act I** (press Enter on the Act I screen and answer: keyboard, disk
(ERASED, picked by number), hostname, user, password, time zone). Everything comes from the stick, no network:
packages at the exact versions tested on the reference T8 Plus (Act I's kernel, Kodi and NVIDIA
set built on the build PC, python-bscpylgtv; Arch's nvidia-utils held at CB1's version; the
NVIDIA set installed only on NVIDIA PCs),
YouTube (Flatpak VacuumTube + runtimes), JellyCon and PlexMod (enabled before Kodi's first
start). GPU/CPU-specific packages and kernel options are chosen automatically (AMD:
`amdgpu.dcfeaturemask=0x402` for HDMI 2.1 on Linux 7.3). After the first boot: sign in to
Jellyfin / Plex from their tiles, pair Moonlight. Unattended/test installs: see the `ACT1_*`
variables at the top of `install/act1-install`. Build parts: `build-repo` (packages),
`build-kodi-addons` (original zips from this box's Kodi download cache, never userdata),
`build-flatpaks` (a separate Flatpak tree from Flathub), `act1-setup` (system + user set-up,
shared by the installer and the live system). The ISO carries this repository as one clean commit, and `check-private` stops the build if any of the building box's
private values (Jellyfin/Plex servers and tokens, Wi-Fi names and passwords, Moonlight PCs,
SSH keys, `~/.config/act1/private-strings`) is found in what would go in.

Hardware adaptation at runtime (`bin/act1-hw`): Hyprland output and scale, the HDMI
colour format (`bin/act1-video`, any Intel/AMD GPU), Kodi's HDMI audio device (re-detected before
every Kodi start, while the menu still drives the display).

## Updates

Settings → Update: **Check for Updates** asks GitHub for the newest release of this
repository; **Update System** installs it, only when the user chooses (with **Automatically
Check for Updates** on, a weekly check shows "Update available" on the Home screen). An update
downloads the release's complete package repository (the same one the ISO carries, one
`act1-packages.tar`), saves the running system as a btrfs snapshot with a boot entry
"Act I (previous version)" (hold Space at power on), installs the packages, moves `~/act1` to
the release tag, runs `install/act1-setup` and the release's migrations, and restarts.
Details: `bin/act1-update`; releases are made with `tools/act1-release`. Releases are planned
about every three months, plus urgent fixes.

## Development machine

A development machine is an Act I box with this repository as its `~/act1`:

1. Install Act I from the latest ISO (Install Act I).
2. Replace `~/act1` with a clone of the development repository (the public one, or the
   maintainer's full one) and log in to GitHub: `gh auth login`.
3. Build Act I's own packages when needed: the kernel, Kodi and the NVIDIA set
   (`pkg/linux-act1-dv`, `pkg/kodi-act1-dv`, `pkg/nvidia-open-act1-dv`, `pkg/egl-gbm-act1`,
   `pkg/libva-nvidia-driver-act1`) in a devtools clean chroot (their READMEs; on the build PC,
   then into `~/act1-build/extra`), `pkg/python-bscpylgtv` with `makepkg`. The Kodi add-on zips
   of each release are attached to its GitHub release.
4. `install/build-iso` builds a new ISO from the packages installed on this machine.

## Logs

`~/.local/state/act1/`: `session.log`, `kodi-logs/` (last 10, `-hung` when the
watchdog killed Kodi), `moonlight-logs/` (last 10), `monitor-*/` measurements.
