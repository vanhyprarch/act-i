// Act I — Bluetooth: any device (controllers first): search, pair (+trust +connect),
// connect, disconnect, forget. Talks to BlueZ through Quickshell.Bluetooth; BlueZ
// picks the adapter (the default one searches and pairs). Bluetooth Interfaces:
// turn adapters on/off (bin/act1-bt-iface). Bluetooth Power Saving: allow or refuse
// devices' power-saving (sniff) mode (bin/act1-bt-power).
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    readonly property var adapter: Bluetooth.defaultAdapter
    property var rows: []            // flattened list: actions, headers, devices
    property int selected: 0
    property var pendingPair: ({})   // address -> true while we pair a device
    property bool ifaceMode: false   // the Bluetooth Interfaces list
    property var ifaces: []          // from act1-bt-iface list
    property int ifaceSelected: 0
    property bool ifaceBusy: false
    property string powerSaving: "on"    // from act1-bt-power get
    property string message: ""

    // Popup with actions for a paired device
    property var menuDevice: null
    property int menuSelected: 0
    readonly property var menuItems: menuDevice ? [
        { key: "toggle", title: menuDevice.connected ? "Disconnect" : "Connect",
          icon: menuDevice.connected ? "link_off" : "link" },
        { key: "forget", title: "Forget this device", icon: "delete" },
        { key: "cancel", title: "Cancel", icon: "close" }
    ] : []

    function deviceLabel(d) {
        return d.name && d.name !== "" ? d.name : d.address;
    }
    function isNamed(d) {
        // Unnamed discoveries (just a MAC) are mostly noise: hide them.
        return d.name && d.name !== "" && d.name.replace(/[-:]/g, "") !== d.address.replace(/:/g, "");
    }
    function deviceIcon(d) {
        const i = d.icon || "";
        return i === "input-gaming" ? "sports_esports" : i === "input-keyboard" ? "keyboard"
             : i === "input-mouse" ? "mouse" : i === "input-tablet" ? "stylus"
             : i.startsWith("audio") ? "headphones" : i === "phone" ? "smartphone" : "bluetooth";
    }
    function ifaceSummary() {
        if (!ifaces.length) return "No Bluetooth adapter found";
        return ifaces.map(a => a.name + (a.on ? " on" : " off")).join("   ·   ");
    }
    function stateText(d) {
        if (d.pairing || page.pendingPair[d.address]) return "Pairing…";
        const s = BluetoothDeviceState.toString(d.state);
        if (d.connected) return d.batteryAvailable ? `Connected · battery ${Math.round(d.battery * 100)}%` : "Connected";
        if (s === "Connecting") return "Connecting…";
        return d.paired ? "Not connected" : "Select to pair";
    }

    function rebuild() {
        const keep = rows.length > 0 && rows[selected] ? rows[selected].id : "";
        const out = [];
        const scanning = adapter && adapter.discovering;
        out.push({ kind: "action", id: "ifaces", icon: "settings_bluetooth", title: "Bluetooth Interfaces",
                   subtitle: ifaceSummary() });
        out.push({ kind: "action", id: "power", icon: "battery_saver", title: "Bluetooth Power Saving",
                   subtitle: powerSaving === "on" ? "On" : "Off · devices stay fully connected",
                   trailing: powerSaving === "on" ? "toggle_on" : "toggle_off" });
        out.push({ kind: "action", id: "scan", icon: scanning ? "bluetooth_searching" : "search",
                   title: scanning ? "Searching…" : "Search",
                   subtitle: scanning ? "Put the device in pairing mode · Enter to stop"
                                      : "Put the device in pairing mode first" });
        const devs = Bluetooth.devices.values;        // every adapter's devices
        const paired = devs.filter(d => d.paired || d.bonded);
        // Game controllers first, then everything else that has a name.
        const avail = devs.filter(d => !(d.paired || d.bonded) && isNamed(d))
                          .sort((a, b) => (b.icon === "input-gaming") - (a.icon === "input-gaming"));
        out.push({ kind: "header", id: "h-paired", title: "Paired" });
        if (paired.length === 0) out.push({ kind: "note", id: "n-paired", title: "No paired devices yet" });
        for (const d of paired) out.push({ kind: "device", id: d.address, dev: d });
        out.push({ kind: "header", id: "h-avail", title: "Available" });
        if (avail.length === 0)
            out.push({ kind: "note", id: "n-avail", title: scanning ? "Looking for devices…" : "Start a search to find devices" });
        for (const d of avail) out.push({ kind: "device", id: d.address, dev: d });
        rows = out;
        const i = out.findIndex(r => r.id === keep);
        selected = i >= 0 ? i : Math.min(selected, out.length - 1);
        if (!selectable(selected)) move(1);
    }
    function selectable(i) { return rows[i] && (rows[i].kind === "action" || rows[i].kind === "device"); }
    function move(dir) {
        let i = selected;
        do { i += dir; } while (i >= 0 && i < rows.length && !selectable(i));
        if (i >= 0 && i < rows.length) selected = i;
    }

    function activate() {
        const r = rows[selected];
        if (r && r.kind === "action" && r.id === "ifaces") {
            ifaceMode = true; ifaceSelected = 0; ifaceProc.running = true;
            return;
        }
        if (r && r.kind === "action" && r.id === "power") {
            if (powerSetProc.running) return;
            const want = powerSaving === "on" ? "off" : "on";
            powerSetProc.command = ["sudo", "-n", Quickshell.env("HOME") + "/act1/bin/act1-bt-power", "set", want];
            powerSetProc.running = true;
            return;
        }
        if (!r || !adapter) return;
        if (r.kind === "action" && r.id === "scan") {
            if (!adapter.enabled) adapter.enabled = true;
            adapter.discovering = !adapter.discovering;
            if (adapter.discovering) scanTimeout.restart();
        } else if (r.kind === "device") {
            const d = r.dev;
            if (d.paired || d.bonded) {
                menuDevice = d; menuSelected = 0;
            } else {
                const p = Object.assign({}, pendingPair); p[d.address] = true; pendingPair = p;
                message = `Pairing with ${deviceLabel(d)}…`;
                d.pair();
            }
        }
        rebuild();
    }
    function menuActivate() {
        const d = menuDevice, k = menuItems[menuSelected].key;
        if (k === "toggle") { if (d.connected) d.disconnect(); else d.connect(); }
        else if (k === "forget") { message = `${deviceLabel(d)} forgotten`; d.forget(); }
        menuDevice = null;
        rebuild();
    }

    // After a successful pairing: trust (auto-reconnect) and connect.
    function finishPairing() {
        const devs = Bluetooth.devices.values;
        let changed = false;
        const p = Object.assign({}, pendingPair);
        for (const addr in p) {
            const d = devs.find(x => x.address === addr);
            if (!d) { delete p[addr]; delete pairAge[addr]; changed = true; continue; }
            if (d.paired || d.bonded) {
                d.trusted = true;
                // Right after pairing the link is still up for SDP, so the device
                // reads "connected" and d.connect() is refused by Quickshell; BlueZ
                // then drops the link and the pad reconnects ~8 s later. Ask BlueZ
                // for the gamepad (HID) channels on the link that is already up.
                Quickshell.execDetached(["act1-bt-connect", addr]);
                message = `${deviceLabel(d)} paired, connecting…`;
                watchConnect[addr] = { start: Date.now(), last: Date.now(), tries: 1 };
                delete p[addr]; delete pairAge[addr]; changed = true;
            } else if (!d.pairing && pairAge[addr] && Date.now() - pairAge[addr] > 30000) {
                message = `Pairing with ${deviceLabel(d)} failed — try again`;
                delete p[addr]; delete pairAge[addr]; changed = true;
            }
        }
        for (const addr in p) if (!pairAge[addr]) pairAge[addr] = Date.now();
        if (changed) pendingPair = p;

        // For 25 s after pairing, reconnect if the link drops: some adapters
        // (UM870's RTL8761 stick) lose the first connect() while the SDP link
        // is torn down, and the controller then just sits in the Paired list.
        for (const addr in watchConnect) {
            const w = watchConnect[addr];
            const d = devs.find(x => x.address === addr);
            const now = Date.now();
            if (!d || now - w.start > 25000) {
                if (d && !d.connected) message = `${deviceLabel(d)} paired — select it and choose Connect`;
                delete watchConnect[addr]; continue;
            }
            const connecting = BluetoothDeviceState.toString(d.state) === "Connecting";
            if (d.connected && now - w.last > 10000) {          // stayed up: done
                message = `${deviceLabel(d)} connected`;
                delete watchConnect[addr];
            } else if (!d.connected && !connecting && now - w.last > 4000 && w.tries < 4) {
                w.tries += 1; w.last = now;                     // link dropped: try again
                d.connect();
            }
        }
    }
    property var pairAge: ({})
    property var watchConnect: ({})   // address -> { start, last, tries } after pairing

    onVisibleChanged: {
        if (visible) { message = ""; ifaceMode = false; ifaceProc.running = true; powerProc.running = true; rebuild(); }
        else if (adapter && adapter.discovering) adapter.discovering = false;
    }
    Timer { interval: 700; running: page.visible; repeat: true
            onTriggered: { page.finishPairing(); page.rebuild(); } }
    Timer { id: scanTimeout; interval: 60000
            onTriggered: if (page.adapter) page.adapter.discovering = false }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space;
        const esc = k === Qt.Key_Escape || k === Qt.Key_Backspace;
        if (ifaceMode) {
            if (k === Qt.Key_Up) ifaceSelected = Math.max(0, ifaceSelected - 1);
            else if (k === Qt.Key_Down) ifaceSelected = Math.min(ifaces.length - 1, ifaceSelected + 1);
            else if (enter) toggleIface();
            else if (esc) { ifaceMode = false; rebuild(); }
            else return;
        } else if (menuDevice) {
            if (k === Qt.Key_Up) menuSelected = Math.max(0, menuSelected - 1);
            else if (k === Qt.Key_Down) menuSelected = Math.min(menuItems.length - 1, menuSelected + 1);
            else if (enter) menuActivate();
            else if (esc) menuDevice = null;
            else return;
        } else {
            if (k === Qt.Key_Up) move(-1);
            else if (k === Qt.Key_Down) move(1);
            else if (enter) activate();
            else if (esc) page.back();
            else return;
        }
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 160 }
        text: page.ifaceMode ? "Bluetooth Interfaces" : "Bluetooth"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        visible: !page.ifaceMode
        text: !page.adapter ? "No Bluetooth adapter"
            : (page.adapter.enabled ? page.adapter.name : "Bluetooth is off")
        color: page.adapter && page.adapter.enabled ? Theme.textMuted : Theme.warn
        font { family: Theme.font; pixelSize: 20 }
    }

    ListView {
        id: list
        visible: !page.ifaceMode
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 32
                  bottom: powerNote.visible ? powerNote.top : hint.top; bottomMargin: 40 }
        width: 1000
        clip: true
        spacing: 12
        model: page.rows
        currentIndex: page.selected
        highlightMoveDuration: 150
        preferredHighlightBegin: 120; preferredHighlightEnd: height - 120
        highlightRangeMode: ListView.ApplyRange
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: list.width
            header: modelData.kind === "header"
            active: page.selected === index && !page.menuDevice
            icon: modelData.kind === "device"
                  ? page.deviceIcon(modelData.dev)
                  : (modelData.icon || "")
            title: modelData.kind === "device" ? page.deviceLabel(modelData.dev) : modelData.title
            subtitle: modelData.kind === "device" ? page.stateText(modelData.dev) : (modelData.subtitle || "")
            trailing: modelData.kind === "device" ? (modelData.dev.connected ? "check_circle" : "")
                                                  : (modelData.trailing || "")
            trailingIcon: true
            trailingColor: modelData.trailing === "toggle_off" ? Theme.textMuted : Theme.ok
            opacity: modelData.kind === "note" ? 0.6 : 1
            onClicked: if (page.selectable(index)) { page.selected = index; page.activate(); }
        }
    }

    // explanation under the list while Bluetooth Power Saving is selected
    Text {
        id: powerNote
        visible: !page.ifaceMode && !page.menuDevice && (page.rows[page.selected] || {}).id === "power"
        anchors { horizontalCenter: parent.horizontalCenter; bottom: hint.top; bottomMargin: 16 }
        width: 1000
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: "Off: connected devices never switch to Bluetooth's power-saving mode. Try it if a controller "
              + "or another device disconnects a few seconds after connecting; devices left on unused drain "
              + "their battery a little faster. Takes effect the next time a device connects."
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }
    Text {
        id: hint
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: page.message !== "" && !page.ifaceMode ? page.message
            : "↑  ↓  to select   ·   Enter to " + (page.ifaceMode || powerNote.visible ? "turn on or off" : "choose")
              + "   ·   Esc to go back"
        color: page.message !== "" ? Theme.textDim : Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }

    // Bluetooth Interfaces: the adapters, each on/off
    function toggleIface() {
        const a = ifaces[ifaceSelected];
        if (!a || ifaceBusy) return;
        ifaceBusy = true;
        ifaceSetProc.command = ["sudo", "-n", Quickshell.env("HOME") + "/act1/bin/act1-bt-iface", "set", a.id, a.on ? "off" : "on"];
        ifaceSetProc.running = true;
    }
    Process {
        id: ifaceProc
        command: ["act1-bt-iface", "list"]
        stdout: StdioCollector { onStreamFinished: { try { page.ifaces = JSON.parse(text); } catch (e) {} page.rebuild(); } }
    }
    Process {
        id: powerProc
        command: ["act1-bt-power", "get"]
        stdout: StdioCollector { onStreamFinished: { page.powerSaving = text.trim() === "off" ? "off" : "on"; page.rebuild(); } }
    }
    Process {
        id: powerSetProc
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: code => {
            if (code === 0) page.message = "";
            powerProc.running = true;
        }
    }
    Process {
        id: ifaceSetProc
        onExited: { page.ifaceBusy = false; ifaceProc.running = true; }
    }
    Column {
        visible: page.ifaceMode
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 32 }
        width: 1000
        spacing: 12
        Repeater {
            model: page.ifaces
            delegate: MenuRow {
                required property var modelData
                required property int index
                width: parent.width
                icon: modelData.builtin ? "memory" : "usb"
                title: modelData.name
                subtitle: (modelData.builtin ? "Built-in" : "USB adapter")
                          + (modelData.on ? (modelData.hci ? " · " + modelData.hci : "") : " · Off")
                trailing: modelData.on ? "toggle_on" : "toggle_off"
                trailingIcon: true
                trailingColor: modelData.on ? Theme.ok : Theme.textMuted
                active: page.ifaceSelected === index
                onClicked: { page.ifaceSelected = index; page.toggleIface(); }
            }
        }
        Text {
            visible: page.ifaces.length === 0
            text: "No Bluetooth adapter found"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }

    // Device actions popup
    Rectangle {
        anchors.fill: parent
        visible: page.menuDevice !== null
        color: "#b0000000"
        MouseArea { anchors.fill: parent; onClicked: page.menuDevice = null }

        Rectangle {
            anchors.centerIn: parent
            width: 720; height: popupCol.implicitHeight + 64
            radius: 28
            color: Theme.bgTop
            border.color: Theme.border
            Column {
                id: popupCol
                anchors { fill: parent; margins: 32 }
                spacing: 12
                Text {
                    text: page.menuDevice ? page.deviceLabel(page.menuDevice) : ""
                    color: Theme.text
                    font { family: Theme.font; pixelSize: 32; weight: Font.Medium }
                    bottomPadding: 12
                }
                Repeater {
                    model: page.menuItems
                    delegate: MenuRow {
                        required property var modelData
                        required property int index
                        width: popupCol.width
                        icon: modelData.icon
                        title: modelData.title
                        active: page.menuSelected === index
                        onClicked: { page.menuSelected = index; page.menuActivate(); }
                    }
                }
            }
        }
    }
}
