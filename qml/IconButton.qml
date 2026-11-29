import QtQuick
import QtQuick.Controls
import "."

Rectangle {
    id: button

    property string glyph: ""
    property string tip: ""
    property bool active: false
    signal clicked()

    implicitWidth: 30
    implicitHeight: 30
    radius: 8
    color: ma.containsMouse ? Theme.surfaceHover : "transparent"
    border.color: active ? Theme.accent : Theme.border
    border.width: 1

    ToolTip.visible: ma.containsMouse
    ToolTip.text: button.tip

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.active ? Theme.accent : Theme.muted
        font.pixelSize: 14
        font.family: Theme.fontFamily
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
