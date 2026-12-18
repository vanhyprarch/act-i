// Act I — Settings → Update: check GitHub for a new release, install it (bin/act1-update).
// Never automatic: the weekly check (when its switch is on) only shows "Update available"
// on the Home screen; installing is the user's choice.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var st: ({ installed: "0", available: false, auto: "on", development: false, progress: null })
    property bool checking: false
    property bool confirm: false              // Update System pressed once: Enter again to start
    property string message: ""
    property bool starting: false             // started, its first progress not read yet
    readonly property var prog: st.progress
    readonly property bool running: !!prog && !prog.error && !prog.done
    readonly property bool restarting: !!prog && !!prog.done

    function versionName(v) { return !v || v === "0" ? "the first installation" : "Act I " + v; }
    function when(iso) {
        if (!iso) return "never";
        const d = new Date(iso), now = new Date();
        const days = Math.floor((now - d) / 86400000);
        return days <= 0 ? "today at " + Qt.formatTime(d, "HH:mm") : days === 1 ? "yesterday" : days + " days ago";
    }
    function gb(bytes) { return (bytes / 1073741824).toFixed(1) + " GB"; }

    readonly property var rows: {
        const out = [{ kind: "auto", title: "Automatically Check for Updates", icon: "event_repeat",
                       subtitle: "Once a week; \"Update available\" appears on the Home screen" },
                     { kind: "check", title: "Check for Updates", icon: "sync",
                       subtitle: checking ? "Checking…"
                               : st.development ? "Development machine: updates are not installed here"
                               : st.error ? st.error
                               : "Installed: " + versionName(st.installed) + " · last checked " + when(st.checked) }];
        if (st.available && !st.development)
            out.push({ kind: "update", title: "Update System", icon: "system_update",
                       subtitle: running ? "Step " + prog.step + " of " + prog.of + " · " + prog.text + "…"
                               : starting ? "Starting…"
                               : restarting ? "Restarting…"
                               : confirm ? "Press Enter again to install · Act I restarts at the end; don't turn it off"
                               : "Act I " + st.latest + " available · " + gb(st.size || 0) + " to download" });
        return out;
    }
    property int cursor: 0
    readonly property int selectedRow: Math.min(cursor, rows.length - 1)

    function activate(i) {
        const r = rows[i];
        if (!r || running || restarting) return;
        if (r.kind === "auto") {
            autoProc.command = ["act1-update", "auto", st.auto === "on" ? "off" : "on"];
            autoProc.running = true;
        } else if (r.kind === "check" && !checking) {
            checking = true; confirm = false; message = "";
            checkProc.running = true;
        } else if (r.kind === "update") {
            if (!confirm) { confirm = true; return; }
            confirm = false;
            starting = true;
            startWait.restart();
            applyProc.running = true;
        }
    }

    Process {
        id: statusProc
        command: ["act1-update", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.st = JSON.parse(text); } catch (e) { return; }
                if (page.running) page.starting = false;
            }
        }
    }
    Timer { id: startWait; interval: 60000; onTriggered: page.starting = false }
    Process {
        id: checkProc
        command: ["act1-update", "check"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: { page.checking = false; statusProc.running = true; }
    }
    Process {
        id: autoProc
        stdout: StdioCollector { onStreamFinished: page.message = text.trim() }
        onExited: statusProc.running = true
    }
    Process {
        id: applyProc
        command: ["act1-update", "apply"]
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: statusProc.running = true
    }
    // while an update runs: its progress (it goes on even if the menu closes)
    Timer {
        interval: 1000
        repeat: true
        running: page.visible && (page.running || page.starting || applyProc.running)
        onTriggered: if (!statusProc.running) statusProc.running = true
    }

    onVisibleChanged: if (visible) { cursor = 0; confirm = false; message = ""; statusProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        if (event.key === Qt.Key_Up) { cursor = Math.max(0, cursor - 1); confirm = false; }
        else if (event.key === Qt.Key_Down) { cursor = Math.min(rows.length - 1, cursor + 1); confirm = false; }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) activate(selectedRow);
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) { if (confirm) confirm = false; else page.back(); }
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 140 }
        text: "Update"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40 }
        width: 1000
        spacing: 10
        Repeater {
            model: page.rows
            delegate: MenuRow {
                required property var modelData
                required property int index
                width: list.width
                icon: modelData.icon
                title: modelData.title
                subtitle: modelData.subtitle
                readonly property bool switchOn: page.st.auto === "on"
                trailing: modelData.kind === "auto" ? (switchOn ? "toggle_on" : "toggle_off")
                          : modelData.kind === "update" && page.confirm ? "warning" : ""
                trailingIcon: true
                trailingColor: modelData.kind === "auto" && !switchOn ? Theme.textMuted
                               : modelData.kind === "update" ? Theme.accent : Theme.ok
                active: page.selectedRow === index
                onClicked: { page.cursor = index; page.activate(index); }
            }
        }
    }

    // what the new release brings (its notes on GitHub), or why it stopped
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: list.bottom; topMargin: 36 }
        width: list.width
        wrapMode: Text.WordWrap
        maximumLineCount: 8
        elide: Text.ElideRight
        visible: text !== ""
        text: page.prog && page.prog.error && !page.starting ? "The update stopped: " + page.prog.error
                                              + ". Nothing was changed, or \"Act I (previous version)\" is in the boot menu (hold Space at power on)."
              : page.st.available && !page.st.development && page.st.notes ? page.st.notes : ""
        color: page.prog && page.prog.error ? Theme.warn : Theme.textDim
        font { family: Theme.font; pixelSize: 22 }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: "↑  ↓  to select   ·   Enter to use   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
