// Act I — home: a grid of app tiles (5 columns, Apple TV style: logo on a
// tile in the app's colours, name below): the pre-installed apps that are not
// hidden (Settings → Apps), the apps added from Flathub, then "Add App".
// Info, Settings, sleep (the moon: suspend now) and power bottom-right. The moon can be hidden
// (Settings → Device Settings → Power Options → Sleep Button on Home: SLEEP_BUTTON, default off:
// sleep does not work on every PC): hidden, the buttons are Info, Settings and power.
import QtQuick
import QtQuick.Effects
import Quickshell.Io

FocusScope {
    id: page

    property string status: ""
    signal launch(string key)
    signal openSettings()
    signal openInfo()
    signal power(string action)       // "poweroff" | "reboot" | "sleep"

    // logo: file in logos/ (see logos/README.md); logoW / logoH: logo size as a
    // fraction of the tile (one of them); c1 → c2: tile gradient; horizontal or vertical.
    readonly property var builtin: [
        { key: "jellyfin", title: "Jellyfin",  logo: "logos/jellyfin.svg",  logoH: 0.58,
          c1: "#aa5cc3", c2: "#00a4dc", horizontal: true },
        { key: "plex",     title: "Plex",      logo: "logos/plex.svg",      logoW: 0.56,
          c1: "#2a2c30", c2: "#121314", horizontal: false },
        { key: "kodi",     title: "Kodi",      logo: "logos/kodi.svg",      logoW: 0.62,
          c1: "#1f2b35", c2: "#12181e", horizontal: false },
        { key: "youtube",  title: "YouTube",   logo: "logos/youtube.svg",   logoW: 0.62,
          c1: "#ffffff", c2: "#e6e6e6", horizontal: false },
        { key: "gaming",   title: "Moonlight", logo: "logos/moonlight.svg", logoH: 0.64,
          c1: "#b9bec5", c2: "#8f959d", horizontal: false }
    ]
    // From `act1-apps home`: which pre-installed apps are shown, the apps the
    // user added from Flathub (icon + tile colours taken from the icon), and the
    // web apps that are on (Settings → Apps → Web Apps, bin/act1-webapps).
    property var apps: ({ preinstalled: {}, apps: [], webapps: [] })
    readonly property var entries: {
        const byKey = {};
        for (const b of builtin)
            if (apps.preinstalled[b.key] !== false) byKey[b.key] = b;
        for (const a of apps.apps || [])
            byKey["app:" + a.id] = { key: "app:" + a.id, title: a.name, logo: a.icon ? "file://" + a.icon : "",
                                     symbol: a.icon ? "" : "apps", logoH: 0.6, c1: a.c1, c2: a.c2, horizontal: false };
        for (const w of apps.webapps || [])
            byKey["web:" + w.id] = { key: "web:" + w.id, title: w.title, logo: w.logo, logoW: w.logoW,
                                     logoH: w.logoH, c1: w.c1, c2: w.c2, horizontal: false };
        // the order chosen in Settings → Apps → Reorder App Icons; Add App always last
        const order = apps.order || builtin.map(b => b.key);
        const e = order.filter(k => byKey[k]).map(k => byKey[k]);
        for (const k in byKey) if (!order.includes(k)) e.push(byKey[k]);
        e.push({ key: "add", title: "Add App", symbol: "add", c1: "#232833", c2: "#191d25", horizontal: false });
        return e;
    }
    onEntriesChanged: selected = Math.min(selected, entries.length - 1)

    Process {
        id: appsProc
        command: ["act1-apps", "home"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.apps = JSON.parse(text); } catch (e) {} }
        }
    }
    // Sleep Button on Home (Power Options), read whenever the Home shows
    property bool sleepButton: false
    Process {
        id: sleepButtonProc
        command: ["act1-setting", "get", "SLEEP_BUTTON", "off"]
        stdout: StdioCollector {
            onStreamFinished: {
                page.sleepButton = text.trim() === "on";
                if (!page.sleepButton && page.bottomSel === 2) page.bottomSel = 3;
            }
        }
    }
    onVisibleChanged: if (visible) { appsProc.running = true; updateProc.running = true; sleepButtonProc.running = true; }
    Component.onCompleted: { appsProc.running = true; updateProc.running = true; sleepButtonProc.running = true; }

    readonly property int columns: 5
    readonly property int tileW: 312
    readonly property int tileH: 188          // 5:3, like tvOS app icons
    readonly property int gapX: 40
    readonly property int gapY: 64
    // Rows scroll Apple-TV style: two rows on screen, the bottom buttons stay put.
    // The window moves one row at a time; the row below peeks in, faded, and once
    // scrolled the rows sit a little lower, with the row above peeking in, faded.
    readonly property int visibleRows: 2
    readonly property int rowPitch: tileH + 56 + gapY
    readonly property int gridTop: 250          // first row at the top of the list
    readonly property int scrolledDrop: 70      // first row lower once scrolled (room for the faded row above)
    property int firstRow: 0          // first row on screen
    // Short, quick-starting animation: no lag after the key press, but not a jump (user)
    readonly property int scrollMs: 110
    property real scrolled: firstRow > 0 ? 1 : 0
    Behavior on scrolled { NumberAnimation { duration: page.scrollMs; easing.type: Easing.OutQuad } }
    readonly property real rowsTop: gridTop + scrolledDrop * scrolled
    // Qt also sends hover moves when tiles slide under a resting pointer: only a
    // change of the pointer's place on the page counts as the user moving it.
    property point lastPointer: Qt.point(-1, -1)
    function pointerMoved(item, x, y) {
        const p = item.mapToItem(page, x, y);
        const moved = Math.abs(p.x - lastPointer.x) > 2 || Math.abs(p.y - lastPointer.y) > 2;
        lastPointer = p;
        return moved && !scrollGuard.running;
    }
    onFirstRowChanged: scrollGuard.restart()
    Timer { id: scrollGuard; interval: 500 }
    onSelectedChanged: {
        const r = Math.floor(selected / columns);
        // a window of two rows sliding one row at a time
        if (r > firstRow + visibleRows - 1) firstRow = r - visibleRows + 1;
        else if (r < firstRow) firstRow = r;
    }

    property int selected: 0          // tile index
    property int bottomSel: -1        // bottom-right buttons: -1 none, 0 info, 1 settings, 2 sleep, 3 power
    readonly property bool infoFocused: bottomSel === 0
    readonly property bool settingsFocused: bottomSel === 1
    readonly property bool sleepFocused: bottomSel === 2
    readonly property bool powerFocused: bottomSel === 3

    // Power popup
    property bool powerOpen: false
    property int powerSelected: 0
    readonly property var powerItems: [
        { key: "poweroff", title: "Shut down", icon: "power_settings_new" },
        { key: "reboot",   title: "Restart",   icon: "restart_alt" },
        { key: "cancel",   title: "Cancel",    icon: "close" }
    ]
    function openPower() { powerSelected = 0; powerOpen = true; }
    function powerActivate() {
        const key = powerItems[powerSelected].key;
        powerOpen = false;
        if (key !== "cancel") page.power(key);
    }
    function activate() {
        if (infoFocused) page.openInfo();
        else if (settingsFocused) page.openSettings();
        else if (powerFocused) openPower();
        else if (sleepFocused) page.power("sleep");
        else page.launch(entries[selected].key);
    }

    function isEnter(k) { return k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space; }

    function move(k) {
        const n = entries.length, col = selected % columns;
        const row = Math.floor(selected / columns), lastRow = Math.floor((n - 1) / columns);
        if (bottomSel >= 0) {
            // the moon (2) is skipped when hidden
            if (k === Qt.Key_Left) bottomSel = Math.max(0, bottomSel - (bottomSel === 3 && !sleepButton ? 2 : 1));
            else if (k === Qt.Key_Right) bottomSel = Math.min(3, bottomSel + (bottomSel === 1 && !sleepButton ? 2 : 1));
            else if (k === Qt.Key_Up) bottomSel = -1;
        } else if (k === Qt.Key_Left) {
            if (col > 0) selected--;
        } else if (k === Qt.Key_Right) {
            if (col < columns - 1 && selected + 1 < n) selected++;
        } else if (k === Qt.Key_Up) {
            if (row > 0) selected -= columns;
        } else if (k === Qt.Key_Down) {
            if (row < lastRow) selected = Math.min(selected + columns, n - 1);
            else bottomSel = sleepButton ? 2 : 3;   // land on sleep (used most): one step to power or
                                                    // Settings; without the moon, on power (a popup asks)
        }
    }

    // The key that wakes the box from sleep also reaches the menu: ignore keys for a moment
    // after a wake-up, or it would act on the focused button (the moon puts the box straight
    // back to sleep, a tile opens its app). A wake-up shows as a jump of the clock: this timer
    // cannot run while the box sleeps.
    property real lastTick: Date.now()
    property real wakeGuardUntil: 0
    function justWoke() {
        const now = Date.now();
        if (now - lastTick > 3000) wakeGuardUntil = now + 1500;
        lastTick = now;
        return now < wakeGuardUntil;
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: page.justWoke() }

    Keys.onPressed: event => {
        if (page.justWoke()) { event.accepted = true; return; }
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (powerOpen) {
            if (k === Qt.Key_Up) powerSelected = Math.max(0, powerSelected - 1);
            else if (k === Qt.Key_Down) powerSelected = Math.min(powerItems.length - 1, powerSelected + 1);
            else if (isEnter(k)) powerActivate();
            else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) powerOpen = false;
            else return;
        } else if (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down) {
            move(k);
        } else if (isEnter(k)) {
            activate();
        } else {
            return;
        }
        event.accepted = true;
    }

    // Fade mask for the grid: opaque on the two rows on screen, fading into the
    // row below (and, once scrolled, the row above). Alpha of a vertical gradient.
    function fadeY(y) { return Math.max(0, Math.min(1, y / page.height)); }
    Item {
        id: fadeMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                // above: the previous row's lower part, faded (only once scrolled)
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1 - page.scrolled) }
                GradientStop { position: page.fadeY(page.rowsTop - 190); color: Qt.rgba(1, 1, 1, 1 - page.scrolled) }
                GradientStop { position: page.fadeY(page.rowsTop - 70); color: Qt.rgba(1, 1, 1, 1 - 0.6 * page.scrolled) }
                GradientStop { position: page.fadeY(page.rowsTop - 14); color: "white" }
                // below: the next row's upper part, faded
                GradientStop { position: page.fadeY(page.rowsTop + 2 * page.rowPitch - page.gapY); color: "white" }
                GradientStop { position: page.fadeY(page.rowsTop + 2 * page.rowPitch); color: Qt.rgba(1, 1, 1, 0.6) }
                GradientStop { position: page.fadeY(page.rowsTop + 2 * page.rowPitch + 130); color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
        }
    }

    // App grid, left-aligned under the "Act I" title
    Item {
        id: gridLayer
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: fadeMask
            // smoothstep(0, 1, mask alpha): the gradient's alpha, not a hard edge
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    Grid {
        id: grid
        anchors { left: parent.left; top: parent.top; leftMargin: 96
                  topMargin: page.rowsTop - page.firstRow * page.rowPitch }
        Behavior on anchors.topMargin { NumberAnimation { duration: page.scrollMs; easing.type: Easing.OutQuad } }
        columns: page.columns
        columnSpacing: page.gapX
        rowSpacing: page.gapY

        Repeater {
            model: page.entries
            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property bool active: page.bottomSel < 0 && page.selected === index
                readonly property int row: Math.floor(index / page.columns)
                readonly property bool onScreen: row >= page.firstRow && row < page.firstRow + page.visibleRows
                width: page.tileW
                height: page.tileH + 56
                z: active ? 1 : 0
                enabled: onScreen

                // Shadow as a separate item: a layer on the tile would blur the
                // logo when the tile scales up.
                RectangularShadow {
                    anchors.fill: tile
                    scale: tile.scale
                    radius: tile.radius
                    offset.y: cell.active ? 18 : 6
                    blur: cell.active ? 48 : 20
                    color: cell.active ? "#b0000000" : "#60000000"
                    Behavior on offset.y { NumberAnimation { duration: 200 } }
                }
                Rectangle {
                    id: tile
                    width: page.tileW
                    height: page.tileH
                    radius: 14
                    scale: cell.active ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    gradient: Gradient {
                        orientation: cell.modelData.horizontal ? Gradient.Horizontal : Gradient.Vertical
                        GradientStop { position: 0.0; color: cell.modelData.c1 }
                        GradientStop { position: 1.0; color: cell.modelData.c2 }
                    }

                    Text {                              // "Add App" (+), or an app without icon
                        anchors.centerIn: parent
                        visible: !!cell.modelData.symbol
                        text: cell.modelData.symbol || ""
                        color: Theme.textDim
                        font { family: Theme.icons; pixelSize: tile.height * 0.5 }
                    }
                    Image {
                        anchors.centerIn: parent
                        visible: !cell.modelData.symbol
                        source: cell.modelData.logo || ""
                        fillMode: Image.PreserveAspectFit
                        width: cell.modelData.logoW ? tile.width * cell.modelData.logoW : tile.height * cell.modelData.logoH
                        height: cell.modelData.logoH ? tile.height * cell.modelData.logoH : tile.width * cell.modelData.logoW
                        sourceSize.width: width * 3       // crisp at 2x UI scale and when focused
                        sourceSize.height: height * 3
                        smooth: true
                        mipmap: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        // only a real mouse move selects: tiles scrolling under a resting
                        // (hidden) pointer must not steal the keyboard / controller focus
                        onPositionChanged: mouse => {
                            if (page.pointerMoved(this, mouse.x, mouse.y)) { page.bottomSel = -1; page.selected = cell.index; }
                        }
                        onClicked: page.launch(cell.modelData.key)
                    }
                }
                Text {
                    anchors { horizontalCenter: tile.horizontalCenter; top: tile.bottom
                              topMargin: cell.active ? 28 : 16 }
                    Behavior on anchors.topMargin { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    text: cell.modelData.title
                    color: cell.active ? Theme.text : Theme.textMuted
                    font { family: Theme.font; pixelSize: 26; weight: cell.active ? Font.Medium : Font.Normal }
                }
            }
        }
    }

    }   // gridLayer

    // Settings → Update: a new release was found (weekly check or "Check for Updates");
    // installing it is the user's choice, from Settings → Update
    property var update: ({})
    Process {
        id: updateProc
        command: ["act1-update", "status"]
        stdout: StdioCollector { onStreamFinished: { try { page.update = JSON.parse(text); } catch (e) {} } }
    }
    Timer {                          // the weekly check may find one while the Home is shown
        interval: 3600000
        repeat: true
        running: page.visible
        onTriggered: updateProc.running = true
    }
    Text {
        anchors { right: bottomRow.left; rightMargin: 28; verticalCenter: bottomRow.verticalCenter }
        visible: !!page.update.available && !page.update.development
        text: "Update available"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    // The rescue kernel runs (Arch's kernel, chosen in the boot menu; bin/act1-kernel): Act I works,
    // without Dolby Vision. A restart goes back to Act I's kernel, the default entry.
    property bool rescueKernel: false
    Process {
        id: kernelProc
        command: ["act1-kernel", "status"]
        running: true
        stdout: StdioCollector { onStreamFinished: { try { page.rescueKernel = JSON.parse(text).rescue === true; } catch (e) {} } }
    }
    Text {
        anchors { left: parent.left; leftMargin: 96; verticalCenter: bottomRow.verticalCenter }
        width: parent.width * 0.5
        visible: page.rescueKernel
        text: "Started with the rescue kernel: Dolby Vision is not available. Restart to use Act I's main kernel."
        color: Theme.warn
        wrapMode: Text.WordWrap
        font { family: Theme.font; pixelSize: 20 }
    }

    // Info, settings, sleep and power buttons, bottom-right
    Row {
        id: bottomRow
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: 96; bottomMargin: 60 }
        spacing: 24
        CircleButton {
            icon: "info"
            active: page.infoFocused
            onHovered: page.bottomSel = 0
            onClicked: page.openInfo()
        }
        CircleButton {
            icon: "settings"
            active: page.settingsFocused
            onHovered: page.bottomSel = 1
            onClicked: page.openSettings()
        }
        CircleButton {
            icon: "bedtime"
            visible: page.sleepButton
            active: page.sleepFocused
            onHovered: page.bottomSel = 2
            onClicked: page.power("sleep")
        }
        CircleButton {
            icon: "power_settings_new"
            active: page.powerFocused
            onHovered: page.bottomSel = 3
            onClicked: page.openPower()
        }
    }

    // Only while something is happening (e.g. "Starting Jellyfin…")
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        visible: page.status !== ""
        text: page.status
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }

    // Power popup
    Rectangle {
        anchors.fill: parent
        visible: page.powerOpen
        color: "#b0000000"
        MouseArea { anchors.fill: parent; onClicked: page.powerOpen = false }

        Rectangle {
            anchors.centerIn: parent
            width: 720; height: powerCol.implicitHeight + 64
            radius: 28
            color: Theme.bgTop
            border.color: Theme.border
            MouseArea { anchors.fill: parent }   // swallow clicks inside the box
            Column {
                id: powerCol
                anchors { fill: parent; margins: 32 }
                spacing: 12
                Text {
                    text: "Power"
                    color: Theme.text
                    font { family: Theme.font; pixelSize: 32; weight: Font.Medium }
                    bottomPadding: 12
                }
                Repeater {
                    model: page.powerItems
                    delegate: MenuRow {
                        required property var modelData
                        required property int index
                        width: powerCol.width
                        icon: modelData.icon
                        title: modelData.title
                        active: page.powerSelected === index
                        onClicked: { page.powerSelected = index; page.powerActivate(); }
                    }
                }
            }
        }
    }
}
