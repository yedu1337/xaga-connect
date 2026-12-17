import QtQuick
import QtQuick.Controls
import "."

Rectangle {
    id: button

    property string glyph: ""
    property string tip: ""
    property bool active: false
    signal clicked()

    implicitWidth: 28
    implicitHeight: 28
    radius: 8
    color: active ? Theme.accentSoft : (ma.containsMouse ? "#243244" : "#141C27")
    border.color: active ? "#4A93B0" : (ma.containsMouse ? "#3A4D61" : "#2A3747")
    border.width: 1

    ToolTip.visible: ma.containsMouse && tip.length > 0
    ToolTip.text: button.tip
    ToolTip.delay: 500

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.active ? Theme.accent : (ma.containsMouse ? Theme.text : Theme.muted)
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
