// Act I — Settings → Device Settings → Power Options: sleep after a time without input.
// Enable Sleep (default off: sleep does not work on every PC) and Sleep After (minutes, default 15, shown only when on), in
// settings.conf (SLEEP_ENABLED, SLEEP_AFTER) through bin/act1-setting; bin/act1-idle reads them
// and puts the box to sleep (it also keeps it awake while a film or video plays, Moonlight
// streams or an update runs, and closes an open app first). Sleep Button on Home (SLEEP_BUTTON,
// default off) shows or hides the Home's moon (HomePage.qml). Both off by default (user's decision
// 2026-12-22): whoever wants sleep turns it on.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    readonly property var minuteSteps: [5, 10, 15, 20, 25, 30, 35, 40, 45, 60]
    property bool enabled_: false
    property int minutes: 15
    property bool sleepButton: false
    property int cursor: 0
    readonly property var rows: enabled_ ? ["enable", "after", "button"] : ["enable", "button"]

    Process {
        id: getProc
        command: ["sh", "-c", "act1-setting get SLEEP_ENABLED off; act1-setting get SLEEP_AFTER 15; "
                  + "act1-setting get SLEEP_BUTTON off"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                page.enabled_ = l[0] === "on";
                const m = parseInt(l[1]);
                page.minutes = page.minuteSteps.indexOf(m) >= 0 ? m : 15;
                page.sleepButton = l[2] === "on";
            }
        }
    }
    Process { id: setProc }
    function save(key, value) {
        setProc.command = ["act1-setting", "set", key, String(value)];
        setProc.running = true;
    }

    function toggle() {
        enabled_ = !enabled_;
        save("SLEEP_ENABLED", enabled_ ? "on" : "off");
        cursor = 0;
    }
    function toggleButton() {
        sleepButton = !sleepButton;
        save("SLEEP_BUTTON", sleepButton ? "on" : "off");
    }
    function step(dir) {                     // -1 / +1, wraps around
        const n = minuteSteps.length;
        const i = (minuteSteps.indexOf(minutes) + dir + n) % n;
        minutes = minuteSteps[i];
        save("SLEEP_AFTER", minutes);
    }

    onVisibleChanged: if (visible) { cursor = 0; getProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        const row = rows[cursor];
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(rows.length - 1, cursor + 1);
        else if (row === "enable" && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space
                                      || k === Qt.Key_Left || k === Qt.Key_Right)) toggle();
        else if (row === "button" && (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space
                                      || k === Qt.Key_Left || k === Qt.Key_Right)) toggleButton();
        else if (row === "after" && k === Qt.Key_Left) step(-1);
        else if (row === "after" && (k === Qt.Key_Right || k === Qt.Key_Return || k === Qt.Key_Enter
                                     || k === Qt.Key_Space)) step(1);
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: "Power Options"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40 }
        width: 1000
        spacing: 14
        MenuRow {
            width: list.width
            icon: "bedtime"
            title: "Enable Sleep"
            subtitle: page.enabled_ ? "Sleeps after a time without using the remote, keyboard, mouse or controller"
                                    : "The box never goes to sleep by itself"
            trailing: page.enabled_ ? "toggle_on" : "toggle_off"
            trailingIcon: true
            trailingColor: page.enabled_ ? Theme.ok : Theme.textMuted
            active: page.cursor === 0
            onClicked: { page.cursor = 0; page.toggle(); }
        }
        MenuRow {
            width: list.width
            visible: page.enabled_
            icon: "timer"
            title: "Sleep After"
            trailing: "‹   " + page.minutes + " min   ›"
            active: page.cursor === 1
            onClicked: { page.cursor = 1; page.step(1); }
        }
        MenuRow {
            width: list.width
            icon: "bedtime_off"
            title: "Sleep Button on Home"
            subtitle: page.sleepButton ? "The moon on the Home puts the box to sleep at once"
                                       : "Hidden: the Home cannot put the box to sleep, not even by mistake"
            trailing: page.sleepButton ? "toggle_on" : "toggle_off"
            trailingIcon: true
            trailingColor: page.sleepButton ? Theme.ok : Theme.textMuted
            active: page.cursor === page.rows.indexOf("button")
            onClicked: { page.cursor = page.rows.indexOf("button"); page.toggleButton(); }
        }
        Text {
            width: list.width
            leftPadding: 8
            rightPadding: 8
            topPadding: 6
            wrapMode: Text.WordWrap
            text: "Never while a film or video plays, Moonlight streams or an update runs. "
                  + "An open app is closed first."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: "↑  ↓  to select   ·   Enter or ←  →  to change   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
