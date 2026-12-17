import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

Item {
    id: sidebar

    property int page: 0
    property bool compact: false
    readonly property bool tight: width < 272
    signal toggleCompact()
    signal toggleVideoOnly()

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Theme.glass
        border.color: Theme.glassStroke
        border.width: 1
        clip: true

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: 90
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#14FFFFFF" }
                GradientStop { position: 1.0; color: "#00FFFFFF" }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: sidebar.tight ? 8 : (sidebar.compact ? 10 : 14)
            spacing: sidebar.compact ? 8 : 10

            // ---- Brand ------------------------------------------------
            RowLayout {
                Layout.fillWidth: true
                spacing: sidebar.compact ? 6 : 10

                Rectangle {
                    Layout.preferredWidth: sidebar.compact ? 28 : 34
                    Layout.preferredHeight: sidebar.compact ? 28 : 34
                    radius: 10
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#2B6F93" }
                        GradientStop { position: 1.0; color: "#163D56" }
                    }
                    border.color: "#6CC9F0"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "X"
                        color: "#EAF8FF"
                        font.pixelSize: sidebar.compact ? 14 : 16
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !sidebar.tight
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: "Xaga Connect"
                        color: Theme.text
                        font.pixelSize: sidebar.compact ? 13 : 15
                        font.bold: true
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !sidebar.compact
                        text: "Your phone, on your desktop"
                        color: Theme.faint
                        font.pixelSize: 10
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                }

                IconButton {
                    visible: !sidebar.tight
                    glyph: backend.sideControlsVisible ? "◉" : "○"
                    tip: backend.sideControlsVisible
                         ? "Hide phone controls (Ctrl+Shift+C)"
                         : "Show phone controls (Ctrl+Shift+C)"
                    active: backend.sideControlsVisible
                    onClicked: backend.setSideControlsVisible(!backend.sideControlsVisible)
                }
                PanelToggle {
                    panelOpen: true
                    tip: "Hide side panel (Ctrl+Shift+D)"
                    onClicked: sidebar.toggleVideoOnly()
                }
                IconButton {
                    visible: !sidebar.tight
                    glyph: sidebar.compact ? "›" : "‹"
                    tip: sidebar.compact ? "Expand panel" : "Compact panel"
                    onClicked: sidebar.toggleCompact()
                }
                IconButton {
                    visible: sidebar.tight
                    glyph: "⋯"
                    tip: "More options"
                    onClicked: overflowMenu.opened ? overflowMenu.close() : overflowMenu.open()
                }
            }

            Popup {
                id: overflowMenu
                x: sidebar.width - width - 8
                y: 44
                width: 190
                padding: 6

                background: Rectangle {
                    color: Theme.surfaceAlt
                    border.color: Theme.border
                    radius: 10
                }

                contentItem: Column {
                    spacing: 4

                    AppButton {
                        width: parent.width
                        controlHeight: 30
                        label: backend.sideControlsVisible ? "Hide phone controls" : "Show phone controls"
                        onClicked: {
                            backend.setSideControlsVisible(!backend.sideControlsVisible);
                            overflowMenu.close();
                        }
                    }
                    AppButton {
                        width: parent.width
                        controlHeight: 30
                        label: sidebar.compact ? "Expand panel layout" : "Compact panel layout"
                        onClicked: {
                            sidebar.toggleCompact();
                            overflowMenu.close();
                        }
                    }
                    AppButton {
                        width: parent.width
                        controlHeight: 30
                        label: "Reset width to 320"
                        onClicked: {
                            backend.sidebarWidth = 320;
                            overflowMenu.close();
                        }
                    }
                }
            }

            // ---- Segmented tabs ---------------------------------------
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: 10
                color: "#CC111922"
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        model: [
                            { label: "Device", glyph: "▣" },
                            { label: "Tools", glyph: "⚙" }
                        ]
                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: sidebar.page === index ? "#1E3A50" : (tabMa.containsMouse ? "#18222D" : "transparent")
                            border.color: sidebar.page === index ? "#4D95B5" : "transparent"
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                spacing: 5
                                Text {
                                    visible: !sidebar.tight
                                    text: modelData.glyph
                                    color: sidebar.page === index ? Theme.accent : Theme.faint
                                    font.pixelSize: 11
                                    font.family: Theme.fontFamily
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.label
                                    color: sidebar.page === index ? Theme.text : Theme.muted
                                    font.pixelSize: 11
                                    font.bold: sidebar.page === index
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            MouseArea {
                                id: tabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sidebar.page = index
                            }
                        }
                    }
                }
            }

            // ---- Pages -------------------------------------------------
            StackLayout {
                currentIndex: sidebar.page
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                DevicePage { compact: sidebar.compact }
                ToolsPage { compact: sidebar.compact }
            }

            // ---- Error -------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                visible: backend.error.length > 0
                implicitHeight: errText.implicitHeight + 16
                radius: 10
                color: "#CC2A1418"
                border.color: "#7A3A42"
                border.width: 1

                Text {
                    id: errText
                    anchors.fill: parent
                    anchors.margins: 8
                    text: backend.error
                    color: Theme.error
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontFamily
                }
            }

            Text {
                visible: !sidebar.compact
                Layout.alignment: Qt.AlignHCenter
                text: "Local session · no cloud"
                color: "#5B6A7A"
                font.pixelSize: 9
                font.family: Theme.fontFamily
            }
        }
    }
}
