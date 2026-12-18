"""Act I — data for the Jellyfin home screen of skin.act1.jellyfin.

Reads the user's Jellyfin libraries (with JellyCon's server address and login)
and publishes them as Home window properties for the skin:

    act1.lib.count            number of video libraries (max 12)
    act1.lib.N.name           library name                       (N = 1..count)
    act1.lib.N.type           movies | tvshows | ...
    act1.lib.N.art            library image (Jellyfin "Primary", landscape)
    act1.lib.N.browse         JellyCon path: every title in the library, A-Z
    act1.lib.N.latest         JellyCon path: latest additions (movies / shows)
    act1.home.ready           "1" once published
    act1.row.ID               "1" = row (container ID) may load; act1.row.ID.done once loaded
    act1.pane                 JellyCon path of the library grid (LibraryPane)
    act1.pane.show            "1" when act1.pane matches the sidebar selection
    act1.detail.req / .src    title page asked for from list ID / shown for it (DetailPane)
    act1.detail, act1.d.*     title page shown + its fields
    act1.view                 "" | seasons | episodes (series pages, Navigator)
    act1.c.ID                 content path loaded in grid ID (4000 library, 4100 seasons,
                              4200 episodes); empty = parked (Navigator)
    act1.open.req / back.req  folder clicked in list ID / Back pressed (Navigator)
    act1.search.ID            JellyCon search path for result row ID (4301 movies,
                              4302 shows, 4303 episodes; SearchPane); .done once loaded;
                              act1.search.msg = "Searching…" / "No results for …"

Rows that call JellyCon are switched on a few at a time (RowStager): Kodi runs
each plugin call in its own Python interpreter, and Arch's Kodi crashed (Python
3.14) when ~15 rows started together (fixed in Act I's kodi-gles).

Paths go through JellyCon (mode=GET_CONTENT), so playback, resume points and
watched state stay JellyCon's job.
"""
import json
import os
import re
import time
import urllib.parse
import urllib.request

import xbmc
import xbmcgui
import xbmcvfs

JELLYCON = "plugin.video.jellycon"
MAX_LIBS = 12
VIDEO_TYPES = {"movies": ("Movie", "movies"), "tvshows": ("Series", "tvshows"),
               "homevideos": ("Video", "homevideos"), "mixed": ("Movie,Series", "mixed")}
FIELDS = ("DateCreated,EpisodeCount,SeasonCount,Path,Genres,Studios,Etag,Taglines,SortName,"
          "RecursiveItemCount,ChildCount,ProductionLocations,CriticRating,OfficialRating,"
          "CommunityRating,PremiereDate,ProductionYear,AirTime,Status,Tags,MediaStreams,Overview")



def updating(cid):
    """Container cid is loading. Only a shown container can be: Kodi finishes a
    load only while the container is drawn, so a hidden one reports IsUpdating
    forever (e.g. the episode grid reloaded behind a title page that was then
    closed) and must not block the others. Control.IsVisible of the container
    itself stays true inside a hidden group: ask its page group (skin: grid
    page = grid ID + 9, search page 4390, home rows 2000)."""
    page = "2000" if cid[:2] in ("30", "31") else "4390" if cid.startswith("430") else cid + "9"
    return xbmc.getCondVisibility(f"Control.IsVisible({page}) + Container({cid}).IsUpdating")

def log(msg):
    xbmc.log(f"[service.act1] jellyfin home: {msg}", xbmc.LOGINFO)


def jellycon_login():
    """(server, user_id, token) from JellyCon's settings, or None."""
    base = xbmcvfs.translatePath(f"special://profile/addon_data/{JELLYCON}/")
    try:
        settings = open(os.path.join(base, "settings.xml")).read()
        auth = json.load(open(os.path.join(base, "auth.json")))
    except (OSError, ValueError):
        return None
    server = re.search(r'id="server_address"[^>]*>([^<]+)<', settings)
    user = re.search(r'id="username"[^>]*>([^<]+)<', settings)
    if not server or not user or user.group(1) not in auth:
        return None
    a = auth[user.group(1)]
    return server.group(1).rstrip("/"), a.get("user_id"), a.get("token")


def content_path(query, media_type):
    """JellyCon GET_CONTENT path for a Jellyfin /Users/{userid}/Items query."""
    url = "/Users/{userid}/Items?" + urllib.parse.urlencode({**query, "Fields": FIELDS,
                                                             "ImageTypeLimit": 1, "format": "json"})
    return (f"plugin://{JELLYCON}/?mode=GET_CONTENT&media_type={media_type}"
            f"&url={urllib.parse.quote(url, safe='')}")


def nextup_path(library_id):
    """JellyCon GET_CONTENT path for Jellyfin's Next Up of one library: per series being
    watched, the next episode (the one left half-watched included), most recent first."""
    url = ("/Shows/NextUp?userId={userid}&" +
           urllib.parse.urlencode({"ParentId": library_id, "Fields": FIELDS, "ImageTypeLimit": 1,
                                   "format": "json"}))
    return (f"plugin://{JELLYCON}/?mode=GET_CONTENT&media_type=episodes"
            f"&url={urllib.parse.quote(url, safe='')}")


