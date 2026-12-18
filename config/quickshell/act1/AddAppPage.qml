// Act I — Add App (home tile "+"): apps from Flathub. With nothing typed it shows
// apps suggested for a TV; typing searches all of Flathub. Enter installs the app
// (system-wide, bin/act1-apps); it then appears on the home screen. The search field
// is the first row: Enter on it opens the on-screen keyboard (controller / remote);
// a real keyboard can type anywhere.
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property string query: ""
    property var suggested: []
    property var results: []
    property bool searching: false
    property string error: ""
    property int cursor: -1                 // -1: the search field, else a row of the list
    property bool typing: false             // on-screen keyboard open
    property string installing: ""          // app id being installed
    property int progress: 0
    property string message: ""
    property var justInstalled: ({})

    readonly property var rows: query.length >= 2 ? results : suggested

    function isInstalled(a) { return a.installed || page.justInstalled[a.id] === true; }

    Process {
        id: suggestedProc
        command: ["act1-apps", "suggested"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.suggested = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: {
                page.searching = false;
                try {
                    const d = JSON.parse(text);
                    if (d.error) { page.error = d.error; page.results = []; }
                    else { page.error = ""; page.results = d; }
                } catch (e) { page.results = []; }
                if (page.cursor >= 0) page.cursor = 0;
            }
        }
    }
    Timer {                                  // search after a short pause in typing
        id: debounce
        interval: 600
        onTriggered: {
            if (page.query.length < 2) return;
            page.searching = true;
            searchProc.command = ["act1-apps", "search", page.query];
            searchProc.running = true;
        }
    }
    onQueryChanged: { if (cursor >= 0) cursor = 0; error = ""; debounce.restart(); }

    Process {
        id: installProc
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("progress ")) page.progress = parseInt(line.slice(9));
                else if (line === "done") {
                    const j = Object.assign({}, page.justInstalled);
                    j[page.installing] = true;
                    page.justInstalled = j;
                    page.message = page.installingName + " installed — it is on the home screen";
                } else if (line.startsWith("error ")) page.message = "Could not install: " + line.slice(6);
            }
        }
        onExited: page.installing = ""
    }
    property string installingName: ""
    function install(a) {
        if (!a || installing || isInstalled(a)) return;
        installing = a.id;
        installingName = a.name;
        progress = 0;
        message = "Installing " + a.name + "…";
        installProc.command = ["act1-apps", "install", a.id];
        installProc.running = true;
    }

    onVisibleChanged: if (visible) {
        query = ""; cursor = -1; typing = false; message = ""; justInstalled = ({});
        suggestedProc.running = true;
    }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (typing) {
            if (osk.handleKey(event)) event.accepted = true;
            return;
        }
        if (k === Qt.Key_Up) cursor = Math.max(-1, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(rows.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (cursor < 0) { if (Prefs.osk) { osk.reset(); typing = true; } } else install(rows[cursor]);
        }
        else if (k === Qt.Key_Escape) { if (query) query = ""; else page.back(); }
        else if (k === Qt.Key_Backspace) { if (query) query = query.slice(0, -1); else page.back(); }
        else if (event.text && event.text.length === 1 && event.text >= " ") query += event.text;
        else return;
        event.accepted = true;
    }
    onCursorChanged: if (cursor >= 0) list.positionViewAtIndex(cursor, ListView.Contain)

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 140 }
        text: "Add App"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    // search "field": what the user types goes here (keys are handled by the page)
    Rectangle {
        id: field
        anchors { left: list.left; right: list.right; top: heading.bottom; topMargin: 20 }
        height: 64
        radius: 18
        readonly property bool active: page.cursor < 0
        color: active ? Theme.cardActive : Theme.card
        border.width: active ? 3 : 1
        border.color: active ? Theme.accent : Theme.border
        MouseArea { anchors.fill: parent; onClicked: { page.cursor = -1; if (Prefs.osk) { osk.reset(); page.typing = true; } } }
        Text {
            id: lens
            anchors { left: parent.left; leftMargin: 24; verticalCenter: parent.verticalCenter }
            text: "search"
            color: Theme.textMuted
            font { family: Theme.icons; pixelSize: 32 }
        }
        Text {
            anchors { left: lens.right; leftMargin: 16; right: parent.right; rightMargin: 24
                      verticalCenter: parent.verticalCenter }
            elide: Text.ElideLeft
            text: page.query !== "" ? page.query + "▏"
                  : page.typing ? "▏" : page.cursor < 0 ? (Prefs.osk ? "Search Flathub: press Enter or type" : "Type to search Flathub") : "Search Flathub"
            color: page.query !== "" ? Theme.text : Theme.textMuted
            font { family: Theme.font; pixelSize: 26 }
        }
    }
    Text {
        id: section
        anchors { left: list.left; top: field.bottom; topMargin: 22 }
        leftPadding: 8
        text: page.query.length >= 2
              ? (page.searching ? "Searching…" : page.error ? page.error
                 : page.results.length ? "Results" : "No apps found")
              : "Suggested for TV"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 18; weight: Font.DemiBold; letterSpacing: 2; capitalization: Font.AllUppercase }
    }

    ListView {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: section.bottom; topMargin: 12
                  bottom: osk.visible ? osk.top : hint.top; bottomMargin: 20 }
        width: 1000
        spacing: 8
        clip: true
        model: page.rows
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool active: page.cursor === index
            readonly property bool busy: page.installing === modelData.id
            width: list.width
            height: 84
            Rectangle {
                anchors.fill: parent
                radius: 18
                color: row.active ? Theme.cardActive : Theme.card
                border.width: row.active ? 3 : 1
                border.color: row.active ? Theme.accent : Theme.border
            }
            Image {
                id: icon
                anchors { left: parent.left; leftMargin: 20; verticalCenter: parent.verticalCenter }
                width: 52; height: 52
                source: row.modelData.icon ? "file://" + row.modelData.icon : ""
                sourceSize: Qt.size(104, 104)
                smooth: true
                fillMode: Image.PreserveAspectFit
            }
            Column {
                anchors { left: icon.right; leftMargin: 20; right: trail.left; rightMargin: 20
                          verticalCenter: parent.verticalCenter }
                spacing: 2
                Row {
                    spacing: 8
                    Text {
                        text: row.modelData.name
                        color: row.active ? Theme.text : Theme.textDim
                        font { family: Theme.font; pixelSize: 26; weight: Font.Medium }
                    }
                    Text {                       // Flathub-verified publisher
                        visible: row.modelData.verified
                        anchors.verticalCenter: parent.verticalCenter
                        text: "verified"
                        color: Theme.accent
                        font { family: Theme.icons; pixelSize: 22 }
                    }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: row.busy ? "Installing… " + page.progress + "%" : row.modelData.summary
                    color: Theme.textMuted
                    font { family: Theme.font; pixelSize: 19 }
                }
            }
            Text {
                id: trail
                anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
                text: page.isInstalled(row.modelData) ? "check_circle" : row.busy ? "downloading" : "download"
                color: page.isInstalled(row.modelData) ? Theme.ok : Theme.textMuted
                font { family: Theme.icons; pixelSize: 32 }
            }
            MouseArea { anchors.fill: parent; onClicked: { page.cursor = row.index; page.install(row.modelData); } }
        }
    }

    OnScreenKeyboard {
        id: osk
        visible: page.typing && Prefs.osk
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        text: page.query
        onEdited: t => page.query = t
        onDone: { page.typing = false; page.cursor = page.rows.length ? 0 : -1; }
        onClosed: page.typing = false
    }

    Text {
        id: hint
        visible: !osk.visible
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
        text: "↑  ↓  to select   ·   Enter to search or install   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
