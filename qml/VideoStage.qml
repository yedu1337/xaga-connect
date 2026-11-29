import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Xaga 1.0
import "."

Item {
    id: stage

    property bool videoOnly: false
    signal toggleVideoOnly()
    property bool screenOff: false

    Rectangle {
        anchors.fill: parent
        color: "#05080B"
    }

    VideoItem {
        id: video
        objectName: "videoItem"
        anchors.fill: parent
        visible: backend.streaming
        focus: backend.streaming

        onKeyPressed: (key, modifiers) => backend.handleKey(key, true, modifiers)
        onKeyReleased: (key, modifiers) => backend.handleKey(key, false, modifiers)
        onTextInput: (text) => backend.handleText(text)
        onTouchInjected: (action, x, y, buttons, actionButton, pressure) =>
            backend.handleTouch(action, x, y, buttons, actionButton, pressure)
        onScrollEvent: (x, y, h, v, buttons) => backend.handleScroll(x, y, h, v, buttons)
    }

    // Drag-and-drop file transfer
    DropArea {
        anchors.fill: parent
        visible: backend.streaming
        onDropped: (drop) => {
            if (drop.hasUrls) {
                for (let i = 0; i < drop.urls.length; ++i) {
                    backend.sendFile(drop.urls[i]);
                }
            }
        }
    }

    // ---- Placeholder -------------------------------------------------
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 12
        visible: !backend.streaming

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 64; height: 64; radius: 20
            color: Theme.surface
            border.color: Theme.border
            Text {
                anchors.centerIn: parent
                text: "⌁"
                color: Theme.accent
                font.pixelSize: 30
            }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: backend.state === "connecting" ? "Establishing session…" : "No active session"
            color: Theme.text
            font.pixelSize: 16
            font.bold: true
            font.family: Theme.fontFamily
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: backend.usbAvailable ? "USB device detected — press Connect"
                : backend.wirelessAvailable ? "Wireless device detected — press Connect"
                : "Plug in the phone with USB debugging enabled"
            color: Theme.muted
            font.pixelSize: 12
            font.family: Theme.fontFamily
        }
    }

    // ---- Top overlay -------------------------------------------------
    RowLayout {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 14
        spacing: 8
        visible: backend.streaming

        Rectangle {
            implicitWidth: statText.implicitWidth + 22
            implicitHeight: 26
            radius: 13
            color: "#99101820"
            border.color: Theme.border
            Text {
                id: statText
                anchors.centerIn: parent
                text: (backend.transport === "usb" ? "USB" : "Wi-Fi")
                      + " · " + backend.videoWidth + "×" + backend.videoHeight
                      + " · " + backend.fps.toFixed(0) + " fps"
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
        }

        Item { Layout.fillWidth: true }

        Rectangle {
            implicitWidth: 32; implicitHeight: 26; radius: 13
            color: vma.containsMouse ? Theme.surfaceHover : "#99101820"
            border.color: Theme.border
            Text { anchors.centerIn: parent; text: videoOnly ? "⤡" : "⤢"; color: Theme.text; font.pixelSize: 13 }
            MouseArea {
                id: vma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: stage.toggleVideoOnly()
            }
        }
    }

    // ---- Bottom toolbar ---------------------------------------------
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 18
        visible: backend.streaming
        implicitWidth: toolbarRow.implicitWidth + 20
        implicitHeight: 48
        radius: 24
        color: "#CC101820"
        border.color: Theme.border

        RowLayout {
            id: toolbarRow
            anchors.centerIn: parent
            spacing: 4

            Repeater {
                model: [
                    { icon: "◁", code: 4,  tip: "Back" },
                    { icon: "◉", code: 3,  tip: "Home" },
                    { icon: "▣", code: 187, tip: "Recents" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 40; height: 36; radius: 12
                    color: hov.containsMouse ? Theme.surfaceHover : "transparent"
                    Text { anchors.centerIn: parent; text: modelData.icon; color: Theme.text; font.pixelSize: 15 }
                    MouseArea {
                        id: hov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            backend.handleKey(modelData.code, true, 0);
                            backend.handleKey(modelData.code, false, 0);
                        }
                    }
                }
            }

            Rectangle { width: 1; height: 22; color: Theme.border }

            Repeater {
                model: [
                    { icon: "−", code: 25, tip: "Volume down" },
                    { icon: "+", code: 24, tip: "Volume up" },
                    { icon: "⏻", code: 26, tip: "Power" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 40; height: 36; radius: 12
                    color: hov2.containsMouse ? Theme.surfaceHover : "transparent"
                    Text { anchors.centerIn: parent; text: modelData.icon; color: Theme.text; font.pixelSize: 15 }
                    MouseArea {
                        id: hov2
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            backend.handleKey(modelData.code, true, 0);
                            backend.handleKey(modelData.code, false, 0);
                        }
                    }
                }
            }

            Rectangle { width: 1; height: 22; color: Theme.border }

            Rectangle {
                width: 40; height: 36; radius: 12
                color: stage.screenOff ? Theme.accentSoft : (sov.containsMouse ? Theme.surfaceHover : "transparent")
                Text { anchors.centerIn: parent; text: "◐"; color: stage.screenOff ? Theme.accent : Theme.text; font.pixelSize: 15 }
                MouseArea {
                    id: sov
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        stage.screenOff = !stage.screenOff;
                        backend.setDisplayPower(!stage.screenOff);
                    }
                }
            }
        }
    }
}
