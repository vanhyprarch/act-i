# Blu-ray discs with MakeMKV (optional, not part of Act I)

Act I plays Blu-ray discs in the **Kodi** app from a USB Blu-ray drive: Kodi mounts the disc,
shows **Disc → Play disc**, and runs the disc's own menus (Java). Most commercial discs are
encrypted, and Act I includes no decryption software.

[MakeMKV](https://www.makemkv.com) is a commercial program by GuinpinSoft inc. It is not part of
Act I and Act I does not distribute it. If you choose to use it, this folder holds a recipe that
downloads its official Linux sources and builds the parts a TV box needs: `makemkvcon` and
`libmmbd`. Kodi's Blu-ray library uses `libmmbd` by itself once it is installed. Its licence,
evaluation period and any purchase are between you and MakeMKV's authors.

## Install

1. Turn on **Settings → Device Settings → Network → SSH Server** and connect to the box over SSH.
2. Build and install:

   ```
   cd ~/act1/extras/makemkv
   makepkg -si
   ```

   `makepkg` downloads MakeMKV's official sources from makemkv.com (about 25 MB; the box needs
   internet), checks them against the recipe, builds and installs. The first run stops and shows where MakeMKV's licence is. Read it; if you accept it, run:

   ```
   MAKEMKV_ACCEPT_EULA=yes makepkg -si
   ```

3. With a disc in the drive, run once:

   ```
   makemkvcon -r info disc:0
   ```

   This starts MakeMKV's evaluation period (or uses your key). On a drive that supports it,
   the output includes *Using LibreDrive mode*, which UHD Blu-ray discs need.
4. Open **Kodi**, choose **Disc → Play disc**. The first 4K (UHD) disc can take a few minutes to
   start: MakeMKV first downloads its keys for UHD discs (kept in `~/.MakeMKV`). After that, discs
   start in seconds.

A registration key, if you buy one: `makemkvcon reg <key>`.

## Notes

- Do not install `libaacs` as well: Kodi would use it instead of `libmmbd`.
- The disc must be in the drive before Kodi opens it; the **Kodi** app (Estuary) shows the Disc
  entry.
- UHD Blu-ray needs a drive with a LibreDrive-compatible firmware (see MakeMKV's forum).
- MakeMKV's evaluation and beta versions stop working some time after their release. For a newer
  version, set `pkgver` (makemkv-bin) and `_ossver` (makemkv-oss) in `PKGBUILD` to the version
  numbers on makemkv.com, replace `sha256sums` with the output of `makepkg -g`, and build again.
- Remove it with `sudo pacman -R makemkv`.
- `ffmpeg9.patch` comes from the AUR package `makemkv` (maintainer Fabio Loli): it lets the
  open-source part build with FFmpeg 9.
