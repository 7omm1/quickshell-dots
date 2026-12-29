import Quickshell
import Quickshell.Wayland
import QtQuick
import "../services"
import "../sidebar"

Scope {
    Variants {
        model: UIState.realScreens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: System.osdVisible || osdPanel.progress > 0
            color: "transparent"
            WlrLayershell.namespace: "qs-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.right: true
            anchors.top: true
            margins.top: (modelData.height - implicitHeight) / 2
            implicitWidth: 82
            implicitHeight: 230
            mask: Region { x: 0; y: 0; width: 0; height: 0 }

            onImplicitHeightChanged: osdPanel.updateGeometry()
            Connections {
                target: modelData
                function onHeightChanged() { osdPanel.updateGeometry() }
            }
            Component.onDestruction: UIState.setOsdGeometry(modelData.name, null)

            Item {
                id: osdPanel
                property real progress: 0
                readonly property real corner: Math.min(18 * progress, width / 2, height / 2)
                x: parent.width - 10 - width
                width: 72 * progress
                height: 230
                clip: true

                function updateGeometry() {
                    UIState.setOsdGeometry(modelData.name, progress > 0 ? {
                        top: (modelData.height - height) / 2,
                        bottom: (modelData.height + height) / 2,
                        left: modelData.width - 10 - width,
                        corner: corner
                    } : null)
                }
                onWidthChanged: updateGeometry()
                onCornerChanged: updateGeometry()
                onHeightChanged: updateGeometry()
                Component.onCompleted: updateGeometry()
                DropReveal { target: osdPanel; open: System.osdVisible }

                Column {
                    x: parent.width - 68
                    width: 64
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.max(0, (osdPanel.progress - 0.3) / 0.7)
                    spacing: 14

                    Text {
                        text: System.osdIcon
                        color: System.osdLabel === "Mute" ? Theme.rose : Theme.accent
                        font.family: Theme.font
                        font.pixelSize: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Item {
                        width: 16; height: 130
                        anchors.horizontalCenter: parent.horizontalCenter
                        Rectangle { anchors.fill: parent; radius: 8; color: Theme.tintHover }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: parent.height * Math.max(0, Math.min(1, System.osdValue))
                            radius: 8
                            color: System.osdLabel === "Mute" ? Theme.rose : Theme.accent
                            Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: System.osdLabel
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: 13
                        font.bold: true
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }
        }
    }
}
