import QtQuick
import QtQuick.Controls
import "."

// Circular sidebar toggle in the spirit of ChatGPT's chat-panel button:
// a thin outlined circle with a "panel" glyph inside.
Rectangle {
    id: btn

    property bool panelOpen: true
    property string tip: ""
    readonly property bool hovered: ma.containsMouse
    signal clicked()

    implicitWidth: 28
    implicitHeight: 28
    radius: width / 2
    color: ma.containsMouse ? "#1E2C3D" : "#10161FCC"
    border.color: ma.containsMouse ? "#4A6076" : "#33415380"
    border.width: 1

    Behavior on color { ColorAnimation { duration: 120 } }

    ToolTip.visible: ma.containsMouse && tip.length > 0
    ToolTip.text: btn.tip
    ToolTip.delay: 400

    Item {
        anchors.centerIn: parent
        width: 14
        height: 12

        Rectangle {
            anchors.fill: parent
            radius: 2.5
            color: "transparent"
            border.width: 1.2
            border.color: btn.panelOpen ? Theme.accent : Theme.muted
        }
        Rectangle {
            x: 1.2; y: 1.2
            width: 3.6; height: parent.height - 2.4
            radius: 1.2
            color: btn.panelOpen ? Theme.accent : "transparent"
        }
        Rectangle {
            x: 5.8; y: 0
            width: 1.2; height: parent.height
            color: btn.panelOpen ? Theme.accent : Theme.muted
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
