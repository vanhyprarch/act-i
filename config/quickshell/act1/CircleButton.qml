// Act I — round icon button (settings / power on the home page).
import QtQuick

Rectangle {
    id: btn
    property string icon: ""
    property bool active: false
    signal hovered()
    signal clicked()
    width: 88; height: 88; radius: 44
    color: active ? Theme.cardActive : "transparent"
    border.width: active ? 3 : 0
    border.color: Theme.accent
    Text {
        anchors.centerIn: parent
        text: btn.icon
        color: btn.active ? Theme.text : Theme.textMuted
        font { family: Theme.icons; pixelSize: 48 }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: btn.hovered()
        onClicked: btn.clicked()
    }
}
