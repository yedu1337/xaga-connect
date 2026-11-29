import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "."

ColumnLayout {
    id: devicePage

    property bool compact: false
    property int buttonHeight: compact ? 24 : 30
    property int bigButtonHeight: compact ? 30 : 36
    property int fieldHeight: compact ? 26 : 32

    spacing: compact ? 8 : 14

    // ---- Device card -----------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: deviceCol.implicitHeight + 28
        radius: Theme.radius
        color: Theme.surfaceAlt
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            id: deviceCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            RowLayout {
                spacing: 8
                Rectangle {
                    width: 8; height: 8; radius: 4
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
                    implicitWidth: tlabel.implicitWidth + 16
                    implicitHeight: 20
                    radius: 10
                    color: backend.transport === "usb" ? "#16324A" : "#1B3A2A"
                    Text {
                        id: tlabel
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
                text: backend.deviceModel.length ? backend.deviceModel : "No device"
                color: Theme.text
                font.pixelSize: 15
                font.bold: true
                font.family: Theme.fontFamily
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                visible: backend.deviceSerial.length > 0
                text: backend.deviceSerial
                color: Theme.faint
                font.pixelSize: 10
                font.family: "monospace"
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }
            Text {
                visible: backend.streaming
                text: (backend.transport === "usb" ? "USB" : "Wi-Fi")
                      + " · " + backend.videoWidth + "×" + backend.videoHeight
                      + " · " + backend.fps.toFixed(0) + " fps"
                color: Theme.muted
                font.pixelSize: 10
                font.family: Theme.fontFamily
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            // Battery / thermal state, polled over adb.
            RowLayout {
                visible: backend.batteryLevel >= 0
                spacing: 8

                Rectangle {
                    implicitWidth: 22; implicitHeight: 11; radius: 2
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
    }

    // ---- Connection mode -------------------------------------------
    Text {
        text: "CONNECTION MODE"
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
                { id: "auto", label: "Auto" },
                { id: "usb", label: "USB" },
                { id: "wireless", label: "Wireless" }
            ]
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: devicePage.buttonHeight
                radius: 9
                color: backend.mode === modelData.id ? Theme.accentSoft : Theme.surfaceAlt
                border.color: backend.mode === modelData.id ? Theme.accent : Theme.border
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: modelData.label
                    color: backend.mode === modelData.id ? Theme.accent : Theme.muted
                    font.pixelSize: 12
                    font.bold: backend.mode === modelData.id
                    font.family: Theme.fontFamily
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: backend.mode = modelData.id
                }
            }
        }
    }

    // ---- Primary action --------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: devicePage.bigButtonHeight
        radius: 10
        color: ma.pressed ? "#3AA9E0" : Theme.accent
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
            id: ma
            anchors.fill: parent
            enabled: !backend.busy
            cursorShape: Qt.PointingHandCursor
            onClicked: backend.streaming ? backend.disconnectDevice() : backend.connectDevice()
        }
    }

    // ---- Quality ---------------------------------------------------
    Text {
        text: "QUALITY"
        color: Theme.faint
        font.pixelSize: 10
        font.bold: true
        font.letterSpacing: 1.2
        font.family: Theme.fontFamily
    }

    ComboBox {
        id: profileBox
        Layout.fillWidth: true
        implicitHeight: devicePage.fieldHeight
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
            color: Theme.surfaceAlt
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

    // ---- Wireless --------------------------------------------------
    Text {
        text: "WIRELESS"
        color: Theme.faint
        font.pixelSize: 10
        font.bold: true
        font.letterSpacing: 1.2
        font.family: Theme.fontFamily
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: devicePage.buttonHeight
        radius: 9
        color: wma.containsMouse ? Theme.surfaceHover : Theme.surfaceAlt
        border.color: Theme.border
        border.width: 1
        Text {
            anchors.centerIn: parent
            text: "Enable wireless ADB"
            color: Theme.text
            font.pixelSize: 12
            font.family: Theme.fontFamily
        }
        MouseArea {
            id: wma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: confirmDialog.open()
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
            text: "This runs `adb tcpip 5555` on the phone over USB, which restarts adbd in TCP mode, then connects over your local network.\n\nThe phone and laptop must be on the same Wi-Fi. Wireless ADB is unencrypted on the LAN — only use it on a network you trust. You can revert it with `adb usb`."
        }
    }
}
