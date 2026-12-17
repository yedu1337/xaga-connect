import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ColumnLayout {
    id: devicePage

    property bool compact: false
    property int buttonHeight: compact ? 30 : 34
    property int bigButtonHeight: compact ? 34 : 40

    spacing: compact ? 10 : 14

    // ---- Device card -------------------------------------------------
    AppCard {
        Layout.fillWidth: true
        pad: compact ? 12 : 16
        gap: compact ? 8 : 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 9

            Rectangle {
                Layout.preferredWidth: 9
                Layout.preferredHeight: 9
                radius: 5
                color: backend.state === "streaming" ? Theme.success
                     : backend.state === "connecting" ? Theme.warning
                     : backend.state === "error" ? Theme.danger
                     : Theme.faint
            }
            Text {
                text: backend.state === "streaming" ? "Connected"
                    : backend.state === "connecting" ? "Connecting…"
                    : backend.state === "error" ? "Error"
                    : "Not connected"
                color: Theme.text
                font.pixelSize: 12
                font.bold: true
                font.family: Theme.fontFamily
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                visible: backend.transport !== "none"
                implicitWidth: transportLabel.implicitWidth + 18
                implicitHeight: 21
                radius: 11
                color: backend.transport === "usb" ? "#16324A" : "#1B3A2A"

                Text {
                    id: transportLabel
                    anchors.centerIn: parent
                    text: backend.transport === "usb" ? "USB" : "Wi-Fi"
                    color: backend.transport === "usb" ? Theme.accent : Theme.success
                    font.pixelSize: 10
                    font.bold: true
                    font.family: Theme.fontFamily
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: backend.deviceModel.length ? backend.deviceModel : "No device"
            color: Theme.text
            font.pixelSize: 16
            font.bold: true
            font.family: Theme.fontFamily
            elide: Text.ElideRight
        }
        Text {
            visible: backend.deviceSerial.length > 0
            Layout.fillWidth: true
            text: backend.deviceSerial
            color: Theme.faint
            font.pixelSize: 10
            font.family: "monospace"
            elide: Text.ElideMiddle
        }
        Text {
            visible: backend.streaming
            Layout.fillWidth: true
            text: (backend.transport === "usb" ? "USB" : "Wi-Fi")
                  + " · " + backend.videoWidth + "×" + backend.videoHeight
                  + " · " + backend.fps.toFixed(0) + " fps"
            color: Theme.muted
            font.pixelSize: 11
            font.family: Theme.fontFamily
            wrapMode: Text.WordWrap
        }

        RowLayout {
            visible: backend.batteryLevel >= 0
            Layout.fillWidth: true
            spacing: 9

            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 12
                radius: 3
                color: "transparent"
                border.color: Theme.faint
                border.width: 1

                Rectangle {
                    x: 1; y: 1
                    width: (parent.width - 2) * Math.max(0, Math.min(100, backend.batteryLevel)) / 100
                    height: parent.height - 2
                    radius: 2
                    color: backend.charging ? Theme.success
                         : backend.batteryLevel <= 15 ? Theme.danger
                         : Theme.text
                }
                Rectangle {
                    anchors.left: parent.right
                    anchors.leftMargin: 1
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2; height: 6; radius: 1
                    color: Theme.faint
                }
            }
            Text {
                text: backend.batteryLevel + "%"
                color: Theme.text
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            Text {
                visible: backend.batteryTemperature > 0
                text: (backend.batteryTemperature / 10).toFixed(1) + "°C"
                color: Theme.muted
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            Text {
                visible: backend.charging
                text: "charging"
                color: Theme.success
                font.pixelSize: 11
                font.family: Theme.fontFamily
            }
            Item { Layout.fillWidth: true }
        }
    }

    // ---- Connection --------------------------------------------------
    AppCard {
        Layout.fillWidth: true
        pad: compact ? 12 : 16
        gap: compact ? 8 : 11

        SectionLabel { text: "CONNECTION MODE" }

        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            Repeater {
                model: [
                    { id: "auto", label: "Auto" },
                    { id: "usb", label: "USB" },
                    { id: "wireless", label: "Wireless" }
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

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: devicePage.bigButtonHeight
            radius: 10
            color: connectMa.pressed ? "#3AA9E0" : Theme.accent
            opacity: backend.busy ? 0.6 : 1.0

            Text {
                anchors.centerIn: parent
                text: backend.streaming ? "Disconnect"
                    : backend.busy ? "Connecting…"
                    : "Connect"
                color: "#06121A"
                font.pixelSize: 13
                font.bold: true
                font.family: Theme.fontFamily
            }
            MouseArea {
                id: connectMa
                anchors.fill: parent
                enabled: !backend.busy
                cursorShape: Qt.PointingHandCursor
                onClicked: backend.streaming ? backend.disconnectDevice() : backend.connectDevice()
            }
        }
    }

    // ---- Picture quality --------------------------------------------
    AppCard {
        Layout.fillWidth: true
        pad: compact ? 12 : 16
        gap: compact ? 8 : 11

        SectionLabel { text: "PICTURE QUALITY" }

        ComboBox {
            id: profileBox
            Layout.fillWidth: true
            implicitHeight: devicePage.buttonHeight + 2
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
                leftPadding: 12
                text: profileBox.displayText
                color: Theme.text
                font.pixelSize: 12
                font.family: Theme.fontFamily
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 9
                color: Theme.surface
                border.color: Theme.border
                border.width: 1
            }
            indicator: Text {
                x: profileBox.width - width - 12
                y: (profileBox.height - height) / 2
                text: "▾"
                color: Theme.muted
                font.pixelSize: 12
            }
            popup: Popup {
                y: profileBox.height + 4
                width: profileBox.width
                padding: 4
                background: Rectangle {
                    color: Theme.surfaceAlt
                    border.color: Theme.border
                    radius: 10
                }
                contentItem: ListView {
                    implicitHeight: contentHeight
                    model: profileBox.popup.visible ? profileBox.delegateModel : null
                    currentIndex: profileBox.highlightedIndex
                    clip: true
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: backend.maxSize === 0
                  ? ("Native · " + backend.maxFps + " fps · " + (backend.bitRate / 1000000).toFixed(0) + " Mbps")
                  : (backend.maxSize + "px · " + backend.maxFps + " fps · " + (backend.bitRate / 1000000).toFixed(0) + " Mbps")
            color: Theme.muted
            font.pixelSize: 11
            font.family: Theme.fontFamily
            wrapMode: Text.WordWrap
        }
        Text {
            Layout.fillWidth: true
            text: "Changing the profile restarts the stream with new encoder settings."
            color: Theme.faint
            font.pixelSize: 10
            font.family: Theme.fontFamily
            wrapMode: Text.WordWrap
        }
    }

    // ---- Wireless ----------------------------------------------------
    AppCard {
        Layout.fillWidth: true
        pad: compact ? 12 : 16
        gap: compact ? 8 : 11

        SectionLabel { text: "WIRELESS ADB" }

        Connections {
            target: backend
            function onWirelessHostChanged() {
                if (!wirelessAddress.activeFocus)
                    wirelessAddress.text = backend.wirelessHost
            }
        }

        AppButton {
            Layout.fillWidth: true
            controlHeight: devicePage.buttonHeight
            actionable: backend.usbAvailable || backend.wirelessHost.length > 0
            label: backend.usbAvailable || !backend.wirelessHost.length
                   ? "Enable wireless ADB"
                   : "Reconnect wireless"
            onClicked: backend.usbAvailable
                       ? confirmDialog.open()
                       : backend.connectToHost(backend.wirelessHost)
        }
        Text {
            Layout.fillWidth: true
            text: backend.usbAvailable
                  ? "Runs adb tcpip 5555 over USB. Unencrypted on your network — use only a network you trust."
                  : (backend.wirelessHost.length
                     ? "Connects to " + backend.wirelessHost + " automatically when available."
                     : "Connect the phone over USB once to enable wireless ADB.")
            color: Theme.faint
            font.pixelSize: 10
            font.family: Theme.fontFamily
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            TextField {
                id: wirelessAddress
                Layout.fillWidth: true
                implicitHeight: devicePage.buttonHeight
                placeholderText: "ip:5555"
                text: backend.wirelessHost
                color: Theme.text
                placeholderTextColor: Theme.faint
                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter
                font.pixelSize: 11
                font.family: "monospace"
                leftPadding: 10
                rightPadding: 10
                background: Rectangle {
                    radius: 9
                    color: Theme.surface
                    border.color: wirelessAddress.activeFocus ? Theme.accent : Theme.border
                    border.width: 1
                }
            }
            AppButton {
                Layout.preferredWidth: 92
                controlHeight: devicePage.buttonHeight
                label: "Connect"
                onClicked: backend.connectToHost(wirelessAddress.text)
            }
        }
        Text {
            Layout.fillWidth: true
            text: "Phone and laptop must share a Wi-Fi network or the phone's hotspot. Revert with adb usb."
            color: Theme.faint
            font.pixelSize: 10
            font.family: Theme.fontFamily
            wrapMode: Text.WordWrap
        }
    }

    Item { Layout.fillHeight: true }

    Dialog {
        id: confirmDialog
        title: "Enable wireless ADB?"
        modal: true
        anchors.centerIn: parent
        width: 420
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: backend.enableWireless()

        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: 12
            text: "This runs adb tcpip 5555 on the phone over USB. adbd restarts and the USB link drops briefly, then the app connects over the network and remembers the address.\n\nThe phone and laptop must share a Wi-Fi network or the phone's hotspot. Wireless ADB is unencrypted on that network — only use a network you trust. Revert with adb usb; a phone reboot also reverts it."
        }
    }
}
