import QtQuick
import QtQuick.Controls
import "."

// Circular "focus / clean view" toggle: four corner brackets.
Rectangle {
    id: btn

    property bool active: false
    property string tip: ""
    signal clicked()

    implicitWidth: 28
    implicitHeight: 28
    radius: width / 2
    color: active ? "#143446" : (ma.containsMouse ? "#1E2C3D" : "#10161FCC")
    border.color: active ? "#4A93B0" : (ma.containsMouse ? "#4A6076" : "#33415380")
    border.width: 1

    Behavior on color { ColorAnimation { duration: 120 } }

    ToolTip.visible: ma.containsMouse && tip.length > 0
    ToolTip.text: btn.tip
    ToolTip.delay: 400

    // Four corner brackets, 14x14 box.
    Item {
        anchors.centerIn: parent
        width: 14
        height: 14

        Repeater {
            model: [
                { x: 0,   y: 0,   hx: 1, hy: 1 },
                { x: 14,  y: 0,   hx: -1, hy: 1 },
                { x: 0,   y: 14,  hx: 1, hy: -1 },
                { x: 14,  y: 14,  hx: -1, hy: -1 }
            ]
            delegate: Item {
                required property var modelData
                x: modelData.hx > 0 ? modelData.x : modelData.x - 5
                y: modelData.hy > 0 ? modelData.y : modelData.y - 5
                width: 5; height: 5

                Rectangle {
                    x: 0; y: modelData.hy > 0 ? 0 : 3.8
                    width: 5; height: 1.2
                    color: btn.active ? Theme.accent : Theme.muted
                }
                Rectangle {
                    x: modelData.hx > 0 ? 0 : 3.8; y: 0
                    width: 1.2; height: 5
                    color: btn.active ? Theme.accent : Theme.muted
                }
            }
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
