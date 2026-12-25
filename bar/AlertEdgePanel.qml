import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../services"
import "../sidebar"

Scope {
    id: root
    property bool hoverManaged: false
    property var hoveredSources: []

    function setHovered(source, hovered) {
        const remaining = hoveredSources.filter(item => item !== source)
        hoveredSources = hovered ? [...remaining, source] : remaining
    }

    Timer {
        interval: 250
        running: AlertCenter.open && root.hoverManaged && root.hoveredSources.length === 0
        onTriggered: AlertCenter.hide()
    }

    Connections {
        target: AlertCenter
        function onOpenChanged() {
            if (!AlertCenter.open) {
                root.hoverManaged = false
                root.hoveredSources = []
            }
        }
    }

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: trigger
            required property var modelData
            readonly property var monitor: Hyprland.monitorFor(modelData)
            screen: modelData
            visible: !(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
            color: "transparent"
            anchors.bottom: true
            anchors.right: true
            margins.right: 10
            implicitWidth: Math.max(0, Math.min(350, Math.min(400, modelData.width) - 32))
            implicitHeight: 34
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "qs-alert-trigger"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Component.onDestruction: root.setHovered(trigger, false)
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onEntered: {
                    root.setHovered(trigger, true)
                    if (!AlertCenter.open) {
                        root.hoverManaged = true
                        AlertCenter.show()
                    }
                }
                onExited: root.setHovered(trigger, false)
            }
        }
    }

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            readonly property real padding: 14
            readonly property real heightLimit: Math.max(0, modelData.height - Theme.barHeight - 42)
            screen: modelData
            visible: AlertCenter.open || frame.progress > 0
            color: "transparent"
            anchors.bottom: true
            anchors.right: true
            implicitWidth: Math.min(400, modelData.width)
            implicitHeight: heightLimit + 32
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "qs-alert-panel"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: AlertCenter.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: frame }

            Component.onDestruction: {
                root.setHovered(win, false)
                UIState.setAlertPanelGeometry(modelData.name, null)
            }
            Connections {
                target: AlertCenter
                function onOpenChanged() {
                    if (AlertCenter.open) Qt.callLater(function() { frame.forceActiveFocus() })
                }
            }
            Shortcut {
                sequence: "Escape"
                enabled: AlertCenter.open
                onActivated: AlertCenter.hide()
            }

            Item {
                id: frame
                property real progress: 0
                property real contentHeight: Math.min(win.heightLimit, panel.implicitHeight + win.padding * 2)
                readonly property real corner: Math.min(22 * progress, width / 2, height / 2)
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                width: Math.min(350, win.width - 32)
                height: contentHeight * progress

                function updateGeometry() {
                    UIState.setAlertPanelGeometry(win.modelData.name, progress > 0 ? {
                        left: win.modelData.width - 10 - width,
                        top: win.modelData.height - 10 - height,
                        corner: corner
                    } : null)
                }
                onHeightChanged: updateGeometry()
                onWidthChanged: updateGeometry()
                onCornerChanged: updateGeometry()
                Component.onCompleted: updateGeometry()

                Behavior on contentHeight {
                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                }
                DropReveal { target: frame; open: AlertCenter.open; openMs: 320; closeMs: 220 }
                HoverHandler {
                    enabled: AlertCenter.open
                    blocking: false
                    onHoveredChanged: root.setHovered(win, hovered)
                }

                Item {
                    anchors.fill: parent
                    clip: true
                    opacity: Math.max(0, (frame.progress - 0.3) / 0.7)
                    AlertPanel {
                        id: panel
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: win.padding
                        heightLimit: win.heightLimit - win.padding * 2
                        enabled: AlertCenter.open
                    }
                }
            }
        }
    }
}
