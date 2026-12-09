// Act I — Settings → Device Settings → Experimental Kernel: choose which Linux
// kernel starts next time (bin/act1-kernel), and restart.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var info: ({ running: "", running_experimental: false, standard: "",
                          experimental: "", next: "standard" })
    property bool busy: false
    property string message: ""
    property int cursor: 0

    readonly property bool installed: info.experimental !== ""
    readonly property bool useExp: info.next === "experimental"
    readonly property bool pending: installed && useExp !== info.running_experimental
    readonly property var rows: {
        const r = [{ key: "toggle", icon: "science", title: "Use Experimental Kernel",
                     subtitle: installed ? info.experimental + " (CachyOS)" : "Not installed" }];
        if (pending)
            r.push({ key: "restart", icon: "restart_alt", title: "Restart Now",
                     subtitle: "Start with the " + (useExp ? "experimental" : "standard") + " kernel" });
        return r;
    }

    function activate() {
        const row = rows[Math.min(cursor, rows.length - 1)];
        if (row.key === "toggle" && installed && !busy) {
            busy = true;
            message = "";
            useProc.command = ["act1-kernel", "use", useExp ? "standard" : "experimental"];
            useProc.running = true;
        } else if (row.key === "restart") {
            message = "Restarting…";
            restartProc.running = true;
        }
    }

    Process {
        id: statusProc
        command: ["act1-kernel", "status"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.info = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: useProc
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: code => { page.busy = false; statusProc.running = true; }
    }
    Process { id: restartProc; command: ["act1-ctl", "reboot"] }

    onVisibleChanged: if (visible) { cursor = 0; message = ""; statusProc.running = true; }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (event.key === Qt.Key_Down) cursor = Math.min(rows.length - 1, cursor + 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) activate();
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: "Experimental Kernel"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message !== "" ? page.message
              : page.info.running ? "Running now: " + (page.info.running_experimental
                    ? page.info.experimental + " (experimental)" : page.info.standard + " (standard)") : ""
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40 }
        width: 1000
        spacing: 14
        Repeater {
            model: page.rows
            delegate: MenuRow {
                required property var modelData
                required property int index
                width: list.width
                icon: modelData.icon
                title: modelData.title
                subtitle: modelData.subtitle
                trailing: modelData.key === "toggle" ? (page.useExp ? "toggle_on" : "toggle_off") : "chevron_right"
                trailingIcon: true
                trailingColor: modelData.key === "toggle" && page.useExp ? Theme.ok : Theme.textMuted
                active: page.cursor === index
                onClicked: { page.cursor = index; page.activate(); }
            }
        }
    }

    Column {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        width: 1000
        spacing: 16
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "A release candidate of the next Linux version, built by CachyOS. It brings new features "
                  + "before the standard kernel (for example HDMI VRR and ALLM on AMD graphics) but may be "
                  + "less stable. The choice applies from the next start. If the system does not start, pick "
                  + "the standard kernel in the boot menu shown for 3 seconds at power on."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑  ↓  to select   ·   Enter to change   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
