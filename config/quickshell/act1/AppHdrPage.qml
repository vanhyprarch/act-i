// Act I — Settings → Apps → App Optional HDR: which Flatpak apps may switch the TV to HDR
// (YouTube and the apps added from Flathub). All off by default. On = while the
// app runs, Hyprland may put the TV in HDR when the app shows HDR content.
// Data and changes: bin/act1-apps hdr / set-hdr.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property var apps: []
    property int cursor: 0
    readonly property var logoFiles: ({ youtube: "logos/youtube.svg" })

    Process {
        id: getProc
        command: ["act1-apps", "hdr"]
        stdout: StdioCollector { onStreamFinished: { try { page.apps = JSON.parse(text); } catch (e) {} } }
    }
    Process { id: setProc; onExited: getProc.running = true }

    function toggle() {
        const a = apps[cursor];
        if (!a || setProc.running) return;
        const copy = apps.slice();
        copy[cursor] = Object.assign({}, a, { hdr: !a.hdr });
        apps = copy;
        setProc.command = ["act1-apps", "set-hdr", a.key, a.hdr ? "off" : "on"];
        setProc.running = true;
    }

    onVisibleChanged: if (visible) { cursor = 0; getProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(apps.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space
                 || k === Qt.Key_Left || k === Qt.Key_Right) toggle();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: "App Optional HDR"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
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
                icon: "apps"
                iconSource: modelData.icon || (page.logoFiles[modelData.key] ? Qt.resolvedUrl(page.logoFiles[modelData.key]) : "")
                title: modelData.name
                subtitle: modelData.hdr ? "May switch the TV to HDR while it runs" : "Always standard dynamic range"
                trailing: modelData.hdr ? "toggle_on" : "toggle_off"
                trailingIcon: true
                trailingColor: modelData.hdr ? Theme.ok : Theme.textMuted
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
            text: "On: the app may switch the TV to HDR while it shows HDR content, if the app supports it "
                  + "(applies at its next start). "
                  + "While it is open the TV may stay in HDR mode, also for its menus. If the picture becomes "
                  + "unstable with an app, turn its HDR off here."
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
