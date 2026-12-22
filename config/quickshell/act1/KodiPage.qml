// Act I — Settings → Kodi: the Kodi app is set up in its own menus. Act I keeps only:
//   Audio from Device Settings (KODI_AUDIO_FROM_ACT1 in settings.conf, default on): at every
//   start of Kodi, the audio output chosen in Device Settings → Audio (device, channels,
//   passthrough, volume). Off: Kodi's own audio settings (e.g. a USB DAC for Kodi only).
//   Reset Kodi: bin/act1-media reset kodi (erases ~/.kodi-kodi).
// When Kodi starts from scratch (first start, after a reset) bin/act1-session writes once the
// Jellyfin and Plex choices (frame rate switching, languages, Dolby Vision and HDR10+); after
// that they are Kodi's. Kodi's web server keeps Act I's login at every start (sleep, closing
// Kodi cleanly: bin/act1-idle, act1-ctl).
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property bool audioFromAct1: true
    property int cursor: 0                   // 0 reset, 1 audio (Reset first, as in Jellyfin and Plex)
    property bool confirming: false
    property int confirmSel: 0               // 0 Cancel, 1 Reset
    property string message: ""

    Process {
        id: getProc
        command: ["act1-setting", "get", "KODI_AUDIO_FROM_ACT1", "on"]
        stdout: StdioCollector { onStreamFinished: page.audioFromAct1 = text.trim() !== "off" }
    }
    Process { id: setProc }
    function toggleAudio() {
        audioFromAct1 = !audioFromAct1;
        setProc.command = ["act1-setting", "set", "KODI_AUDIO_FROM_ACT1", audioFromAct1 ? "on" : "off"];
        setProc.running = true;
    }

    function confirmActivate() {
        if (confirmSel === 1) {
            message = "Resetting Kodi…";
            resetProc.running = true;
        }
        confirming = false;
    }
    Process {
        id: resetProc
        command: ["act1-media", "reset", "kodi"]
        property string err: ""
        stderr: StdioCollector { onStreamFinished: resetProc.err = text.trim() }
        onExited: code => page.message = code === 0 ? "Kodi reset: it starts clean next time"
                                                    : (resetProc.err || "Reset failed")
    }

    onVisibleChanged: if (visible) { cursor = 0; confirming = false; message = ""; getProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space;
        if (confirming) {
            if (k === Qt.Key_Up || k === Qt.Key_Left) confirmSel = 0;
            else if (k === Qt.Key_Down || k === Qt.Key_Right) confirmSel = 1;
            else if (enter) confirmActivate();
            else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) confirming = false;
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Up) cursor = 0;
        else if (k === Qt.Key_Down) cursor = 1;
        else if (cursor === 0 && enter && !resetProc.running) { confirmSel = 0; confirming = true; }
        else if (cursor === 1 && (enter || k === Qt.Key_Left || k === Qt.Key_Right)) toggleAudio();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 160 }
        text: "Kodi"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message
        color: page.message.startsWith("Resetting") || page.message.startsWith("Kodi reset") ? Theme.textMuted : Theme.warn
        font { family: Theme.font; pixelSize: 20 }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40 }
        width: 1000
        spacing: 14
        // section titles as in Jellyfin and Plex (MediaPage.qml)
        MenuRow { width: list.width; header: true; title: "Reset App" }
        MenuRow {
            width: list.width
            icon: "restart_alt"
            title: "Reset Kodi"
            subtitle: "Erases Kodi's settings, sources, add-ons and library, as after a fresh install"
            active: page.cursor === 0 && !page.confirming
            onClicked: { page.cursor = 0; page.confirmSel = 0; page.confirming = true; }
        }
        MenuRow { width: list.width; header: true; title: "Audio" }
        MenuRow {
            width: list.width
            icon: "speaker"
            title: "Audio from Device Settings"
            subtitle: page.audioFromAct1 ? "The TV's HDMI output, channels and passthrough, as for the rest of Act I"
                                         : "Kodi's own audio settings: e.g. a USB DAC for Kodi only"
            trailing: page.audioFromAct1 ? "toggle_on" : "toggle_off"
            trailingIcon: true
            trailingColor: page.audioFromAct1 ? Theme.ok : Theme.textMuted
            active: page.cursor === 1 && !page.confirming
            onClicked: { page.cursor = 1; page.toggleAudio(); }
        }
        Text {
            width: list.width
            leftPadding: 8
            rightPadding: 8
            topPadding: 6
            wrapMode: Text.WordWrap
            text: "Everything else is set in Kodi's own settings. When Kodi starts from scratch, it gets the "
                  + "Jellyfin and Plex choices once (frame rate switching, languages, Dolby Vision and HDR10+). "
                  + "Kodi's web server stays on with Act I's login: Act I uses it to know when a film plays."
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

    // Reset confirmation
    Rectangle {
        anchors.fill: parent
        visible: page.confirming
        color: "#b0000000"
        MouseArea { anchors.fill: parent; onClicked: page.confirming = false }
        Rectangle {
            anchors.centerIn: parent
            width: 760; height: confirmCol.implicitHeight + 64
            radius: 28
            color: Theme.bgTop
            border.color: Theme.border
            Column {
                id: confirmCol
                anchors { fill: parent; margins: 32 }
                spacing: 12
                Text {
                    text: "Reset Kodi?"
                    color: Theme.text
                    font { family: Theme.font; pixelSize: 32; weight: Font.Medium }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    bottomPadding: 12
                    text: "Erases everything Kodi stored: settings, sources, add-ons, library, cache, where you "
                          + "stopped. At its next start Kodi is as after a fresh install."
                    color: Theme.textDim
                    font { family: Theme.font; pixelSize: 22 }
                }
                MenuRow {
                    width: parent.width
                    icon: "close"
                    title: "Cancel"
                    active: page.confirmSel === 0
                    onClicked: { page.confirmSel = 0; page.confirmActivate(); }
                }
                MenuRow {
                    width: parent.width
                    icon: "restart_alt"
                    title: "Reset Kodi"
                    active: page.confirmSel === 1
                    onClicked: { page.confirmSel = 1; page.confirmActivate(); }
                }
            }
        }
    }
}
