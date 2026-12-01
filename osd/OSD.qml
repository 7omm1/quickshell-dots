import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"

Scope {
    Variants {
        model: UIState.realScreens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: System.osdVisible
            color: "transparent"
            WlrLayershell.namespace: "qs-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // Ventana ajustada a la píldora: no captura clics fuera de ella.
            anchors.bottom: true; anchors.left: true
            margins.bottom: 60
            margins.left: (modelData.width - osdPill.width) / 2
            implicitWidth: osdPill.width
            implicitHeight: osdPill.height

            Rectangle {
                id: osdPill
                x: 0
                y: 0
                width: 260
                height: 54
                color: Theme.bgShell
                radius: 27
                border.color: Theme.borderFocus
                border.width: 1

                Row {
                    anchors.centerIn: parent
                    spacing: 14

                    Text {
                        text: System.osdIcon
                        color: System.osdLabel === "Mute" ? Theme.rose : Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 22
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Item {
                        width: 130; height: 6
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle { anchors.fill: parent; radius: 3; color: Theme.tintHover }
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, System.osdValue))
                            height: parent.height; radius: 3
                            color: System.osdLabel === "Mute" ? Theme.rose : Theme.accent
                            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: System.osdLabel
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                        font.bold: true
                        width: 44
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
