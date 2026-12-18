// Act I — Settings → Apps: hide pre-installed apps from the home screen, remove
// or update the apps added from Flathub (bin/act1-apps). Pre-installed apps are
// only hidden, never removed or updated here (they change with Act I releases).
import QtQuick
import Quickshell.Io

FocusScope {
    id: page
    signal back()
    signal openPage(string name)          // a page of its own (App HDR)

    property string mode: "main"         // main | reorder | hide | remove | update
    property var order: []               // act1-apps order (reorder mode)
    property int picked: -1              // reorder: index of the app being moved
    property var orderBefore: []         // reorder: to cancel a move
    property int cursor: 0
    property var pre: []                 // act1-apps preinstalled
    property var mine: []                // act1-apps updates (user apps + update flag)
    property bool loading: false
    property string busy: ""             // app id (or "all") being removed / updated
    property int progress: 0
    property string message: ""
    property string confirm: ""          // remove: app id waiting for a second Enter

    readonly property var logoFiles: ({ jellyfin: "logos/jellyfin.svg", plex: "logos/plex.svg", kodi: "logos/kodi.svg",
                                         youtube: "logos/youtube.svg", gaming: "logos/moonlight.svg" })
    readonly property var titles: ({ main: "Apps", reorder: "Reorder App Icons", hide: "Hide Pre-installed Apps",
                                      remove: "Remove Apps", update: "Update Apps" })
    readonly property int pending: mine.filter(a => a.update).length
    readonly property var rows: {
        if (mode === "reorder")
            return order.map((o, i) => ({ key: o.key, icon: "apps", title: o.name,
                                          iconFile: o.icon || Qt.resolvedUrl(logoFiles[o.logo] || ""),
                                          subtitle: picked === i ? "Moving: ↑ ↓ to move, Enter to drop, Esc to cancel"
                                                    : !o.shown ? "Hidden from the home screen"
                                                    : "Position " + (i + 1),
                                          trailing: picked === i ? "swap_vert" : "drag_indicator", ok: picked === i }));
        if (mode === "main")
            return [{ key: "reorder", icon: "swap_vert", title: "Reorder App Icons",
                      subtitle: "Choose the order of the apps on the home screen (Add App stays last)", trailing: "chevron_right" },
                    { key: "hide", icon: "visibility_off", title: "Hide Pre-installed Apps",
                      subtitle: "Choose which of Jellyfin, Plex, Kodi, YouTube and Moonlight are on the home screen", trailing: "chevron_right" },
                    { key: "remove", icon: "delete", title: "Remove Apps",
                      subtitle: "Uninstall apps you added from Flathub", trailing: "chevron_right" },
                    { key: "update", icon: "update", title: "Update Apps",
                      subtitle: "Update apps you added from Flathub", trailing: "chevron_right" },
                    { key: "apphdr", icon: "hdr_on", title: "App Optional HDR",
                      subtitle: "Which apps may switch the TV to HDR", trailing: "chevron_right" },
                    { key: "webapps", icon: "language", title: "Web Apps (Google Chrome)",
                      subtitle: "Streaming services in Google Chrome: Netflix, Prime Video, Disney+, NOW TV", trailing: "chevron_right" }];
        if (mode === "hide")
            return pre.map(p => ({ key: p.key, icon: "apps", title: p.name,
                                   subtitle: p.shown ? "On the home screen" : "Hidden",
                                   trailing: p.shown ? "toggle_on" : "toggle_off", on: p.shown }));
        if (mode === "remove")
            return mine.map(a => ({ key: a.id, icon: "apps", title: a.name, iconFile: a.icon,
                                    subtitle: busy === a.id ? "Removing…"
                                              : confirm === a.id ? "Press Enter again to remove " + a.name
                                              : a.id,
                                    trailing: "delete" }));
        const r = [];
        if (pending)
            r.push({ key: "all", icon: "system_update", title: "Update All",
                     subtitle: busy === "all" ? "Updating… " + progress + "%" : pending + " update(s) available",
                     trailing: "chevron_right" });
        for (const a of mine)
            r.push({ key: a.id, icon: "apps", title: a.name, iconFile: a.icon,
                     subtitle: busy === a.id ? "Updating… " + progress + "%" : a.update ? "Update available" : "Up to date",
                     trailing: a.update ? "download" : "check_circle", ok: !a.update });
        return r;
    }

    function open(m) {
        mode = m; cursor = 0; viewY = 0; confirm = ""; message = ""; picked = -1;
        if (m === "reorder") orderProc.running = true;
        if (m === "hide") { preProc.running = true; }
        if (m === "remove" || m === "update") { loading = true; mine = []; mineProc.running = true; }
    }
    function activate() {
        const r = rows[cursor];
        if (!r || busy) return;
        if (mode === "main") {
            if (r.key === "apphdr" || r.key === "webapps") { returnCursor = cursor; page.openPage(r.key); }
            else open(r.key);
        }
        else if (mode === "hide") {
            showProc.command = ["act1-apps", "show", r.key, r.on ? "off" : "on"];
            showProc.running = true;
        } else if (mode === "remove") {
            if (confirm !== r.key) { confirm = r.key; return; }
            confirm = ""; busy = r.key; message = "Removing " + r.title + "…";
            opProc.command = ["act1-apps", "remove", r.key];
            opProc.running = true;
        } else if (mode === "update") {
            const one = mine.find(a => a.id === r.key);
            if (r.key !== "all" && !(one && one.update)) return;
            busy = r.key; progress = 0; message = "Updating…";
            opProc.command = ["act1-apps", "update", r.key];
            opProc.running = true;
        }
    }
    // reorder: move the picked app one place up / down
    function move(step) {
        const j = picked + step;
        if (j < 0 || j >= order.length) return;
        moveRow(picked, j);
        picked = j; cursor = j;
    }
    // Reorder works on a ListModel: rows move in place (no rebuilt list, so no flash
    // and no jump of the view); `order` follows for saving.
    ListModel { id: orderModel }
    function loadOrder(arr) {
        orderModel.clear();
        for (const o of arr)
            orderModel.append({ key: o.key, name: o.name || o.key, shown: o.shown !== false,
                                iconFile: o.icon || String(Qt.resolvedUrl(logoFiles[o.logo] || "")) });
    }
    function moveRow(from, to) {
        orderModel.move(from, to, 1);
        const o = order.slice();
        const [t] = o.splice(from, 1);
        o.splice(to, 0, t);
        order = o;
    }
    function reorderKey(k) {
        if (picked >= 0) {
            if (k === Qt.Key_Up) move(-1);
            else if (k === Qt.Key_Down) move(1);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                picked = -1;
                setOrderProc.command = ["act1-apps", "set-order"].concat(order.map(o => o.key));
                setOrderProc.running = true;
                message = "Order saved";
            } else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) {
                const key = order[picked].key;           // cancel: back to where it was
                const back = Math.max(0, orderBefore.findIndex(o => o.key === key));
                moveRow(picked, back);
                picked = -1;
                cursor = back;
            } else return false;
            return true;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (!order.length) return true;
            orderBefore = order.slice(); picked = cursor; message = "";
            return true;
        }
        return false;
    }
    function goBack() {
        if (confirm) { confirm = ""; return; }
        if (mode !== "main") open("main");
        else page.back();
    }

    Process {
        id: orderProc
        command: ["act1-apps", "order"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.order = JSON.parse(text); page.loadOrder(page.order); } catch (e) {} }
        }
    }
    Process { id: setOrderProc }
    Process {
        id: preProc
        command: ["act1-apps", "preinstalled"]
        stdout: StdioCollector { onStreamFinished: { try { page.pre = JSON.parse(text); } catch (e) {} } }
    }
    Process { id: showProc; onExited: preProc.running = true }
    Process {
        id: mineProc
        command: ["act1-apps", "updates"]
        stdout: StdioCollector {
            onStreamFinished: { page.loading = false; try { page.mine = JSON.parse(text); } catch (e) {} }
        }
    }
    Process {
        id: opProc
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("progress ")) page.progress = parseInt(line.slice(9));
                else if (line === "done") page.message = page.mode === "remove" ? "Removed" : "Updated";
                else if (line.startsWith("error ")) page.message = "Error: " + line.slice(6);
            }
        }
        onExited: { page.busy = ""; page.loading = true; mineProc.running = true; }
    }

    property int returnCursor: 0          // back from App HDR: land on its row
    onVisibleChanged: if (visible) { open("main"); cursor = returnCursor; returnCursor = 0; }
    onModeChanged: { list.positionViewAtBeginning(); reorderList.positionViewAtBeginning(); }
    // The view only scrolls to keep the selected row on screen. A new rows array
    // (Enter picking an app up, a move, a list refreshed after an action) resets the
    // ListView to the top: put it back exactly where it was (viewY), then scroll
    // only if the selected row went off screen.
    property real viewY: 0
    function follow() {
        if (mode === "reorder") { reorderList.positionViewAtIndex(cursor, ListView.Contain); return; }
        list.positionViewAtIndex(cursor, ListView.Contain); viewY = list.contentY;
    }
    onCursorChanged: { confirm = ""; follow(); }
    onRowsChanged: if (mode !== "reorder") Qt.callLater(() => { list.contentY = viewY; follow(); })

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        if (mode === "reorder" && reorderKey(event.key)) { event.accepted = true; return; }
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
        text: page.titles[page.mode]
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
        id: reorderList
        visible: page.mode === "reorder"
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40
                  bottom: footer.top; bottomMargin: 24 }
        width: 1000
        spacing: 14
        clip: true
        model: orderModel
        boundsBehavior: Flickable.StopAtBounds
        delegate: MenuRow {
            required property int index
            required property string name
            required property string iconFile
            required property bool shown
            width: reorderList.width
            icon: "apps"
            iconSource: iconFile
            title: name
            subtitle: page.picked === index ? "Moving: ↑ ↓ to move, Enter to drop, Esc to cancel"
                      : !shown ? "Hidden from the home screen" : "Position " + (index + 1)
            trailing: page.picked === index ? "swap_vert" : "drag_indicator"
            trailingIcon: true
            trailingColor: page.picked === index ? Theme.ok : Theme.textMuted
            active: page.cursor === index
            onClicked: { page.cursor = index; page.reorderKey(Qt.Key_Return); }
        }
    }

    ListView {
        id: list
        visible: page.mode !== "reorder"
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40
                  bottom: footer.top; bottomMargin: 24 }
        width: 1000
        spacing: 14
        clip: true
        model: page.rows
        boundsBehavior: Flickable.StopAtBounds
        delegate: MenuRow {
            required property var modelData
            required property int index
            width: list.width
            icon: modelData.icon
            iconSource: modelData.iconFile || ""
            title: modelData.title
            subtitle: modelData.subtitle
            trailing: modelData.trailing
            trailingIcon: true
            trailingColor: (modelData.on || modelData.ok) ? Theme.ok
                           : (page.mode === "remove" && page.confirm === modelData.key) ? Theme.warn : Theme.textMuted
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
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: text !== ""
            text: page.mode === "reorder" ? "Enter picks an app up, ↑ ↓ move it, Enter puts it down. Add App always stays last."
                  : page.mode === "hide" ? "Hidden apps stay installed; turn them back on here at any time."
                  : (page.mode === "remove" || page.mode === "update") && page.loading ? "Checking…"
                  : (page.mode === "remove" || page.mode === "update") && !page.mine.length
                    ? "No apps added yet: use Add App on the home screen." : ""
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 20 }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑  ↓  to select   ·   Enter to " + (page.mode === "main" ? "open" : page.mode === "reorder" ? (page.picked >= 0 ? "drop" : "move")
                  : page.mode === "hide" ? "change"
                  : page.mode === "remove" ? "remove" : "update") + "   ·   Esc to go back"
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 22 }
        }
    }
}
