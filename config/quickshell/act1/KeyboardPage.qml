// Act I — Settings → Device Settings → Keyboard: the system keyboard layout
// (bin/act1-keyboard → localectl). Hyprland, Kodi and the console follow by
// themselves (act1-keymap.path → act1-keymap-sync). Common layouts first, then
// "All Layouts".
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var info: ({ current: "", common: [], all: [] })
    property string mode: "common"       // common | all
    property int cursor: 0
    property string message: ""
    onCursorChanged: {           // keep the section title above the row on screen too
        if (rows[cursor - 1] && rows[cursor - 1].kind === "header")
            list.positionViewAtIndex(cursor - 1, ListView.Contain);
        list.positionViewAtIndex(cursor, ListView.Contain);
    }

    function nameOf(id) {
        const l = info.all.find(x => x.id === id);
        return l ? l.name : id;
    }
    readonly property var rows: {
        const src = mode === "common" ? info.common : info.all;
        const r = src.map(l => ({ kind: "layout", id: l.id, title: l.name,
                                  trailing: l.id === info.current ? "check_circle" : "" }));
        if (mode === "common") {
            r.push({ kind: "all", id: "", title: "All Layouts", trailing: "chevron_right" });
            r.unshift({ kind: "header", id: "", title: "Layout" });
            r.unshift({ kind: "osk", id: "", title: "On-Screen Keyboard", icon: "keyboard",
                        subtitle: "For search, Wi-Fi passwords and addresses with a controller or remote",
                        trailing: Prefs.osk ? "toggle_on" : "toggle_off" });
        }
        return r;
    }

    function open(m) {
        mode = m;
        const i = rows.findIndex(r => r.id === info.current);
        cursor = Math.max(0, i);
        list.positionViewAtIndex(cursor, ListView.Center);
    }
    function step(d) {               // skip the "Layout" header
        let c = cursor + d;
        if (rows[c] && rows[c].kind === "header") c += d;
        if (c >= 0 && c < rows.length) cursor = c;
    }
    function activate() {
        const r = rows[cursor];
        if (!r) return;
        if (r.kind === "osk") { Prefs.setOsk(!Prefs.osk); return; }
        if (r.kind === "all") { open("all"); return; }
        if (r.id === info.current) return;
        message = "Setting " + r.title + "…";
        setProc.command = ["act1-keyboard", "set", r.id];
        setProc.running = true;
    }

    Process {
        id: getProc
        command: ["act1-keyboard", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.info = JSON.parse(text); } catch (e) { return; }
                if (page.message === "") page.open(page.mode);
            }
        }
    }
    Process {
        id: setProc
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: code => {
            if (code === 0) page.message = "Keyboard: " + page.nameOf(page.rows[page.cursor].id);
            getProc.running = true;
        }
    }

    onVisibleChanged: if (visible) { message = ""; mode = "common"; getProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (k === Qt.Key_Up) step(-1);
        else if (k === Qt.Key_Down) step(1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activate();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
            if (mode === "all") { message = ""; open("common"); } else page.back();
        } else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: page.mode === "common" ? "Keyboard" : "All Layouts"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message !== "" ? page.message
              : page.info.current ? "Now: " + page.nameOf(page.info.current) : ""
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    ListView {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40
                  bottom: footer.top; bottomMargin: 24 }
        width: 1000
        spacing: 10
        clip: true
        model: page.rows
        boundsBehavior: Flickable.StopAtBounds
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: list.width
            height: modelData.kind === "osk" ? 88 : modelData.kind === "header" ? 48 : 64
            header: modelData.kind === "header"
            icon: modelData.icon || ""     // a list of names: no icon per layout row
            title: modelData.title
            subtitle: modelData.subtitle || ""
            trailing: modelData.trailing || ""
            trailingIcon: true
            trailingColor: modelData.trailing === "check_circle" || modelData.trailing === "toggle_on"
                           ? Theme.ok : Theme.textMuted
            active: page.cursor === index
            onClicked: { page.cursor = index; page.activate(); }
        }
    }

    Column {
        id: footer
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        width: 1000
        spacing: 16
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: (page.rows[page.cursor] || {}).kind === "osk"
                  ? "On: a keyboard appears on screen when a field needs text. Off: type with a real keyboard "
                    + "(Enter keeps, Esc cancels)."
                  : "The layout of every keyboard connected to this box, applied right away to the menu "
                    + "and the console; Jellyfin, Plex and Moonlight use it from their next start."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑  ↓  to select   ·   Enter to " + ((page.rows[page.cursor] || {}).kind === "osk" ? "turn on or off" : "use") + "   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
