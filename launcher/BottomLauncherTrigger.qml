import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../services"

Scope {
    Variants {
        model: UIState.realScreens
        PanelWindow {
            required property var modelData
            readonly property var monitor: Hyprland.monitorFor(modelData)
            screen: modelData
            visible: !(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
            color: "transparent"
            anchors.bottom: true
            anchors.left: true
            readonly property real panelTotalW: Math.ceil(LauncherState.panelWidth * 1.04) + 44 * 2 + 48
            margins.left: Math.max(10, Math.min(modelData.width - panelTotalW - 10,
                                                modelData.width / 2 - panelTotalW / 2))
                          + (panelTotalW - implicitWidth) / 2
            implicitWidth: Math.min(LauncherState.panelWidth, modelData.width)
            implicitHeight: 34
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "qs-bottom-launcher-trigger"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    UIState.launcherBottomTriggerHovered = true
                    if (!UIState.launcherOpen) {
                        LauncherState.show(modelData, true)
                    }
                }
                onExited: UIState.launcherBottomTriggerHovered = false
            }
        }
    }
}
