import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../services"

Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData
            readonly property var monitor: Hyprland.monitorFor(modelData)
            screen: modelData
            visible: !(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
            color: "transparent"
            anchors.left: true
            anchors.top: true
            anchors.bottom: true
            implicitWidth: 32
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 32
            WlrLayershell.namespace: "qs-left-edge-tabs"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: tabs }

            MouseArea {
                id: tabs
                y: Math.max(Theme.barHeight + 22, (win.modelData.height - height) / 2)
                width: win.width
                height: UIState.leftEdgeTabsHeight
                hoverEnabled: true
                acceptedButtons: Qt.NoButton

                // Keep the opening delay running when crossing between tabs.
                readonly property int hoveredTab: {
                    if (!containsMouse) return -1
                    let bottom = 0
                    for (let i = 0; i < UIState.leftEdgeTabs.length; ++i) {
                        bottom += UIState.leftEdgeTabs[i].height
                        if (mouseY < bottom) return i
                    }
                    return -1
                }

                onHoveredTabChanged: {
                    if (hoveredTab >= 0) LeftSidebarState.tabRequested(hoveredTab)
                }
                onContainsMouseChanged: UIState.setSidebarHovered("left", tabs, containsMouse, true)
                Component.onDestruction: UIState.setSidebarHovered("left", tabs, false, true)
            }
        }
    }
}
