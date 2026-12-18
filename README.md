<h1 align="center">
  <img src="assets/readme/banner.svg" alt="Act I — a living-room OS for your home theater" width="960">
</h1>

<p align="center">
  <strong>Beta 2026.12</strong> · x86_64 · GPL-2.0-only
</p>

<p align="center">
  <a href="https://vanhyprarch.it/acti/">Website</a> ·
  <a href="#install">Install</a> ·
  <a href="https://github.com/vanhyprarch/act-i/releases/tag/2026.12-beta">Release notes</a> ·
  <a href="TECHNICAL.md">Technical overview</a>
</p>

Act I turns a small PC next to your TV into the heart of your home theater. It starts
straight into one full-screen menu and puts your **Jellyfin** and
**Plex** libraries, **Kodi**, **game streaming** from your PC, **YouTube** and any app from **Flathub**
behind it, all driven by a simple remote, a keyboard or a game controller — and a mouse, for
the apps that want one.

It is made for people who care about picture and sound: films play at their **native frame
rate** (23.976 Hz stays 23.976 Hz), **Dolby Vision**, **HDR10+** and **HDR10** reach the TV in
the form it handles best, and **lossless audio** (Dolby TrueHD and DTS-HD, Atmos included)
reaches your receiver or soundbar untouched.

