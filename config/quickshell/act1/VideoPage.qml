// Act I — Settings → Device Settings → Video: resolution and frame rate of the menu,
// HDMI colour format, and whether Moonlight follows them (Jellyfin, Plex and Kodi never do)
// (bin/act1-video). A change applies at once and goes back by itself unless it is
// confirmed within 15 s (a mode the TV cannot show must not leave it black).
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property string mode: "main"            // main | mode | format
    property var info: ({ supported: false, vendor: "", tv: "", modes: [], menu_mode: "",
                          settings: { mode: "auto", format: "auto", media: "off" }, current: null })
    property bool loaded: false
    property bool restoring: false          // re-created during a change: go back to its list
    property int cursor: 0
    property string message: ""
    // the change being tried (bin/act1-video runs it detached and reports it in "status")
    readonly property var attempt: info.attempt || null
    readonly property bool busy: attempt !== null && (attempt.state === "applying" || attempt.state === "applied")
    readonly property string pending: attempt && attempt.state === "applied" ? "applied" : ""
    readonly property int countdown: attempt && attempt.remaining !== undefined ? attempt.remaining : 0
    readonly property string result: !attempt ? "" : attempt.state === "kept" ? "Saved"
                                     : attempt.state === "reverted" ? "Not confirmed: the previous setting is back"
                                     : attempt.state === "error" ? attempt.message : attempt.state === "applying" ? "Applying…" : ""

    readonly property var fmtNames: ({ rgb10: "RGB 10-bit", y420: "YCbCr 4:2:0 10-bit", rgb8: "RGB 8-bit" })
    readonly property var vendorNames: ({ intel: "Intel graphics", amd: "AMD graphics", nvidia: "NVIDIA graphics" })
    readonly property var menuMode: info.modes.find(m => m.id === info.menu_mode) || null
    readonly property bool manual: info.settings.mode !== "auto" || info.settings.format !== "auto"
    // NVIDIA: resolution and frame rate only, the graphics driver chooses the color format
    readonly property bool formats: info.formats !== false

    function resName(h) { return h === 2160 ? "4K" : h + "p"; }
    function modeLabel(m) { return m ? resName(m.h) + " · " + m.hz + " Hz" : "—"; }
    // the format the driver uses for mode m with setting f (as bin/act1-video)
    function resulting(m, f) {
        if (!m) return "";
        if (f === "auto") return m.formats[0];
        if (m.formats.indexOf(f) >= 0) return f;
        return (m.formats.indexOf("rgb10") >= 0 && f !== "rgb8") ? "rgb10" : "rgb8";
    }
    function formatValue() {
        const f = info.settings.format;
        if (f === "off") return "Off";
        const name = fmtNames[resulting(menuMode, f)] || "";
        return f === "auto" ? "Automatic · " + name : name;
    }

    readonly property var rows: {
        if (!info.supported) return [];
        if (mode === "main") {
            const r = [{ key: "mode", icon: "aspect_ratio", title: "Resolution and Frame Rate",
                         subtitle: "Of the Act I menu and apps",
                         value: (info.settings.mode === "auto" ? "Automatic · " : "") + modeLabel(menuMode) }];
            if (!formats) return r;
            r.push({ key: "format", icon: "palette", title: "HDMI Color Format",
                     subtitle: "How the picture is sent to the TV", value: formatValue() });
            if (manual)
                r.push({ key: "media", icon: "sports_esports", title: "Apply to Moonlight",
                         subtitle: info.settings.media === "on"
                                   ? "On: Moonlight also uses the settings above"
                                   : "Off: Moonlight chooses the best mode and format by itself",
                         toggle: true, on: info.settings.media === "on" });
            return r;
        }
        if (mode === "mode") {
            const best = info.modes[0];
            const r = [{ key: "auto", icon: "auto_awesome", title: "Automatic",
                         subtitle: "The highest available: " + modeLabel(best),
                         chosen: info.settings.mode === "auto" }];
            for (const m of info.modes) {
                const f = info.settings.format;
                const res = resulting(m, f);
                const lost = f !== "auto" && f !== "off" && res !== f;
                r.push({ key: m.id, icon: "", title: modeLabel(m),
                         subtitle: m.w + " × " + m.h + (!formats ? ""
                                   : "   ·   " + (lost ? fmtNames[f] + " not possible: " + fmtNames[res]
                                   : f === "off" ? "Format chosen by the driver" : fmtNames[res])),
                         warn: formats && lost, chosen: info.settings.mode === m.id });
            }
            return r;
        }
        const ok = f => menuMode && menuMode.formats.indexOf(f) >= 0;
        const at = " at " + modeLabel(menuMode);
        return [{ key: "auto", icon: "auto_awesome", title: "Automatic",
                  subtitle: "The best that fits each mode — now " + (fmtNames[resulting(menuMode, "auto")] || ""),
                  chosen: info.settings.format === "auto" },
                { key: "rgb10", icon: "", title: "RGB 10-bit", enabled: ok("rgb10"),
                  subtitle: ok("rgb10") ? "Full colour, smooth gradients" : "Not enough bandwidth" + at,
                  chosen: info.settings.format === "rgb10" },
                { key: "y420", icon: "", title: "YCbCr 4:2:0 10-bit", enabled: ok("y420"),
                  subtitle: ok("y420") ? "10-bit with half the bandwidth; small coloured text a little softer"
                                       : "The TV does not accept it" + at,
                  chosen: info.settings.format === "y420" },
                { key: "rgb8", icon: "", title: "RGB 8-bit", enabled: ok("rgb8"),
                  subtitle: ok("rgb8") ? "Sharpest text; gradients may show steps" : "Not possible" + at,
                  chosen: info.settings.format === "rgb8" },
                { key: "off", icon: "block", title: "Off",
                  subtitle: "Act I changes nothing: the graphics driver chooses",
                  chosen: info.settings.format === "off" }];
    }
    readonly property var selectable: rows.map((r, i) => r.enabled === false ? -1 : i).filter(i => i >= 0)
    readonly property int selectedRow: selectable.length ? selectable[Math.min(cursor, selectable.length - 1)] : -1

    function refresh() { if (!statusProc.running) statusProc.running = true; }
    function open(m) {
        mode = m; message = "";
        const k = m === "mode" ? info.settings.mode : info.settings.format;
        cursor = 0;
        if (m !== "main") {
            const i = rows.findIndex(r => r.key === k);
            cursor = Math.max(0, selectable.indexOf(i));
        }
    }
    function activate() {
        const r = rows[selectedRow];
        if (!r || busy || tryProc.running) return;
        if (mode === "main") {
            if (r.key === "media") {
                mediaProc.command = ["act1-video", "set", "media", r.on ? "off" : "on"];
                mediaProc.running = true;
            } else open(r.key);
            return;
        }
        if (r.chosen) { open("main"); return; }
        message = "";
        tryProc.command = ["act1-video", "try", mode, r.key];
        tryProc.running = true;
    }

    Process {
        id: statusProc
        command: ["act1-video", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.info = JSON.parse(text); page.loaded = true; } catch (e) { return; }
                if (page.restoring) {
                    page.restoring = false;
                    const a = page.info.attempt;
                    if (a && (a.what === "mode" || a.what === "format")) page.open(a.what);
                }
            }
        }
    }
    Process { id: mediaProc; onExited: page.refresh() }
    Process { id: keepProc; command: ["act1-video", "keep"]; onExited: page.refresh() }
    Process { id: revertProc; command: ["act1-video", "revert"]; onExited: page.refresh() }
    Process {
        id: tryProc
        stdout: SplitParser { onRead: line => { if (line.startsWith("error ")) page.message = line.slice(6); } }
        onExited: page.refresh()
    }
    // follow a change being tried (and show its result for a moment)
    Timer { interval: 1000; repeat: true; running: page.visible && page.attempt !== null; onTriggered: page.refresh() }

    onVisibleChanged: if (visible) { restoring = false; open("main"); refresh(); }
    // re-created while visible (the window is rebuilt when the output changes):
    // back to the list the change was made in
    Component.onCompleted: if (visible) { restoring = true; refresh(); }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (busy) {
            if (pending && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)) keepProc.running = true;
            else if (pending && (k === Qt.Key_Escape || k === Qt.Key_Backspace)) revertProc.running = true;
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(selectable.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activate();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
            if (mode !== "main") { const m = mode; open("main"); cursor = Math.max(0, rows.findIndex(r => r.key === m)); }
            else page.back();
        } else return;
        event.accepted = true;
    }
    onSelectedRowChanged: list.positionViewAtIndex(selectedRow, ListView.Contain)

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 140 }
        text: page.mode === "mode" ? "Resolution and Frame Rate" : page.mode === "format" ? "HDMI Color Format" : "Video"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message || page.result
        color: (page.message || page.result).startsWith("Not") ? Theme.warn : Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }
    // what the TV receives now
    Text {
        id: statusLine
        anchors { left: list.left; right: list.right; top: heading.bottom; topMargin: 14 }
        leftPadding: 4
        elide: Text.ElideRight
        text: !page.loaded ? "Reading the TV…"
              : [page.info.tv || "TV", page.vendorNames[page.info.vendor] || "Graphics: " + (page.info.driver || "unknown")]
                .join("   ·   ") + (page.info.current
                ? "   ·   Now: " + page.info.current.w + " × " + page.info.current.h + " · " + page.info.current.hz + " Hz"
                  + (page.info.current.format ? " · " + page.info.current.format : "") : "")
        color: Theme.textDim
        font { family: Theme.font; pixelSize: 20 }
    }

    ListView {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: statusLine.bottom; topMargin: 26
                  bottom: footer.top; bottomMargin: 20 }
        width: 1000
        spacing: page.mode === "mode" ? 8 : 14
        clip: true
        model: page.rows
        boundsBehavior: Flickable.StopAtBounds
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: list.width
            height: page.mode === "mode" ? 72 : 80
            icon: modelData.icon || (modelData.chosen ? "radio_button_checked" : "radio_button_unchecked")
            title: modelData.title
            subtitle: modelData.subtitle
            trailing: modelData.value !== undefined ? modelData.value
                      : modelData.toggle ? (modelData.on ? "toggle_on" : "toggle_off")
                      : modelData.chosen ? "check" : page.mode === "main" ? "chevron_right" : ""
            trailingIcon: modelData.value === undefined
            trailingColor: (modelData.on || modelData.chosen) ? Theme.ok : modelData.warn ? Theme.warn : Theme.textMuted
            opacity: modelData.enabled === false ? 0.45 : 1
            active: page.selectedRow === index && !page.busy
            onClicked: { page.cursor = Math.max(0, page.selectable.indexOf(index)); page.activate(); }
        }
    }

    // confirmation after a change
    Rectangle {
        visible: page.pending !== ""
        anchors.centerIn: parent
        width: 900; height: 220
        radius: 24
        color: Theme.cardActive
        border.width: 3
        border.color: Theme.accent
        Column {
            anchors.centerIn: parent
            spacing: 18
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Keep this setting?"
                color: Theme.text
                font { family: Theme.font; pixelSize: 36 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Enter to keep it   ·   Esc to go back now   ·   back by itself in " + page.countdown + " s"
                color: Theme.textDim
                font { family: Theme.font; pixelSize: 22 }
            }
        }
    }

    Column {
        id: footer
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
        width: 1000
        spacing: 16
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: !page.loaded ? ""
                  : !page.info.supported ? "Not available: no TV found on HDMI, or graphics not supported."
                  : page.mode === "mode" ? "The menu keeps the same layout at every resolution. After a change, press Enter within 15 s to keep it."
                  : !page.formats ? "Applies to the Act I menu, apps and Moonlight. Jellyfin, Plex and Kodi choose the best mode by "
                                    + "themselves. The NVIDIA graphics driver chooses the HDMI color format."
                  : page.mode === "format" ? "10-bit gives smoother gradients and better HDR. YCbCr 4:2:0 fits 10-bit into a link without "
                                             + "enough bandwidth for RGB 10-bit; video and games look the same, small coloured text a little softer."
                  : "Applies to the Act I menu and apps. Moonlight chooses the best mode and format by itself, unless "
                    + "it is set to follow these settings. Jellyfin, Plex and Kodi always choose the best mode and format "
                    + "by themselves."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: page.pending ? "Enter to keep   ·   Esc to go back now" : "↑  ↓  to select   ·   Enter to " + (page.mode === "main" ? "open" : "choose") + "   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
