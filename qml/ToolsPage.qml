import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "."

Flickable {
    id: tools

    property string lastClipboard: ""
    property bool compact: false
    property int buttonHeight: compact ? 24 : 30
    property int smallButtonHeight: compact ? 22 : 26

    contentWidth: width
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Connections {
        target: backend
        function onClipboardReceived(text) { tools.lastClipboard = text }
    }

    ColumnLayout {
        id: content
        width: tools.width
        spacing: tools.compact ? 7 : 10

        // ---- Clipboard ---------------------------------------------
        Text {
            text: "CLIPBOARD"
            color: Theme.faint
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 1.2
            font.family: Theme.fontFamily
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: tools.buttonHeight
                radius: 9
                color: sh.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                border.color: Theme.border
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "Send host clipboard"
                    color: Theme.text
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: sh
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.sendHostClipboard()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: tools.buttonHeight
                radius: 9
                color: ph.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                border.color: Theme.border
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: "Pull from phone"
                    color: Theme.text
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: ph
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.pullClipboard()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 78
            radius: 9
            color: Theme.surfaceAlt
            border.color: Theme.border
            border.width: 1

            TextArea {
                id: clipArea
                anchors.fill: parent
                anchors.margins: 8
                readOnly: true
                wrapMode: TextArea.Wrap
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
                placeholderText: "Clipboard from the phone appears here"
                placeholderTextColor: Theme.faint
                text: tools.lastClipboard
                background: null
                selectByMouse: true
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tools.smallButtonHeight
            radius: 8
            visible: tools.lastClipboard.length > 0
            color: cp.containsMouse ? Theme.surfaceHover : "transparent"
            border.color: Theme.border
            border.width: 1
            Text {
                anchors.centerIn: parent
                text: "Copy received text to host"
                color: Theme.muted
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            MouseArea {
                id: cp
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: backend.copyToHostClipboard(tools.lastClipboard)
            }
        }

        // Auto-sync toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Text {
                text: "Auto-pull clipboard (every 5 s)"
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            Item { Layout.fillWidth: true }
            Switch {
                id: syncSwitch
                checked: backend.clipboardSyncEnabled
                onToggled: backend.clipboardSyncEnabled = checked
            }
        }

        // ---- Media -------------------------------------------------
        Text {
            Layout.topMargin: 6
            text: "MEDIA & VOLUME"
            color: Theme.faint
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 1.2
            font.family: Theme.fontFamily
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { label: "Prev", action: "prev" },
                    { label: "Play / Pause", action: "playpause" },
                    { label: "Next", action: "next" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: tools.buttonHeight
                    radius: 9
                    color: mb.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
                    border.color: Theme.border
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: Theme.text
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                    }
                    MouseArea {
                        id: mb
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.mediaAction(modelData.action)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "🔈"
                color: Theme.muted
                font.pixelSize: 14
            }

            Slider {
                id: volumeSlider
                Layout.fillWidth: true
                implicitHeight: 26
                from: 0
                to: Math.max(1, backend.volumeMax)
                stepSize: 1
                value: backend.volume < 0 ? 0 : backend.volume
                enabled: backend.streaming
                onMoved: backend.setVolume(Math.round(value))

                background: Rectangle {
                    x: volumeSlider.leftPadding
                    y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
                    width: volumeSlider.availableWidth
                    height: 4
                    radius: 2
                    color: Theme.border

                    Rectangle {
                        width: volumeSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 2
                        color: Theme.accent
                    }
                }
                handle: Rectangle {
                    x: volumeSlider.leftPadding + volumeSlider.visualPosition
                       * (volumeSlider.availableWidth - width)
                    y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
                    width: 14
                    height: 14
                    radius: 7
                    color: volumeSlider.pressed ? "#7FD4FF" : Theme.accent
                }
            }

            Text {
                text: backend.volume < 0 ? "—" : backend.volume + "/" + backend.volumeMax
                color: Theme.muted
                font.pixelSize: 11
                font.family: "monospace"
            }
        }

        Text {
            Layout.fillWidth: true
            visible: backend.volumeLocked
            text: "The phone did not apply the change. Android only routes volume keys to the media stream while media is playing; some ROMs block shell volume control entirely."
            color: Theme.warning
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
        }

        // ---- Transfer ----------------------------------------------
        Text {
            Layout.topMargin: 6
            text: "TRANSFER"
            color: Theme.faint
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 1.2
            font.family: Theme.fontFamily
        }

        // Transfer progress
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 64
            radius: 9
            visible: backend.transferStatus !== "idle" && backend.transferStatus !== "cancelled"
            color: Theme.surfaceAlt
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: backend.transferFileName
                        color: Theme.text
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                    Text {
                        text: backend.transferStatus === "completed" ? "✓ Done"
                            : backend.transferStatus === "failed" ? "✗ Failed"
                            : backend.transferProgress + "%"
                        color: backend.transferStatus === "completed" ? Theme.success
                            : backend.transferStatus === "failed" ? Theme.danger
                            : Theme.accent
                        font.pixelSize: 11
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    implicitHeight: 4
                    from: 0
                    to: 100
                    value: backend.transferProgress
                    indeterminate: backend.transferStatus === "transferring" && backend.transferProgress === 0
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: backend.transferBytes > 0
                              ? (backend.transferBytes / 1024).toFixed(0) + " KB / " + (backend.transferTotal / 1024).toFixed(0) + " KB"
                              : ""
                        color: Theme.muted
                        font.pixelSize: 10
                        font.family: Theme.fontFamily
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: backend.transferStatus === "transferring"
                        implicitWidth: 46
                        implicitHeight: tools.smallButtonHeight
                        radius: 6
                        color: cancelMa.containsMouse ? Theme.surfaceHover : "transparent"
                        border.color: Theme.border
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: Theme.danger
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                        }
                        MouseArea {
                            id: cancelMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: backend.cancelTransfer()
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tools.buttonHeight
            radius: 9
            color: sf.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
            border.color: Theme.border
            border.width: 1
            Text {
                anchors.centerIn: parent
                text: "Send file to phone…"
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            MouseArea {
                id: sf
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sendDialog.open()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tools.buttonHeight
            radius: 9
            color: ss.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
            border.color: Theme.border
            border.width: 1
            Text {
                anchors.centerIn: parent
                text: "Save screenshot…"
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            MouseArea {
                id: ss
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: shotDialog.open()
            }
        }

    // Inline screenshot preview
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 120
        radius: 9
        visible: backend.lastScreenshot.length > 0
        color: Theme.surfaceAlt
        border.color: Theme.border
        border.width: 1

        Image {
            anchors.fill: parent
            anchors.margins: 6
            source: backend.lastScreenshot
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
    }

        // ---- Audio -------------------------------------------------
        Text {
            Layout.topMargin: 6
            text: "AUDIO OUTPUT"
            color: Theme.faint
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 1.2
            font.family: Theme.fontFamily
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { id: "phone", label: "Phone" },
                    { id: "laptop", label: "Laptop" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: tools.buttonHeight
                    radius: 9
                    color: backend.audioMode === modelData.id ? Theme.accentSoft : Theme.surfaceAlt
                    border.color: backend.audioMode === modelData.id ? Theme.accent : Theme.border
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: backend.audioMode === modelData.id ? Theme.accent : Theme.muted
                        font.pixelSize: 12
                        font.bold: backend.audioMode === modelData.id
                        font.family: Theme.fontFamily
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: backend.audioMode = modelData.id
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: backend.audioMode === "laptop"
                  ? "Phone audio is forwarded to your laptop speakers."
                  : "Audio plays through the phone's speaker."
            color: Theme.muted
            font.pixelSize: 11
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
        }

        // ---- Screen control -----------------------------------------
        Text {
            Layout.topMargin: 6
            text: "SCREEN CONTROL"
            color: Theme.faint
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 1.2
            font.family: Theme.fontFamily
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tools.buttonHeight
            radius: 9
            enabled: backend.streaming
            color: !enabled ? Theme.surfaceAlt
                 : (phoneMa.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
            border.color: Theme.border
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: backend.screenOn
                      ? "Turn phone screen off (laptop stays on)"
                      : "Turn phone screen on"
                color: parent.enabled ? Theme.text : Theme.faint
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            MouseArea {
                id: phoneMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: backend.setScreenOn(!backend.screenOn)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tools.buttonHeight
            radius: 9
            enabled: backend.streaming
            color: !enabled ? Theme.surfaceAlt
                 : (bothMa.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt)
            border.color: Theme.border
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: (!backend.screenOn && !backend.mirrorOn)
                      ? "Turn phone + laptop display on"
                      : "Turn phone + laptop display off"
                color: parent.enabled ? Theme.text : Theme.faint
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            MouseArea {
                id: bothMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const restore = !backend.screenOn && !backend.mirrorOn;
                    backend.setScreenOn(restore);
                    backend.setMirrorOn(restore);
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: "Use the first button to keep working from the laptop; the second blanks both displays."
            color: Theme.faint
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            font.family: Theme.fontFamily
        }

        // ---- Status ------------------------------------------------
        Text {
            Layout.topMargin: 6
            text: "STATUS"
            color: Theme.faint
            font.pixelSize: 10
            font.bold: true
            font.letterSpacing: 1.2
            font.family: Theme.fontFamily
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: backend.batteryLevel < 0
                      ? "Battery status unavailable"
                      : (backend.batteryLevel + "%"
                         + (backend.batteryTemperature > 0
                            ? " · " + (backend.batteryTemperature / 10).toFixed(1) + "°C" : "")
                         + (backend.charging ? " · charging" : ""))
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }

            Rectangle {
                implicitWidth: 62
                implicitHeight: tools.smallButtonHeight
                radius: 8
                color: rf.containsMouse ? Theme.surfaceHover : "transparent"
                border.color: Theme.border
                Text {
                    anchors.centerIn: parent
                    text: "Refresh"
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    id: rf
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        backend.refreshDeviceStatus();
                        backend.refreshVolume();
                    }
                }
            }
        }

        Item { Layout.fillHeight: true; implicitHeight: 8 }
    }

    FileDialog {
        id: sendDialog
        title: "Send file to phone"
        fileMode: FileDialog.OpenFile
        onAccepted: backend.sendFile(selectedFile)
    }

    FileDialog {
        id: shotDialog
        title: "Save screenshot"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "png"
        nameFilters: ["PNG images (*.png)"]
        onAccepted: backend.takeScreenshot(selectedFile)
    }
}
