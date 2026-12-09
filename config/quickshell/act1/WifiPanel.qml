// Act I — Settings → Device Settings → Network → Wi-Fi (shown inside NetworkPage):
// Wi-Fi on/off, the network in use, the networks around, Other Network… (hidden),
// password typed with the on-screen keyboard (dots unless "Show Password").
// bin/act1-network wifi … does the work; the password goes to it on stdin.
import QtQuick
import Quickshell.Io

Item {
    id: panel
    signal back()
    signal openIpv4(var dev)        // IPv4 settings of the Wi-Fi interface (NetworkPage)

    property var status: ({ device: "", radio: true, current: null, networks: [] })
    property string mode: "list"    // list | network | password | hidden
    property var target: null       // network being joined / looked at
    property int cursor: 0
    property string ssidText: ""    // Other Network…: its name
    property string password: ""
    property bool showPassword: false
    property string editing: ""     // "ssid" | "password" while the keyboard is open
    property bool busy: false
    property string message: ""
    property bool wrong: false      // last try: wrong password

    function bars(sig) {
        return sig >= 75 ? "network_wifi" : sig >= 50 ? "network_wifi_3_bar"
             : sig >= 25 ? "network_wifi_2_bar" : "network_wifi_1_bar";
    }
    function secText(n) {
        if (n.enterprise) return "Not supported (company network)";
        return (n.saved ? "Saved · " : "") + (n.secure ? "Secured" : "Open");
    }
    function dots(s) { return s.replace(/./g, "•"); }

    readonly property var rows: {
        const r = [];
        if (mode === "list") {
            r.push({ kind: "radio", icon: status.radio ? "wifi" : "wifi_off", title: "Wi-Fi",
                     subtitle: status.radio ? "On" : "Off", trailing: status.radio ? "toggle_on" : "toggle_off" });
            if (!status.radio) return r;
            const cur = status.current;
            if (cur) {
                r.push({ kind: "header", title: "Connected" });
                r.push({ kind: "current", icon: bars(cur.signal), title: cur.ssid,
                         subtitle: "Connected · " + cur.ip, trailing: "chevron_right" });
            }
            r.push({ kind: "header", title: "Networks" });
            for (const n of status.networks) {
                if (cur && n.ssid === cur.ssid) continue;
                r.push({ kind: "net", icon: bars(n.signal), title: n.ssid, subtitle: secText(n),
                         trailing: n.secure ? "lock" : "", net: n, enabled: !n.enterprise });
            }
            if (!status.networks.length)
                r.push({ kind: "note", title: "Looking for networks…" });
            r.push({ kind: "other", icon: "add", title: "Other Network…",
                     subtitle: "A network that does not show its name" });
        } else if (mode === "network") {
            r.push({ kind: "ipv4", icon: "lan", title: "IPv4 Settings",
                     subtitle: "Automatic (DHCP) or manual address", trailing: "chevron_right" });
            r.push({ kind: "forget", icon: "delete", title: "Forget This Network",
                     subtitle: "Disconnect; the password must be typed again next time", trailing: "" });
        } else {
            if (mode === "hidden")
                r.push({ kind: "field", key: "ssid", icon: "wifi", title: "Network Name",
                         value: editing === "ssid" ? ssidText + "▏" : (ssidText || "—") });
            const pw = showPassword ? password : dots(password);
            r.push({ kind: "field", key: "password", icon: "password", title: "Password",
                     value: editing === "password" ? pw + "▏"
                            : (password ? pw : (mode === "hidden" ? "(none: open network)" : "—")) });
            r.push({ kind: "show", icon: showPassword ? "visibility" : "visibility_off", title: "Show Password",
                     subtitle: "Anyone looking at the TV can read it",
                     trailing: showPassword ? "toggle_on" : "toggle_off" });
            const ready = mode === "hidden" ? ssidText.trim() !== "" : password.length >= 8;
            r.push({ kind: "connect", icon: "check", title: "Connect",
                     subtitle: mode === "password" && password.length < 8 ? "At least 8 characters"
                               : "Join " + (mode === "hidden" ? (ssidText || "the network") : target.ssid),
                     enabled: ready && !busy });
        }
        return r;
    }
    readonly property var selectable: rows.map((r, i) => (r.kind === "header" || r.kind === "note"
                                                          || r.enabled === false) ? -1 : i).filter(i => i >= 0)
    readonly property int selectedRow: selectable.length ? selectable[Math.min(cursor, selectable.length - 1)] : -1
    onSelectedRowChanged: if (selectedRow >= 0) {     // keep the section title above on screen too
        if (rows[selectedRow - 1] && rows[selectedRow - 1].kind === "header")
            list.positionViewAtIndex(selectedRow - 1, ListView.Contain);
        list.positionViewAtIndex(selectedRow, ListView.Contain);
    }

    function open() { mode = "list"; cursor = 0; message = ""; editing = ""; refresh(); rescanProc.running = true; }
    function refresh() { if (!statusProc.running) statusProc.running = true; }

    function startJoin(n) {
        target = n; password = ""; showPassword = false; wrong = false; message = "";
        if (!n.secure || n.saved) { connect(); return; }      // open or saved: no password to ask
        mode = "password"; cursor = 0; editing = "password"; osk.reset();
    }
    function connect() {
        busy = true; wrong = false;
        message = "Connecting to " + (mode === "hidden" ? ssidText : target.ssid) + "…";
        connectProc.command = ["act1-network", "wifi", "connect",
                               mode === "hidden" ? ssidText.trim() : target.ssid].concat(mode === "hidden" ? ["hidden"] : []);
        connectProc.running = true;
    }
    function activate() {
        const r = rows[selectedRow];
        if (!r || busy) return;
        if (r.kind === "radio") { radioProc.command = ["act1-network", "wifi", "radio", status.radio ? "off" : "on"]; radioProc.running = true; }
        else if (r.kind === "current") { target = status.current; mode = "network"; cursor = 0; }
        else if (r.kind === "net") startJoin(r.net);
        else if (r.kind === "other") { mode = "hidden"; ssidText = ""; password = ""; showPassword = false;
                                       cursor = 0; editing = "ssid"; osk.reset(); message = ""; }
        else if (r.kind === "ipv4") panel.openIpv4({ device: status.device, name: "Wi-Fi", editable: true });
        else if (r.kind === "forget") { forgetProc.command = ["act1-network", "wifi", "forget", target.ssid]; forgetProc.running = true; }
        else if (r.kind === "field") { editing = r.key; osk.reset(); }
        else if (r.kind === "show") showPassword = !showPassword;
        else if (r.kind === "connect" && r.enabled) connect();
    }

    // NetworkPage forwards its keys here while the panel is shown
    function handleKey(event) {
        const k = event.key;
        if (editing) return osk.handleKey(event);
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(selectable.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activate();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
            if (busy) return true;
            if (mode === "list") panel.back();
            else { mode = "list"; cursor = 0; message = ""; refresh(); }
        } else return false;
        return true;
    }

    Process {
        id: statusProc
        command: ["act1-network", "wifi", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                // the list is re-sorted by signal: keep the cursor on the same network
                const sel = panel.rows[panel.selectedRow];
                const key = sel ? sel.kind + ":" + sel.title : "";
                try { panel.status = JSON.parse(text); } catch (e) { return; }
                const i = panel.rows.findIndex(r => r.kind + ":" + r.title === key);
                const c = panel.selectable.indexOf(i);
                if (c >= 0) panel.cursor = c;
            }
        }
    }
    Process { id: rescanProc; command: ["act1-network", "wifi", "rescan"]; onExited: panel.refresh() }
    Process { id: radioProc; onExited: { panel.refresh(); panel.cursor = 0; } }
    Process {
        id: forgetProc
        onExited: { panel.mode = "list"; panel.cursor = 0; panel.message = "Network forgotten"; panel.refresh(); }
    }
    Process {
        id: connectProc
        stdinEnabled: true
        onStarted: { write(panel.password + "\n"); }
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("done ")) {
                    panel.message = "Connected · " + line.slice(5);
                    panel.mode = "list"; panel.cursor = 0; panel.password = "";
                } else if (line === "error wrong-password") {
                    panel.wrong = true;
                    panel.message = "Wrong password";
                    if (panel.mode === "list") {               // a saved one that no longer works
                        panel.mode = "password"; panel.password = "";
                    }
                    panel.cursor = 0; panel.editing = "password"; osk.reset();
                } else if (line.startsWith("error ")) {
                    panel.message = line.slice(6).charAt(0).toUpperCase() + line.slice(7);
                }
            }
        }
        onExited: { panel.busy = false; stdinEnabled = true; panel.refresh(); }
    }
    Timer { interval: 4000; repeat: true; running: panel.visible && !panel.busy && panel.mode === "list"
            onTriggered: panel.refresh() }
    Timer { interval: 20000; repeat: true; running: panel.visible && panel.mode === "list"
            onTriggered: rescanProc.running = true }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 160 }
        text: panel.mode === "list" ? "Wi-Fi" : panel.mode === "hidden" ? "Other Network"
              : (panel.target ? panel.target.ssid : "")
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        anchors { right: list.right; baseline: heading.baseline }
        text: panel.message
        color: panel.wrong || panel.message.startsWith("Could") ? Theme.warn : Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    ListView {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 32
                  bottom: osk.visible ? osk.top : hints.top; bottomMargin: 20 }
        width: 1000
        spacing: 10
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: panel.rows
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: list.width
            height: modelData.kind === "header" ? 56 : modelData.kind === "note" ? 56 : 80
            header: modelData.kind === "header"
            icon: modelData.icon || ""
            title: modelData.title
            subtitle: modelData.subtitle || ""
            trailing: modelData.kind === "field" ? modelData.value : (modelData.trailing || "")
            trailingIcon: modelData.kind !== "field"
            trailingColor: modelData.kind === "field" && panel.editing === modelData.key ? Theme.accent
                           : (modelData.trailing === "toggle_on") ? Theme.ok : Theme.textDim
            opacity: modelData.enabled === false ? 0.5 : 1
            active: panel.selectedRow === index && !panel.editing
            onClicked: { const c = panel.selectable.indexOf(index); if (c >= 0) { panel.cursor = c; panel.activate(); } }
        }
    }

    OnScreenKeyboard {
        id: osk
        visible: panel.editing !== "" && Prefs.osk
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        text: panel.editing === "ssid" ? panel.ssidText : panel.password
        onEdited: t => {
            if (panel.editing === "ssid") panel.ssidText = t.slice(0, 32);
            else panel.password = t.slice(0, 63);
            panel.wrong = false;
        }
        onDone: {
            const was = panel.editing;
            panel.editing = "";
            if (was === "ssid") { panel.cursor = 1; panel.editing = "password"; osk.reset(); }
            else panel.cursor = panel.selectable.length - 1;          // Connect
        }
        onClosed: panel.editing = ""
    }

    Column {
        id: hints
        visible: !osk.visible
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        width: 1000
        spacing: 16
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: panel.mode === "list" ? "Saved networks join again by themselves. With a cable too, the cable is used."
                  : panel.mode === "network" ? "The password stays saved on this box until you forget the network."
                  : "Home networks: open, WPA2 or WPA3. The password is saved on this box only."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: panel.editing ? "Type with the keyboard   ·   Enter to keep   ·   Esc to cancel"
                  : "↑  ↓  to select   ·   Enter to " + (panel.mode === "list" ? "join" : "change") + "   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
