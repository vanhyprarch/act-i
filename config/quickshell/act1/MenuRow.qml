// Act I — a selectable list row: icon, title, subtitle, trailing text.
import QtQuick

Item {
    id: row
    property string icon: ""
    property string iconSource: ""          // an image (path or URL) instead of a Material Symbol
    property string title: ""
    property string subtitle: ""
    property string trailing: ""
    property color trailingColor: Theme.textMuted
    property bool trailingIcon: false       // trailing is a Material Symbol name
    property bool active: false
    property bool header: false
    property int level: -1                  // 0-100: a horizontal level bar before `trailing`
    property bool levelLocked: false        // bar shown dimmed (the value is held elsewhere)

    signal clicked()

    implicitWidth: 900
    implicitHeight: header ? 56 : 88

    // Section header
    Text {
        visible: row.header
        anchors { left: parent.left; leftMargin: 8; bottom: parent.bottom; bottomMargin: 10 }
        text: row.title.toUpperCase()
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 18; weight: Font.DemiBold; letterSpacing: 2 }
    }

    Rectangle {
        visible: !row.header
        anchors.fill: parent
        radius: 18
        color: row.active ? Theme.cardActive : Theme.card
        border.width: row.active ? 3 : 1
        border.color: row.active ? Theme.accent : Theme.border
        Behavior on color { ColorAnimation { duration: 120 } }

        Text {
            id: ico
            anchors { left: parent.left; leftMargin: 28; verticalCenter: parent.verticalCenter }
            visible: row.iconSource === ""
            width: row.iconSource === "" ? implicitWidth : 44
            text: row.icon
            color: row.active ? Theme.text : Theme.textDim
            font { family: Theme.icons; pixelSize: 40 }
        }
        Image {
            anchors.centerIn: ico
            visible: row.iconSource !== ""
            width: 44; height: 44
            source: !row.iconSource ? "" : row.iconSource.startsWith("/") ? "file://" + row.iconSource : row.iconSource
            sourceSize: Qt.size(88, 88)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        Column {
            anchors { left: ico.right; leftMargin: 24; right: bar.visible ? bar.left : trail.left
                      rightMargin: 24; verticalCenter: parent.verticalCenter }
            spacing: 4
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: row.title
                color: row.active ? Theme.text : Theme.textDim
                font { family: Theme.font; pixelSize: 28; weight: Font.Medium }
            }
            Text {
                visible: row.subtitle !== ""
                width: parent.width
                elide: Text.ElideRight
                text: row.subtitle
                color: Theme.textMuted
                font { family: Theme.font; pixelSize: 20 }
            }
        }
        Rectangle {
            id: bar
            visible: row.level >= 0
            anchors { right: trail.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
            width: 300; height: 10; radius: 5
            color: Theme.border
            Rectangle {
                width: parent.width * Math.max(0, Math.min(100, row.level)) / 100
                height: parent.height; radius: parent.radius
                color: row.levelLocked ? Theme.textMuted : Theme.accent
            }
        }
        Text {
            id: trail
            anchors { right: parent.right; rightMargin: 28; verticalCenter: parent.verticalCenter }
            text: row.trailing
            color: row.trailingColor
            font { family: row.trailingIcon ? Theme.icons : Theme.font; pixelSize: row.trailingIcon ? 36 : 22 }
        }
        MouseArea { anchors.fill: parent; onClicked: row.clicked() }
    }
}
