// Act I — audio settings: the one place that chooses where the sound of all of
// Act I goes (menu, Moonlight, Jellyfin, Plex) and with how many channels.
// Outputs: HDMI (TV / receiver: what it accepts is read from it), S/PDIF (what
// the receiver decodes is set here), analog / USB (PCM only). See bin/act1-audio.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var caps: ({ outputs: [], layouts: [], spdif: {} })   // from `act1-audio caps`
    property var vol: ({ volume: null, muted: false, keep_system: "on", keep_kodi: "on",
                         sounds: "on", sounds_level: "normal" })  // `act1-audio volume`
    property int level: -1                  // the slider: what the user set (sent when idle)
    property int sentLevel: -1
    readonly property bool volumeLocked: vol.keep_system === "on"
    property var tv: ({ enabled: "off", ip: "", state: "off" })   // `act1-tv-volume status`
    property string foundTv: ""             // an LG TV answering on the network (act1-tv-volume find)
    property bool editing: false            // typing the TV's address
    property string buffer: ""
    readonly property var tvState: ({
        "no-ip": foundTv ? "LG TV found at " + foundTv + " · Enter, then Enter again to use it"
                         : "Enter to type it (on the TV: Settings → General → Network)",
        unreachable: "No LG TV answers at this address: is the TV on?",
        unpaired: "Not connected yet: Enter twice, then accept the request on the TV",
        connected: "Ready: the volume keys change the TV volume" })
    property string message: ""

    readonly property var layoutNames: ({ "2.0": "Stereo 2.0", "5.1": "Surround 5.1", "7.1": "Surround 7.1" })
    readonly property var kindIcon: ({ hdmi: "tv", spdif: "cable", pcm: "speaker" })
    readonly property var kindLabel: ({ hdmi: "HDMI", spdif: "Digital optical / coaxial (S/PDIF)", pcm: "Analog / USB" })
    readonly property var rows: {
        const out = [{ kind: "header", title: "Output" }];
        for (const o of caps.outputs || [])
            out.push({ kind: "output", id: o.id, title: o.name, subtitle: kindLabel[o.kind] || "",
                       icon: kindIcon[o.kind] || "speaker", current: o.selected });
        if (caps.output) {
            const layouts = caps.layouts || ["2.0"];
            out.push({ kind: "header", title: "Channels · " + (caps.name || caps.output.name) });
            out.push({ kind: "chan", value: "auto", title: "Automatic", icon: "auto_awesome",
                       subtitle: "Best the output accepts: " + layoutNames[layouts[layouts.length - 1]] });
            for (const l of layouts)
                out.push({ kind: "chan", value: l, title: layoutNames[l] || l, icon: "surround_sound", subtitle: "" });
            if (caps.kind === "spdif") {
                out.push({ kind: "header", title: "S/PDIF receiver decodes" });
                out.push({ kind: "spdif", value: "ac3", title: "Dolby Digital", icon: "graphic_eq",
                           subtitle: "Sent as it is (passthrough) when on" });
                out.push({ kind: "spdif", value: "dts", title: "DTS", icon: "graphic_eq",
                           subtitle: "Sent as it is (passthrough) when on" });
            }
        } else {
            out.push({ kind: "header", title: "No audio output found" });
        }
        // Navigation Sounds: the menu's, Jellyfin's and Plex's (bin/act1-audio sounds, Sfx.qml,
        // Kodi's pack kodi/resource.uisounds.act1); the level only while they are on
        out.push({ kind: "header", title: "Navigation Sounds" });
        out.push({ kind: "sounds", title: "Navigation Sounds", icon: "music_note",
                   subtitle: "A soft sound when the cursor moves and on select · Menu, Jellyfin and Plex" });
        if (vol.sounds !== "off")
            for (const l of [["low", "Low", "Half as loud as Normal", "volume_mute"],
                             ["normal", "Normal", "Soft, in the background", "volume_down"],
                             ["high", "High", "Twice as loud as Normal", "volume_up"]])
                out.push({ kind: "slevel", value: l[0], title: l[1], subtitle: l[2], icon: l[3] });
        out.push({ kind: "header", title: "Volume Control" });
        out.push({ kind: "volume", title: "System Volume", icon: "volume_up",
                   subtitle: vol.volume === null ? "No audio output"
                           : volumeLocked ? "Kept at 100% by the switch below"
                           : (vol.muted ? "Muted · " : "") + "Menu, apps and Moonlight · ←  → to change" });
        out.push({ kind: "keep", value: "system", title: "Keep System Volume at 100%", icon: "lock",
                   subtitle: "Back to 100% at every return to the menu: the TV or amplifier sets the volume" });
        out.push({ kind: "keep", value: "kodi", title: "Keep Kodi Volume at 100%", icon: "movie",
                   subtitle: "Jellyfin and Plex start at 100% and their volume keys do nothing" });
        out.push({ kind: "tv", title: "Control TV Volume with Volume Keys", icon: "settings_remote",
                   subtitle: "Volume keys change the TV volume over the network · For now only recent LG TVs (webOS)" });
        if (tv.enabled === "on")
            out.push({ kind: "tvip", title: "LG TV IP Address", icon: "lan",
                       subtitle: editing ? "Type the TV's address (on the TV: Settings → General → Network)"
                               : tvProc.running ? "Accept the request on the TV with its remote…"
                               : tvState[tv.state] || "",
                       value: editing ? buffer + "▏" : tv.ip || "—" });
        return out;
    }
    readonly property var selectable: rows.map((r, i) => r.kind === "header" ? -1 : i).filter(i => i >= 0)
    property int cursor: 0                    // index into `selectable`
    readonly property int selectedRow: selectable.length ? selectable[Math.min(cursor, selectable.length - 1)] : -1

    // Keeps the selected row on screen, plus the TV address row right under the TV
    // switch. Rows come and go (outputs, the address row) and the list gets shorter
    // while the on-screen keyboard is open, so this runs after every such change.
    function ensureVisible() {
        const item = repeater.itemAt(selectedRow);
        if (!item) return;
        const next = rows[selectedRow] && rows[selectedRow].kind === "tv" ? repeater.itemAt(selectedRow + 1) : null;
        const top = item.y, bottom = (next || item).y + (next || item).height;
        let y = Math.min(flick.contentY, Math.max(0, flick.contentHeight - flick.height));
        if (bottom > y + flick.height) y = bottom - flick.height;
        if (top < y) y = top;
        flick.contentY = Math.max(0, y);
    }
    onSelectedRowChanged: Qt.callLater(ensureVisible)

    function isCurrent(r) {
        if (r.kind === "output") return r.current;
        if (r.kind === "chan") return (caps.setting || "auto") === r.value;
        if (r.kind === "slevel") return (vol.sounds_level || "normal") === r.value;
        return false;
    }
    function run(cmd, msg) {
        message = msg;
        setProc.command = cmd;
        setProc.running = true;
    }
    function activate(i) {
        const r = rows[i];
        if (!r || setProc.running) return;
        if (r.kind === "output" && !r.current) run(["act1-audio", "select", r.id], "Switching to " + r.title + "…");
        else if (r.kind === "chan") run(["act1-audio", "set", r.value], "Applying " + r.title + "…");
        else if (r.kind === "spdif")
            run(["act1-audio", "spdif", r.value, caps.spdif && caps.spdif[r.value] ? "off" : "on"], "");
        else if (r.kind === "keep")
            run(["act1-audio", "keep", r.value, vol["keep_" + r.value] === "on" ? "off" : "on"], "");
        else if (r.kind === "tv")
            run(["act1-tv-volume", "enable", tv.enabled === "on" ? "off" : "on"], "");
        else if (r.kind === "sounds") {
            if (vol.sounds === "off") { Sfx.enabled = true; Sfx.select(); }    // on: one, as a sample
            else Sfx.enabled = false;
            run(["act1-audio", "sounds", vol.sounds === "off" ? "on" : "off"], "");
        } else if (r.kind === "slevel") {
            Sfx.level = r.value;                                                // heard at once
            Sfx.select();
            run(["act1-audio", "sounds-level", r.value], "");
        }
        else if (r.kind === "tvip" && !tvProc.running) {
            editing = true;
            buffer = tv.ip || foundTv;
            osk.reset();
            osk.row = 0;                        // the digits
        }
    }
    function finishEdit(save) {
        editing = false;
        if (!save || !buffer.trim()) return;
        message = "";
        tvProc.command = ["act1-tv-volume", "ip", buffer.trim()];
        tvProc.running = true;
    }
    // ← → on System Volume: the bar moves at once, PipeWire follows (one write at a time).
    function stepVolume(step) {
        if (volumeLocked || vol.volume === null) return;
        level = Math.max(0, Math.min(100, Math.round(((level < 0 ? vol.volume : level) + step) / 5) * 5));
        sendVolume();
    }
    function sendVolume() {
        if (volProc.running || level < 0 || level === sentLevel) return;
        sentLevel = level;
        volProc.command = ["act1-audio", "volume", String(level)];
        volProc.running = true;
    }

    Process {
        id: capsProc
        command: ["act1-audio", "caps"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.caps = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: volGetProc
        command: ["act1-audio", "volume"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.vol = JSON.parse(text); } catch (e) { return; }
                if (!volProc.running) { page.level = page.vol.volume === null ? -1 : page.vol.volume; page.sentLevel = page.level; }
            }
        }
    }
    Process {
        id: volProc
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: if (page.level !== page.sentLevel) page.sendVolume(); else volGetProc.running = true
    }
    Process {
        id: tvGetProc
        command: ["act1-tv-volume", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.tv = JSON.parse(text); } catch (e) { return; }
                if (page.tv.enabled === "on" && !page.tv.ip && !page.foundTv && !findProc.running) findProc.running = true;
            }
        }
    }
    Process {
        id: findProc
        command: ["act1-tv-volume", "find"]
        stdout: StdioCollector {
            onStreamFinished: { const l = text.trim().split("\n").filter(x => x); if (l.length === 1) page.foundTv = l[0]; }
        }
    }
    Process {
        id: tvProc                              // saves the address and pairs (up to a minute)
        stdout: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: tvGetProc.running = true
    }
    Process {
        id: setProc
        stdout: StdioCollector { onStreamFinished: page.message = text.trim() }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: { capsProc.running = true; volGetProc.running = true; tvGetProc.running = true; Sfx.refresh(); }
    }

    onVisibleChanged: if (visible) {
        message = "";
        cursor = 0;
        landed = false;
        editing = false;
        capsProc.running = true;
        volGetProc.running = true;
        tvGetProc.running = true;
    }
    // land on the current output once the list is known
    property bool landed: false
    onCapsChanged: if (!landed) Qt.callLater(() => {
        if (!page.rows) return;              // page gone (menu reloaded) before this ran
        const i = page.rows.findIndex(r => r.kind === "output" && r.current);
        if (i >= 0) { cursor = Math.max(0, selectable.indexOf(i)); landed = true; }
    })

    Keys.onPressed: event => {
        // Navigation Sounds (Sfx.qml); on a level row Enter plays at the new level (activate)
        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space;
        if (!(enter && !editing && rows[selectedRow] && ["slevel", "sounds"].includes(rows[selectedRow].kind)))
            Sfx.key(event);
        if (editing) {                          // typing the address (on-screen keyboard or a real one)
            osk.handleKey(event);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (event.key === Qt.Key_Down) cursor = Math.min(selectable.length - 1, cursor + 1);
        else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right) && rows[selectedRow] && rows[selectedRow].kind === "volume")
            stepVolume(event.key === Qt.Key_Right ? 5 : -5);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) activate(selectedRow);
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: flick.left; top: parent.top; topMargin: 140 }
        text: "Audio"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: flick.right; baseline: heading.baseline }
        text: page.message
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    Flickable {
        id: flick
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 20
                  bottom: osk.visible ? osk.top : note.top; bottomMargin: 20 }
        width: 1000
        contentHeight: list.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onHeightChanged: Qt.callLater(page.ensureVisible)
        onContentHeightChanged: Qt.callLater(page.ensureVisible)
        Column {
            id: list
            width: flick.width
            spacing: 6
            Repeater {
                id: repeater
                model: page.rows
                delegate: MenuRow {
                    required property var modelData
                    required property int index
                    width: list.width
                    height: header ? 44 : 66
                    header: modelData.kind === "header"
                    icon: modelData.icon || ""
                    title: modelData.title
                    subtitle: modelData.subtitle || ""
                    readonly property bool isSwitch: ["spdif", "keep", "tv", "sounds"].includes(modelData.kind)
                    readonly property bool switchOn: modelData.kind === "spdif"
                        ? !!(page.caps.spdif && page.caps.spdif[modelData.value])
                        : modelData.kind === "keep" ? page.vol["keep_" + modelData.value] === "on"
                        : modelData.kind === "sounds" ? page.vol.sounds !== "off"
                        : modelData.kind === "tv" && page.tv.enabled === "on"
                    level: modelData.kind === "volume" ? page.level : -1
                    levelLocked: page.volumeLocked
                    trailing: modelData.kind === "volume" ? (page.level < 0 ? "—" : page.level + "%")
                              : modelData.kind === "tvip" ? modelData.value
                              : isSwitch ? (switchOn ? "toggle_on" : "toggle_off")
                              : (page.isCurrent(modelData) ? "check_circle" : "")
                    trailingIcon: modelData.kind !== "volume" && modelData.kind !== "tvip"
                    trailingColor: modelData.kind === "tvip" ? (page.editing ? Theme.accent : Theme.textDim)
                                   : modelData.kind === "volume" ? Theme.textDim
                                   : isSwitch && !switchOn ? Theme.textMuted : Theme.ok
                    active: page.selectedRow === index
                    onClicked: { page.cursor = Math.max(0, page.selectable.indexOf(index)); page.activate(index); }
                }
            }
        }
    }

    OnScreenKeyboard {
        id: osk
        visible: page.editing && Prefs.osk
        z: 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        text: page.buffer
        onEdited: t => { if (/^[0-9.]*$/.test(t) && t.length <= 15) page.buffer = t; }
        onDone: page.finishEdit(true)
        onClosed: page.finishEdit(false)
    }

    Text {
        id: note
        visible: !osk.visible
        anchors { horizontalCenter: parent.horizontalCenter; bottom: hint.top; bottomMargin: 16 }
        width: 1000
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: "This output is used by all of Act I: menu, Moonlight, Jellyfin and Plex."
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }
    Text {
        id: hint
        visible: !osk.visible
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: page.editing ? "Type the address   ·   Enter to keep   ·   Esc to cancel"
              : "↑  ↓  to select   ·   ←  →  volume   ·   Enter to use   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
