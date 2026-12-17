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
    radius: 9
    color: button.active ? "#1B3A4E"
         : (ma.containsMouse ? "#CC263445" : "#CC121A24")
    border.color: button.highlighted ? Theme.accent : (ma.containsMouse ? "#44586D" : "#18FFFFFF")
    border.width: 1

    ToolTip.visible: ma.containsMouse && tip.length > 0
    ToolTip.text: button.tip
    ToolTip.delay: 500

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.active || button.highlighted ? Theme.accent : Theme.text
        font.pixelSize: 13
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
