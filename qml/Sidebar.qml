import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

Item {
    id: sidebar

    property int page: 0
    property bool compact: false
    signal toggleCompact()
    signal toggleVideoOnly()

    Rectangle {
        anchors.fill: parent
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: sidebar.compact ? 10 : 18
            spacing: sidebar.compact ? 8 : 14

            // ---- Brand -------------------------------------------------
            RowLayout {
                spacing: sidebar.compact ? 6 : 12
                Layout.fillWidth: true

                Rectangle {
                    width: sidebar.compact ? 28 : 40
                    height: sidebar.compact ? 28 : 40
                    radius: sidebar.compact ? 9 : 12
                    color: Theme.accentSoft
                    border.color: Theme.accent
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "X"
                        color: Theme.accent
                        font.pixelSize: sidebar.compact ? 16 : 22
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                }
                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "Xaga Connect"
                        color: Theme.text
                        font.pixelSize: sidebar.compact ? 13 : 17
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                    Text {
                        visible: !sidebar.compact
                        text: "Linux ↔ Android"
                        color: Theme.muted
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                    }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: sideControlsMa.containsMouse ? Theme.surfaceHover : "transparent"
                    border.color: Theme.border
                    border.width: 1
                    ToolTip.visible: sideControlsMa.containsMouse
                    ToolTip.text: backend.sideControlsVisible
                                  ? "Hide phone controls (Ctrl+Shift+C)"
                                  : "Show phone controls (Ctrl+Shift+C)"
                    Text {
                        anchors.centerIn: parent
                        text: backend.sideControlsVisible ? "◉" : "○"
                        color: backend.sideControlsVisible ? Theme.accent : Theme.muted
                        font.pixelSize: 13
                        font.family: Theme.fontFamily
                    }
                    MouseArea {
                        id: sideControlsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.setSideControlsVisible(!backend.sideControlsVisible)
                    }
                }
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: hidePanelMa.containsMouse ? Theme.surfaceHover : "transparent"
                    border.color: Theme.border
                    border.width: 1
                    ToolTip.visible: hidePanelMa.containsMouse
                    ToolTip.text: "Hide side panel (Ctrl+Shift+D)"
                    Text {
                        anchors.centerIn: parent
                        text: "⤡"
                        color: Theme.muted
                        font.pixelSize: 14
                        font.family: Theme.fontFamily
                    }
                    MouseArea {
                        id: hidePanelMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sidebar.toggleVideoOnly()
                    }
                }
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: compactMa.containsMouse ? Theme.surfaceHover : "transparent"
                    border.color: Theme.border
                    border.width: 1
                    ToolTip.visible: compactMa.containsMouse
                    ToolTip.text: sidebar.compact ? "Expand side panel" : "Shrink side panel"
                    Text {
                        anchors.centerIn: parent
                        text: sidebar.compact ? "»" : "«"
                        color: Theme.muted
                        font.pixelSize: 14
                        font.family: Theme.fontFamily
                    }
                    MouseArea {
                        id: compactMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sidebar.toggleCompact()
                    }
                }
            }

            // ---- Tabs --------------------------------------------------
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: ["Device", "Tools"]
                    delegate: Rectangle {
                        required property int index
                        required property string modelData
                        Layout.fillWidth: true
                        implicitHeight: sidebar.compact ? 26 : 30
                        radius: 8
                        color: sidebar.page === index ? Theme.accentSoft : "transparent"
                        border.color: sidebar.page === index ? Theme.accent : Theme.border
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: sidebar.page === index ? Theme.accent : Theme.muted
                            font.pixelSize: 12
                            font.bold: sidebar.page === index
                            font.family: Theme.fontFamily
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sidebar.page = index
                        }
                    }
                }
            }

            // ---- Pages -------------------------------------------------
            StackLayout {
                currentIndex: sidebar.page
                Layout.fillWidth: true
                Layout.fillHeight: true

                DevicePage { compact: sidebar.compact }
                ToolsPage { compact: sidebar.compact }
            }

            // ---- Error -------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                visible: backend.error.length > 0
                implicitHeight: errText.implicitHeight + 20
                radius: 9
                color: "#2A1416"
                border.color: "#5C2226"
                Text {
                    id: errText
                    anchors.fill: parent
                    anchors.margins: 10
                    text: backend.error
                    color: "#FF9B95"
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                    font.family: Theme.fontFamily
                }
            }

            Text {
                visible: !sidebar.compact
                text: "v0.1.0 · local-only · no cloud"
                color: Theme.faint
                font.pixelSize: 10
                font.family: Theme.fontFamily
            }
        }
    }
}
