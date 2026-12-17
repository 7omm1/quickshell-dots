import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

// La capa Overlay permanece visible encima de ventanas a pantalla completa.
Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: System.batWarningVisible && System.hasBattery
            color: "transparent"
            WlrLayershell.namespace: "qs-battery-warning"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.right: true
            margins.top: 24
            margins.right: 24
            implicitWidth: 340
            implicitHeight: warning.implicitHeight

            Rectangle {
                id: warning
                width: parent.width
                implicitHeight: content.implicitHeight + 28
                radius: Theme.radiusLg
                color: Theme.bgShell
                border.width: 1
                border.color: Theme.rose

                RowLayout {
                    id: content
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                    spacing: 12

                    Text {
                        text: "󰁻"
                        color: Theme.rose
                        font.family: Theme.font
                        font.pixelSize: 28
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: "Batería baja · " + System.batPercent + "%"
                            color: Theme.rose
                            font.family: Theme.font
                            font.pixelSize: 14
                            font.bold: true
                        }
                        Text {
                            text: "Conecta el cargador."
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }
                    Text {
                        text: "󰅖"
                        color: Theme.fgDim
                        font.family: Theme.font
                        font.pixelSize: 16
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: System.batWarningVisible = false
                        }
                    }
                }
            }
        }
    }
}
