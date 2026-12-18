// Act I — Info (home page, left of Settings): how to get around with a keyboard,
// remote or controller, and how to leave an app that has no way out of its own.
import QtQuick

FocusScope {
    id: page
    signal back()

    readonly property var sections: [
        { icon: "gamepad", title: "Getting around",
          text: "Arrows, or the controller's D-pad or left stick, to move. Enter, or the bottom "
                + "button (A on Xbox, Cross on PlayStation, B on Switch), to select. Esc, or the right "
                + "button (B on Xbox, Circle on PlayStation, A on Switch), to go back." },
        { icon: "close_fullscreen", title: "Closing an app",
          text: "Most apps close with Back (Esc). If one has no way out, hold Esc for 2 seconds on "
                + "the keyboard, or Home for 2 seconds on a controller: you are back in Act I." },
        { icon: "sports_esports", title: "Controllers",
          text: "Pair them in Settings → Device Settings → Bluetooth. In apps and games "
                + "the controller works as the app expects; motion controls (gyro) are supported for "
                + "Nintendo, PlayStation and Steam controllers." }
    ]

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        const k = event.key;
        if (k === Qt.Key_Escape || k === Qt.Key_Backspace || k === Qt.Key_Return
                || k === Qt.Key_Enter || k === Qt.Key_Space) {
            page.back();
            event.accepted = true;
        }
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 200 }
        text: "Info"
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 48 }
        width: 1100
        spacing: 40
        Repeater {
            model: page.sections
            delegate: Row {
                required property var modelData
                width: list.width
                spacing: 28
                Text {
                    text: modelData.icon
                    color: Theme.accent
                    font { family: Theme.icons; pixelSize: 44 }
                }
                Column {
                    width: parent.width - 72
                    spacing: 8
                    Text {
                        text: modelData.title
                        color: Theme.text
                        font { family: Theme.font; pixelSize: 28 }
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        lineHeight: 1.2
                        text: modelData.text
                        color: Theme.textDim
                        font { family: Theme.font; pixelSize: 22 }
                    }
                }
            }
        }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: "Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
