import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Panel individual de Bluetooth. Se despliega desde la barra al pasar el
// cursor sobre el icono de Bluetooth; misma forma que el panel de batería.
Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: BluetoothPanelState.open || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-bluetooth-panel"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.right: true
            margins.top: 60
            margins.right: 10
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr
            implicitHeight: win.modelData.height - Theme.barH - 20

            // Al abrirse toma el foco para que ESC funcione de inmediato.
            onVisibleChanged: if (visible) Qt.callLater(function() { panel.forceActiveFocus() })

            Timer {
                interval: 5000
                running: BluetoothPanelState.open
                repeat: true
                triggeredOnStart: true
                onTriggered: System.scanBluetooth()
            }

            DropReveal {
                target: panel
                open: BluetoothPanelState.open
                closeMs: 90
            }

            Shortcut {
                sequence: "Escape"
                onActivated: BluetoothPanelState.hide()
            }

            MouseArea {
                x: 0
                y: panel.height
                width: parent.width
                height: Math.max(0, parent.height - panel.height)
                onClicked: UIState.closeAll()
            }

            Item {
                id: panel

                readonly property real cr: 22
                readonly property real rightGap: 10
                readonly property real baseW: 340
                readonly property real fullH: Math.min(win.modelData.height - Theme.barH - 20,
                                                         contentCol.implicitHeight + 28)

                property real progress: 0

                x: parent.width - width
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                Binding {
                    target: BluetoothPanelState
                    property: "panelX"
                    value: modelData.width - panel.baseW - panel.rightGap
                }
                Binding {
                    target: BluetoothPanelState
                    property: "panelTop"
                    value: 60
                }
                Binding {
                    target: BluetoothPanelState
                    property: "panelW"
                    value: panel.baseW
                }
                Binding {
                    target: BluetoothPanelState
                    property: "panelH"
                    value: panel.fullH
                }

                ConcaveCorner {
                    x: -r
                    y: 0
                    r: Math.min(panel.cr * panel.progress, panel.height)
                    color: Theme.bgShell
                }

                Item {
                    id: body
                    anchors.fill: parent
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.bgShell
                        topLeftRadius: 0
                        topRightRadius: 0
                        bottomLeftRadius: panel.cr * panel.progress
                        bottomRightRadius: panel.cr * panel.progress
                    }

                    ColumnLayout {
                        id: contentCol
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 14
                        anchors.rightMargin: 14
                        width: panel.baseW - 28
                        spacing: 10
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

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
                                color: System.btScanning ? Theme.accent : Theme.fgMute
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
                                                color: modelData.connected ? Theme.accent : Theme.fgMute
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
                }
            }
        }
    }
}
