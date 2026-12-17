import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Xaga 1.0
import "."

Item {
    id: stage

    property bool compactControls: false
    readonly property real videoAspect: backend.videoHeight > 0
                                        ? backend.videoWidth / backend.videoHeight : 0.435
    readonly property real shownVideoWidth: backend.streaming && videoAspect > 0
                                           ? Math.min(width, height * videoAspect) : 0
    readonly property real sideGap: Math.max(0, (width - shownVideoWidth) / 2)
    readonly property real sideButtonWidth: Math.min(42, sideGap - 12)
    readonly property bool sideControlsVisible: backend.streaming && backend.sideControlsVisible && sideGap >= 52

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0A1018" }
            GradientStop { position: 1.0; color: "#04070B" }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.6, 420)
        height: width
        radius: width / 2
        color: "#2A8CFF"
        opacity: backend.streaming ? 0.0 : 0.05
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
        visible: backend.streaming && backend.mirrorOn && backend.castingOn && stage.sideControlsVisible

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
        visible: backend.streaming && stage.sideControlsVisible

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

    // ---- Compact fallback controls (narrow / fullscreen / tiling) ---
    Rectangle {
        id: compactBar
        visible: backend.streaming && !stage.sideControlsVisible && backend.sideControlsVisible
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 14
        radius: 14
        color: "#CC161E29"
        border.color: "#18FFFFFF"
        border.width: 1
        implicitWidth: compactRow.implicitWidth + 20
        implicitHeight: 44
        z: 20

        RowLayout {
            id: compactRow
            anchors.centerIn: parent
            spacing: 6

            SideButton { glyph: "◁"; tip: "Back"; Layout.preferredWidth: 36; Layout.preferredHeight: 30; visible: backend.mirrorOn && backend.castingOn; onClicked: { backend.handleAndroidKey(4, true, 0); backend.handleAndroidKey(4, false, 0); } }
            SideButton { glyph: "◉"; tip: "Home"; Layout.preferredWidth: 36; Layout.preferredHeight: 30; visible: backend.mirrorOn && backend.castingOn; onClicked: { backend.handleAndroidKey(3, true, 0); backend.handleAndroidKey(3, false, 0); } }
            SideButton { glyph: "▣"; tip: "Recents"; Layout.preferredWidth: 36; Layout.preferredHeight: 30; visible: backend.mirrorOn && backend.castingOn; onClicked: { backend.handleAndroidKey(187, true, 0); backend.handleAndroidKey(187, false, 0); } }
            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: "#18FFFFFF"; visible: backend.mirrorOn && backend.castingOn }
            SideButton { glyph: "−"; tip: "Volume down"; Layout.preferredWidth: 34; Layout.preferredHeight: 30; visible: backend.mirrorOn && backend.castingOn; onClicked: { backend.handleAndroidKey(25, true, 0); backend.handleAndroidKey(25, false, 0); } }
            SideButton { glyph: "+"; tip: "Volume up"; Layout.preferredWidth: 34; Layout.preferredHeight: 30; visible: backend.mirrorOn && backend.castingOn; onClicked: { backend.handleAndroidKey(24, true, 0); backend.handleAndroidKey(24, false, 0); } }
            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; color: "#18FFFFFF" }
            SideButton { glyph: "◐"; tip: backend.screenOn ? "Turn phone screen off (laptop stays on)" : "Turn phone screen on"; active: !backend.screenOn; Layout.preferredWidth: 34; Layout.preferredHeight: 30; visible: backend.mirrorOn && backend.castingOn; onClicked: backend.setScreenOn(!backend.screenOn) }
            SideButton { glyph: "⧉"; tip: backend.castingOn ? "Pause mirror (privacy)" : "Resume mirror"; active: !backend.castingOn; Layout.preferredWidth: 34; Layout.preferredHeight: 30; visible: backend.mirrorOn; onClicked: backend.setCasting(!backend.castingOn) }
            SideButton { glyph: "◑"; tip: backend.mirrorOn ? "Blank both displays" : "Turn both displays on"; active: !backend.mirrorOn; Layout.preferredWidth: 34; Layout.preferredHeight: 30; onClicked: backend.setBothDisplaysOn(!backend.mirrorOn) }
        }
    }

    // ---- Off-state messages -----------------------------------------
    Text {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 360)
        visible: backend.streaming && !backend.mirrorOn
        text: "Laptop mirror is hidden\nUse ◑ to turn both displays back on"
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        color: Theme.faint
        font.pixelSize: 12
        font.family: Theme.fontFamily
    }
    Text {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 360)
        visible: backend.streaming && backend.mirrorOn && !backend.castingOn
        text: "Mirror paused for privacy\nUse ⧉ to resume"
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        color: Theme.muted
        font.pixelSize: 12
        font.family: Theme.fontFamily
    }

    // ---- Placeholder -------------------------------------------------
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 10
        visible: !backend.streaming

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 56; height: 56; radius: 16
            color: Theme.surface
            border.color: Theme.border
            border.width: 1
            Text {
                anchors.centerIn: parent
                text: "⌁"
                color: Theme.accent
                font.pixelSize: 24
            }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: backend.state === "connecting" ? "Connecting…" : "No active session"
            color: Theme.text
            font.pixelSize: 15
            font.bold: true
            font.family: Theme.fontFamily
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: Math.min(parent.width - 48, 420)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: backend.usbAvailable ? "USB device detected — ready to connect."
                  : backend.wirelessAvailable ? "Wireless device detected — ready to connect."
                  : backend.mode === "wireless" ? "Wireless device not found. Check the network, then connect."
                  : "Plug in the phone with USB debugging enabled."
            color: Theme.muted
            font.pixelSize: 11
            font.family: Theme.fontFamily
        }
        AppButton {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 150
            controlHeight: 34
            primary: (backend.usbAvailable || backend.wirelessAvailable)
            visible: backend.state !== "connecting"
            label: (backend.usbAvailable || backend.wirelessAvailable) ? "Connect device" : "Refresh devices"
            onClicked: (backend.usbAvailable || backend.wirelessAvailable) ? backend.connectDevice() : backend.refresh()
        }
    }
}
