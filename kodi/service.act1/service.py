"""Act I service for Kodi.

App mode: when Act I starts Kodi for one app (ACT1_KODI_LAUNCH, e.g.
script.plexmod for the Plex entry of the menu), open that add-on at start and
quit Kodi as soon as the user leaves it, back to the Act I menu. With skin.act1
Kodi's home screen is black, so Kodi's own menus are never seen. If the add-on
is not installed, Kodi stays open normally (to install / set it up).
"""
import os
import socket

import xbmc
import xbmcaddon
import xbmcgui


def log(msg):
    xbmc.log(f"[service.act1] {msg}", xbmc.LOGINFO)


# Settings forced on an app before it opens (most are set by act1-session with
# Kodi stopped, KODI_ADDON_SETTINGS; this is a second line of defence).
APP_SETTINGS = {"script.plexmod": {"ensure_lastused": "false", "auto_update_check": "false",
                                   "update_check_startup": "false"}}


TV_VOLUME_SOCKET = os.path.join(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"),
                                "act1/tv-volume.sock")


class Act1Monitor(xbmc.Monitor):
    """Control TV Volume with Volume Keys: Kodi grabs the keyboards, so its keymap
    (kodi/keymaps-optional/act1-tv-volume-keys.xml) sends the volume keys here as
    NotifyAll(service.act1,tv_volume_up|down|mute); they go on to act1-tv-volume."""

    def __init__(self):
        super().__init__()
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)

    def onNotification(self, sender, method, data):
        if sender != "service.act1" or not method.startswith("Other.tv_volume_"):
            return
        key = method[len("Other.tv_volume_"):]
        try:
            self.sock.sendto(key.encode(), TV_VOLUME_SOCKET)
        except OSError as e:
            log(f"TV volume key {key}: {e}")


class AppMode:
    """Open ACT1_KODI_LAUNCH at start; quit Kodi when the user leaves it.

    Kodi runs with skin.act1 (tools/kodi-act1-skin), whose home screen is black:
    the app opens on top of it and Kodi falls back to it when the app closes.
    Its one status line (Home window property act1.status) only shows errors
    (app not installed / did not start); starting and leaving stay plain black."""
    GRACE = 2.0                 # seconds back on the home screen before quitting (an app may
                                # restart itself, e.g. after a user switch, within that time)

    def __init__(self, addon):
        self.addon = addon
        self.state = "wait-home"    # -> "launched" -> "running" ; "off"
        self.since = None
        self.home = xbmcgui.Window(10000)

    def status(self, text):
        self.home.setProperty("act1.status", text)

    def name(self):
        try:
            return xbmcaddon.Addon(self.addon).getAddonInfo("name")
        except RuntimeError:
            return self.addon

    def prepare(self):
        for key, value in APP_SETTINGS.get(self.addon, {}).items():
            try:
                a = xbmcaddon.Addon(self.addon)
                if a.getSetting(key) != value:
                    a.setSetting(key, value)
                    log(f"app mode: {self.addon} {key}={value}")
            except RuntimeError as e:
                log(f"app mode: cannot set {self.addon} {key}: {e}")

    def tick(self, now):
        home = xbmc.getCondVisibility("Window.IsActive(home)")
        if self.state == "wait-home":
            if not home:
                return
            if not xbmc.getCondVisibility(f"System.HasAddon({self.addon})"):
                log(f"app mode: {self.addon} is not installed, staying in Kodi")
                self.status(f"{self.addon} is not installed")
                self.state = "off"
                return
            log(f"app mode: opening {self.addon}")
            self.prepare()
            # RunScript for scripts: RunAddon would open add-ons that are also a
            # plugin (PlexMod) through Kodi's Videos window first.
            run = "RunScript" if self.addon.startswith("script.") else "RunAddon"
            xbmc.executebuiltin(f"{run}({self.addon})")
            self.state, self.launched_at = "launched", now
        elif self.state == "launched":
            if not home:
                self.state = "running"
            elif now - self.launched_at > 60:
                log(f"app mode: {self.addon} did not open, staying in Kodi")
                self.status(f"{self.name()} did not start")
                self.state = "off"
        elif self.state == "running":
            back = (home and not xbmc.getCondVisibility("Player.HasMedia")
                    and not xbmc.getCondVisibility("System.HasActiveModalDialog"))
            if not back:
                self.since = None
            elif self.since is None:
                self.since = now
            elif now - self.since >= self.GRACE:
                log(f"app mode: {self.addon} closed, quitting Kodi")
                self.state = "off"
                xbmc.executebuiltin("Quit")


if __name__ == "__main__":
    log("started")
    monitor = Act1Monitor()
    launch = os.environ.get("ACT1_KODI_LAUNCH", "").strip()
    app = AppMode(launch) if launch else None
    jf_home, jf_next = None, 0.0
    if xbmc.getSkinDir() == "skin.act1.jellyfin":
        import sys
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import jellyfin_home as jf_home
        jf_rows = jf_home.RowStager()
        jf_pane = jf_home.LibraryPane(jf_rows)
        jf_detail = jf_home.DetailPane()
        jf_nav = jf_home.Navigator(jf_rows)
        jf_search = jf_home.SearchPane(jf_nav)
        jf_watch = jf_home.ChangeWatcher(jf_rows, jf_nav)
        jf_cast = jf_home.ListCast()
    now = 0.0
    while not monitor.abortRequested():
        if jf_home and now >= jf_next:    # libraries for the home screen: retry / refresh
            try:
                ok = jf_home.publish()
            except Exception as e:
                log(f"jellyfin home error: {e!r}")
                ok = False
            jf_next = now + (900 if ok else 30)
        if jf_home and jf_home.ready():
            try:
                jf_rows.tick(now)
                jf_pane.tick(now)
                jf_detail.tick(now)
                jf_nav.tick(now)
                jf_search.tick(now)
                jf_watch.tick(now)
                jf_cast.tick(now)
            except Exception as e:
                import traceback
                log(f"jellyfin home error: {e!r} {traceback.format_exc()}")
        if app and app.state != "off":
            try:
                app.tick(now)
            except Exception as e:      # never break Kodi because of app mode
                log(f"app mode error: {e!r}")
                app.state = "off"
        step = 0.2 if jf_home else 0.5     # the Jellyfin home reacts to the sidebar focus
        if monitor.waitForAbort(step):
            break
        now += step
    log("stopped")
