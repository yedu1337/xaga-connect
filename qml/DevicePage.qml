import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

Flickable {
    id: devicePage

    property bool compact: false
    property int buttonHeight: compact ? 28 : 30
    property int bigButtonHeight: compact ? 32 : 34

    contentWidth: width
    contentHeight: content.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
        width: 6
    }

    ColumnLayout {
        id: content
        width: devicePage.width
        spacing: devicePage.compact ? 8 : 10

        // ---- Device / status -----------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: devicePage.compact ? 10 : 12
            gap: devicePage.compact ? 6 : 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    color: backend.state === "streaming" ? Theme.success
                         : backend.state === "connecting" ? Theme.accent
                         : backend.state === "error" ? Theme.danger
                         : "#5C6A79"

                    SequentialAnimation on opacity {
                        running: backend.state === "connecting"
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.35; to: 1.0; duration: 700; easing.type: Easing.InOutQuad }
                        NumberAnimation { from: 1.0; to: 0.35; duration: 700; easing.type: Easing.InOutQuad }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: backend.state === "streaming" ? "Connected"
                        : backend.state === "connecting" ? "Connecting…"
                        : backend.state === "error" ? "Connection error"
                        : "Ready to connect"
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                    elide: Text.ElideRight
                }
                Rectangle {
                    visible: backend.transport !== "none"
                    implicitWidth: transportLabel.implicitWidth + 14
                    implicitHeight: 18
                    radius: 9
                    color: backend.transport === "usb" ? "#142B3D" : "#163126"
                    border.color: backend.transport === "usb" ? "#2A5570" : "#2D5A43"
                    border.width: 1

                    Text {
                        id: transportLabel
                        anchors.centerIn: parent
                        text: backend.transport === "usb" ? "USB" : "Wi-Fi"
                        color: backend.transport === "usb" ? Theme.accent : Theme.success
                        font.pixelSize: 9
                        font.bold: true
                        font.family: Theme.fontFamily
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: backend.deviceModel.length ? backend.deviceModel : "No phone detected"
                color: Theme.text
                font.pixelSize: devicePage.compact ? 14 : 15
                font.bold: true
                font.family: Theme.fontFamily
                elide: Text.ElideRight
            }

            Text {
                visible: backend.deviceSerial.length > 0
                Layout.fillWidth: true
                text: backend.deviceSerial
                color: Theme.faint
                font.pixelSize: 9
                font.family: "monospace"
                elide: Text.ElideMiddle
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: backend.streaming || backend.batteryLevel >= 0

                Rectangle {
                    visible: backend.batteryLevel >= 0
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 10
                    radius: 2
                    color: "transparent"
                    border.color: Theme.faint
                    border.width: 1
                    Rectangle {
                        x: 1; y: 1
                        width: (parent.width - 2) * Math.max(0, Math.min(100, backend.batteryLevel)) / 100
                        height: parent.height - 2
                        radius: 1
                        color: backend.charging ? Theme.success
                             : backend.batteryLevel <= 15 ? Theme.danger
                             : Theme.text
                    }
                    Rectangle {
                        anchors.left: parent.right
                        anchors.leftMargin: 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2; height: 5; radius: 1
                        color: Theme.faint
                    }
                }
                Text {
                    visible: backend.batteryLevel >= 0
                    Layout.fillWidth: backend.batteryLevel >= 0
                    text: backend.batteryLevel + "%"
                          + (backend.charging ? " ⚡" : "")
                          + (backend.batteryTemperature > 0 ? "  " + (backend.batteryTemperature / 10).toFixed(1) + "°C" : "")
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                    elide: Text.ElideRight
                }
                Text {
                    visible: backend.streaming
                    Layout.fillWidth: backend.batteryLevel < 0
                    text: backend.videoWidth + "×" + backend.videoHeight + " · " + backend.fps.toFixed(0) + " fps"
                    color: Theme.muted
                    font.pixelSize: 10
                    font.family: Theme.fontFamily
                    elide: Text.ElideRight
                    horizontalAlignment: backend.batteryLevel < 0 ? Text.AlignLeft : Text.AlignRight
                }
            }
        }

        // ---- Connection ----------------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: devicePage.compact ? 10 : 12
            gap: devicePage.compact ? 6 : 8

            SectionLabel { text: "CONNECTION" }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "auto", label: "Auto" },
                        { id: "usb", label: "USB" },
                        { id: "wireless", label: "Wi-Fi" }
                    ]
                    delegate: AppButton {
                        required property var modelData
                        Layout.fillWidth: true
                        controlHeight: devicePage.buttonHeight
                        label: modelData.label
                        selected: backend.mode === modelData.id
                        onClicked: backend.mode = modelData.id
                    }
                }
            }

            AppButton {
                Layout.fillWidth: true
                controlHeight: devicePage.bigButtonHeight
                primary: !backend.streaming
                label: backend.streaming ? "Disconnect"
                    : backend.busy ? "Connecting…"
                    : "Connect"
                hint: backend.streaming ? "End the current session" : ""
                actionable: !backend.busy
                onClicked: backend.streaming ? backend.disconnectDevice() : backend.connectDevice()
            }

            Text {
                Layout.fillWidth: true
                text: "Auto prefers USB and falls back to your saved wireless address."
                color: Theme.faint
                font.pixelSize: 9
                font.family: Theme.fontFamily
                wrapMode: Text.WordWrap
            }
        }

        // ---- Quality -------------------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: devicePage.compact ? 10 : 12
            gap: devicePage.compact ? 6 : 8

            SectionLabel { text: "PICTURE QUALITY" }

            ComboBox {
                id: profileBox
                Layout.fillWidth: true
                implicitHeight: devicePage.buttonHeight
                model: backend.profiles
                textRole: "name"
                valueRole: "id"

                Component.onCompleted: {
                    for (let i = 0; i < model.length; ++i) {
                        if (model[i].id === backend.profile) {
                            currentIndex = i;
                            break;
                        }
                    }
                }
                onActivated: backend.setProfile(currentValue)

                contentItem: Text {
                    leftPadding: 10
                    text: profileBox.displayText
                    color: Theme.text
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                background: Rectangle {
                    radius: 8
                    color: Theme.surface
                    border.color: profileBox.activeFocus ? Theme.accent : Theme.border
                    border.width: 1
                }
                indicator: Text {
                    x: profileBox.width - width - 10
                    y: (profileBox.height - height) / 2
                    text: "▾"
                    color: Theme.muted
                    font.pixelSize: 11
                }
                popup: Popup {
                    y: profileBox.height + 4
                    width: profileBox.width
                    padding: 4
                    background: Rectangle {
                        color: Theme.surfaceAlt
                        border.color: Theme.border
                        radius: 8
                    }
                    contentItem: ListView {
                        implicitHeight: contentHeight
                        model: profileBox.popup.visible ? profileBox.delegateModel : null
                        currentIndex: profileBox.highlightedIndex
                        clip: true
                    }
                }
                delegate: ItemDelegate {
                    width: profileBox.width
                    implicitHeight: 30
                    contentItem: Text {
                        text: (modelData && modelData.name) ? modelData.name : ""
                        color: Theme.text
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    background: Rectangle {
                        radius: 6
                        color: highlighted ? Theme.surfaceHover : "transparent"
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: (backend.maxSize === 0 ? "Native" : backend.maxSize + "px")
                      + " · " + backend.maxFps + " fps · " + (backend.bitRate / 1000000).toFixed(0) + " Mbps"
                      + (backend.streaming ? "  ·  restarts stream on change" : "")
                color: Theme.faint
                font.pixelSize: 10
                font.family: Theme.fontFamily
                wrapMode: Text.WordWrap
            }
        }

        // ---- Wireless ------------------------------------------------
        AppCard {
            Layout.fillWidth: true
            pad: devicePage.compact ? 10 : 12
            gap: devicePage.compact ? 6 : 8

            RowLayout {
                Layout.fillWidth: true
                SectionLabel { text: "WIRELESS ADB"; Layout.fillWidth: true }
                Text {
                    text: backend.wirelessHost.length > 0 ? backend.wirelessHost : "not set"
                    color: backend.wirelessHost.length > 0 ? Theme.muted : Theme.faint
                    font.pixelSize: 9
                    font.family: "monospace"
                    elide: Text.ElideMiddle
                    Layout.maximumWidth: 84
                }
            }

            Connections {
                target: backend
                function onWirelessHostChanged() {
                    if (!wirelessAddress.activeFocus)
                        wirelessAddress.text = backend.wirelessHost
                }
            }

            Text {
                Layout.fillWidth: true
                text: "Use USB once to enable wireless. The address is saved and reconnects automatically."
                color: Theme.faint
                font.pixelSize: 9
                font.family: Theme.fontFamily
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                TextField {
                    id: wirelessAddress
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: devicePage.buttonHeight
                    placeholderText: "Phone IP"
                    text: backend.wirelessHost
                    color: Theme.text
                    placeholderTextColor: "#5E6C7B"
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter
                    font.pixelSize: 10
                    font.family: "monospace"
                    leftPadding: 10
                    rightPadding: 10
                    background: Rectangle {
                        radius: 8
                        color: Theme.surface
                        border.color: wirelessAddress.activeFocus ? Theme.accent : Theme.border
                        border.width: 1
                    }
                    onAccepted: backend.connectToHost(wirelessAddress.text)
                }
                AppButton {
                    Layout.preferredWidth: 68
                    controlHeight: devicePage.buttonHeight
                    label: "Connect"
                    onClicked: backend.connectToHost(wirelessAddress.text)
                }
            }

            AppButton {
                Layout.fillWidth: true
                controlHeight: devicePage.buttonHeight
                actionable: backend.usbAvailable || backend.wirelessHost.length > 0
                label: backend.usbAvailable ? "Enable wireless over USB" : "Reconnect saved address"
                hint: backend.usbAvailable ? "Runs adb tcpip 5555 once" : ""
                onClicked: backend.usbAvailable
                           ? confirmDialog.open()
                           : backend.connectToHost(backend.wirelessHost)
            }
        }

        Item { Layout.preferredHeight: 4 }
    }

    Dialog {
        id: confirmDialog
        title: "Enable wireless ADB?"
        modal: true
        anchors.centerIn: Overlay.overlay
        width: 420
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: backend.enableWireless()

        contentItem: Text {
            width: 360
            wrapMode: Text.WordWrap
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: 12
            text: "This runs adb tcpip 5555 on the phone over USB. adbd restarts and the USB link drops briefly, then the app connects over the network and remembers the address.\n\nThe phone and laptop must be on the same Wi-Fi. Wireless ADB is unencrypted on the LAN — only use it on a network you trust. You can revert it with `adb usb`."
        }
    }
}
