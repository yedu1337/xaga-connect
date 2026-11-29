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

    Shortcut {
        sequence: "Ctrl+Shift+D"
        onActivated: root.videoOnly = !root.videoOnly
    }

    Shortcut {
        sequence: "Ctrl+Shift+C"
        onActivated: backend.setSideControlsVisible(!backend.sideControlsVisible)
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Sidebar {
            Layout.preferredWidth: root.videoOnly ? 0 : (backend.sidebarCompact ? 248 : 330)
            Layout.fillHeight: true
            visible: !root.videoOnly
            compact: backend.sidebarCompact
            onToggleCompact: backend.setSidebarCompact(!backend.sidebarCompact)
            onToggleVideoOnly: root.videoOnly = !root.videoOnly
        }

        VideoStage {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
