import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    id: card

    property int pad: 14
    property int gap: 10
    default property alias content: contentColumn.data

    radius: Theme.radius
    color: Theme.surfaceAlt
    border.color: Theme.border
    border.width: 1
    implicitHeight: contentColumn.implicitHeight + pad * 2

    ColumnLayout {
        id: contentColumn
        anchors.fill: parent
        anchors.margins: card.pad
        spacing: card.gap
    }
}
