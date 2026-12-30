import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    spacing: 10

    Timer {
        interval: 5000
        running: BluetoothPanelState.open
        repeat: true
        triggeredOnStart: true
        onTriggered: System.scanBluetooth()
    }

    // ── Cabecera ──────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        Rectangle {
            width: 40; height: 40; radius: 13
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)

            Text {
                anchors.centerIn: parent
                text: System.btAvailable && System.btPowered ? "󰂯" : "󰂲"
                color: System.btAvailable && System.btPowered ? Theme.accent : Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 19
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                text: "Bluetooth"
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 14
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                text: !System.btAvailable ? "No disponible"
                    : (System.btStatus !== "" ? System.btStatus
                        : (System.btPowered ? "Encendido" : "Apagado"))
                color: Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }

        // Interruptor de radio Bluetooth
        Rectangle {
            property real jellyX: 1
            property real jellyY: 1
            id: btToggle
            visible: System.btAvailable
            width: 42; height: 22; radius: 11
            color: System.btPowered ? Theme.accent : Theme.bgInput
            border.color: System.btPowered ? Theme.accent : Theme.borderFocus
            border.width: 1

            transform: Scale {
                origin.x: btToggle.width / 2
                origin.y: btToggle.height / 2
                xScale: btToggle.jellyX
                yScale: btToggle.jellyY
            }

            Rectangle {
                width: 16; height: 16; radius: 8
                anchors.verticalCenter: parent.verticalCenter
                x: System.btPowered ? (parent.width - width - 3) : 3
                color: System.btPowered ? Theme.onAccent : Theme.fgMute
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            }

            GummyMouseArea {
                id: btToggleMa
                anchors.fill: parent
                onClicked: System.toggleBluetoothPower()
            }
        }
    }

    // ── Lista de dispositivos ─────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Text {
            Layout.fillWidth: true
            text: "Dispositivos"
            color: Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 10
            font.bold: true
        }

        Text {
            property real jellyX: 1
            property real jellyY: 1
            id: btScanIcon
            visible: System.btAvailable && System.btPowered
            text: System.btScanning ? "󰄉" : "󰑐"
            color: System.btScanning || btScanMa.containsMouse ? Theme.accent : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 14

            transform: Scale {
                origin.x: btScanIcon.width / 2
                origin.y: btScanIcon.height / 2
                xScale: btScanIcon.jellyX
                yScale: btScanIcon.jellyY
            }

            GummyMouseArea {
                id: btScanMa
                anchors.fill: parent
                anchors.margins: -4
                onClicked: System.startBtDiscovery()
            }
        }
    }

    Text {
        visible: !System.btAvailable || !System.btPowered || System.btDevices.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 2
        wrapMode: Text.WordWrap
        text: !System.btAvailable
            ? "No se encontró un adaptador Bluetooth."
            : (!System.btPowered
                ? "Bluetooth apagado. Enciéndelo con el interruptor de arriba."
                : (System.btScanning
                    ? "Escaneando dispositivos cercanos..."
                    : "Sin dispositivos en la lista. Toca 󰑐 arriba para buscar."))
        color: Theme.fgMute
        font.family: Theme.font
        font.pixelSize: 10
    }

    Flickable {
        id: btScroll
        visible: System.btAvailable && System.btPowered && System.btDevices.length > 0
        Layout.fillWidth: true
        implicitHeight: Math.min(220, Math.max(40, btCol.implicitHeight + 2))
        contentWidth: width
        contentHeight: btCol.implicitHeight
        boundsBehavior: Flickable.DragAndOvershootBounds
        clip: true

        ColumnLayout {
            id: btCol
            width: btScroll.width
            spacing: 5

            Repeater {
                model: System.btDevices

                delegate: Rectangle {
                    property real jellyX: 1
                    property real jellyY: 1
                    id: btRow
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: Theme.radiusSm
                    color: btMouse.containsMouse
                        ? Theme.bgCardHover
                        : (modelData.connected ? Theme.bgSurface : "transparent")

                    transform: Scale {
                        origin.x: btRow.width / 2
                        origin.y: btRow.height / 2
                        xScale: btRow.jellyX
                        yScale: btRow.jellyY
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                        spacing: 6

                        Text {
                            text: "󰂯"
                            color: modelData.connected || btMouse.containsMouse ? Theme.accent : Theme.fgMute
                            font.family: Theme.font; font.pixelSize: 12
                        }
                        Text {
                            text: modelData.name
                            color: modelData.connected ? Theme.fg : Theme.fgDim
                            font.family: Theme.font; font.pixelSize: 11
                            font.bold: modelData.connected
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            width: 36; height: 18; radius: 9
                            color: modelData.connected ? Theme.accent : Theme.bgInput
                            border.color: modelData.connected ? Theme.accent : Theme.borderCard
                            border.width: 1

                            Rectangle {
                                width: 12; height: 12; radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                x: modelData.connected ? (parent.width - width - 3) : 3
                                color: modelData.connected ? Theme.onAccent : Theme.fgMute
                                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                            }
                        }
                    }

                    GummyMouseArea {
                        id: btMouse
                        anchors.fill: parent
                        intensity: 0.55
                        onClicked: System.toggleBtDevice(modelData.mac, modelData.connected)
                    }
                }
            }
        }
    }
}
