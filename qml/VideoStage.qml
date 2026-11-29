import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Xaga 1.0
import "."

Item {
    id: stage

    readonly property real videoAspect: backend.videoHeight > 0
                                        ? backend.videoWidth / backend.videoHeight : 0.435
    readonly property real shownVideoWidth: backend.streaming && videoAspect > 0
                                           ? Math.min(width, height * videoAspect) : 0
    readonly property real sideGap: Math.max(0, (width - shownVideoWidth) / 2)
    readonly property real sideButtonWidth: Math.min(42, sideGap - 12)

    Rectangle {
        anchors.fill: parent
        color: "#05080B"
    }

    VideoItem {
        id: video
        objectName: "videoItem"
        anchors.fill: parent
        visible: backend.streaming && backend.mirrorOn
        focus: backend.streaming && backend.mirrorOn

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
            if (drop.hasUrls)
                backend.sendFiles(drop.urls);
        }
    }

    // ---- Side controls (only in the blank space beside the mirror) ----
    Item {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: stage.sideGap
        visible: backend.streaming && backend.mirrorOn && backend.sideControlsVisible
                 && stage.sideGap >= 48

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            spacing: 6

            Repeater {
                model: [
                    { icon: "◁", code: 4, tip: "Back" },
                    { icon: "◉", code: 3, tip: "Home" },
                    { icon: "▣", code: 187, tip: "Recents" },
                    { icon: "⏻", code: 26, tip: "Power" }
                ]
                delegate: Rectangle {
                    Layout.preferredWidth: stage.sideButtonWidth
                    Layout.preferredHeight: 28
                    radius: 8
                    color: keyHover.containsMouse ? Theme.surfaceHover : "#99101820"
                    border.color: Theme.border
                    ToolTip.visible: keyHover.containsMouse
                    ToolTip.text: modelData.tip
                    Text {
                        anchors.centerIn: parent
                        text: modelData.icon
                        color: Theme.text
                        font.pixelSize: 13
                        font.family: Theme.fontFamily
                    }
                    MouseArea {
                        id: keyHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            backend.handleAndroidKey(modelData.code, true, 0);
                            backend.handleAndroidKey(modelData.code, false, 0);
                        }
                    }
                }
            }
        }
    }

    Item {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: stage.sideGap
        visible: backend.streaming && backend.sideControlsVisible
                 && stage.sideGap >= 48

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            spacing: 6

            Rectangle {
                visible: backend.mirrorOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 28
                radius: 8
                color: volDownHover.containsMouse ? Theme.surfaceHover : "#99101820"
                border.color: Theme.border
                ToolTip.visible: volDownHover.containsMouse
                ToolTip.text: "Volume down"
                Text {
                    anchors.centerIn: parent
                    text: "−"
                    color: Theme.text
                    font.pixelSize: 14
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: volDownHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        backend.handleAndroidKey(25, true, 0);
                        backend.handleAndroidKey(25, false, 0);
                    }
                }
            }

            Rectangle {
                visible: backend.mirrorOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 28
                radius: 8
                color: volUpHover.containsMouse ? Theme.surfaceHover : "#99101820"
                border.color: Theme.border
                ToolTip.visible: volUpHover.containsMouse
                ToolTip.text: "Volume up"
                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: Theme.text
                    font.pixelSize: 14
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: volUpHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        backend.handleAndroidKey(24, true, 0);
                        backend.handleAndroidKey(24, false, 0);
                    }
                }
            }

            Rectangle {
                visible: backend.mirrorOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 28
                radius: 8
                color: !backend.screenOn ? Theme.accentSoft
                       : (screenHover.containsMouse ? Theme.surfaceHover : "#99101820")
                border.color: Theme.border
                ToolTip.visible: screenHover.containsMouse
                ToolTip.text: backend.screenOn
                              ? "Turn phone screen off (laptop stays on)"
                              : "Turn phone screen on"
                Text {
                    anchors.centerIn: parent
                    text: "◐"
                    color: backend.screenOn ? Theme.text : Theme.accent
                    font.pixelSize: 13
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: screenHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.setScreenOn(!backend.screenOn)
                }
            }

            Rectangle {
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 28
                radius: 8
                color: !backend.mirrorOn ? Theme.accentSoft
                       : (bothHover.containsMouse ? Theme.surfaceHover : "#99101820")
                border.color: Theme.border
                ToolTip.visible: bothHover.containsMouse
                ToolTip.text: !backend.mirrorOn
                              ? "Turn phone + laptop display on"
                              : "Turn phone + laptop display off"
                Text {
                    anchors.centerIn: parent
                    text: "◑"
                    color: !backend.mirrorOn ? Theme.accent : Theme.text
                    font.pixelSize: 13
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: bothHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const restore = !backend.mirrorOn;
                        backend.setScreenOn(restore);
                        backend.setMirrorOn(restore);
                    }
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: backend.streaming && !backend.mirrorOn
        text: "Laptop display off\nPress ◑ on the right to turn both displays on"
        horizontalAlignment: Text.AlignHCenter
        color: Theme.faint
        font.pixelSize: 12
        font.family: Theme.fontFamily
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
}
