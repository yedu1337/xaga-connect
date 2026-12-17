import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "."

Flickable {
    id: tools

    property string lastClipboard: ""
    property bool compact: false
    property int buttonHeight: compact ? 28 : 30
    property int smallButtonHeight: compact ? 26 : 28

    contentWidth: width
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
        width: 6
    }

    Connections {
        target: backend
        function onClipboardReceived(text) { tools.lastClipboard = text }
    }

    ColumnLayout {
        id: content
        width: tools.width
        spacing: tools.compact ? 8 : 10

        // ---- Clipboard ---------------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: tools.compact ? 10 : 12
            gap: tools.compact ? 6 : 8

            RowLayout {
                Layout.fillWidth: true
                SectionLabel { text: "CLIPBOARD"; Layout.fillWidth: true }
                Text {
                    text: backend.clipboardSyncEnabled ? "auto-pull on" : "manual"
                    color: Theme.faint
                    font.pixelSize: 9
                    font.family: Theme.fontFamily
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                AppButton {
                    Layout.fillWidth: true
                    controlHeight: tools.buttonHeight
                    label: "Send to phone"
                    hint: "Uses host clipboard"
                    onClicked: backend.sendHostClipboard()
                }
                AppButton {
                    Layout.fillWidth: true
                    controlHeight: tools.buttonHeight
                    label: "Get from phone"
                    hint: "Pulls phone clipboard"
                    onClicked: backend.pullClipboard()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: tools.lastClipboard.length > 0 ? (tools.compact ? 64 : 72) : 40
                radius: 8
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                TextArea {
                    anchors.fill: parent
                    anchors.margins: 8
                    readOnly: true
                    wrapMode: TextArea.Wrap
                    color: Theme.text
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                    placeholderText: "Phone clipboard will appear here…"
                    placeholderTextColor: "#5E6C7B"
                    text: tools.lastClipboard
                    background: null
                    selectByMouse: true
                }
            }

            AppButton {
                Layout.fillWidth: true
                visible: tools.lastClipboard.length > 0
                controlHeight: tools.smallButtonHeight
                label: "Copy to this computer"
                onClicked: backend.copyToHostClipboard(tools.lastClipboard)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: "Auto-pull every 5 s"
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                    elide: Text.ElideRight
                }
                Switch {
                    checked: backend.clipboardSyncEnabled
                    onToggled: backend.clipboardSyncEnabled = checked
                    implicitHeight: 24
                    scale: 0.8
                }
            }
        }

        // ---- Media & audio -----------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: tools.compact ? 10 : 12
            gap: tools.compact ? 6 : 8

            SectionLabel { text: "MEDIA & AUDIO" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { label: "⏮", hint: "Prev", action: "prev" },
                        { label: "⏯", hint: "Play", action: "playpause" },
                        { label: "⏭", hint: "Next", action: "next" }
                    ]
                    delegate: AppButton {
                        required property var modelData
                        Layout.fillWidth: true
                        controlHeight: tools.buttonHeight
                        label: modelData.label
                        hint: modelData.hint
                        onClicked: backend.mediaAction(modelData.action)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Volume"
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                }

                Slider {
                    id: volumeSlider
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: 24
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
                    color: Theme.faint
                    font.pixelSize: 10
                    font.family: "monospace"
                    Layout.preferredWidth: 42
                    horizontalAlignment: Text.AlignRight
                }
            }

            Text {
                Layout.fillWidth: true
                visible: backend.volumeLocked
                text: "Volume change was not applied on this ROM."
                color: Theme.warning
                font.pixelSize: 9
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
                opacity: 0.7
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Sound"
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                    Layout.preferredWidth: 42
                }

                Repeater {
                    model: [
                        { id: "phone", label: "Phone" },
                        { id: "laptop", label: "Laptop" }
                    ]
                    delegate: AppButton {
                        required property var modelData
                        Layout.fillWidth: true
                        controlHeight: tools.smallButtonHeight
                        label: modelData.label
                        selected: backend.audioMode === modelData.id
                        onClicked: backend.audioMode = modelData.id
                    }
                }
            }
        }

        // ---- Files -------------------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: tools.compact ? 10 : 12
            gap: tools.compact ? 6 : 8

            SectionLabel { text: "FILES & SCREENSHOT" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                AppButton {
                    Layout.fillWidth: true
                    controlHeight: tools.buttonHeight
                    label: "Send file"
                    hint: "Saves to Download"
                    onClicked: sendDialog.open()
                }
                AppButton {
                    Layout.fillWidth: true
                    controlHeight: tools.buttonHeight
                    label: "Screenshot"
                    hint: "Capture mirror frame"
                    onClicked: shotDialog.open()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                visible: backend.transferStatus !== "idle" && backend.transferStatus !== "cancelled"
                implicitHeight: transferCol.implicitHeight + 16
                radius: 8
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: transferCol
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: backend.transferFileName
                            color: Theme.text
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            elide: Text.ElideMiddle
                        }
                        Text {
                            text: backend.transferStatus === "completed" ? "Done"
                                : backend.transferStatus === "failed" ? "Failed"
                                : backend.transferProgress + "%"
                            color: backend.transferStatus === "completed" ? Theme.success
                                : backend.transferStatus === "failed" ? Theme.danger
                                : Theme.accent
                            font.pixelSize: 10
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
                            Layout.fillWidth: true
                            text: backend.transferBytes > 0
                                  ? (backend.transferBytes / 1024).toFixed(0) + " KB / "
                                    + (backend.transferTotal / 1024).toFixed(0) + " KB"
                                  : ""
                            color: Theme.faint
                            font.pixelSize: 9
                            font.family: Theme.fontFamily
                            elide: Text.ElideMiddle
                        }
                        AppButton {
                            visible: backend.transferStatus === "transferring"
                            Layout.preferredWidth: 64
                            controlHeight: 24
                            label: "Cancel"
                            onClicked: backend.cancelTransfer()
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 96
                radius: 8
                visible: backend.lastScreenshot.length > 0
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                Image {
                    anchors.fill: parent
                    anchors.margins: 6
                    source: backend.lastScreenshot
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }
            }
        }

        // ---- Display & privacy -------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: tools.compact ? 10 : 12
            gap: tools.compact ? 6 : 8

            SectionLabel { text: "PHONE DISPLAY" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    radius: 7
                    color: "#18232E"
                    border.color: Theme.border
                    border.width: 1
                    implicitHeight: 22
                    Text {
                        id: phoneState
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: "Phone: " + (backend.screenOn ? "On" : "Off")
                        color: backend.screenOn ? Theme.success : Theme.warning
                        font.pixelSize: 9
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    radius: 7
                    color: "#18232E"
                    border.color: Theme.border
                    border.width: 1
                    implicitHeight: 22
                    Text {
                        id: laptopState
                        anchors.fill: parent
                        anchors.leftMargin: 7
                        anchors.rightMargin: 7
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: "Laptop: " + (backend.castingOn && backend.mirrorOn ? "Showing" : "Hidden")
                        color: (backend.castingOn && backend.mirrorOn) ? Theme.success : Theme.warning
                        font.pixelSize: 9
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                }
            }

            AppButton {
                Layout.fillWidth: true
                controlHeight: tools.buttonHeight
                actionable: backend.streaming
                label: backend.screenOn ? "Turn phone screen off" : "Turn phone screen on"
                hint: backend.screenOn ? "Laptop mirror stays on" : "Wake the phone panel"
                onClicked: backend.setScreenOn(!backend.screenOn)
            }
            AppButton {
                Layout.fillWidth: true
                controlHeight: tools.buttonHeight
                actionable: backend.streaming
                selected: !backend.castingOn
                label: backend.castingOn ? "Pause laptop mirror" : "Resume laptop mirror"
                hint: backend.castingOn ? "Phone stays on; hides video here" : "Show the phone on this computer again"
                onClicked: backend.setCasting(!backend.castingOn)
            }
            AppButton {
                Layout.fillWidth: true
                controlHeight: tools.buttonHeight
                actionable: backend.streaming
                label: backend.mirrorOn ? "Turn both screens off" : "Turn both screens on"
                hint: backend.mirrorOn ? "Phone panel off + laptop mirror hidden" : "Restore phone panel and laptop mirror"
                onClicked: backend.setBothDisplaysOn(!backend.mirrorOn)
            }
        }

        // ---- Status ------------------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: tools.compact ? 10 : 12
            gap: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    SectionLabel { text: "DEVICE STATUS" }
                    Text {
                        Layout.fillWidth: true
                        text: backend.batteryLevel < 0
                              ? "Battery status unavailable"
                              : ("Battery " + backend.batteryLevel + "%"
                                 + (backend.charging ? " · charging" : "")
                                 + (backend.batteryTemperature > 0
                                    ? " · " + (backend.batteryTemperature / 10).toFixed(1) + "°C" : ""))
                        color: Theme.muted
                        font.pixelSize: 10
                        font.family: Theme.fontFamily
                        wrapMode: Text.WordWrap
                    }
                }

                AppButton {
                    Layout.preferredWidth: 72
                    controlHeight: tools.smallButtonHeight
                    label: "Refresh"
                    onClicked: {
                        backend.refreshDeviceStatus();
                        backend.refreshVolume();
                    }
                }
            }
        }

        Item { Layout.preferredHeight: 2 }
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
