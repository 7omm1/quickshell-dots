import QtQuick
import QtQuick.Layouts
import "../services"

ColumnLayout {
    id: panel

    spacing: 10

    readonly property color batteryColor: System.batPercent < 20 ? Theme.rose : Theme.accent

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
