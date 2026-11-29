import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

Item {
    id: sidebar

    property int page: 0

    Rectangle {
        anchors.fill: parent
        color: Theme.surface
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            // ---- Brand -------------------------------------------------
            RowLayout {
                spacing: 12
                Layout.fillWidth: true

                Rectangle {
                    width: 40; height: 40; radius: 12
                    color: Theme.accentSoft
                    border.color: Theme.accent
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "X"
                        color: Theme.accent
                        font.pixelSize: 22
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                }
                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "Xaga Connect"
                        color: Theme.text
                        font.pixelSize: 17
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                    Text {
                        text: "Linux ↔ Android"
                        color: Theme.muted
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                    }
                }
                Item { Layout.fillWidth: true }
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
                        implicitHeight: 32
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

                DevicePage { }
                ToolsPage { }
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
                text: "v0.1.0 · local-only · no cloud"
                color: Theme.faint
                font.pixelSize: 10
                font.family: Theme.fontFamily
            }
        }
    }
}
