# kodi-act1-dv — Kodi 22 with LibreELEC × CB1's native Dolby Vision

Act I's Dolby Vision support (Settings → Device Settings → Experimental Features). Installs in
`/opt/kodi-act1-dv`, next to Act I's `kodi-gles`, and changes nothing outside that folder (its
licences go to `/usr/share/licenses/kodi-act1-dv`). Part of Act I's package list: every box has it; Jellyfin, Plex and Kodi use it while the Dolby Vision kernel runs.

## What it builds (one package, in this order)
Everything follows libreelec-CB1 tag `R2.2.0` (commit `93e1396a0bb801f5b39be2d640ef6bcce97b564b`),
`Generic` / x86_64 / GBM; every archive has the sha256 that CB1's recipes pin.

| Part | Source | On top |
| --- | --- | --- |
| LightGBM 4.7.0 (HDR10 AI estimator) | PyPI sdist | — |
| FFmpeg 9.0.2 | `CroqueMr/FFmpeg` @ `189ee04` (CB1's Generic series inside) | LibreELEC's configure set + VAAPI, libdrm, dav1d; no programs |
| libplacebo 7.387.0 | `CroqueMr/libplacebo` @ `5f00846` | CB1's 14 overlays (`libplacebo-cb1-*.patch`), OpenGL/GLES, no Vulkan |
| libbluray 1.5.2 | `CroqueMr/libbluray-cb1` @ `dfd20f2` + libudfread `139a219` (its submodule) | with CB1's BD-J jars (Blu-ray Java menus), as CB1 builds it for Generic x86_64 |
| libdisplay-info 0.4.0 | freedesktop release (CB1's version; Arch has 0.3.0, without `cta-vic.h`) | — |
| Kodi 22.0 RC2 | `CroqueMr/xbmc` @ `1efdf90` (CB1's GBM series inside) | CB1's 170 overlays (`kodi-*.patch`, "cb1-v2") |
| CB1 Dolby Vision engine 2.0 | `CroqueMr/CB1` @ `fbb38da` | none (R2.2.0 has no patch series for this commit); compiled into Kodi (`dvbridge_core`) |

Kodi's internal libraries (libdvdcss/nav/read, crossguid, fstrcmp, flatbuffers 23.3.3, udfread
1.2.0) come from Kodi's own pins (mirrors.kodi.tv); the rest are Arch's packages.

## Changes of this package (not in CB1)
- Prefix `/opt/kodi-act1-dv` with an RPATH to its `lib`: the private FFmpeg, libplacebo,
  libbluray, libdisplay-info and LightGBM never meet Arch's. CB1's hard-coded `/usr/share/cb1` (L1/L3 model,
  external upscalers) is rewritten to `/opt/kodi-act1-dv/share/cb1`.
- Blu-ray Java menus (BD-J): CB1's own jars, `libbluray-j2se-1.5.2.jar` and
  `libbluray-awt-j2se-1.5.2.jar`, go to `/opt/kodi-act1-dv/share/java`. libbluray looks there
  (`../share/java` next to itself) before `/usr/share/java`, so Arch's upstream jar, which lacks
  CB1's native methods (`getPresentedTimeN`), is never used. Built with `jdk21-openjdk` + `ant`
  (javac 21 writes Java 8 class files); at run time BD-J needs a full JRE (`java-runtime`
  optdepend; Act I installs `jre21-openjdk`: `-headless` lacks the AWT library BD-J uses).
- The LibreELEC-only parts (appliance settings, DRM hand-off units, kodi.sh, secure updater,
  the `cb1-boot-target` helper behind R2.2.0's "restart into a UEFI target", hidden without it)
  are not packaged; CB1 NScale is not included (not free software).
- Arch's CA bundle linked as Kodi's `cacert.pem` (as Arch's kodi does).
- Build fix (R2.2.0): CB1's `0161-tv-led-menu-output` adds the folder of the generated
  `DVBridgeShaders.h` to `windowing/gbm` as `${CMAKE_BINARY_DIR}/xbmc/cores/VideoPlayer/VideoRenderers`,
  but Kodi generates it in the videorenderers library's build folder
  (`build/cores/VideoPlayer/videorenderers`): `GuiOutputPicture.cpp` failed with "No such file".
  `prepare()` points that include at `$<TARGET_PROPERTY:videorenderers,BINARY_DIR>` (and stops if
  CB1's line changes).

## Act I's settings in CB1's Kodi (check at every CB1 update)
Act I writes CB1 settings into each DV app's guisettings.xml before every start of Jellyfin DV,
Plex DV and Kodi DV (`bin/act1-session` → `bin/act1-dv kodi` → `tools/kodi-settings.py --set`),
so the menu's Dolby Vision Settings always win over changes made inside Kodi. If CB1 renames,
removes or re-means one of these ids, Act I silently applies the wrong thing. At every CB1
update, before installing the new package on a box:

    tools/act1-dv-settings-check OLD.pkg.tar.zst NEW.pkg.tar.zst   # or an installed prefix

It compares CB1's definitions (type, default, level, options with their labels, range,
dependencies) of every id below, checks that each value act1-dv can write is still an option and
that the new kodi.bin still reads the id, and lists the dvbridge ids that appeared or went.
Then, after a first start of each DV app, every profile's guisettings.xml must still hold
act1-dv's values (Kodi resets invalid ones to the default when it saves).

What Act I writes (meanings as of R2.2.0; the panel's choices → CB1):

| Id | Values act1-dv writes | CB1's meaning |
| --- | --- | --- |
| `dvbridge.outputmode` | 4, 0, 1, 7, 2 | Dolby Vision Master Reference (TV-led), Dolby Vision Reference (lighter), HDR10 / HDR10+ conversion, Dolby Vision LLDV Reference, Kodi Default |
| `dvbridge.hdr10method` | 0, 1, 2 | HDR10 Rendering, HDR10 LLDV Reference (converted to HDR10 with a known TV peak), HDR10+ Conversion |
| `dvbridge.hdr10plussource` | 5, 0, 3 | HDR10+ Native, Kodi Default (plain HDR10), Dolby Vision Rendering |
| `dvbridge.hybridsource` | 0, 1 | DV + HDR10+ files: Dolby Vision, HDR10+ |
| `dvbridge.expertpeak`, `dvbridge.tvpeak` | 0 or 50-10000 | TV peak in nits (0 = not set) |
| `dvbridge.expertblack` | 0, 1, 2 | OLED (0 nits), LCD / Mini-LED (0.005), Projector (0.05) |
| `dvbridge.tvpanel` | 1, 2, 0 | OLED, LCD, Unset (projector) |
| `dvbridge.expertgamut`, `dvbridge.tvgamut` | 1, 2, 3 | BT709, P3-D65, BT2020 |
| `dvbridge.displaytargetpeak` | 0 | Display target off (see below) |

The `expert*` ids are CB1's HDR10 rendering targets (used when CB1 itself maps the picture to the
TV, e.g. Dolby Vision converted to HDR10); the `tv*` ids are its TV profile.

Decisions and findings, with dates (read them again when CB1 changes these areas):
- 2026-12-18, R2.1.0 → R2.2.0 (checked on the T8 with the tool above): all ten ids unchanged in
  type, default and option meanings; both kodi.bin builds read them. Changes: `hdr10plussource`
  option 10 relabelled ("HDR10+ to Dolby Vision LLDV" → "Dolby Vision LLDV Rendering"; Act I does
  not use 10); `expertpeak`, `expertblack`, `expertgamut` moved from Kodi settings level 0 to 3
  (Expert: hidden in Kodi's menu at the Standard level; still read, and Act I writes them anyway).
- 2026-12-18, **Display target kept off** (the user's decision). R2.2.0 added
  `dvbridge.displaytargetpeak` / `displaytargetblack` / `displaytargetgamut` (level 3, no label in
  Kodi's menu, set only from CB1 Studio; defaults 0 / 0 / 2). Once its peak is set (50-10000 nits)
  CB1 uses it instead of `expertpeak` / `expertblack` / `expertgamut`, so the panel's TV figures
  would stop having any effect on HDR10 rendering without anything showing it. act1-dv therefore
  writes `dvbridge.displaytargetpeak=0` before every start (older CB1 builds ignore the unknown id),
  keeping the Dolby Vision Settings panel in charge as for its other values. Revisit if a CB1
  update: makes the Display target visible in Kodi's normal menu, drops or stops reading the
  `expert*` ids (then act1-dv must write the TV figures into `displaytarget*` instead), changes the
  "applies from 50 nits" rule, or adds another setting that overrides act1-dv's.
- New in R2.2.0 and not written by Act I, all at R2.1.0's behaviour by default (checked in the T8's
  three DV profiles): `guioutput` 0 (SDR menu), `guiwhite` 100, `sdrhdmiformat` 0 / `sdrhdmidepth` 0
  (Auto), `hdr10reference42212` 0 (Auto; 1 = YCbCr 4:2:2 12-bit for HDR10). If a later CB1 changes
  one of these defaults, decide whether act1-dv should write it.
- 2026-12-18, **Blu-ray playback mode** (`disc.playback`, a Kodi setting, not CB1's): Act I leaves
  Kodi's default in both Kodis (the user's decision; easy to change in Kodi: Settings → Player →
  Discs → Blu-ray playback mode). The numbers differ: Kodi 22 (CB1) 0 Automatic menu selection,
  1 Show simplified menu, 2 Show Blu-ray menu, 3 Play main movie; Kodi 21 (Arch) 0 Show simplified
  menu, 1 Show Blu-ray menu, 2 Play main movie. Never copy one Kodi's value into the other.
- The other Kodi settings Act I writes into the DV apps (`bin/act1-media kodi`, `bin/act1-audio
  kodi`: languages, subtitles, mode switching, audio output) are Kodi's own ids; checked against
  CB1's Kodi 22 settings.xml when the DV apps were added (R2.1.0) and again for R2.2.0 on
  2026-12-18 (the 19 ids they wrote on the T8 all exist). Check them too when CB1 moves Kodi's base.

## Licences
Kodi as built here is GPL-3.0-only (the combined executable, as CB1's LICENSING.md states;
FFmpeg with `--enable-gpl --enable-version3` is GPL-3.0-or-later); the CB1 engine GPL-2.0-or-later (its additions);
libplacebo LGPL-2.1-or-later; libbluray and its BD-J jars LGPL-2.1-or-later, the jar bundling the
core of ASM 5.0.4 (BSD-3-Clause); LightGBM MIT; the L1/L3 model GPL-2.0-or-later (CB1's grant).
Licence texts are installed with the package, with the CB1 engine's third-party notices
(`cb1-engine-LICENSES/`: dovi_tool, HDR10+ code, LightGBM, ...).

## Building (devtools clean chroot `~/Documents/Claude/acti-chroot`)
    cp -a pkg/kodi-act1-dv "<Act I>/lab/build/"
    # put the archives of lab/distfiles (all but the kernel) next to the PKGBUILD
    cd "<Act I>/lab/build/kodi-act1-dv" && MAKEFLAGS="-j16" makechrootpkg -c -r ~/Documents/Claude/acti-chroot -- --log
