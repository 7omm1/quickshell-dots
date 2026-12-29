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

            Column {
                id: tabs
                y: Math.max(Theme.barHeight + 22, (win.modelData.height - height) / 2)
                width: win.width
                spacing: 0
                Repeater {
                    model: UIState.leftEdgeTabs
                    Item {
                        id: tab
                        required property int index
                        required property var modelData
                        width: tabs.width
                        height: modelData.height
                        Component.onDestruction: UIState.setSidebarHovered("left", tab, false, true)
                        HoverHandler {
                            onHoveredChanged: {
                                UIState.setSidebarHovered("left", tab, hovered, true)
                                if (hovered) LeftSidebarState.tabRequested(tab.index)
                            }
                        }
                        TapHandler { onTapped: LeftSidebarState.showTab(tab.index) }
                    }
                }
            }
        }
    }
}
