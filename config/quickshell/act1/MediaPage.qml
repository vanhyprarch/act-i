// Act I — Settings → Multimedia Servers: playback settings shared by the Kodi
// apps (Jellyfin, Plex, and Kodi itself for Playback, Audio and Subtitles). Stored and
// applied by bin/act1-media at the next start of each; the menu wins over changes made in Kodi.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()
    signal openPage(string name)     // Dolby Vision Settings (DvSettingsPage.qml)
    property int returnCursor: -1    // the row to come back to from that page

    property var values: ({})        // from `act1-media get`
    property var choices: ({})
    property var gpu: []
    property bool loaded: false
    property string videoFixed: ""   // a mode fixed in Device Settings → Video for Kodi too
    property var commonLanguages: []
    // Language pickers (like Keyboard) for audio_language / subtitle_language:
    // common choices first, then All Languages
    readonly property var langKeys: ["audio_language", "subtitle_language"]
    property string pickerKey: ""    // the item being picked
    property string picker: ""       // "" | common | all
    property int pickerCursor: 0
    function choiceLabel(key, v) { return ((labels[key] || {})[v]) || v; }
    readonly property var pickerRows: {
        if (picker === "") return [];
        const langs = commonLanguages.slice();
        const special = pickerKey === "audio_language" ? ["mediadefault", "original"] : [];
        const src = picker === "common" ? special.concat(langs)
                                        : (choices[pickerKey] || []).filter(v => special.indexOf(v) < 0);
        const r = src.map(v => ({ kind: "value", value: v, title: choiceLabel(pickerKey, v),
                                  trailing: v === values[pickerKey] ? "check_circle" : "" }));
        if (picker === "common") r.push({ kind: "all", title: "All Languages", trailing: "chevron_right" });
        return r;
    }
    readonly property string pickerTitle: pickerKey === "audio_language" ? "Audio Language" : "Subtitle Language"
    onPickerCursorChanged: pickerList.positionViewAtIndex(pickerCursor, ListView.Contain)
    function openPicker(key, which) {
        pickerKey = key;
        picker = which;
        const i = pickerRows.findIndex(r => r.value === values[key]);
        pickerCursor = Math.max(0, i);
        pickerList.positionViewAtIndex(pickerCursor, ListView.Center);
    }
    function pickerActivate() {
        const r = pickerRows[pickerCursor];
        if (!r) return;
        if (r.kind === "all") { openPicker(pickerKey, "all"); return; }
        const nv = Object.assign({}, values);
        nv[pickerKey] = r.value;
        values = nv;
        queue.push([pickerKey, r.value]);
        if (!setProc.running) saveNext();
        picker = "";
    }
    readonly property var modeKeys: ["match_frame_rate", "match_resolution"]
    function locked(r) {
        if (r && r.key === "subtitle_language") return values.subtitles !== "always";
        return videoFixed !== "" && r && modeKeys.indexOf(r.key) >= 0;
    }

    readonly property var labels: ({
        mode_change_delay: { "0": "0 s", "1": "1 s", "2": "2 s", "3": "3 s", "4": "4 s", "5": "5 s" },
        quality: { original: "Original", "20": "20 Mbps", "10": "10 Mbps", "4": "4 Mbps" },
        subtitles: { always: "Always", forced: "Forced Only", off: "Off" },
        subtitle_size: { small: "Small", medium: "Medium", large: "Large" },
        audio_language: { mediadefault: "Media Default", original: "Original" }
    })
    readonly property var rows: [
        { kind: "header", title: "Reset Apps" },
        { kind: "reset", key: "jellyfin", icon: "restart_alt", title: "Reset Jellyfin",
          help: "Signs out of the Jellyfin server and erases everything Jellyfin stored (database, cache, artwork, where you stopped), as after a fresh install. Your Multimedia Servers settings stay." },
        { kind: "reset", key: "plex", icon: "restart_alt", title: "Reset Plex",
          help: "Signs out of your Plex account and erases everything Plex stored (database, cache, artwork, where you stopped), as after a fresh install. Your Multimedia Servers settings stay." },
        { kind: "reset", key: "kodi", icon: "restart_alt", title: "Reset Kodi",
          help: "Erases everything Kodi stored (settings, sources, add-ons, database, cache, where you stopped), as after a fresh install. Your Multimedia Servers settings stay." },
        { kind: "header", title: "Dolby Vision" },
        { kind: "page", key: "dvsettings", icon: "hdr_on", title: "Dolby Vision Settings",
          help: "How Jellyfin, Plex and Kodi play Dolby Vision and HDR10+ on this TV: chosen from what the TV declares, or set by hand." },
        { kind: "header", title: "Playback" },
        { kind: "toggle", key: "match_frame_rate", icon: "slow_motion_video", title: "Match Frame Rate",
          help: "Switch the TV to the video's frame rate (e.g. 23.976 Hz for films) for smooth motion." },
        { kind: "toggle", key: "match_resolution", icon: "aspect_ratio", title: "Match Resolution",
          help: "Switch the TV to the video's resolution (e.g. 1080p) and let the TV upscale it." },
        { kind: "choice", key: "mode_change_delay", icon: "timer", title: "Delay After Mode Change",
          help: "Wait before playback starts after the TV changes mode, for TVs that need time to resync." },
        { kind: "header", title: "Audio" },
        { kind: "toggle", key: "passthrough", icon: "surround_sound", title: "Passthrough",
          help: "Send Dolby and DTS audio (Atmos and DTS:X included) to the TV as it is, when the TV accepts it. Off: the player decodes it to PCM." },
        { kind: "choice", key: "audio_language", icon: "record_voice_over", title: "Audio Language",
          help: "Jellyfin and Kodi: the file's default track, the film's original language, or a language (when the film has it). Plex follows your Plex account (plex.tv → Settings → Languages)." },
        { kind: "header", title: "Subtitles" },
        { kind: "choice", key: "subtitles", icon: "subtitles", title: "Subtitles",
          help: "Jellyfin and Kodi: Always shows the subtitles in the language below when the film has them, even with audio in that language; Forced Only shows just signs and foreign-language parts. Plex follows your Plex account (plex.tv → Settings → Languages)." },
        { kind: "choice", key: "subtitle_language", icon: "translate", title: "Subtitle Language",
          help: "Language of the subtitles shown by default (Jellyfin and Kodi)." },
        { kind: "choice", key: "subtitle_size", icon: "format_size", title: "Subtitle Size",
          help: "Size of the subtitles in Jellyfin, Plex and Kodi. Subtitles stored as pictures (as on Blu-ray discs) keep their own size." },
        { kind: "header", title: "Streaming" },
        { kind: "choice", key: "quality", icon: "speed", title: "Quality",
          help: "Jellyfin and Plex: Original plays the files as they are. A lower bitrate makes the server convert videos that exceed it." },
        { kind: "header", title: "Codecs" },
        { kind: "toggle", key: "direct_play_hevc", icon: "movie", title: "Direct Play HEVC",
          help: "Jellyfin and Plex: On, HEVC (H.265) videos are played as they are. Off, the server converts them first." },
        { kind: "toggle", key: "direct_play_av1", icon: "movie", title: "Direct Play AV1",
          help: "Jellyfin and Plex: On, AV1 videos are played as they are. Off, the server converts them first." }
    ]
    readonly property var selectable: rows.map((r, i) => r.kind === "header" ? -1 : i).filter(i => i >= 0)
    property int cursor: 0
    readonly property int selectedRow: selectable[Math.min(cursor, selectable.length - 1)]

    function valueLabel(r) {
        if (r && r.kind === "reset") return "";
        if (r && r.kind === "page") return "›";
        if (r && r.key === "subtitle_language" && locked(r)) return values[r.key] || "";
        if (locked(r)) return "Set by Video";
        const v = values[r.key];
        if (v === undefined) return "";
        if (langKeys.indexOf(r.key) >= 0) return choiceLabel(r.key, v) + "   ›";   // opens a list
        return r.kind === "toggle" ? (v === "on" ? "toggle_on" : "toggle_off")
                                   : "‹   " + ((labels[r.key] || {})[v] || v) + "   ›";
    }
    // step: +1 / -1 through the choices (toggles just flip)
    function change(i, step) {
        const r = rows[i];
        if (r && r.kind === "reset") { if (step === 1) { resetApp = r.key; resetSel = 0; } return; }
        if (r && r.kind === "page") { if (step === 1) { returnCursor = cursor; openPage(r.key); } return; }
        const list = choices[r.key];
        if (!r || !list || values[r.key] === undefined || locked(r)) return;
        if (langKeys.indexOf(r.key) >= 0) { openPicker(r.key, "common"); return; }
        let v;
        if (r.kind === "toggle") v = values[r.key] === "on" ? "off" : "on";
        else v = list[(list.indexOf(values[r.key]) + step + list.length) % list.length];
        const nv = Object.assign({}, values);
        nv[r.key] = v;
        values = nv;
        queue.push([r.key, v]);
        if (!setProc.running) saveNext();
    }
    // Writes run one at a time (fast key presses queue up).
    property var queue: []
    function saveNext() {
        const w = queue.shift();
        if (!w) { getProc.running = true; return; }   // done: show what was saved
        setProc.command = ["act1-media", "set", w[0], w[1]];
        setProc.running = true;
    }

    Process {
        id: getProc
        command: ["act1-media", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    page.values = d.values; page.choices = d.choices; page.gpu = d.gpu;
                    page.videoFixed = d.video_fixed || "";
                    page.commonLanguages = d.common_languages || [];
                    page.loaded = true;
                } catch (e) { page.loaded = false; }
            }
        }
    }
    Process { id: setProc; onExited: page.saveNext() }

    // Reset Apps: confirmation, then act1-media reset APP
    property string resetApp: ""     // app being confirmed
    property int resetSel: 0         // 0 Cancel, 1 Reset
    property string resetMessage: ""
    readonly property string resetName: ({ jellyfin: "Jellyfin", plex: "Plex", kodi: "Kodi" })[resetApp] || "Jellyfin"
    function resetActivate() {
        if (resetSel === 1) {
            resetMessage = "Resetting " + resetName + "…";
            resetProc.command = ["act1-media", "reset", resetApp];
            resetProc.running = true;
        }
        resetApp = "";
    }
    Process {
        id: resetProc
        property string err: ""
        stderr: StdioCollector { onStreamFinished: resetProc.err = text.trim() }
        onExited: code => {
            page.resetMessage = code === 0
                ? (page.resetName + " reset: sign in at its next start")
                : (resetProc.err || "Reset failed");
        }
    }

    onVisibleChanged: if (visible) {
        cursor = returnCursor >= 0 ? returnCursor : 0;
        returnCursor = -1;
        picker = ""; resetApp = ""; resetMessage = ""; getProc.running = true;
    }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (resetApp !== "") {
            if (k === Qt.Key_Up || k === Qt.Key_Left) resetSel = 0;
            else if (k === Qt.Key_Down || k === Qt.Key_Right) resetSel = 1;
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) resetActivate();
            else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) resetApp = "";
            else return;
            event.accepted = true;
            return;
        }
        if (picker !== "") {
            if (k === Qt.Key_Up) pickerCursor = Math.max(0, pickerCursor - 1);
            else if (k === Qt.Key_Down) pickerCursor = Math.min(pickerRows.length - 1, pickerCursor + 1);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) pickerActivate();
            else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
                if (picker === "all") openPicker(pickerKey, "common"); else picker = "";
            } else return;
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (event.key === Qt.Key_Down) cursor = Math.min(selectable.length - 1, cursor + 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space
                 || event.key === Qt.Key_Right) change(selectedRow, 1);
        else if (event.key === Qt.Key_Left) change(selectedRow, -1);
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 130 }
        text: page.picker === "" ? "Multimedia Servers" : page.picker === "common" ? page.pickerTitle : "All Languages"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.picker === "" ? (page.resetMessage || "Jellyfin, Plex and Kodi · applied at their next start")
              : "Now: " + page.choiceLabel(page.pickerKey, page.values[page.pickerKey] || "")
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    // Keep the section title above the selected row on screen too (going back up)
    onSelectedRowChanged: {
        if (rows[selectedRow - 1] && rows[selectedRow - 1].kind === "header")
            list.positionViewAtIndex(selectedRow - 1, ListView.Contain);
        list.positionViewAtIndex(selectedRow, ListView.Contain);
    }
    ListView {
        id: pickerList
        visible: page.picker !== ""
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 24
                  bottom: helpText.top; bottomMargin: 16 }
        width: 1000
        spacing: 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.pickerRows
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: pickerList.width
            height: 64
            icon: ""                       // a list of names: no icon per row
            title: modelData.title
            trailing: modelData.trailing
            trailingIcon: true
            trailingColor: modelData.trailing === "check_circle" ? Theme.ok : Theme.textMuted
            active: page.pickerCursor === index
            onClicked: { page.pickerCursor = index; page.pickerActivate(); }
        }
    }

    ListView {
        id: list
        visible: page.picker === ""
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 12
                  bottom: helpText.top; bottomMargin: 16 }
        width: 1000
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: page.rows
        delegate: MenuRow {
                required property var modelData
                required property int index
                width: list.width
                height: header ? 40 : 60
                header: modelData.kind === "header"
                icon: modelData.icon || ""
                title: modelData.title
                trailing: page.valueLabel(modelData)
                trailingIcon: modelData.kind === "toggle" && !page.locked(modelData)
                opacity: page.locked(modelData) ? 0.5 : 1
                trailingColor: page.locked(modelData) ? Theme.textMuted : modelData.kind === "toggle"
                               ? (page.values[modelData.key] === "on" ? Theme.ok : Theme.textMuted)
                               : (page.selectedRow === index ? Theme.text : Theme.textDim)
                active: page.selectedRow === index
                onClicked: { page.cursor = page.selectable.indexOf(index); page.change(index, 1); }
            }
        footer: Text {
            width: list.width
            leftPadding: 8
            topPadding: 6
            text: "GPU decodes: " + (page.gpu.length ? page.gpu.join("  ·  ") : (page.loaded ? "not detected" : "…"))
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
    }

    Text {
        id: helpText
        anchors { horizontalCenter: parent.horizontalCenter; bottom: hint.top; bottomMargin: 16 }
        width: 1000
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: page.locked(page.rows[page.selectedRow]) && page.modeKeys.indexOf(page.rows[page.selectedRow].key) >= 0
              ? "Jellyfin, Plex and Kodi stay at " + page.videoFixed + ": set in Device Settings → Video "
                + "(Apply to Multimedia Servers and Moonlight)."
              : page.rows[page.selectedRow] ? page.rows[page.selectedRow].help : ""
        color: Theme.textDim
        font { family: Theme.font; pixelSize: 20 }
    }
    Text {
        id: hint
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
        text: page.picker !== "" ? "↑  ↓  to select   ·   Enter to use   ·   Esc to go back"
              : "↑  ↓  to select   ·   Enter or  ←  →  to change   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }

    // Reset confirmation
    Rectangle {
        anchors.fill: parent
        visible: page.resetApp !== ""
        color: "#b0000000"
        MouseArea { anchors.fill: parent; onClicked: page.resetApp = "" }
        Rectangle {
            anchors.centerIn: parent
            width: 760; height: resetCol.implicitHeight + 64
            radius: 28
            color: Theme.bgTop
            border.color: Theme.border
            Column {
                id: resetCol
                anchors { fill: parent; margins: 32 }
                spacing: 12
                Text {
                    text: "Reset " + page.resetName + "?"
                    color: Theme.text
                    font { family: Theme.font; pixelSize: 32; weight: Font.Medium }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    bottomPadding: 12
                    text: ({ plex: "Signs out of your Plex account and erases", kodi: "Erases",
                             jellyfin: "Signs out of the Jellyfin server and erases" })[page.resetApp]
                          + " everything " + page.resetName + " stored: database, cache, artwork, "
                          + "where you stopped. At its next start " + page.resetName + " is as after a fresh install."
                    color: Theme.textDim
                    font { family: Theme.font; pixelSize: 22 }
                }
                MenuRow {
                    width: parent.width
                    icon: "close"
                    title: "Cancel"
                    active: page.resetSel === 0
                    onClicked: { page.resetSel = 0; page.resetActivate(); }
                }
                MenuRow {
                    width: parent.width
                    icon: "restart_alt"
                    title: "Reset " + page.resetName
                    active: page.resetSel === 1
                    onClicked: { page.resetSel = 1; page.resetActivate(); }
                }
            }
        }
    }
}
