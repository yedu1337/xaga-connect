import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ApplicationWindow {
    id: root

    width: 1200
    height: 780
    minimumWidth: 900
    minimumHeight: 560
    visible: true
    title: "Xaga Connect"
    color: Theme.bg

    property bool videoOnly: false

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
            Layout.preferredWidth: root.videoOnly ? 0 : 330
            Layout.fillHeight: true
            visible: !root.videoOnly
        }

        VideoStage {
            Layout.fillWidth: true
            Layout.fillHeight: true
            videoOnly: root.videoOnly
            onToggleVideoOnly: root.videoOnly = !root.videoOnly
        }
    }
}