**Dolby Vision, built in.** Act I runs the kernel and Kodi of
[LibreELEC × CB1](https://github.com/CroqueMr/libreelec-CB1), which bring **Dolby Vision to a
PC**: Jellyfin, Plex and Kodi send it to a Dolby Vision TV, which does the Dolby Vision
processing as with a licensed player — including **profile 7 with its full enhancement layer
(FEL)** from UHD Blu-ray remuxes, and UHD Blu-ray discs themselves. TVs without Dolby Vision get
it converted to **HDR10+** or **HDR10**, chosen from what the TV declares; HDR10+ films play as
HDR10+ on HDR10+ TVs and as Dolby Vision on the others. Tested at length on an Intel N100 with
an LG OLED and on an AMD Radeon 780M with a Samsung QLED. Not certified by Dolby.

**Blu-ray and UHD Blu-ray discs** play from a USB drive in the Kodi app, with their own menus.
Act I includes no decryption software: see [extras/makemkv](extras/makemkv/README.md) for an
optional program you can install yourself.

The same kernel brings **4K 120 Hz HDR with variable refresh rate (VRR)** to AMD graphics with
an HDMI 2.1 port, for game streaming.

One ISO does both: try Act I **live** from a USB stick, without touching your disk, or
**install** it.

## In pictures

<p align="center">
  <a href="assets/readme/home.webp"><img src="assets/readme/home.webp" alt="The Act I Home screen right after installing: Jellyfin, Plex, Kodi, YouTube and Moonlight, and Add App for any app from Flathub" width="960"></a>
  <br>
  <sub>The Home screen right after installing: the media servers, Kodi, YouTube and game streaming; Add App brings any app from Flathub.</sub>
</p>

<table>
  <tr>
    <th align="center">Getting around</th>
    <th align="center">Multimedia Servers</th>
  </tr>
  <tr>
    <td width="50%"><a href="assets/readme/info.webp"><img src="assets/readme/info.webp" alt="The Info page: how to move, close an app and pair controllers" width="100%"></a></td>
    <td width="50%"><a href="assets/readme/media.webp"><img src="assets/readme/media.webp" alt="Multimedia Servers: frame rate and resolution matching, passthrough, languages and subtitles for Jellyfin, Plex and Kodi, and the Dolby Vision Settings" width="100%"></a></td>
  </tr>
  <tr>
    <th align="center">Device Settings</th>
    <th align="center">Audio</th>
  </tr>
  <tr>
    <td width="50%"><a href="assets/readme/device.webp"><img src="assets/readme/device.webp" alt="Device Settings: Bluetooth, video, audio, network, keyboard and time" width="100%"></a></td>
    <td width="50%"><a href="assets/readme/audio.webp"><img src="assets/readme/audio.webp" alt="Audio: the output, its channels read from the TV or receiver, and volume control" width="100%"></a></td>
  </tr>
</table>

<p align="center">
  <a href="assets/readme/dolby-vision.webp"><img src="assets/readme/dolby-vision.webp" alt="Dolby Vision Settings: the TV is recognised as an LG with Dolby Vision; Playback is Automatic, so Dolby Vision films are processed by the TV and HDR10+ films play as Dolby Vision" width="960"></a>
  <br>
  <sub>Dolby Vision Settings: Act I reads what the TV declares and chooses how Dolby Vision and HDR10+ play.</sub>
</p>

## Made for the home theater

| | What you get |
| :--- | :--- |
| **Films** | Jellyfin and Plex in Kodi, and Kodi itself, with the TV switched to each film's frame rate and resolution, Dolby Vision, HDR10+ and HDR10, 10-bit colour, audio and subtitle languages chosen for you. |
| **Dolby Vision** | From [LibreELEC × CB1](https://github.com/CroqueMr/libreelec-CB1), for Jellyfin, Plex and Kodi alike. On a Dolby Vision TV the TV does the Dolby Vision processing, as with a licensed player: profiles 5, 7 (with the full enhancement layer of UHD Blu-ray remuxes), 8.1 and 8.4, smooth up to 4K 60 Hz even on an Intel N100, and HDR10+ films play as Dolby Vision too. On other TVs Dolby Vision is converted to HDR10+ (scene by scene, the TV maps it) or to HDR10 mapped to the TV's peak brightness. Act I picks all this from what the TV declares, or you set it in Settings → Multimedia Servers → Dolby Vision Settings. Not certified by Dolby. |
| **Discs** | Blu-ray and UHD Blu-ray from a USB drive in the Kodi app, with the disc's own menus. Act I includes no decryption software: [extras/makemkv](extras/makemkv/README.md) explains an optional program you install yourself; UHD discs also need a drive that supports it. |
| **Sound** | Dolby Digital Plus, TrueHD and DTS-HD sent as they are to your receiver or soundbar (bitstream). Channels and formats are read from what your TV or receiver declares. The system volume can stay at 100% so the amplifier is in charge — or, on recent LG TVs, the volume keys can drive the TV's own volume. |
| **Games** | Moonlight streaming from your gaming PC up to 4K 120 Hz with HDR on HDMI 2.1, VRR on AMD graphics, Bluetooth controllers with motion controls. |
| **Apps** | YouTube in its TV interface, and any app from Flathub, shown full screen. |
| **Picture** | Resolution, frame rate and HDMI colour format for the menu and apps, tried safely: if the TV shows nothing, the previous setting comes back by itself. |
| **Control** | A simple USB or Bluetooth remote, an air mouse, a keyboard or a game controller. (HDMI-CEC, the TV's own remote, needs extra hardware and is not supported.) |
| **Updates** | About every three months, installed when you choose, from Settings → Update. The version before each update stays one click away in the boot menu. |

## How it's built

- **Arch Linux, frozen at a tested state.** Act I uses Arch's own packages, but not its daily
  stream of updates: each release is one set of package versions tested together, and an update
  moves the whole system to the next tested set at once.
- **A light menu.** The menu is a [Quickshell](https://quickshell.org) interface on
  [Hyprland](https://hyprland.org); YouTube and Flathub apps open inside it.
- **Players straight on the screen.** Jellyfin, Plex (both in Kodi) and Moonlight do not run
  inside Hyprland: when you open one, the menu steps aside and the player drives the display
  directly. With nothing in between, even a low-power PC plays 4K HDR smoothly, with hardware
  video decoding. (On NVIDIA graphics Moonlight runs as a full-screen window inside Hyprland,
  the path that gives it HDR there.)
- **Kernel and Kodi from LibreELEC × CB1.** Act I builds CB1's kernel patches and its Kodi for
  Arch (`pkg/linux-act1-dv`, `pkg/kodi-act1-dv`) and uses them for everything. Arch's standard
  kernel stays installed as a rescue kernel: if the main kernel ever fails to start, hold Space
  at power on and pick it; Act I tells you when it is running.
- **Sources included.** Every release carries the source archives of the software Act I builds
  itself — the kernel, Kodi and their libraries, NVIDIA's open kernel modules — as their
  licences ask.
- **Tested at length** on an Intel N100 mini PC and on an AMD Ryzen 7 8745H mini PC (Radeon
  780M), with LG and Samsung TVs, and on a laptop with an NVIDIA GeForce RTX 2060.

## Install

The ISO is both a **live system** and an **installer**: try Act I straight from a USB stick,
without touching your disk, and install it when you are ready.

**You need:** a PC with an x86-64 CPU and its graphics: Intel (Core 8th generation or newer,
N-series) or AMD (Ryzen with Radeon graphics, Radeon RX 5000 or newer); NVIDIA GeForce GTX 16 /
RTX 20 or newer works too, as an experiment (tested on one RTX 2060). PCs that have both
integrated and NVIDIA graphics are not supported: turn one of them off. Also: UEFI firmware
with Secure Boot off, at least 32 GB of storage (the whole disk is used), and a 4K TV, receiver
or soundbar on HDMI. Act I was developed on an Acemagician T8 Plus (Intel N100) with an LG OLED
TV, and on a Minisforum UM870 (AMD Radeon 780M, HDMI 2.1) with a Samsung QLED TV and a Sonos
soundbar.

1. **Download the ISO**: [act1-2026.12-beta-x86_64.iso](https://vanhyprarch.it/acti/iso/act1-2026.12-beta-x86_64.iso)
   (5.0 GB, [SHA-256](https://vanhyprarch.it/acti/iso/act1-2026.12-beta-x86_64.iso.sha256)).
2. Copy it to a [Ventoy](https://www.ventoy.net) stick, or write it to a USB stick.
3. Boot it and choose **Try Act I** to run it live from the stick, without touching the disk,
   or **Install Act I** to erase the disk you choose and install. Everything comes from the stick:
   no network is needed.
4. After the first start, sign in to Jellyfin or Plex from their tiles and pair Moonlight with
   your PC.

## Already using Act I?

Open **Settings → Update**. With **Automatically Check for Updates** on, Act I checks once a
week and shows *Update available* on the Home screen; nothing is installed until you choose
**Update System**. Before every update Act I saves the running system: hold **Space** while
the PC starts and pick **Act I (previous version)** to go back. Coming from the alpha: the
update to the beta moves every app to the Dolby Vision kernel and Kodi 22, and keeps your
settings and sign-ins — the release notes explain what changes.

## Documentation

| Topic | Read more |
| :--- | :--- |
| **How Act I is built** | [Technical overview](TECHNICAL.md) — architecture, files, the ISO, updates, logs |
| **Licenses of the parts made by others** | [Third-party components](THIRD-PARTY.md) |

## License

The Act I code is licensed under **[GPL-2.0-only](LICENSE)**. Components made by others keep
their own licenses: see [THIRD-PARTY.md](THIRD-PARTY.md). Jellyfin, Plex, YouTube and Moonlight
are trademarks of their respective owners.
