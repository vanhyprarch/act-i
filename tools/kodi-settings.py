#!/usr/bin/env python3
"""Act I — apply baseline Kodi settings to guisettings.xml (Kodi must be stopped)."""
import os, subprocess, sys
import xml.etree.ElementTree as ET

# KODI_DATA = the Kodi data folder of the app being started (see bin/act1-session)
KODI_DATA = os.environ.get("KODI_DATA") or os.path.expanduser("~/.kodi-jellyfin")
PATH = os.path.join(KODI_DATA, "userdata/guisettings.xml")

def detect_hdmi():
    """ALSA HDMI device of the connected TV (bin/act1-hw), e.g. ALSA:hdmi:CARD=PCH,DEV=0."""
    hw = os.path.expanduser("~/act1/bin/act1-hw")
    try:
        return subprocess.run([hw, "KODI_AUDIO"], capture_output=True, text=True,
                              timeout=10).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""

def hdmi_settings(dev=""):
    dev = dev or detect_hdmi()
    return {"audiooutput.audiodevice": dev, "audiooutput.passthroughdevice": dev} if dev else {}

# Audio profiles. The LG TV takes only 2-channel PCM but decodes every
# bitstream format (DD, DD+/Atmos, DTS, DTS-HD/DTS:X, TrueHD/Atmos), so
# "passthrough" lets the TV's own Atmos virtualizer do the work.
_CODECS = ["ac3", "eac3", "dts", "truehd", "dtshd"]
AUDIO_PROFILES = {
    "passthrough": {"audiooutput.passthrough": "true",
                    **{f"audiooutput.{c}passthrough": "true" for c in _CODECS},
                    "audiooutput.channels": "1"},          # 2.0 for PCM sources
    "pcm":         {"audiooutput.passthrough": "false",
                    "audiooutput.channels": "1"},          # Kodi decodes + downmixes
}

# Applied at every start of Jellyfin and Plex (not Kodi as it is: it keeps Kodi's own
# add-on update settings, the user's choice), on every Kodi data folder, so a
# profile created earlier with other values follows too.
# general.addonupdates 2 = never: add-ons are part of an Act I release (pinned
# versions, tested together); they change only with a new release.
# Mode switching (frame rate / resolution, whitelist, delay after a mode change)
# comes from Settings → Jellyfin and Plex: bin/act1-media, applied by act1-session.
ENFORCED = {"general.addonupdates": "2",
            "addons.updatemode": "0"}

# Kodi's web server with Act I's login: act1-idle (sleep: is a film playing?) and act1-ctl
# (closing Kodi cleanly) talk to Kodi through JSON-RPC. Written at every start of every app
# (--webserver), so a change made in Kodi's own menus cannot leave Act I blind.
WEBSERVER = {"services.webserver": "true",
             "services.webserverauthentication": "true",
             "services.webserverusername": "kodi",
             "services.webserverpassword": "act1"}

SETTINGS = {
    # Audio straight to the TV over HDMI (device added by main: hdmi_settings()).
    **AUDIO_PROFILES["passthrough"],
    # Remote control / test automation over JSON-RPC (LAN only).
    **WEBSERVER,
    # Needed to install the Jellyfin repository from zip.
    "addons.unknownsources": "true",
}

def main(settings):
    if not os.path.exists(PATH):
        # First run: Kodi fills in every setting not listed here with its default.
        os.makedirs(os.path.dirname(PATH), exist_ok=True)
        with open(PATH, "w") as f:
            f.write('<settings version="2">\n</settings>\n')
    tree = ET.parse(PATH)
    root = tree.getroot()
    existing = {s.get("id"): s for s in root.iter("setting")}
    changed = 0
    for key, value in settings.items():
        el = existing.get(key)
        # Kodi stores audio devices as "<device>|<friendly name>".
        if el is not None and (el.text or "").split("|")[0] == value:
            continue
        if el is None:
            el = ET.SubElement(root, "setting", id=key)
        el.attrib.pop("default", None)
        el.text = value
        changed += 1
    if changed:
        tree.write(PATH, encoding="utf-8", xml_declaration=False)
    print(f"changed {changed} of {len(settings)} settings in {PATH}")

def full_volume():
    """Kodi's volume (<audio> in guisettings.xml, not a <setting>): 100%, unmuted.
    Before Kodi's first start there is nothing to change (Kodi starts at 100%)."""
    if not os.path.exists(PATH):
        return
    tree = ET.parse(PATH)
    root = tree.getroot()
    audio = root.find("audio")
    if audio is None:
        audio = ET.SubElement(root, "audio")
    want = {"mute": "false", "fvolumelevel": "1.000000"}
    changed = 0
    for tag, value in want.items():
        el = audio.find(tag)
        if el is None:
            el = ET.SubElement(audio, tag)
        if el.text != value:
            el.text = value
            changed += 1
    if changed:
        tree.write(PATH, encoding="utf-8", xml_declaration=False)
        print(f"Kodi volume set to 100% in {PATH}")

if __name__ == "__main__":
    if os.system("pgrep -x kodi.bin >/dev/null") == 0:
        sys.exit("Kodi is running: stop it first")
    # usage: kodi-settings.py                 -> apply the Act I baseline
    #        kodi-settings.py --first-run     -> baseline only if Kodi was never configured
    #        kodi-settings.py --hdmi-audio [DEV] -> audio to the HDMI port the TV is on
    #                                            (DEV as detected earlier, else detect now)
    #        kodi-settings.py --set id=value  -> set individual settings
    #        kodi-settings.py --audio passthrough|pcm
    #        kodi-settings.py --enforced       -> ENFORCED (every Jellyfin / Plex start)
    #        kodi-settings.py --webserver      -> WEBSERVER (every Kodi start, every app)
    #        kodi-settings.py --full-volume    -> Kodi's own volume at 100%, unmuted
    args = sys.argv[1:]
    if args == ["--first-run"]:
        if not os.path.exists(PATH):
            main({**SETTINGS, **hdmi_settings()})
    elif args[:1] == ["--hdmi-audio"] and len(args) <= 2:
        if os.path.exists(PATH):
            hdmi = hdmi_settings(args[1] if len(args) == 2 else "")
            main(hdmi) if hdmi else print("no connected HDMI audio device found, unchanged")
    elif args[:1] == ["--audio"] and len(args) == 2 and args[1] in AUDIO_PROFILES:
        main(AUDIO_PROFILES[args[1]])
    elif args == ["--webserver"]:
        if os.path.exists(PATH):
            main(WEBSERVER)
    elif args == ["--enforced"]:
        if os.path.exists(PATH):
            main(ENFORCED)
    elif args == ["--full-volume"]:
        full_volume()
    elif args and args[0] == "--set":
        main(dict(a.split("=", 1) for a in args[1:]))
    else:
        main({**SETTINGS, **hdmi_settings()})
