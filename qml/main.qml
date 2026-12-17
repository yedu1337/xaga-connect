import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ApplicationWindow {
    id: root

    width: 1240
    height: 760
    minimumWidth: 760
    minimumHeight: 520
    visible: true
    title: "Xaga Connect"
    color: Theme.bg

    palette.window: Theme.bg
    palette.windowText: Theme.text
    palette.base: Theme.surface
    palette.alternateBase: Theme.surfaceAlt
    palette.text: Theme.text
    palette.button: Theme.surfaceAlt
    palette.buttonText: Theme.text
    palette.highlight: Theme.accent
    palette.highlightedText: "#06121A"
    palette.placeholderText: Theme.faint
    palette.mid: Theme.border
    palette.dark: Theme.surface
    palette.light: Theme.surfaceHover
    palette.toolTipBase: Theme.surfaceAlt
    palette.toolTipText: Theme.text

    property bool videoOnly: false
    property bool cleanMode: false
    property bool sideControlsBeforeClean: true
    property bool videoOnlyBeforeClean: false

    readonly property bool narrow: width < 980
    readonly property int chromeMargin: cleanMode ? 0 : (narrow ? 6 : 10)
    readonly property int effectiveSidebarWidth: Math.max(200, Math.min(backend.sidebarWidth, 420))

    function enterCleanMode() {
        if (cleanMode)
            return;
        sideControlsBeforeClean = backend.sideControlsVisible;
        videoOnlyBeforeClean = videoOnly;
        cleanMode = true;
        videoOnly = true;
        backend.setSideControlsVisible(false);
    }

    function exitCleanMode() {
        if (!cleanMode)
            return;
        cleanMode = false;
        backend.setSideControlsVisible(sideControlsBeforeClean);
        videoOnly = videoOnlyBeforeClean;
    }

    function toggleCleanMode() {
        cleanMode ? exitCleanMode() : enterCleanMode();
    }

    Shortcut {
        sequence: "Ctrl+Shift+D"
        onActivated: {
            if (root.cleanMode)
                root.exitCleanMode();
            else
                root.videoOnly = !root.videoOnly;
        }
    }

    Shortcut {
        sequence: "Ctrl+Shift+C"
        onActivated: backend.setSideControlsVisible(!backend.sideControlsVisible)
    }

    Shortcut {
        sequence: "Ctrl+Shift+F"
        onActivated: root.toggleCleanMode()
    }

    Shortcut {
        sequence: "Esc"
        enabled: root.cleanMode
        onActivated: root.exitCleanMode()
    }

    // Background atmosphere
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0C1420" }
            GradientStop { position: 0.45; color: "#090E15" }
            GradientStop { position: 1.0; color: "#070B10" }
        }
    }
    Rectangle {
        width: 420; height: 420; radius: 210
        x: -80; y: -60
        color: "#1A6FA8"
        opacity: 0.10
    }
    Rectangle {
        width: 360; height: 360; radius: 180
        x: parent.width - 320; y: parent.height - 280
        color: "#2A8CFF"
        opacity: 0.06
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.chromeMargin
        spacing: root.chromeMargin

        // ---- Resizable sidebar host --------------------------------
        Item {
            id: sidebarHost
            Layout.preferredWidth: root.videoOnly ? 0 : root.effectiveSidebarWidth
            Layout.minimumWidth: root.videoOnly ? 0 : 200
            Layout.maximumWidth: root.videoOnly ? 0 : 420
            Layout.fillHeight: true
            visible: !root.videoOnly

            Rectangle {
                anchors.fill: sidebar
                anchors.margins: -2
                radius: 20
                color: "#000000"
                opacity: 0.18
            }

            Sidebar {
                id: sidebar
                anchors.fill: parent
                compact: root.narrow || backend.sidebarCompact || root.effectiveSidebarWidth < 262
                onToggleCompact: backend.setSidebarCompact(!backend.sidebarCompact)
                onToggleVideoOnly: root.videoOnly = !root.videoOnly
            }

            // Drag handle to resize the sidebar (sits in the seam).
            Rectangle {
                id: resizeHandle
                anchors.right: parent.right
                anchors.rightMargin: -6
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 6
                color: "transparent"
                z: 100

                Rectangle {
                    anchors.centerIn: parent
                    width: 2
                    height: 40
                    radius: 1
                    color: resizeMa.containsMouse || resizeMa.pressed ? Theme.accent : "transparent"
                    Behavior on color { ColorAnimation { duration: 100 } }
                }

                MouseArea {
                    id: resizeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.SplitHCursor
                    property real pressGlobalX: 0
                    property int pressWidth: 0

                    onPressed: (mouse) => {
                        pressGlobalX = mapToItem(null, mouse.x, 0).x;
                        pressWidth = root.effectiveSidebarWidth;
                    }
                    onPositionChanged: (mouse) => {
                        if (!pressed)
                            return;
                        const g = mapToItem(null, mouse.x, 0).x;
                        backend.sidebarWidth = Math.round(pressWidth + (g - pressGlobalX));
                    }
                    onDoubleClicked: backend.sidebarWidth = 320
                }
            }
        }

        // ---- Video stage -------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 320
            radius: root.cleanMode ? 0 : (root.narrow ? 14 : 18)
            color: "#05080C"
            border.color: "#12FFFFFF"
            border.width: root.cleanMode ? 0 : 1
            clip: true

            VideoStage {
                anchors.fill: parent
                anchors.margins: root.cleanMode ? 0 : 1
                compactControls: root.narrow
            }

            // Floating escape hatches, top-left over the stage.
            Row {
                id: floatingToggles
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 10
                spacing: 6
                z: 40

                PanelToggle {
                    visible: root.videoOnly && !root.cleanMode
                    panelOpen: false
                    tip: "Show side panel (Ctrl+Shift+D)"
                    opacity: hovered ? 1.0 : 0.85
                    onClicked: root.videoOnly = false
                }

                StageFocusToggle {
                    visible: !root.cleanMode
                    tip: "Clean view — hide everything but the phone screen (Ctrl+Shift+F)"
                    onClicked: root.enterCleanMode()
                }

                PanelToggle {
                    visible: root.cleanMode
                    panelOpen: true
                    tip: "Exit clean view (Esc)"
                    opacity: 0.55
                    onClicked: root.exitCleanMode()
                }
            }
        }
    }
}
