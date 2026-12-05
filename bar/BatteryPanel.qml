import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"
import "../sidebar"

// Battery flyout that drops from the bar; same shape language as the side panels.
Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: BatteryPanelState.open || panel.progress > 0.001
            color: "transparent"
            WlrLayershell.namespace: "qs-battery-panel"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            // Ventana ajustada al panel para no bloquear barra ni otros paneles.
            anchors.top: true; anchors.right: true
            margins.top: 60
            margins.right: 10
            implicitWidth: Math.ceil(panel.baseW * 1.04) + panel.cr
            implicitHeight: modelData.height - Theme.barH - 20

            // Al abrirse toma el foco para que ESC funcione de inmediato.
            onVisibleChanged: if (visible) Qt.callLater(function() { panel.forceActiveFocus() })

            DropReveal {
                target: panel
                open: BatteryPanelState.open
                closeMs: 90
            }

            Shortcut {
                sequence: "Escape"
                onActivated: BatteryPanelState.hide()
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
                readonly property real fullH: Math.min(modelData.height - Theme.barH - 20,
                                                         contentCol.implicitHeight + 28)
                readonly property color batteryColor: System.batPercent < 20 ? Theme.rose : Theme.accent

                property real progress: 0

                x: parent.width - width
                y: 0
                width: baseW * (0.55 + 0.45 * progress)
                height: Math.max(0, fullH * progress)

                // Exposed panel geometry for hover probing
                Binding {
                    target: BatteryPanelState
                    property: "panelX"
                    value: modelData.width - panel.baseW - panel.rightGap
                }
                Binding {
                    target: BatteryPanelState
                    property: "panelTop"
                    value: 60
                }
                Binding {
                    target: BatteryPanelState
                    property: "panelW"
                    value: panel.baseW
                }
                Binding {
                    target: BatteryPanelState
                    property: "panelH"
                    value: panel.fullH
                }

                // Concave wing on the left edge only: the right edge lines up with
                // the bar's right edge, so a second wing would fall off-screen.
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
                        spacing: 12
                        opacity: Math.max(0, Math.min(1, (panel.progress - 0.3) / 0.7))

                        // Header
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                width: 40; height: 40; radius: 13
                                color: Qt.rgba(panel.batteryColor.r, panel.batteryColor.g, panel.batteryColor.b, 0.14)
                                border.width: 1
                                border.color: Qt.rgba(panel.batteryColor.r, panel.batteryColor.g, panel.batteryColor.b, 0.28)

                                Text {
                                    anchors.centerIn: parent
                                    text: System.batCharging ? "󰂄" : (System.batPercent < 20 ? "󰁻" : "󰁹")
                                    color: System.batPercent < 20 ? Theme.rose : (System.batCharging ? Theme.accent : Theme.fg)
                                    font.family: Theme.font
                                    font.pixelSize: 19
                                }
                            }

                            ColumnLayout {
                                spacing: 2
                                Text {
                                    text: "Batería"
                                    color: Theme.fg
                                    font.family: Theme.font
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                                Text {
                                    visible: System.batTimeLabel !== ""
                                    text: System.batTimeLabel
                                    color: Theme.fgMute
                                    font.family: Theme.font
                                    font.pixelSize: 10
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: System.batPercent + "%"
                                color: System.batPercent < 20 ? Theme.rose : Theme.fg
                                font.family: Theme.font
                                font.pixelSize: 22
                                font.bold: true
                            }
                        }

                        // Power profiles
                        Text {
                            text: "Perfil de energía"
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 10
                            font.bold: true
                            Layout.topMargin: 2
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    { key: "power-saver", label: "Ahorro",      icon: "\uf06c" },
                                    { key: "balanced",    label: "Equilibrado", icon: "\uf24e" },
                                    { key: "performance", label: "Rendimiento", icon: "\uf0e7" }
                                ]

                                Rectangle {
                                    id: modeBtn
                                    property real jellyX: 1
                                    property real jellyY: 1
                                    required property var modelData
                                    readonly property bool active: System.powerProfile === modelData.key

                                    Layout.fillWidth: true
                                    implicitHeight: 70
                                    radius: Theme.radiusLg
                                    color: active
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.17)
                                        : (modeMa.containsMouse && System.powerProfileAvailable
                                            ? Theme.bgCardHover
                                            : Theme.bgCard)
                                    border.width: 1
                                    border.color: Theme.borderCard
                                    opacity: System.powerProfileAvailable ? 1 : 0.55

                                    transform: Scale {
                                        origin.x: modeBtn.width / 2
                                        origin.y: modeBtn.height / 2
                                        xScale: modeBtn.jellyX
                                        yScale: modeBtn.jellyY
                                    }

                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    Behavior on border.color { ColorAnimation { duration: 160 } }
                                    Behavior on opacity { NumberAnimation { duration: 160 } }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 3

                                        Text {
                                            text: modelData.icon
                                            color: active ? Theme.accent : Theme.fgMute
                                            font.family: Theme.font
                                            font.pixelSize: 18
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                        Text {
                                            text: modelData.label
                                            color: active ? Theme.fg : Theme.fgDim
                                            font.family: Theme.font
                                            font.pixelSize: 9
                                            font.bold: true
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                    }

                                    GummyMouseArea {
                                        id: modeMa
                                        anchors.fill: parent
                                        intensity: 0.7
                                        enabled: System.powerProfileAvailable
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: System.setPowerProfile(modelData.key)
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
