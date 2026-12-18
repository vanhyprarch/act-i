// Act I — Settings → Apps → Web Apps (Google Chrome): streaming services as web
// apps in Google Chrome, kiosk mode. Turning on the first one installs Google Chrome
// (proprietary) into Act I's own Flatpak installation; turning one off erases its
// profile (sign-in included); with all off, Chrome is uninstalled. bin/act1-webapps.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var apps: []
    property bool chrome: false
    property int cursor: 0
    property string busy: ""              // web app id being turned on / off
    property string step: ""              // what act1-webapps is doing (its output)
    property string confirm: ""           // turning off: id waiting for a second Enter
    property string message: ""

    Process {
        id: getProc
        command: ["act1-webapps", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const d = JSON.parse(text); page.apps = d.apps; page.chrome = d.chrome; } catch (e) {}
            }
        }
    }
    Process {
        id: setProc
        stdout: SplitParser { onRead: line => page.step = line }
        stderr: StdioCollector { id: setErr }
        onExited: code => {
            page.message = code === 0 ? "" : "Error: " + (setErr.text.trim().split("\n").pop() || "failed");
            page.busy = ""; page.step = "";
            getProc.running = true;
        }
    }

    function toggle() {
        const a = apps[cursor];
        if (!a || busy) return;
        if (a.on && confirm !== a.id) { confirm = a.id; return; }
        confirm = ""; message = "";
        busy = a.id;
        step = a.on ? "Turning off…" : (chrome ? "Turning on…" : "Installing Google Chrome…");
        setProc.command = ["act1-webapps", a.on ? "disable" : "enable", a.id];
        setProc.running = true;
    }

    onVisibleChanged: if (visible) { cursor = 0; confirm = ""; message = ""; getProc.running = true; }
    onCursorChanged: confirm = ""

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(apps.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) toggle();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
            if (confirm) confirm = "";
            else if (!busy) page.back();
        } else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: "Web Apps (Google Chrome)"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message
        color: Theme.warn
        font { family: Theme.font; pixelSize: 20 }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40 }
        width: 1000
        spacing: 14
        Repeater {
            model: page.apps
            delegate: MenuRow {
                required property var modelData
                required property int index
                width: list.width
                icon: "language"
                title: modelData.name
                subtitle: page.busy === modelData.id ? page.step
                          : page.confirm === modelData.id ? "Press Enter again to turn off: its sign-in is erased"
                          : modelData.subtitle + (modelData.on ? " · on the home screen" : "")
                trailing: modelData.on ? "toggle_on" : "toggle_off"
                trailingIcon: true
                trailingColor: page.confirm === modelData.id ? Theme.warn : modelData.on ? Theme.ok : Theme.textMuted
                active: page.cursor === index
                onClicked: { page.cursor = index; page.toggle(); }
            }
        }
        Text {
            width: list.width
            leftPadding: 8
            rightPadding: 8
            topPadding: 6
            wrapMode: Text.WordWrap
            text: "Web apps run in Google Chrome, which is proprietary software by Google, not open source. "
                  + "Turning on the first web app downloads Google Chrome from Flathub (internet needed); it is "
                  + "kept separate from any Chrome you install yourself, updates automatically every day, and "
                  + "is removed completely when every web app is off. Turning a web app off also erases its "
                  + "sign-in. In a browser on Linux, streaming services usually play at 720p–1080p, in stereo, "
                  + "without HDR. A mouse or air mouse helps: these are websites, not TV apps."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: "↑  ↓  to select   ·   Enter to change   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
