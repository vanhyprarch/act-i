// Act I — on-screen keyboard for the menu's text fields, driven by arrows + Enter
// (controller through bin/act1-pad, remote or keyboard). The page owning the field
// forwards its keys to handleKey() while the keyboard is open. A controller's left
// button arrives as Delete (erase) and its top button as Insert (space).
// "#+=" switches the letters to symbols: with them every printable ASCII
// character can be typed (ready for a Wi-Fi password). Shift (left of Space) works
// like a phone's: once = the next letter in upper case, twice = caps lock until it
// is pressed again.
import QtQuick

Rectangle {
    id: osk
    property string text: ""
    signal edited(string text)
    signal done()                    // "Done" key
    signal closed()                  // Esc / Back

    // 10 columns per row; the last row: Caps (col 0), Space (1-3), #+= (4-5), Delete (6-7), Done (8-9)
    property bool symbols: false
    property int shift: 0            // 0 off, 1 next letter only, 2 caps lock
    readonly property bool upper: shift > 0
    readonly property var letterRows: [
        "1234567890".split(""),
        "qwertyuiop".split(""),
        "asdfghjkl-".split(""),
        "zxcvbnm.'_".split(""),
    ]
    readonly property var symbolRows: [            // with - and . above: all of ASCII
        "1234567890".split(""),
        "!@#$%^&*()".split(""),
        "~`+=[]{}\\|".split(""),
        ";:\",<>/?'_".split(""),
    ]
    readonly property var rowsOfKeys: symbols ? symbolRows
        : upper ? letterRows.map(r => r.map(c => c.toUpperCase())) : letterRows
    readonly property var specials: [
        { key: "shift",   label: "",       icon: shift === 2 ? "shift_lock" : "shift", span: 1, from: 0 },
        { key: "space",   label: "Space",  icon: "space_bar", span: 3, from: 1 },
        { key: "symbols", label: symbols ? "abc" : "#+=", icon: "", span: 2, from: 4 },
        { key: "delete",  label: "Delete", icon: "backspace", span: 2, from: 6 },
        { key: "done",    label: "Done",   icon: "check",     span: 2, from: 8 },
    ]
    property int row: 1
    property int col: 0
    property int lastCol: 0          // column to go back to when leaving the last row
    property bool typedDirectly: false   // a real keyboard typed last: its Enter means Done

    readonly property int unit: 88
    readonly property int gap: 10

    function reset() { row = 1; col = 0; lastCol = 0; symbols = false; shift = 0; typedDirectly = false; }
    function special(c) { return specials.findIndex(s => c >= s.from && c < s.from + s.span); }

    function press() {
        if (row < rowsOfKeys.length) {
            edited(text + rowsOfKeys[row][col]);
            if (shift === 1 && !symbols) shift = 0;
        }
        else {
            const s = specials[col].key;
            if (s === "space") edited(text + " ");
            else if (s === "symbols") symbols = !symbols;
            else if (s === "shift") shift = (shift + 1) % 3;
            else if (s === "delete") edited(text.slice(0, -1));
            else done();
        }
    }

    // true when the key was used
    function handleKey(event) {
        const k = event.key, last = rowsOfKeys.length;
        if (!Prefs.osk) {                    // keyboard on screen turned off: a real keyboard only
            if (k === Qt.Key_Return || k === Qt.Key_Enter) done();
            else if (k === Qt.Key_Escape) closed();
            else if (k === Qt.Key_Backspace || k === Qt.Key_Delete) edited(text.slice(0, -1));
            else if (event.text && event.text.length === 1 && event.text >= " ") edited(text + event.text);
            else return false;
            return true;
        }
        if (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down)
            typedDirectly = false;
        if (k === Qt.Key_Left) {
            col = Math.max(0, col - 1);
        } else if (k === Qt.Key_Right) {
            col = Math.min(row < last ? 9 : specials.length - 1, col + 1);
        } else if (k === Qt.Key_Up) {
            if (row === last) { row = last - 1; col = specials[col].from <= lastCol
                                && lastCol < specials[col].from + specials[col].span ? lastCol : specials[col].from; }
            else row = Math.max(0, row - 1);
        } else if (k === Qt.Key_Down) {
            if (row < last - 1) row++;
            else if (row === last - 1) { lastCol = col; row = last; col = special(col); }
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (typedDirectly) done(); else press();
        } else if (k === Qt.Key_Escape) {
            closed();
        } else if (k === Qt.Key_Backspace || k === Qt.Key_Delete) {
            edited(text.slice(0, -1));
        } else if (k === Qt.Key_Insert) {
            edited(text + " ");
        } else if (event.text && event.text.length === 1 && event.text >= " ") {
            edited(text + event.text);           // a real keyboard still types
            typedDirectly = true;
        } else {
            return false;
        }
        return true;
    }

    width: 10 * unit + 9 * gap + 64
    height: keys.implicitHeight + hint.implicitHeight + 76
    radius: 28
    color: Theme.card
    border.width: 1
    border.color: Theme.border

    Column {
        id: keys
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 32 }
        spacing: osk.gap
        Repeater {
            model: osk.rowsOfKeys
            delegate: Row {
                id: keyRow
                required property var modelData
                required property int index
                spacing: osk.gap
                Repeater {
                    model: keyRow.modelData
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property bool active: osk.row === keyRow.index && osk.col === index
                        width: osk.unit; height: 68; radius: 14
                        color: active ? Theme.cardActive : "#161a23"
                        border.width: active ? 3 : 1
                        border.color: active ? Theme.accent : Theme.border
                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData
                            color: parent.active ? Theme.text : Theme.textDim
                            font { family: Theme.font; pixelSize: 28 }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { osk.row = keyRow.index; osk.col = parent.index; osk.press(); }
                        }
                    }
                }
            }
        }
        Row {
            spacing: osk.gap
            Repeater {
                model: osk.specials
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool active: osk.row === osk.rowsOfKeys.length && osk.col === index
                    width: modelData.span * osk.unit + (modelData.span - 1) * osk.gap
                    height: 68; radius: 14
                    color: active ? Theme.cardActive : "#161a23"
                    border.width: active ? 3 : 1
                    border.color: active ? Theme.accent : Theme.border
                    Row {
                        anchors.centerIn: parent
                        spacing: 10
                        Text {
                            visible: modelData.icon !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.icon
                            color: modelData.key === "shift" && osk.upper ? Theme.accent
                                   : active ? Theme.text : Theme.textDim
                            font { family: Theme.icons; pixelSize: 30 }
                        }
                        Text {
                            visible: modelData.label !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            color: active ? Theme.text : Theme.textDim
                            font { family: Theme.font; pixelSize: 24 }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: { osk.row = osk.rowsOfKeys.length; osk.col = parent.index; osk.press(); }
                    }
                }
            }
        }
    }

    Text {
        id: hint
        anchors { horizontalCenter: parent.horizontalCenter; top: keys.bottom; topMargin: 20 }
        text: "Enter to type   ·   left button: delete   ·   top button: space   ·   Esc to close"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 20 }
    }
}
