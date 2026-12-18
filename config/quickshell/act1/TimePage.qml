// Act I — Settings → Device Settings → System Time: the time zone (the clock
// itself is set automatically over the internet, NTP). Picker in two steps:
// region, then city. Data and changes: bin/act1-time.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()
    signal zoneChanged()

    property var info: ({ zone: "", offset: "", ntp: false, synced: false, regions: [] })
    property string mode: "main"         // main | regions | zones
    property int region: 0               // index into info.regions
    property int cursor: 0
    property string message: ""
    onCursorChanged: list.positionViewAtIndex(cursor, ListView.Contain)

    readonly property var rows: {
        if (mode === "regions")
            return info.regions.map(r => ({ title: r.name, subtitle: "", trailing: "chevron_right", icon: "public" }));
        if (mode === "zones") {
            const r = info.regions[region];
            return r ? r.zones.map(z => ({ title: z.name, subtitle: "", value: z.id,
                                           trailing: z.id === info.zone ? "check_circle" : "",
                                           offset: z.offset, icon: "schedule" })) : [];
        }
        return [{ title: "Time Zone", subtitle: info.zone ? info.zone.replace(/_/g, " ") + "  ·  " + info.offset : "…",
                  trailing: "chevron_right", icon: "public" }];
    }

    function open(m, idx) {
        mode = m;
        cursor = idx;
        list.positionViewAtIndex(cursor, ListView.Center);
    }
    function activate() {
        if (mode === "main") {
            const cur = info.zone.split("/")[0];
            const i = info.regions.findIndex(r => r.name === cur);
            open("regions", Math.max(0, i));
        } else if (mode === "regions") {
            region = cursor;
            const j = info.regions[region].zones.findIndex(z => z.id === info.zone);
            open("zones", Math.max(0, j));
        } else {
            const z = rows[cursor];
            message = "Setting " + z.title + "…";
            setProc.command = ["act1-time", "set", z.value];
            setProc.running = true;
        }
    }
    function goBack() {
        if (mode === "zones") open("regions", region);
        else if (mode === "regions") open("main", 0);
        else page.back();
    }

    Process {
        id: getProc
        command: ["act1-time", "get"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.info = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: setProc
        stdout: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: code => {
            getProc.running = true;
            if (code === 0) { page.zoneChanged(); page.open("main", 0); }
        }
    }

    onVisibleChanged: if (visible) { message = ""; open("main", 0); getProc.running = true; }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        if (event.key === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (event.key === Qt.Key_Down) cursor = Math.min(rows.length - 1, cursor + 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) activate();
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) goBack();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: page.mode === "main" ? "System Time"
              : page.mode === "regions" ? "Time Zone" : (page.info.regions[page.region] || {}).name || ""
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message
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
            height: page.mode === "main" ? 88 : 64
            icon: modelData.icon
            title: modelData.title
            subtitle: modelData.subtitle
            trailing: modelData.trailing || modelData.offset || ""
            trailingIcon: modelData.trailing === "chevron_right" || modelData.trailing === "check_circle"
            trailingColor: modelData.trailing === "check_circle" ? Theme.ok : Theme.textMuted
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
            visible: page.mode === "main"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: page.info.ntp
                  ? "The clock is set automatically over the internet" + (page.info.synced ? " (synchronized)." : " (not synchronized yet).")
                  : "Automatic time over the internet (NTP) is off."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑  ↓  to select   ·   Enter to " + (page.mode === "zones" ? "use" : "open") + "   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
