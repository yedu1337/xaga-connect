import QtQuick
import "."

Rectangle {
    id: button

    property string label: ""
    property string hint: ""
    property bool selected: false
    property bool actionable: true
    property bool primary: false
    property int controlHeight: 32
    signal clicked()

    implicitHeight: hint.length > 0 ? Math.max(controlHeight, 42) : controlHeight
    radius: 10
    gradient: primary ? primaryGradient : null
    color: primary ? "transparent"
         : !actionable ? "#18212C"
         : selected ? Theme.accentSoft
         : (ma.pressed ? "#243243" : (ma.containsMouse ? Theme.surfaceHover : "#1A2431"))
    border.color: !actionable ? "#263241"
                : primary ? "#70A6E6FF"
                : selected ? "#4A93B0"
                : (ma.containsMouse ? "#3A4D61" : Theme.border)
    border.width: 1
    opacity: actionable ? 1.0 : 0.52

    Gradient {
        id: primaryGradient
        GradientStop { position: 0.0; color: ma.pressed ? "#4FC0F2" : (ma.containsMouse ? "#7ADBFF" : "#66D2FF") }
        GradientStop { position: 1.0; color: ma.pressed ? "#258FC2" : (ma.containsMouse ? "#3AAEE4" : "#2E9FD6") }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 1
        height: parent.height / 2
        radius: button.radius - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: primary ? "#35FFFFFF" : "#10FFFFFF" }
            GradientStop { position: 1.0; color: "#00FFFFFF" }
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 16
        spacing: hint.length > 0 ? 1 : 0

        Text {
            width: parent.width
            text: button.label
            color: primary ? "#06202D"
                 : selected ? Theme.accent
                 : (button.actionable ? Theme.text : Theme.faint)
            font.pixelSize: 11
            font.bold: primary || selected
            font.family: Theme.fontFamily
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
        Text {
            visible: hint.length > 0
            width: parent.width
            text: button.hint
            color: primary ? "#0D3344" : Theme.faint
            font.pixelSize: 9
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
