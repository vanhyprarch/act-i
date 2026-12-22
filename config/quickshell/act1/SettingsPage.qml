// Act I — a list of settings pages (Settings, Device Settings).
import QtQuick

FocusScope {
    id: page
    signal back()
    signal open(string key)

    property string title: "Settings"
    property var items: []                    // { key, icon or iconSource, title, subtitle }
    property int selected: 0

    Keys.onPressed: event => {
        Sfx.key(event);             // Navigation Sounds (Sfx.qml)
        if (event.key === Qt.Key_Up) selected = Math.max(0, selected - 1);
        else if (event.key === Qt.Key_Down) selected = Math.min(items.length - 1, selected + 1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
            page.open(items[selected].key);
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) page.back();
        else return;
        event.accepted = true;
    }

    Text {
        id: heading
        anchors { left: list.left; top: parent.top; topMargin: 140 }
        text: page.title
        color: Theme.text
        font { family: Theme.font; pixelSize: 44; weight: Font.Light }
    }

    Column {
        id: list
        anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: 40 }
        width: 1000
        spacing: 10
        Repeater {
            model: page.items
            delegate: MenuRow {
                required property var modelData
                required property int index
                width: list.width
                icon: modelData.icon || ""
                iconSource: modelData.iconSource || ""
                title: modelData.title
                subtitle: modelData.subtitle
                trailing: "chevron_right"
                trailingIcon: true
                active: page.selected === index
                onClicked: page.open(modelData.key)
            }
        }
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 84 }
        text: "↑  ↓  to select   ·   Enter to open   ·   Esc to go back"
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 22 }
    }
}
