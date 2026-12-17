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
        visible: backend.streaming && backend.mirrorOn && backend.castingOn
        focus: visible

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

    // ---- Left gutter: navigation -----------------------------------
    Item {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: stage.sideGap
        visible: backend.streaming && backend.mirrorOn && backend.castingOn
                 && backend.sideControlsVisible && stage.sideGap >= 48

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            spacing: 6

            Repeater {
                model: [
                    { glyph: "◁", code: 4, tip: "Back" },
                    { glyph: "◉", code: 3, tip: "Home" },
                    { glyph: "▣", code: 187, tip: "Recents" },
                    { glyph: "⏻", code: 26, tip: "Power" }
                ]
                delegate: SideButton {
                    Layout.preferredWidth: stage.sideButtonWidth
                    Layout.preferredHeight: 30
                    glyph: modelData.glyph
                    tip: modelData.tip
                    onClicked: {
                        backend.handleAndroidKey(modelData.code, true, 0);
                        backend.handleAndroidKey(modelData.code, false, 0);
                    }
                }
            }
        }
    }

    // ---- Right gutter: device and display controls ------------------
    Item {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: stage.sideGap
        visible: backend.streaming && backend.sideControlsVisible && stage.sideGap >= 48

        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 28
            spacing: 6

            SideButton {
                visible: backend.mirrorOn && backend.castingOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 30
                glyph: "−"
                tip: "Volume down"
                onClicked: {
                    backend.handleAndroidKey(25, true, 0);
                    backend.handleAndroidKey(25, false, 0);
                }
            }
            SideButton {
                visible: backend.mirrorOn && backend.castingOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 30
                glyph: "+"
                tip: "Volume up"
                onClicked: {
                    backend.handleAndroidKey(24, true, 0);
                    backend.handleAndroidKey(24, false, 0);
                }
            }
            SideButton {
                visible: backend.mirrorOn && backend.castingOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 30
                glyph: "◐"
                tip: backend.screenOn
                     ? "Turn phone panel off (laptop stays on)"
                     : "Turn phone panel on"
                active: !backend.screenOn
                onClicked: backend.setScreenOn(!backend.screenOn)
            }
            SideButton {
                visible: backend.mirrorOn
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 30
                glyph: "⧉"
                tip: backend.castingOn
                     ? "Pause casting to laptop (privacy)"
                     : "Resume casting to laptop"
                active: !backend.castingOn
                onClicked: backend.setCasting(!backend.castingOn)
            }
            SideButton {
                Layout.preferredWidth: stage.sideButtonWidth
                Layout.preferredHeight: 30
                glyph: "◑"
                tip: backend.mirrorOn
                     ? "Blank phone + laptop"
                     : "Turn phone + laptop displays on"
                active: !backend.mirrorOn
                onClicked: backend.setBothDisplaysOn(!backend.mirrorOn)
            }
        }
    }

    // ---- Off-state messages -----------------------------------------
    Text {
        anchors.centerIn: parent
        visible: backend.streaming && !backend.mirrorOn
        text: "Laptop display off\nPress ◑ on the right to turn both displays on"
        horizontalAlignment: Text.AlignHCenter
        color: Theme.faint
        font.pixelSize: 12
        font.family: Theme.fontFamily
    }
    Text {
        anchors.centerIn: parent
        visible: backend.streaming && backend.mirrorOn && !backend.castingOn
        text: "Casting paused\nNothing from the phone is shown here\nPress ⧉ on the right to resume"
        horizontalAlignment: Text.AlignHCenter
        color: Theme.muted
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
                  : backend.mode === "wireless" ? "Wireless ADB lost — check the network, then press Connect"
                  : "Plug in the phone with USB debugging enabled"
            color: Theme.muted
            font.pixelSize: 12
            font.family: Theme.fontFamily
        }
    }
}
