import QtQuick
import "."

Rectangle {
    id: button

    property string label: ""
    property string hint: ""
    property bool selected: false
    property bool actionable: true
    property int controlHeight: 34
    signal clicked()

    implicitHeight: controlHeight
    radius: 9
    color: !actionable ? Theme.surfaceAlt
         : selected ? Theme.accentSoft
         : (ma.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
    border.color: selected ? Theme.accent : Theme.border
    border.width: 1
    opacity: actionable ? 1.0 : 0.55

    Column {
        anchors.centerIn: parent
        width: parent.width - 18
        spacing: hint.length > 0 ? 2 : 0

        Text {
            width: parent.width
            text: button.label
            color: selected ? Theme.accent : (button.actionable ? Theme.text : Theme.faint)
            font.pixelSize: 12
            font.bold: selected
            font.family: Theme.fontFamily
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
        Text {
            visible: hint.length > 0
            width: parent.width
            text: button.hint
            color: Theme.muted
            font.pixelSize: 10
            font.family: Theme.fontFamily
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: button.actionable
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
