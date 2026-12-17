import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    id: card

    property int pad: 12
    property int gap: 8
    default property alias content: contentColumn.data

    radius: 14
    color: Theme.glass
    border.color: Theme.glassStroke
    border.width: 1
    implicitHeight: contentColumn.implicitHeight + pad * 2

    // Subtle top highlight
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 1
        height: Math.max(20, parent.height / 3)
        radius: card.radius - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#12FFFFFF" }
            GradientStop { position: 1.0; color: "#00FFFFFF" }
        }
    }

    ColumnLayout {
        id: contentColumn
        anchors.fill: parent
        anchors.margins: card.pad
        spacing: card.gap
    }
}
