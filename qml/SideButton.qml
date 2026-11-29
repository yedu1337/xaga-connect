import QtQuick
import QtQuick.Controls
import "."

Rectangle {
    id: button

    property string glyph: ""
    property string tip: ""
    property bool active: false
    property bool highlighted: false
    signal clicked()

    implicitWidth: 38
    implicitHeight: 30
    radius: 8
    color: button.active ? Theme.accentSoft
         : (ma.containsMouse ? Theme.surfaceHover : "#99101820")
    border.color: button.highlighted ? Theme.accent : Theme.border
    border.width: 1

    ToolTip.visible: ma.containsMouse
    ToolTip.text: button.tip

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.active || button.highlighted ? Theme.accent : Theme.text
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
