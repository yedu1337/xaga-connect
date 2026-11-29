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
            anchors.margins: sidebar.compact ? 12 : 18
            spacing: sidebar.compact ? 10 : 16

            // ---- Brand and window actions ----------------------------
            RowLayout {
                Layout.fillWidth: true
                spacing: sidebar.compact ? 8 : 12

                Rectangle {
                    Layout.preferredWidth: sidebar.compact ? 30 : 38
                    Layout.preferredHeight: sidebar.compact ? 30 : 38
                    radius: 11
                    color: Theme.accentSoft
                    border.color: Theme.accent
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "X"
                        color: Theme.accent
                        font.pixelSize: sidebar.compact ? 15 : 20
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        text: "Xaga Connect"
                        color: Theme.text
                        font.pixelSize: sidebar.compact ? 13 : 17
                        font.bold: true
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: !sidebar.compact
                        text: "Local Linux ↔ Android link"
                        color: Theme.muted
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                    }
                }

                IconButton {
                    glyph: backend.sideControlsVisible ? "◉" : "○"
                    tip: backend.sideControlsVisible
                         ? "Hide phone controls (Ctrl+Shift+C)"
                         : "Show phone controls (Ctrl+Shift+C)"
                    active: backend.sideControlsVisible
                    onClicked: backend.setSideControlsVisible(!backend.sideControlsVisible)
                }
                IconButton {
                    glyph: "⤡"
                    tip: "Hide side panel (Ctrl+Shift+D)"
                    onClicked: sidebar.toggleVideoOnly()
                }
                IconButton {
                    glyph: sidebar.compact ? "»" : "«"
                    tip: sidebar.compact ? "Expand side panel" : "Shrink side panel"
                    onClicked: sidebar.toggleCompact()
                }
            }

            // ---- Tabs -------------------------------------------------
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: 10
                color: Theme.surfaceAlt
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3

                    Repeater {
                        model: [
                            { label: "Device", glyph: "▤" },
                            { label: "Tools", glyph: "◇" }
                        ]
                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: sidebar.page === index ? Theme.accentSoft : "transparent"

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: modelData.glyph
                                    color: sidebar.page === index ? Theme.accent : Theme.faint
                                    font.pixelSize: 12
                                    font.family: Theme.fontFamily
                                }
                                Text {
                                    text: modelData.label
                                    color: sidebar.page === index ? Theme.accent : Theme.muted
                                    font.pixelSize: 12
                                    font.bold: sidebar.page === index
                                    font.family: Theme.fontFamily
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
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
                border.width: 1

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
                Layout.alignment: Qt.AlignHCenter
                text: "v0.1.0 · local-only · no cloud"
                color: Theme.faint
                font.pixelSize: 10
                font.family: Theme.fontFamily
            }
        }
    }
}
