// Act I — Settings → Device Settings → Experimental Features: choose which Linux
// kernel starts next time (bin/act1-kernel), and restart. Two experimental kernels
// that exclude each other: the VRR kernel (CachyOS) and the VRR and Dolby Vision
// kernel (LibreELEC x CB1); with both off the standard kernel starts. While the Dolby
// Vision kernel is chosen, Dolby Vision Settings (DvSettingsPage.qml) opens below it.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()
    signal openPage(string name)          // Dolby Vision Settings

    property var info: ({ running: "", running_experimental: false, running_dv: false,
                          standard: "", experimental: "", dv: "", next: "standard" })
    property bool busy: false
    property string message: ""
    property int cursor: 0

    readonly property string runningKind: info.running_dv ? "dv" : info.running_experimental ? "experimental" : "standard"
    readonly property bool pending: info.running !== "" && info.next !== runningKind
    readonly property var names: ({ standard: "standard kernel", experimental: "experimental VRR kernel",
                                    dv: "experimental VRR and Dolby Vision kernel" })
    readonly property var rows: {
        const r = [{ key: "experimental", icon: "science", title: "Experimental VRR Kernel",
                     subtitle: info.experimental !== "" ? info.experimental + " (CachyOS)" : "Not installed" },
                   { key: "dv", icon: "hdr_on", title: "Experimental VRR and Dolby Vision Support Kernel",
                     subtitle: info.dv !== "" ? info.dv + " (LibreELEC × CB1)" : "Not installed" }];
        if (info.next === "dv")
            r.push({ key: "dvsettings", icon: "tune", title: "Dolby Vision Settings",
                     subtitle: "How Jellyfin, Plex and Kodi play Dolby Vision and HDR10+ on this TV" });
        if (pending)
            r.push({ key: "restart", icon: "restart_alt", title: "Restart Now",
                     subtitle: "Start with the " + names[info.next] });
        return r;
    }

    function activate() {
        const row = rows[Math.min(cursor, rows.length - 1)];
        if ((row.key === "experimental" || row.key === "dv") && info[row.key] !== "" && !busy) {
            busy = true;
            message = "";
            // one switch on turns the other off: there is a single kernel to start
            useProc.command = ["act1-kernel", "use", info.next === row.key ? "standard" : row.key];
            useProc.running = true;
        } else if (row.key === "dvsettings") {
            returnCursor = cursor;
            page.openPage("dvsettings");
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

    property int returnCursor: 0          // back from Dolby Vision Settings: land on its row
    onVisibleChanged: if (visible) { cursor = returnCursor; returnCursor = 0; message = ""; statusProc.running = true; }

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
        text: "Experimental Features"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message !== "" ? page.message
              : page.info.running ? "Running now: " + (page.runningKind === "dv" ? page.info.dv + " (VRR and Dolby Vision)"
                    : page.runningKind === "experimental" ? page.info.experimental + " (experimental VRR)"
                    : page.info.standard + " (standard)") : ""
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
                readonly property bool isSwitch: modelData.key === "experimental" || modelData.key === "dv"
                readonly property bool on: isSwitch && page.info.next === modelData.key
                width: list.width
                icon: modelData.icon
                title: modelData.title
                subtitle: modelData.subtitle
                trailing: isSwitch ? (on ? "toggle_on" : "toggle_off") : "chevron_right"
                trailingIcon: true
                trailingColor: on ? Theme.ok : Theme.textMuted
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
            text: "Experimental VRR Kernel: a release candidate of the next Linux version, built by CachyOS. "
                  + "It brings new features before the standard kernel (for example HDMI VRR and ALLM on AMD "
                  + "graphics) but may be less stable."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "Experimental VRR and Dolby Vision Support Kernel: built on the work of LibreELEC × CB1, it "
                  + "starts a kernel with HDMI VRR and adds Dolby Vision support: Jellyfin, Plex and Kodi then play Dolby Vision. "
                  + "Kodi becomes a different version of Kodi: set it up again there; the setup of the "
                  + "other version is kept."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "Only one can be on; with both off the standard kernel starts. The choice applies from the next "
                  + "start. If the system does not start, pick the standard kernel in the boot menu shown for "
                  + "3 seconds at power on."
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
