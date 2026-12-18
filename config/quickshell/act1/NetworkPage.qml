// Act I — Settings → Device Settings → Network: the interfaces, then the IPv4
// settings of one of them: Automatic (DHCP) or Manual. Apply restores the previous
// settings by itself if the gateway does not answer afterwards (bin/act1-network).
// Wi-Fi opens WifiPanel (networks, password). Addresses are typed with the
// on-screen keyboard (or a real one).
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()

    property string mode: "list"            // list | ipv4 | wifi
    property string ipv4From: "list"        // where Esc goes back to from ipv4
    property var devices: []
    property var dev: null                   // the interface being edited
    property var current: ({})               // its live IPv4 (from the device)
    property string method: "dhcp"           // dhcp | manual (being edited)
    property var form: ({ ip: "", mask: "", gateway: "", dns1: "", dns2: "" })
    property string savedJson: ""            // to know whether something changed
    property int cursor: 0
    property string editing: ""              // field key being typed into
    property string buffer: ""
    property bool busy: false
    property string message: ""

    readonly property var fieldDefs: [
        { key: "ip", title: "IP Address", icon: "lan" },
        { key: "mask", title: "Subnet Mask", icon: "filter_list" },
        { key: "gateway", title: "Gateway", icon: "router" },
        { key: "dns1", title: "DNS Server", icon: "dns" },
        { key: "dns2", title: "DNS Server 2", icon: "dns", optional: true }
    ]
    readonly property bool changed: JSON.stringify({ m: method, f: form }) !== savedJson
    readonly property var rows: {
        if (mode === "list")
            return devices.map(d => ({ kind: "dev", title: d.name, subtitle: d.status,
                                       icon: d.type === "wifi" ? "wifi" : "settings_ethernet",
                                       trailing: d.editable || d.type === "wifi" ? "chevron_right" : "", dev: d }))
                .concat([{ kind: "header", title: "Remote access" },
                         { kind: "ssh", title: "SSH Server", icon: "terminal",
                           subtitle: ssh.on ? "On · " + ssh.user + "@" + (ssh.addresses[0] || "…") : "Off",
                           trailing: ssh.on ? "toggle_on" : "toggle_off" }]);
        const r = [{ kind: "method", title: "IPv4", icon: "tune",
                     subtitle: method === "dhcp" ? "Settings from the router" : "Fixed settings typed here",
                     value: method === "dhcp" ? "Automatic (DHCP)" : "Manual" }];
        for (const f of fieldDefs) {
            const shown = method === "dhcp"
                ? (f.key === "ip" ? current.ip : f.key === "mask" ? current.mask : f.key === "gateway" ? current.gateway
                   : f.key === "dns1" ? (current.dns || [])[0] : (current.dns || [])[1]) || "—"
                : (editing === f.key ? buffer + "▏" : form[f.key] || (f.optional ? "(optional)" : "—"));
            r.push({ kind: "field", key: f.key, title: f.title, icon: f.icon, value: shown,
                     enabled: method === "manual" });
        }
        r.push({ kind: "apply", title: "Apply", icon: "check",
                 subtitle: changed ? "Use these settings now" : "Nothing changed", enabled: changed && !busy });
        return r;
    }
    readonly property var selectable: rows.map((r, i) => ((r.kind === "field" && !r.enabled) || r.kind === "header") ? -1 : i).filter(i => i >= 0)
    property var ssh: ({ on: false, user: "", addresses: [] })
    readonly property int selectedRow: selectable.length ? selectable[Math.min(cursor, selectable.length - 1)] : -1

    function loadDevices() { devProc.running = true; sshProc.running = true; }
    function openDevice(d, from) {
        if (d.type === "wifi" && from !== "wifi") { mode = "wifi"; wifi.open(); return; }
        if (!d.editable) return;
        ipv4From = from || "list";
        dev = d; mode = "ipv4"; cursor = 0; editing = ""; message = "";
        ipv4Proc.command = ["act1-network", "ipv4", d.device];
        ipv4Proc.running = true;
    }
    function useCurrentAsForm() {
        form = { ip: current.ip || "", mask: current.mask || "", gateway: current.gateway || "",
                 dns1: (current.dns || [])[0] || "", dns2: (current.dns || [])[1] || "" };
    }
    function activate() {
        const r = rows[selectedRow];
        if (!r || busy) return;
        if (r.kind === "dev") openDevice(r.dev);
        else if (r.kind === "ssh") {
            message = ssh.on ? "Turning the SSH server off…" : "Turning the SSH server on…";
            sshSetProc.command = ["act1-network", "ssh", ssh.on ? "off" : "on"];
            sshSetProc.running = true;
        }
        else if (r.kind === "method") {
            method = method === "dhcp" ? "manual" : "dhcp";
            if (method === "manual" && !form.ip) useCurrentAsForm();
        } else if (r.kind === "field") { editing = r.key; buffer = form[r.key] || ""; osk.reset(); osk.row = 0; }
        else if (r.kind === "apply" && r.enabled) apply();
    }
    function apply() {
        const cmd = ["act1-network", "set", dev.device, method];
        if (method === "manual") {
            cmd.push(form.ip, form.mask, form.gateway, form.dns1);
            if (form.dns2) cmd.push(form.dns2);
        }
        busy = true; message = "Applying…";
        setProc.command = cmd;
        setProc.running = true;
    }
    function finishEdit(save) {
        if (save) { const f = Object.assign({}, form); f[editing] = buffer.trim(); form = f; }
        editing = "";
    }

    Process {
        id: sshProc
        command: ["act1-network", "ssh", "status"]
        stdout: StdioCollector { onStreamFinished: { try { page.ssh = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: sshSetProc
        stderr: StdioCollector { onStreamFinished: if (text.trim()) page.message = text.trim() }
        onExited: code => { if (code === 0) page.message = ""; sshProc.running = true; }
    }
    Process {
        id: devProc
        command: ["act1-network", "devices"]
        stdout: StdioCollector { onStreamFinished: { try { page.devices = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: ipv4Proc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    page.current = d.current;
                    page.method = d.profile.method;
                    if (d.profile.method === "manual")
                        page.form = { ip: d.profile.ip, mask: d.profile.mask, gateway: d.profile.gateway,
                                      dns1: d.profile.dns[0] || "", dns2: d.profile.dns[1] || "" };
                    else page.useCurrentAsForm();
                    page.savedJson = JSON.stringify({ m: page.method, f: page.form });
                } catch (e) { page.message = "Cannot read the settings"; }
            }
        }
    }
    Process {
        id: setProc
        stdout: SplitParser {
            onRead: line => {
                if (line === "applying") page.message = "Applying… the connection drops for a moment";
                else if (line === "restoring") page.message = "No answer from the gateway: restoring the previous settings…";
                else if (line.startsWith("done saved")) page.message = "Saved: used when this interface is connected";
                else if (line.startsWith("done ")) page.message = "Connected · " + line.slice(5);
                else if (line.startsWith("error ")) page.message = line.slice(6).charAt(0).toUpperCase() + line.slice(7);
            }
        }
        onExited: {
            page.busy = false;
            ipv4Proc.command = ["act1-network", "ipv4", page.dev.device];
            ipv4Proc.running = true;
            page.loadDevices();
        }
    }

    onVisibleChanged: if (visible) { mode = "list"; cursor = 0; message = ""; editing = ""; loadDevices(); }

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (mode === "wifi") {
            if (wifi.handleKey(event)) event.accepted = true;
            return;
        }
        if (editing) {                       // typing an address (on-screen keyboard or a real one)
            osk.handleKey(event);
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Up) cursor = Math.max(0, cursor - 1);
        else if (k === Qt.Key_Down) cursor = Math.min(selectable.length - 1, cursor + 1);
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) activate();
        else if ((k === Qt.Key_Left || k === Qt.Key_Right) && rows[selectedRow] && rows[selectedRow].kind === "method") activate();
        else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
            if (busy) return;
            if (mode === "ipv4" && ipv4From === "wifi") { mode = "wifi"; wifi.open(); }
            else if (mode === "ipv4") { mode = "list"; cursor = 0; message = ""; loadDevices(); }
            else page.back();
        } else return;
        event.accepted = true;
    }

    WifiPanel {
        id: wifi
        anchors.fill: parent
        visible: page.mode === "wifi"
        onBack: { page.mode = "list"; page.cursor = 0; page.loadDevices(); }
        onOpenIpv4: d => page.openDevice(d, "wifi")
    }

    OnScreenKeyboard {
        id: osk
        visible: page.editing !== "" && page.mode === "ipv4" && Prefs.osk
        z: 2
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 40 }
        text: page.buffer
        onEdited: t => { if (/^[0-9.]*$/.test(t) && t.length <= 15) page.buffer = t; }
        onDone: page.finishEdit(true)
        onClosed: page.finishEdit(false)
    }

    Text {
        id: heading
        visible: page.mode !== "wifi"
        anchors { left: list.left; top: parent.top; topMargin: 160 }
        text: page.mode === "list" ? "Network" : (page.dev ? page.dev.name : "")
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }
    Text {
        visible: page.mode !== "wifi"
        anchors { right: list.right; baseline: heading.baseline }
        text: page.message
        color: page.message.startsWith("No answer") || page.message.startsWith("The ") ? Theme.warn : Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }

    Column {
        id: list
        visible: page.mode !== "wifi"
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 32 }
        width: 1000
        spacing: 10
        Repeater {
            model: page.rows
            delegate: MenuRow {
                required property var modelData
                required property int index
                width: list.width
                height: modelData.kind === "header" ? 64 : page.mode === "list" || modelData.kind !== "field" ? 80 : 64
                header: modelData.kind === "header"
                icon: modelData.icon || ""
                title: modelData.title
                subtitle: modelData.subtitle || ""
                trailing: modelData.kind === "dev" || modelData.kind === "ssh" ? (modelData.trailing || "")
                          : modelData.kind === "method" ? "‹   " + modelData.value + "   ›"
                          : modelData.kind === "field" ? modelData.value : ""
                trailingIcon: modelData.kind === "dev" || modelData.kind === "ssh"
                trailingColor: modelData.trailing === "toggle_on" ? Theme.ok
                               : modelData.kind === "field" && page.editing === modelData.key ? Theme.accent
                               : (modelData.kind === "field" && !modelData.enabled) ? Theme.textMuted : Theme.textDim
                opacity: (modelData.kind === "apply" && !modelData.enabled) ? 0.5 : 1
                active: page.selectedRow === index
                onClicked: { page.cursor = Math.max(0, page.selectable.indexOf(index)); page.activate(); }
            }
        }
    }

    Column {
        visible: page.mode !== "wifi" && !osk.visible
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        width: 1000
        spacing: 16
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: page.mode === "list"
                  ? ((page.rows[page.selectedRow] || {}).kind === "ssh"
                     ? "Lets another computer on your network log in to this box (ssh). Off by default; turning it off keeps sessions already open."
                     : "Wi-Fi networks, and the IPv4 settings of each network interface.")
                  : page.method === "dhcp" ? "Automatic: the router gives the address (shown above)."
                  : "If the gateway does not answer after Apply, the previous settings come back by themselves."
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: page.editing ? "Type the address   ·   Enter to keep   ·   Esc to cancel"
                  : "↑  ↓  to select   ·   Enter to " + ((page.rows[page.selectedRow] || {}).kind === "ssh" ? "turn on or off"
                                 : page.mode === "list" ? "open" : "change") + "   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