def api(server, token, path, timeout=10):
    """GET a Jellyfin API path (JSON)."""
    auth = (f'MediaBrowser Client="Act I", Device="{xbmc.getInfoLabel("System.FriendlyName") or "Act I"}", '
            f'DeviceId="act1-home", Version="1.0", Token="{token}"')
    req = urllib.request.Request(f"{server}{path}", headers={"Authorization": auth, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


def api_send(server, token, path, method, timeout=10):
    """POST / DELETE a Jellyfin API path (no body)."""
    auth = (f'MediaBrowser Client="Act I", Device="{xbmc.getInfoLabel("System.FriendlyName") or "Act I"}", '
            f'DeviceId="act1-home", Version="1.0", Token="{token}"')
    req = urllib.request.Request(f"{server}{path}", method=method, data=b"" if method == "POST" else None,
                                 headers={"Authorization": auth, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.status


def act1_settings():
    """Act I menu choices (~/.config/act1/settings.conf), KEY -> value."""
    out = {}
    try:
        for line in open(os.path.expanduser("~/.config/act1/settings.conf")):
            m = re.match(r"^([A-Z0-9_]+)=(.*)$", line.strip())
            if m:
                out[m.group(1)] = m.group(2).strip('"')
    except OSError:
        pass
    return out


def lang_code(name):
    """Kodi language name (e.g. "English") -> ISO 639-2 code as Jellyfin uses (eng)."""
    try:
        return (xbmc.convertLanguage(name, xbmc.ISO_639_2) or "").lower()
    except Exception:
        return ""


def lang_name(code):
    if not code or code == "und":
        return "Unknown"
    try:
        return xbmc.convertLanguage(code, xbmc.ENGLISH_NAME) or code
    except Exception:
        return code


def libraries(server, user_id, token):
    return api(server, token, f"/Users/{user_id}/Views").get("Items", [])


def ready():
    return xbmcgui.Window(10000).getProperty("act1.home.ready") == "1"


# JellyCon settings the home screen relies on: no "All" entry among the seasons,
# a series with one season still lists its season (as the Jellyfin apps do; with
# flattening the season grid would get episodes), episode titles without the
# series name in front (the skin shows it separately).
JELLYCON_SETTINGS = {"show_all_episodes": "false", "flatten_single_season": "false",
                     "episode_name_format": "{ItemName}"}


def jellycon_settings():
    import xbmcaddon
    try:
        a = xbmcaddon.Addon(JELLYCON)
    except RuntimeError:
        return
    for k, v in JELLYCON_SETTINGS.items():
        if a.getSetting(k) != v:
            a.setSetting(k, v)
            log(f"JellyCon {k} = {v}")


def publish():
    home = xbmcgui.Window(10000)
    jellycon_settings()
    login = jellycon_login()
    if not login:
        log("JellyCon is not signed in yet")
        return False
    server, user_id, token = login
    try:
        views = libraries(server, user_id, token)
    except Exception as e:      # server down: the skin shows the rows without libraries
        log(f"cannot read libraries: {e!r}")
        return False
    n = 0
    for v in views:
        ctype = v.get("CollectionType", "mixed")
        if ctype not in VIDEO_TYPES or n >= MAX_LIBS:
            continue
        n += 1
        item_types, media_type = VIDEO_TYPES[ctype]
        base = {"ParentId": v["Id"], "Recursive": "true", "IsMissing": "false",
                "IncludeItemTypes": item_types}
        latest_sort = "DateLastContentAdded" if ctype == "tvshows" else "DateCreated"
        tag = (v.get("ImageTags") or {}).get("Primary", "")
        p = f"act1.lib.{n}."
        home.setProperty(p + "name", v.get("Name", ""))
        home.setProperty(p + "type", ctype)
        home.setProperty(p + "art", f"{server}/Items/{v['Id']}/Images/Primary?maxWidth=800&tag={tag}" if tag else "")
        home.setProperty(p + "browse", content_path({**base, "SortBy": "SortName", "SortOrder": "Ascending"},
                                                    media_type))
        home.setProperty(p + "latest", content_path({**base, "SortBy": latest_sort, "SortOrder": "Descending",
                                                     "Limit": 20}, media_type))
        # library view bar filters (act1.filter): no 20-title limit as in JellyCon's own nodes
        home.setProperty(p + "f.unwatched", content_path({**base, "IsPlayed": "false", "SortBy": "SortName",
                                                          "SortOrder": "Ascending"}, media_type))
        if ctype == "tvshows":      # series: Next Up (button "Next Up"); the series last added to
            home.setProperty(p + "f.progress", nextup_path(v["Id"]))
        else:
            home.setProperty(p + "f.progress", content_path({**base, "Filters": "IsResumable", "SortBy": "DatePlayed",
                                                             "SortOrder": "Descending"}, media_type))
        home.setProperty(p + "f.recent", content_path({**base, "SortBy": latest_sort, "SortOrder": "Descending",
                                                       "Limit": 100}, media_type))
    for i in range(n + 1, MAX_LIBS + 1):
        for k in ("name", "type", "art", "browse", "latest", "f.unwatched", "f.progress", "f.recent"):
            home.clearProperty(f"act1.lib.{i}.{k}")
    home.setProperty("act1.lib.count", str(n))
    home.setProperty("act1.home.ready", "1")
    log(f"{n} video libraries")
    return True


def confirm_exit():
    """Like Plex: Back at the top level asks before leaving (Exit focused)."""
    if xbmcgui.Dialog().yesno("Confirm Exit", "Are you ready to exit Jellyfin?",
                              nolabel="Cancel", yeslabel="Exit",
                              defaultbutton=xbmcgui.DLG_YESNO_YES_BTN):
        xbmc.executebuiltin("Quit")


class RowStager:
    """Switch the home rows on, a few at a time, each kept hidden until it has loaded.

    Two ways (setting JELLYFIN_HOME_LOAD in ~/.config/act1/settings.conf, read at
    Kodi start):
      fast    (default since 2026-12-04) 0.5 s after start, 3 rows at a time, the
              next one as soon as one has loaded. Safe with Act I's kodi-gles, which
              has Kodi 22's Python thread-state fix (pkg/kodi): the parallel JellyCon
              calls that crashed Arch's Kodi (Python 3.14) no longer do.
      staged  the original: 3 s after start, one row at a time, at least 0.5 s each.
              `act1-setting set JELLYFIN_HOME_LOAD staged` goes back to it.
    """
    ROWS = ["3002", "3003"] + [str(3100 + i) for i in range(1, MAX_LIBS + 1)]
    MODES = {"fast": {"start": 0.5, "min_wait": 0.2, "parallel": 3},
             "staged": {"start": 3.0, "min_wait": 0.5, "parallel": 1}}
    MAX_WAIT = 8.0

    def __init__(self):
        self.home = xbmcgui.Window(10000)
        self.mode = act1_settings().get("JELLYFIN_HOME_LOAD", "fast")
        cfg = self.MODES.get(self.mode, self.MODES["fast"])
        self.START_DELAY, self.MIN_WAIT, self.PARALLEL = cfg["start"], cfg["min_wait"], cfg["parallel"]
        log(f"home rows: {self.mode} ({self.PARALLEL} at a time, start after {self.START_DELAY} s)")
        # move focus to the first loaded row when coming back to a row (set in tick()); not at
        # start: the focus stays on Home in the sidebar (user, 2026-12-17)
        self.autofocus = False
        self.in_rows = False
        self.focus_req = None       # (row ID, position, ids): focus there once that row has loaded
        self.rev = 1                # token in each row's path (act1.row.ID): a new one reloads it
        self.reset()

    def reset(self):
        for r in self.ROWS:
            self.home.clearProperty(f"act1.row.{r}")
            self.home.clearProperty(f"act1.row.{r}.done")
        self.refresh_queue = []     # rows to reload in place (JellyCon reported a change)
        self.next = 0               # index in ROWS of the next row to switch on
        self.loading = {}           # row -> time it was switched on
        self.done, self.skipped = set(), set()

    def busy(self):
        """A row is still loading (rows load only while the home rows are shown)."""
        return any(updating(r) for r in self.loading)

    def tick(self, now):
        if not xbmc.getCondVisibility("Window.IsActive(home)"):
            if self.next > 0:           # rows reload when home comes back: stage them again
                self.reset()
                self.autofocus = self.in_rows
            return
        self.in_rows = xbmc.getCondVisibility("ControlGroup(2000).HasFocus")
        if now < self.START_DELAY or not xbmc.getCondVisibility("Control.IsVisible(2000)"):
            return
        for row, t0 in list(self.loading.items()):
            waited = now - t0
            if waited < self.MIN_WAIT or (updating(row) and waited < self.MAX_WAIT):
                continue
            del self.loading[row]
            self.done.add(row)
            self.home.setProperty(f"act1.row.{row}.done", "1")
            if self.focus_req and self.focus_req[0] == row:
                pos = locate(row, *self.focus_req[1:])
                xbmc.executebuiltin(f"SetFocus({row},{pos},absolute)")
                self.focus_req, self.autofocus = None, False
        # Rows are hidden until loaded, so Kodi cannot give them the focus: move it to
        # the first row (from the top) with content, once the rows above it are done.
        if self.autofocus:
            for row in self.ROWS:
                if row in self.skipped:
                    continue
                if row not in self.done:
                    break
                if xbmc.getCondVisibility(f"Integer.IsGreater(Container({row}).NumItems,0)"):
                    self.autofocus = False
                    if not xbmc.getCondVisibility("ControlGroup(2000).HasFocus"):
                        xbmc.executebuiltin(f"SetFocus({row})")
                    break
        while len(self.loading) < self.PARALLEL and self.next < len(self.ROWS):
            row = self.ROWS[self.next]
            self.next += 1
            if row.startswith("31") and not self.home.getProperty(f"act1.lib.{int(row) - 3100}.latest"):
                self.skipped.add(row)       # no such library
                continue
            self.home.setProperty(f"act1.row.{row}", str(self.rev))
            self.loading[row] = now
        # reloads in place (refresh): a new token changes the row's path; .done cleared so the
        # row stays on screen while Kodi loads it again
        while len(self.loading) < self.PARALLEL and self.refresh_queue and self.next >= len(self.ROWS):
            row = self.refresh_queue.pop(0)
            self.done.discard(row)
            self.home.clearProperty(f"act1.row.{row}.done")
            self.home.setProperty(f"act1.row.{row}", str(self.rev))
            self.loading[row] = now

    def refresh(self, nav):
        """Reload the rows already loaded, a few at a time, keeping the focus on the same
        title (ChangeWatcher). Rows still being staged load fresh anyway."""
        self.rev += 1
        self.refresh_queue = [r for r in self.ROWS if r in self.done and r not in self.skipped]
        cur = xbmc.getInfoLabel("System.CurrentControlId")
        if cur in self.refresh_queue:
            nav.remember(cur)
            self.focus_req = (cur, nav.pos.get(cur, 0), nav.ident.get(cur))


class LibraryPane:
    """Load the grid of the library selected in the sidebar, once the selection
    has settled (scrolling through the sidebar must not start a JellyCon call
    per library) and no other row is loading."""
    SETTLE = 0.4

    def __init__(self, stager):
        self.home = xbmcgui.Window(10000)
        self.stager = stager
        self.wanted, self.since, self.current, self.sel = "", 0.0, "", ""

    def path_for(self, sel, flt):
        """The library's path for the view bar filter flt (act1.filter; empty = All)."""
        if sel and flt:
            for n in range(1, MAX_LIBS + 1):
                if self.home.getProperty(f"act1.lib.{n}.browse") == sel:
                    return self.home.getProperty(f"act1.lib.{n}.f.{flt}") or sel
        return sel

    def tick(self, now):
        if not xbmc.getCondVisibility("Window.IsActive(home)"):
            return
        if xbmc.getCondVisibility("Control.HasFocus(9000)"):
            sel = xbmc.getInfoLabel("Container(9000).ListItem.Property(browse)")
            if sel != self.sel:
                self.sel = sel
                self.home.clearProperty("act1.filter")      # another library: All again
        path = self.path_for(self.sel, self.home.getProperty("act1.filter"))
        if path != self.wanted:
            self.wanted, self.since = path, now
            if path != self.current:
                self.home.clearProperty("act1.pane.show")
        if not self.wanted or self.wanted == self.current:
            if self.wanted and not self.home.getProperty("act1.pane.show"):
                self.home.setProperty("act1.pane.show", "1")
            return
        if now - self.since < self.SETTLE or updating("4000") or self.stager.busy():
            return
        self.home.setProperty("act1.pane", self.wanted)
        self.home.setProperty("act1.pane.show", "1")
        self.current = self.wanted


class DetailPane:
    """Title page inside the home screen (right side, no overlay): the skin asks
    for it by setting Home property act1.detail.req = ID of the list the title
    was clicked in; copy that title's details into act1.d.* and show the page."""
    VIDEO = {"4K": "4K", "1080": "1080p", "720": "720p", "576": "576p", "480": "480p"}
    HDR = {"hdr10": "HDR10", "dolbyvision": "Dolby Vision", "hlg": "HLG"}
    VCODEC = {"hevc": "HEVC", "h265": "HEVC", "h264": "H.264", "avc1": "H.264", "av1": "AV1",
              "vc1": "VC-1", "mpeg2video": "MPEG-2"}
    ACODEC = {"truehd": "TrueHD", "eac3": "Dolby Digital+", "ac3": "Dolby Digital", "dtshd_ma": "DTS-HD MA",
              "dtshd_hra": "DTS-HD HRA", "dca": "DTS", "dts": "DTS", "aac": "AAC", "flac": "FLAC",
              "opus": "Opus", "mp3": "MP3", "pcm": "PCM"}
    CHANNELS = {"8": "7.1", "7": "6.1", "6": "5.1", "3": "2.1", "2": "2.0", "1": "Mono"}

    def __init__(self):
        self.home = xbmcgui.Window(10000)
        self.home_since = None      # home screen active since (None = not active)
        self.audios, self.subs = [], []     # the title's tracks (Jellyfin MediaStreams)
        self.sel_audio, self.sel_sub = 0, -1     # chosen: index in audios / subs (-1 = off)
        self.item_id = self.series_id = ""
        self.played = False
        self.applied = False                # tracks set for the playback running now
        self.live = self.base = None        # tracks in use during that playback: now / first read
        self.live_next = 0.0                # next time to read them
        self.play_key = ""                  # whose choice they are (series or film ID)
        self.refocus_until = 0.0            # keep putting the focus on Resume / Play until then
        self.next_dialog = False            # JellyCon's "Play the next episode?" is open

    def keep_focus(self, now):
        """Back on the home screen (e.g. after playback) with a title page open:
        focus its buttons. If the sidebar ends up with the focus anyway, close
        the page so it can never stay stuck on screen."""
        if not xbmc.getCondVisibility("Window.IsActive(home)"):
            self.home_since = None
            return
        returned = self.home_since is None
        if returned:
            self.home_since = now
        # JellyCon's "Play the next episode?" (skin: PlayNextDialog.xml) over the page:
        # leave its focus alone; after Cancel, the page's buttons again.
        if xbmc.getCondVisibility("Window.IsActive(PlayNextDialog.xml)"):
            self.next_dialog = True
            return
        if self.next_dialog:
            self.next_dialog = False
            if self.home.getProperty("act1.detail"):
                self.focus_play()
                self.refocus_until = max(self.refocus_until, now + 1.5)
        if not self.home.getProperty("act1.detail"):
            if self.home.getProperty("act1.view") and now - self.home_since >= 1.0 \
                    and xbmc.getCondVisibility("Control.HasFocus(9000)"):
                self.home.clearProperty("act1.view")
            return
        if returned:
            self.refresh()          # new resume point after playback
            self.focus_play()
            self.refocus_until = now + 3.0
        if now < self.refocus_until:
            # Back from playback Kodi gives the home screen its default focus (the
            # sidebar) a moment *after* the window is active, and the buttons may still
            # be hidden (refresh() rebuilds Resume): a first SetFocus is often lost
            # (seen 2026-12-04: focus none → sidebar → page closed). For 3 s, whenever
            # the focus is not on the page's buttons, put it back on Resume / Play.
            if not xbmc.getCondVisibility("ControlGroup(5000).HasFocus | ControlGroup(5100).HasFocus"
                                          " | ControlGroup(5200).HasFocus"):
                self.focus_play()
            return
        if now - self.home_since >= 1.0 and xbmc.getCondVisibility("Control.HasFocus(9000)"):
            self.home.clearProperty("act1.detail")
            self.home.clearProperty("act1.view")

    def refresh(self):
        path = getattr(self, "path", "")
        m = re.search(r"item_id=([0-9a-f]+)", path)
        login = jellycon_login()
        if not (m and login):
            return
        p = lambda k, v: self.home.setProperty(f"act1.d.{k}", v or "")
        p("resume", "")
        p("resumelabel", "")
        try:
            self.from_server(path, *login, m.group(1), p)
        except Exception as e:
            log(f"title details: {e!r}")

    RANGE = {"HDR10": "HDR10", "HDR10Plus": "HDR10+", "DOVI": "Dolby Vision", "DOVIWithHDR10": "Dolby Vision",
             "DOVIWithHLG": "Dolby Vision", "DOVIWithSDR": "Dolby Vision", "DOVIWithHDR10Plus": "Dolby Vision",
             "HLG": "HLG"}

    def from_server(self, path, server, user_id, token, item_id, p):
        it = api(server, token, f"/Users/{user_id}/Items/{item_id}", timeout=5)
        streams = []
        for src in it.get("MediaSources") or []:
            streams = src.get("MediaStreams") or []
            break
        streams = streams or it.get("MediaStreams") or []
        video = next((x for x in streams if x.get("Type") == "Video"), None)
        audios = [x for x in streams if x.get("Type") == "Audio"]
        self.tracks(it, streams, p)
        audio = next((x for x in audios if x.get("IsDefault")), audios[0] if audios else None)
        tech = []
        if video:
            w = video.get("Width") or 0
            tech.append("4K" if w >= 3200 else "1080p" if w >= 1800 else "720p" if w >= 1200 else
                        "SD" if w else "")
            tech.append(self.RANGE.get(video.get("VideoRangeType", ""), ""))
            tech.append(self.VCODEC.get((video.get("Codec") or "").lower(), (video.get("Codec") or "").upper()))
        if audio:
            codec = (audio.get("Codec") or "").lower()
            name = self.ACODEC.get(codec, codec.upper())
            prof = audio.get("Profile") or ""
            if codec.startswith("dts") and "MA" in prof:
                name = "DTS-HD MA"
            if "Atmos" in prof:
                name += " Atmos"
            elif "DTS:X" in prof:
                name = "DTS:X"
            layout = audio.get("ChannelLayout") or self.CHANNELS.get(str(audio.get("Channels", "")), "")
            tech.append(f"{name} {layout.replace('(side)', '').strip()}".strip())
        if any(tech):
            p("tech", "  ·  ".join(t for t in tech if t))
        people = it.get("People") or []
        directors = [x["Name"] for x in people if x.get("Type") == "Director"]
        actors = [x["Name"] for x in people if x.get("Type") == "Actor"][:6]
        if directors:
            p("director", ", ".join(directors))
        if actors:
            p("cast", ", ".join(actors))
        ticks = int((it.get("UserData") or {}).get("PlaybackPositionTicks") or 0)
        if ticks > 0:
            p("resume", f"{path}&auto_resume={ticks}")
            p("resumelabel", f"Resume from {self.hms(ticks / 10_000_000)}")

    # ---- audio / subtitle tracks and watched state (second row of buttons) ----
    # The user's choices, by Jellyfin ID: the series for an episode (the whole series),
    # else the title itself (a film). {"audio": "eng", "subs": "off" | "eng" |
    # "eng:forced" | "eng:sdh"} (a plain language = the normal track of that language).
    # Set from the title page's Audio / Subtitles buttons and from the tracks in use
    # when playback stops (changed in Kodi's player menu). File name kept from when
    # only series were remembered.
    PREFS_FILE = "special://profile/addon_data/service.act1/series_tracks.json"

    def pref_key(self):
        return self.series_id or self.item_id

    def prefs(self):
        try:
            return json.load(open(xbmcvfs.translatePath(self.PREFS_FILE)))
        except (OSError, ValueError):
            return {}

    def save_pref(self, key, value, title=None):
        title = title or self.pref_key()
        if not title:
            return
        prefs = self.prefs()
        prefs.setdefault(title, {})[key] = value
        path = xbmcvfs.translatePath(self.PREFS_FILE)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            json.dump(prefs, f)
        log(f"tracks remembered for {title}: {key} = {value}")

    @staticmethod
    def sub_kind(x):
        return "forced" if x.get("IsForced") else "sdh" if x.get("IsHearingImpaired") else ""

    def sub_pref(self, x):
        kind = self.sub_kind(x)
        return (x.get("Language") or "").lower() + (f":{kind}" if kind else "")

    def tracks(self, it, streams, p):
        """The title's audio / subtitle tracks, the ones that will play (Act I settings,
        or the choice remembered for the series / the film), the watched button."""
        self.item_id = it.get("Id", "")
        self.series_id = it.get("SeriesId") or ""
        ud = it.get("UserData") or {}
        self.played = bool(ud.get("Played"))
        by_index = lambda x: x.get("Index", 0)
        self.audios = sorted((x for x in streams if x.get("Type") == "Audio" and not x.get("IsExternal")), key=by_index)
        subs = [x for x in streams if x.get("Type") == "Subtitle"]
        self.subs = sorted((x for x in subs if not x.get("IsExternal")), key=by_index) + \
                    sorted((x for x in subs if x.get("IsExternal")), key=by_index)
        cfg = act1_settings()
        pref = self.prefs().get(self.pref_key(), {}) if self.pref_key() else {}
        # audio: the remembered language, else Act I's Audio Language, else the default track
        want = pref.get("audio") or ("" if cfg.get("MEDIA_AUDIO_LANGUAGE", "mediadefault") in ("mediadefault", "original")
                                     else lang_code(cfg.get("MEDIA_AUDIO_LANGUAGE", "")))
        i = next((k for k, a in enumerate(self.audios) if want and (a.get("Language") or "").lower() == want), None)
        if i is None:
            i = next((k for k, a in enumerate(self.audios) if a.get("IsDefault")), 0)
        self.sel_audio = i
        alang = (self.audios[i].get("Language") or "").lower() if self.audios else ""
        # subtitles: the remembered track, else Act I's Subtitles / Subtitle Language
        mode = cfg.get("MEDIA_SUBTITLES", "always")
        slang = lang_code(cfg.get("MEDIA_SUBTITLE_LANGUAGE", "English"))
        kind = ""
        if pref.get("subs"):
            mode = "off" if pref["subs"] == "off" else "always"
            slang, _, kind = pref["subs"].partition(":")
        lang_of = lambda x: (x.get("Language") or "").lower()
        self.sel_sub = -1
        if mode == "always":
            cands = [k for k, x in enumerate(self.subs) if lang_of(x) == slang]
            same_kind = [k for k in cands if self.sub_kind(self.subs[k]) == kind]
            plain = [k for k in cands if not self.sub_kind(self.subs[k])]
            self.sel_sub = (same_kind or plain or cands or [-1])[0]
        elif mode == "forced":
            self.sel_sub = next((k for k, x in enumerate(self.subs) if x.get("IsForced") and lang_of(x) == alang), -1)
        self.labels(p)

    def audio_label(self, a):
        codec = (a.get("Codec") or "").lower()
        name = self.ACODEC.get(codec, codec.upper())
        prof = a.get("Profile") or ""
        if codec.startswith("dts") and "MA" in prof:
            name = "DTS-HD MA"
        if "Atmos" in prof:
            name += " Atmos"
        layout = (a.get("ChannelLayout") or self.CHANNELS.get(str(a.get("Channels", "")), "")).replace("(side)", "").strip()
        title = a.get("Title") or ""
        extra = f" ({title})" if title and "comment" in title.lower() else ""
        return f"{lang_name(a.get('Language'))} · {name} {layout}".strip() + extra

    def sub_label(self, x):
        tags = [t for t, on in (("Forced", x.get("IsForced")), ("SDH", x.get("IsHearingImpaired")),
                                ("External", x.get("IsExternal"))) if on]
        return lang_name(x.get("Language")) + (f" ({', '.join(tags)})" if tags else "")

    def labels(self, p=None):
        p = p or (lambda k, v: self.home.setProperty(f"act1.d.{k}", v or ""))
        p("audiolabel", "Audio: " + (self.audio_label(self.audios[self.sel_audio]) if self.audios else "—"))
        p("sublabel", "Subtitles: " + (self.sub_label(self.subs[self.sel_sub]) if self.sel_sub >= 0 else "Off"))
        p("watchlabel", "Mark Unplayed" if self.played else "Mark Played")

    def choose(self, what):
        if what == "audio" and self.audios:
            items = [self.audio_label(a) for a in self.audios]
            r = xbmcgui.Dialog().select("Audio", items, preselect=self.sel_audio)
            if r >= 0:
                self.sel_audio = r
                self.save_pref("audio", (self.audios[r].get("Language") or "").lower())
        elif what == "subs":
            items = ["Off"] + [self.sub_label(x) for x in self.subs]
            r = xbmcgui.Dialog().select("Subtitles", items, preselect=self.sel_sub + 1)
            if r >= 0:
                self.sel_sub = r - 1
                self.save_pref("subs", "off" if r == 0 else self.sub_pref(self.subs[r - 1]))
        elif what == "watched":
            login = jellycon_login()
            if login and self.item_id:
                server, user_id, token = login
                api_send(server, token, f"/Users/{user_id}/PlayedItems/{self.item_id}",
                         "DELETE" if self.played else "POST")
                self.played = not self.played
                if self.played:             # watched: no resume point any more
                    self.home.clearProperty("act1.d.resume")
                    self.home.clearProperty("act1.d.resumelabel")
                self.home.setProperty("act1.d.watched", "1" if self.played else "")
                xbmc.executebuiltin("SetFocus(5103)")      # stay on the button (Resume may go away)
                self.reload_rows()
        self.labels()

    def apply_tracks(self):
        """Playback started from the title page: set the chosen tracks (Kodi would
        otherwise pick with its own rules). Kodi lists the file's own tracks in
        order, so the ordinal among them maps; external subtitles by language."""
        player = xbmc.Player()
        try:
            if self.audios:
                k_audio = player.getAvailableAudioStreams()
                if len(k_audio) == len(self.audios):
                    player.setAudioStream(self.sel_audio)
                else:
                    want = (self.audios[self.sel_audio].get("Language") or "").lower()
                    k = next((n for n, l in enumerate(k_audio) if l.lower() == want), None)
                    if k is not None:
                        player.setAudioStream(k)
            if self.sel_sub < 0:
                player.showSubtitles(False)
            else:
                k_subs = [l.lower() for l in player.getAvailableSubtitleStreams()]
                want = (self.subs[self.sel_sub].get("Language") or "").lower()
                same = [k for k, x in enumerate(self.subs) if (x.get("Language") or "").lower() == want]
                nth = same.index(self.sel_sub)
                hits = [n for n, l in enumerate(k_subs) if l == want]
                if len(k_subs) == len(self.subs):
                    k = self.sel_sub
                else:
                    k = hits[min(nth, len(hits) - 1)] if hits else None
                if k is not None:
                    player.setSubtitleStream(k)
                    player.showSubtitles(True)
            log(f"tracks: audio {self.sel_audio}, subtitles {self.sel_sub}")
        except Exception as e:
            log(f"tracks: {e!r}")

    def watch_playback(self, now):
        """Apply the chosen tracks once, when a video started while a title page is open;
        while it plays, note the tracks in use; when it stops, remember them if the user
        changed them in Kodi's player menu."""
        player = xbmc.Player()
        if not player.isPlayingVideo():
            if self.live and self.base:
                self.remember_live()
            self.applied, self.live, self.base = False, None, None
            return
        if self.applied:
            if now >= self.live_next:
                self.live_next = now + 1.0
                self.live = self.tracks_in_use() or self.live
                self.base = self.base or self.live      # as set at start (not a user change)
            return
        if not self.home.getProperty("act1.detail") or not self.item_id:
            return
        try:
            if player.getTotalTime() <= 0:
                return
        except Exception:
            return
        playing = self.playing_item()
        if playing and playing != self.item_id and self.series_id:
            self.follow(playing)            # e.g. "Play the next episode?" → Play
        self.applied = True
        self.apply_tracks()
        self.play_key = self.pref_key()
        self.live = self.base = None
        self.live_next = now + 2.0      # first read (the baseline) once Kodi has switched tracks

    def playing_item(self):
        """Jellyfin ID of what JellyCon is playing (its now_playing property)."""
        try:
            return json.loads(self.home.getProperty("plugin.video.jellycon-now_playing") or "{}").get("item_id") or ""
        except ValueError:
            return ""

    def follow(self, item_id):
        """Another episode of the series is playing (JellyCon's Play Next): the title page
        becomes that episode's, so stopping comes back to it (and Back finds it in the
        episode list, see Navigator.back)."""
        login = jellycon_login()
        if not login:
            return
        server, user_id, token = login
        try:
            it = api(server, token, f"/Users/{user_id}/Items/{item_id}", timeout=5)
        except Exception as e:
            log(f"follow {item_id}: {e!r}")
            return
        if it.get("Type") != "Episode" or it.get("SeriesId") != self.series_id:
            return
        p = lambda k, v: self.home.setProperty(f"act1.d.{k}", v or "")
        p("title", it.get("SeriesName"))
        p("subtitle", f"S{it.get('ParentIndexNumber', '')}:E{it.get('IndexNumber', '')} · {it.get('Name', '')}")
        mins = int((it.get("RunTimeTicks") or 0) / 600_000_000)
        rating = it.get("CommunityRating")
        meta = [str(it.get("ProductionYear") or ""), mins and f"{mins} min", it.get("OfficialRating") or "",
                rating and f"★ {rating:.1f}"]
        p("meta", "  ·  ".join(m for m in meta if m))
        p("genre", ", ".join(it.get("Genres") or []))
        p("tech", "")
        p("tagline", (it.get("Taglines") or [""])[0])
        p("plot", it.get("Overview"))
        p("director", "")
        p("cast", "")
        tag = (it.get("ImageTags") or {}).get("Primary")       # the URL JellyCon gives Kodi (cached)
        p("poster", f"{server}/Items/{item_id}/Images/Primary/0?Format=original&Tag={tag}" if tag else "")
        p("episode", "1")
        path = self.path = f"plugin://plugin.video.jellycon/?item_id={item_id}&mode=PLAY"
        p("play", f"{path}&auto_resume=0")
        p("resume", "")
        p("resumelabel", "")
        p("watched", "1" if (it.get("UserData") or {}).get("Played") else "")
        self.from_server(path, server, user_id, token, item_id, p)     # tracks, tech, people, resume
        log(f"title page follows the episode playing: {it.get('SeriesName')} S{it.get('ParentIndexNumber')}E{it.get('IndexNumber')}")

    def audio_pref(self, i):
        return (self.audios[i].get("Language") or "").lower() if 0 <= i < len(self.audios) else ""

    def subs_pref(self, i):
        return self.sub_pref(self.subs[i]) if 0 <= i < len(self.subs) else "off"

    def tracks_in_use(self):
        """(audio index, subtitle index, -1 = off) in this title's track lists (None =
        not found), read from
        Kodi's player. Kodi lists the file's own tracks in order: the same position
        when it has as many as Jellyfin, else the n-th track of that language."""
        try:
            r = json.loads(xbmc.executeJSONRPC(json.dumps({"jsonrpc": "2.0", "id": 1, "method": "Player.GetProperties",
                "params": {"playerid": 1, "properties": ["currentaudiostream", "currentsubtitle", "subtitleenabled",
                                                         "audiostreams", "subtitles"]}}))).get("result") or {}
        except (ValueError, TypeError):
            return None
        if not r:
            return None

        def find(cur, streams, ours):
            if not isinstance(cur, dict) or "index" not in cur or not streams:
                return None
            idx = cur["index"]
            if len(streams) == len(ours):
                return idx if 0 <= idx < len(ours) else None
            lang = (cur.get("language") or "").lower()
            nth = sum(1 for s in streams if s.get("index", 0) < idx and (s.get("language") or "").lower() == lang)
            same = [k for k, x in enumerate(ours) if (x.get("Language") or "").lower() == lang]
            return same[min(nth, len(same) - 1)] if same else None

        a = find(r.get("currentaudiostream"), r.get("audiostreams") or [], self.audios)
        s = find(r.get("currentsubtitle"), r.get("subtitles") or [], self.subs) if r.get("subtitleenabled") else -1
        return a, s

    def remember_live(self):
        """Playback stopped: what the user changed in Kodi's player menu since the start
        (not what Kodi or apply_tracks set) becomes the choice for the series / film."""
        (a0, s0), (a, s) = self.base, self.live
        changed = False
        if a is not None and a0 is not None and a != a0 and self.audio_pref(a):
            self.save_pref("audio", self.audio_pref(a), self.play_key)
            changed = True
        if s is not None and s0 is not None and s != s0:
            self.save_pref("subs", self.subs_pref(s), self.play_key)
            changed = True
        if changed and self.play_key == self.pref_key():     # the page shows the new choice
            if a is not None:
                self.sel_audio = a
            if s is not None:
                self.sel_sub = s
            self.labels()

    def focus_play(self):
        """Focus Resume when the title was partly watched, else Play (not the last
        button used: Kodi's grouplist would remember e.g. Mark Played). The group
        first: it takes the focus even while a button is still hidden."""
        xbmc.executebuiltin("SetFocus(5000)")
        xbmc.executebuiltin("SetFocus(5001)" if self.home.getProperty("act1.d.resume") else "SetFocus(5002)")

    def reload_rows(self):
        """Continue Watching / Next Up after Mark Played / Unplayed: a new value of
        act1.row.ID gives the row a new path, so Kodi and JellyCon load it again."""
        for row in ("3002", "3003"):
            if self.home.getProperty(f"act1.row.{row}"):
                self.home.setProperty(f"act1.row.{row}", str(int(time.time() * 1000)))

    @staticmethod
    def hms(seconds):
        s = int(float(seconds or 0))
        return f"{s // 3600}:{s % 3600 // 60:02d}:{s % 60:02d}" if s >= 3600 else f"{s // 60}:{s % 60:02d}"

    def tick(self, now):
        self.keep_focus(now)
        self.watch_playback(now)
        req = self.home.getProperty("act1.d.req")
        if req:
            self.home.clearProperty("act1.d.req")
            try:
                self.choose(req)
            except Exception as e:
                log(f"title page {req}: {e!r}")
        src = self.home.getProperty("act1.detail.req")
        if not src:
            return
        self.home.clearProperty("act1.detail.req")
        li = lambda k: xbmc.getInfoLabel(f"Container({src}).ListItem.{k}")
        p = lambda k, v: self.home.setProperty(f"act1.d.{k}", v or "")
        episode = li("DBType") == "episode"
        p("title", li("Title") if not episode else li("TVShowTitle"))
        p("subtitle", f"S{li('Season')}:E{li('Episode')} · {li('Title')}" if episode else "")
        meta = [li("Year"), li("Duration(mins)") and f"{li('Duration(mins)')} min", li("Mpaa"),
                li("Rating") and f"★ {li('Rating')}"]
        p("meta", "  ·  ".join(m for m in meta if m))
        p("genre", li("Genre").replace(" / ", ", "))
        res = li("VideoResolution")
        tech = [self.VIDEO.get(res, res), self.HDR.get(li("HdrType"), ""),
                self.VCODEC.get(li("VideoCodec"), li("VideoCodec").upper()),
                " ".join(x for x in (self.ACODEC.get(li("AudioCodec"), li("AudioCodec").upper()),
                                     self.CHANNELS.get(li("AudioChannels"), "")) if x)]
        p("tech", "  ·  ".join(t for t in tech if t))
        p("tagline", li("Tagline"))
        p("plot", li("Plot"))
        p("director", li("Director").replace(" / ", ", "))
        p("cast", ", ".join(li("Cast").split("\n")[:6]))
        p("poster", li("Art(poster)") if not episode else li("Art(thumb)"))
        p("episode", "1" if episode else "")
        path = self.path = li("FileNameAndPath")
        p("play", f"{path}&auto_resume=0" if path else "")
        resume = li("Property(ResumeTime)")
        if resume and float(resume) > 0 and path:
            p("resume", f"{path}&auto_resume={int(float(resume))}0000000")
            p("resumelabel", f"Resume from {self.hms(resume)}")
        else:
            p("resume", "")
            p("resumelabel", "")
        p("watched", "1" if (li("PlayCount") or "0") not in ("", "0") else "")
        # Exact resume point, HDR, audio, people: from Jellyfin (JellyCon gives Kodi
        # only the percentage played and no HDR type).
        m = re.search(r"item_id=([0-9a-f]+)", path or "")
        login = jellycon_login()
        if m and login:
            try:
                self.from_server(path, *login, m.group(1), p)
            except Exception as e:
                log(f"title details: {e!r}")
        self.home.setProperty("act1.detail.src", src)
        self.home.setProperty("act1.detail", "1")
        xbmc.sleep(50)
        self.focus_play()
        self.refocus_until = now + 1.0     # (the buttons appear a frame after the page)


SEASON_NUMBER = re.compile(r"(?i)\bseason\s*0*(\d{1,2})\s*$")


def season_label(label):
    """"Game of Thrones Season 01" (a season folder Jellyfin could not number) -> "Season 1"."""
    m = SEASON_NUMBER.search(label or "")
    return f"Season {int(m.group(1))}" if m else label


def season_posters(home, series_id):
    """Posters of a series' numbered seasons as act1.sp.N (N = 1..40), for the skin
    (Act1PosterArt). Jellyfin numbers a season folder only when its name minus the series
    folder name is "Season NN": under "Game of Thrones (2011)", "Game of Thrones Season 01"
    stays unnumbered and has no image, while the official Season 1 from the metadata has
    one (and the same episodes). The skin shows that poster on the folder season."""
    for n in range(1, 41):
        home.clearProperty(f"act1.sp.{n}")
    login = jellycon_login()
    if not (login and series_id):
        return
    server, user_id, token = login
    try:
        seasons = api(server, token, f"/Shows/{series_id}/Seasons?userId={user_id}&Fields=ImageTags",
                      timeout=5).get("Items", [])
    except Exception as e:
        log(f"season posters: {e!r}")
        return
    for s in seasons:
        n, tag = s.get("IndexNumber"), (s.get("ImageTags") or {}).get("Primary")
        if n and 1 <= n <= 40 and tag:
            home.setProperty(f"act1.sp.{n}", f"{server}/Items/{s['Id']}/Images/Primary/0"
                             f"?Format=original&Tag={tag}")


class Navigator:
    """Series pages and Back, inside the home screen.

    Grids: 4000 library (path act1.pane, from LibraryPane), 4100 seasons of a
    series, 4200 episodes of a season. Kodi reloads every container with a path
    when the home screen comes back (e.g. after playback), which would start
    several JellyCon calls at once (Kodi's Python 3.14 crashes). So the grids
    are parked (path cleared, position remembered) while the home screen is
    not shown, and only the one needed is loaded again, one at a time.
    """
    GRIDS = {"4000": "act1.pane", "4100": "act1.series.path", "4200": "act1.season.path",
             "4301": "act1.search.4301", "4302": "act1.search.4302", "4303": "act1.search.4303"}
    SEARCH_ROWS = ("4301", "4302", "4303")

    def __init__(self, stager):
        self.home = xbmcgui.Window(10000)
        self.stager = stager
        self.pos = {}               # list ID -> 0-based position remembered
        self.ident = {}             # home row ID -> (item id, series id) of the title remembered
        self.focus_after = None     # (grid ID, position) once that grid has loaded
        self.parked = False
        self.stale = set()          # lists reloaded since they were left: restore position
        self.rev = 0                # refresh token added to the grids' paths (wanted)
        self.fresh_rev = -1         # the token of a Refresh button reload (no JellyCon cache)

    def prop(self, k):
        return self.home.getProperty(k)

    def setp(self, k, v):
        if v:
            self.home.setProperty(k, v)
        else:
            self.home.clearProperty(k)

    def loaded(self, gid):
        return self.prop(f"act1.c.{gid}")

    def wanted(self, gid):
        path = self.prop(self.GRIDS[gid])
        # after a change reported by JellyCon, a new token makes the grid load again (refresh)
        if path and self.rev and gid in ("4000", "4100", "4200"):
            path += f"&act1r={self.rev}"
            if self.rev == self.fresh_rev:      # Refresh button: skip JellyCon's list cache
                path += "&use_cache=false"
        return path

    def refresh(self, fresh=False):
        """Reload the grid on screen (the others when shown again), back at the same place.
        fresh (the library's Refresh button): from the server, not from JellyCon's cache."""
        self.rev += 1
        if fresh:
            self.fresh_rev = self.rev

    def ready(self, gid):
        return self.loaded(gid) and self.loaded(gid) == self.wanted(gid) and \
            not updating(gid)

    def remember(self, lid):
        try:
            self.pos[lid] = max(0, int(xbmc.getInfoLabel(f"Container({lid}).CurrentItem") or 1) - 1)
        except ValueError:
            pass
        if lid.startswith("30") or lid.startswith("31"):       # a home row: which title, too
            self.ident[lid] = (xbmc.getInfoLabel(f"Container({lid}).ListItem.Property(id)"),
                               xbmc.getInfoLabel(f"Container({lid}).ListItem.Property(series_id)"))

    def needed(self):
        src = self.prop("act1.detail.src")
        if self.prop("act1.detail"):
            return src if src in self.GRIDS else None
        view = self.prop("act1.view")
        if view == "episodes":
            return "4200"
        if view == "seasons":
            return "4100"
        if search_shown():      # the search result rows, one at a time
            return next((r for r in self.SEARCH_ROWS
                         if self.wanted(r) and self.loaded(r) != self.wanted(r)), None)
        if xbmc.getInfoLabel("Container(9000).ListItem.Property(browse)"):
            return "4000"
        return None

    def focus(self, lid):
        """Focus list lid: Kodi keeps its selection unless it was reloaded since
        (parked during playback): then go back to the remembered position."""
        pos = self.pos.get(lid, 0)
        stale = lid in self.stale
        self.stale.discard(lid)
        if lid in self.GRIDS:
            self.focus_after = (lid, None if not stale else pos)    # once visible and loaded
        elif lid.startswith("30") or lid.startswith("31"):      # a home row
            if self.prop(f"act1.row.{lid}.done") and not stale:
                self.focus_after = (lid, None)
            else:
                self.stager.focus_req = (lid, pos, self.ident.get(lid))
        else:
            xbmc.executebuiltin("SetFocus(9000)")

    def open(self, src):
        dbtype = xbmc.getInfoLabel(f"Container({src}).ListItem.DBType")
        path = xbmc.getInfoLabel(f"Container({src}).ListItem.FolderPath")
        self.remember(src)
        if dbtype == "tvshow":
            self.setp("act1.series.path", path)
            self.setp("act1.series.title", xbmc.getInfoLabel(f"Container({src}).ListItem.Label"))
            self.setp("act1.series.src", src)
            season_posters(self.home, xbmc.getInfoLabel(f"Container({src}).ListItem.Property(id)"))
            self.pos["4100"] = 0
            self.setp("act1.view", "seasons")
            self.focus_after = ("4100", 0)
        elif dbtype == "season":
            self.setp("act1.season.path", path)
            self.setp("act1.season.title", season_label(xbmc.getInfoLabel(f"Container({src}).ListItem.Label")))
            self.pos["4200"] = 0
            self.setp("act1.view", "episodes")
            self.focus_after = ("4200", 0)
        elif path:          # anything else (collections, folders): Kodi's own view
            xbmc.executebuiltin(f'ActivateWindow(Videos,"{path}",return)')

    def back(self):
        if self.prop("act1.detail"):
            src = self.prop("act1.detail.src")
            self.setp("act1.detail", "")
            # the page may show another title than the one clicked (it follows the episode
            # playing): select that one in the list, if the list has it
            m = re.search(r"item_id=([0-9a-f]+)", self.prop("act1.d.play"))
            if m and src in self.GRIDS:
                n = int(xbmc.getInfoLabel(f"Container({src}).NumItems") or 0)
                i = next((k for k in range(n) if m.group(1) in
                          xbmc.getInfoLabel(f"Container({src}).ListItemAbsolute({k}).FileNameAndPath")), None)
                if i is not None and i != self.pos.get(src):
                    self.pos[src] = i
                    self.stale.add(src)
            self.focus(src)
        elif self.prop("act1.view") == "episodes":
            self.setp("act1.view", "seasons")
            self.focus("4100")
        elif self.prop("act1.view") == "seasons":
            self.setp("act1.view", "")
            self.focus(self.prop("act1.series.src"))
        else:
            xbmc.executebuiltin("SetFocus(9000)")

    def tick(self, now):
        if not xbmc.getCondVisibility("Window.IsActive(home)"):
            if not self.parked:             # leaving the home screen: park the grids
                for gid in self.GRIDS:
                    if self.loaded(gid):
                        self.setp(f"act1.c.{gid}", "")
                        self.stale.add(gid)
                for lid in (self.prop("act1.detail.src"), self.prop("act1.series.src")):
                    if lid and lid not in self.GRIDS:   # a home row: reloaded by the stager
                        self.stale.add(lid)
                self.parked = True
            return
        self.parked = False
        # remember where the user is in each list (needed after a reload)
        cur = xbmc.getInfoLabel("System.CurrentControlId")
        if cur in self.GRIDS or cur.startswith("300") or cur.startswith("310") or cur.startswith("311"):
            self.remember(cur)
        req = self.prop("act1.open.req")
        if req:
            self.setp("act1.open.req", "")
            self.open(req)
        if self.prop("act1.back.req"):
            self.setp("act1.back.req", "")
            self.back()
        if self.prop("act1.refresh.req"):       # library view bar: Refresh (never a server scan)
            self.setp("act1.refresh.req", "")
            log("Refresh: reloading the library list from the server")
            self.refresh(fresh=True)
        if self.prop("act1.exit.req"):          # Back on the sidebar (skin: list 9000)
            self.setp("act1.exit.req", "")
            confirm_exit()
        # load the grid on screen (or the one a title page goes back to), one at a time
        gid = self.needed()
        if gid and self.wanted(gid) and self.loaded(gid) != self.wanted(gid):
            busy = self.stager.busy() or any(self.loaded(g) and updating(g) for g in self.GRIDS)
            if not busy:
                self.setp(f"act1.c.{gid}", self.wanted(gid))
                # (not while typing a search: results reload under the search field)
                if not self.focus_after and gid in self.pos and not self.prop("act1.detail") \
                        and not xbmc.getCondVisibility("Control.HasFocus(9000) | Control.HasFocus(4300)"
                                                       " | ControlGroup(4380).HasFocus | ControlGroup(4388).HasFocus"):
                    self.focus_after = (gid, self.pos[gid])
        if self.focus_after:
            fid, pos = self.focus_after[:2]
            if len(self.focus_after) == 2:
                self.focus_after = (fid, pos, now)
            # Kodi starts loading a moment after the path is set: wait for items
            loaded = self.ready(fid) if fid in self.GRIDS else bool(self.prop(f"act1.row.{fid}.done"))
            if loaded and xbmc.getCondVisibility(
                    f"Control.IsVisible({fid}) + Integer.IsGreater(Container({fid}).NumItems,0)"):
                xbmc.executebuiltin(f"SetFocus({fid})" if pos is None else f"SetFocus({fid},{pos},absolute)")
                self.focus_after = None
            elif now - self.focus_after[2] > 10:
                self.focus_after = None


class ListCast:
    """Library list view (Skin.String act1.libview = list): the cast of the title under the
    cursor, as act1.l.cast, asked for that title only once the cursor rests. The library
    listing does not carry it: with People the listing of 391 films takes 3.6 s instead of
    0.4 s (measured 2026-12-17)."""
    SETTLE = 0.4

    def __init__(self):
        self.home = xbmcgui.Window(10000)
        self.cur, self.since, self.cache = "", 0.0, {}

    def tick(self, now):
        if xbmc.getInfoLabel("Skin.String(act1.libview)") != "list":
            return
        item = xbmc.getInfoLabel("Container(4000).ListItem.Property(id)")
        if item != self.cur:
            self.cur, self.since = item, now
            if item in self.cache:
                self.home.setProperty("act1.l.cast", self.cache[item])
            else:
                self.home.clearProperty("act1.l.cast")
            return
        if not item or item in self.cache or now - self.since < self.SETTLE:
            return
        login = jellycon_login()
        if not login:
            return
        server, user_id, token = login
        try:
            it = api(server, token, f"/Users/{user_id}/Items/{item}", timeout=4)
        except Exception as e:
            log(f"list cast: {e!r}")
            self.cache[item] = ""
            return
        names = [p.get("Name") for p in it.get("People") or [] if p.get("Type") == "Actor" and p.get("Name")]
        if len(self.cache) > 500:
            self.cache.clear()
        self.cache[item] = ", ".join(names[:8])
        if item == xbmc.getInfoLabel("Container(4000).ListItem.Property(id)"):
            self.home.setProperty("act1.l.cast", self.cache[item])


class ChangeWatcher:
    """JellyCon's "something changed" signal: the Home window property
    plugin.video.jellycon-jellycon_widget_reload, set after a server notification (an item
    added, a watched state) or when JellyCon's list cache finds newer data. Reload what the
    home screen shows, in place: the rows (RowStager.refresh) and the grid (Navigator).
    Not during playback or away from the home screen: everything reloads when it comes back.
    Act I never asks the server to scan (the user's rule, 2026-12-17): it only shows changes."""
    PROP = "plugin.video.jellycon-jellycon_widget_reload"
    SETTLE = 1.0

    def __init__(self, rows, nav):
        self.rows, self.nav = rows, nav
        self.home = xbmcgui.Window(10000)
        self.seen = self.home.getProperty(self.PROP)
        self.since = None

    WARMUP = 10.0           # JellyCon's first checks right after start: the rows load fresh anyway

    def tick(self, now):
        value = self.home.getProperty(self.PROP)
        if value != self.seen:
            self.seen = value
            self.since = now if value and now >= self.WARMUP else None
        if self.since is None or now - self.since < self.SETTLE:
            return
        self.since = None
        if xbmc.Player().isPlayingVideo() or not xbmc.getCondVisibility("Window.IsActive(home)"):
            return
        log("JellyCon reported a change: reloading the home rows and the grid shown")
        self.rows.refresh(self.nav)
        self.nav.refresh()


def locate(lid, pos, ident=None):
    """Where to put the focus in a home row that was reloaded (e.g. after playback): on the
    same title, else on a title of the same series (Next Up: the next episode), else at the
    old position. Continue Watching and Next Up change order: the title just played comes
    first (user, 2026-12-17)."""
    n = int(xbmc.getInfoLabel(f"Container({lid}).NumItems") or 0)
    for key, value in zip(("id", "series_id"), ident or ()):
        if value:
            for k in range(n):
                if xbmc.getInfoLabel(f"Container({lid}).ListItemAbsolute({k}).Property({key})") == value:
                    return k
    return min(pos, max(n - 1, 0))


def search_shown():
    return xbmc.getCondVisibility(
        "String.IsEqual(Container(9000).ListItem.Property(page),search)"
        " + String.IsEmpty(Window(Home).Property(act1.detail))"
        " + String.IsEmpty(Window(Home).Property(act1.view))")


class SearchPane:
    """Sidebar "Search": the text typed in edit control 4300 becomes three
    Jellyfin searches through JellyCon (movies, shows, episodes), published as
    act1.search.4301..4303 for Navigator to load one at a time. Searches start
    after a short pause in typing, from 2 characters on."""
    ROWS = {"4301": ("Movie", "movies"), "4302": ("Series", "tvshows"), "4303": ("Episode", "episodes")}
    SETTLE = 0.6

    MIN_WAIT = 0.5          # Kodi starts loading a moment after the path is set

    def __init__(self, nav):
        self.home = xbmcgui.Window(10000)
        self.nav = nav
        self.text, self.typed, self.since = "", "", 0.0
        self.seen = {}          # row ID -> (path loaded, time it was set)

    def done(self, r):
        return bool(self.home.getProperty(f"act1.search.{r}.done"))

    def track(self, now):
        """Mark a row done once its path has loaded: the skin keeps a row visible
        until then (Kodi doesn't load a hidden list), then only if it has items."""
        for r in self.ROWS:
            path = self.nav.loaded(r)
            if self.seen.get(r, ("", 0))[0] != path:
                self.seen[r] = (path, now)
                self.nav.setp(f"act1.search.{r}.done", "")
            if path and path == self.nav.wanted(r) and not self.done(r) \
                    and now - self.seen[r][1] >= self.MIN_WAIT \
                    and not xbmc.getCondVisibility(f"Container({r}).IsUpdating"):
                self.nav.setp(f"act1.search.{r}.done", "1")

    def tick(self, now):
        if not xbmc.getCondVisibility("Window.IsActive(home)") or not search_shown():
            return
        typed = xbmc.getInfoLabel("Control.GetLabel(4300).index(1)").strip()
        if typed != self.typed:
            self.typed, self.since = typed, now
        if self.typed != self.text and now - self.since >= self.SETTLE:
            self.text = self.typed
            for rid, (item_type, media_type) in self.ROWS.items():
                path = content_path({"searchTerm": self.text, "IncludeItemTypes": item_type,
                                     "Recursive": "true", "IsMissing": "false", "Limit": 40},
                                    media_type) if len(self.text) >= 2 else ""
                self.nav.setp(f"act1.search.{rid}", path)
                self.nav.pos.pop(rid, None)        # new results: start from the first
        self.track(now)
        self.message()

    def message(self):
        msg = ""
        if len(self.text) >= 2:
            pending = not all(self.done(r) for r in self.ROWS)
            if pending or self.typed != self.text:
                msg = "Searching…"
            elif not any(xbmc.getCondVisibility(f"Integer.IsGreater(Container({r}).NumItems,0)")
                         for r in self.ROWS):
                msg = f"No results for \u201c{self.text}\u201d"
        if self.home.getProperty("act1.search.msg") != msg:
            self.nav.setp("act1.search.msg", msg)
