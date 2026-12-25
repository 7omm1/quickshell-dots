import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../services"

Scope {
    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: frame
            required property var modelData
            readonly property real edge: 10
            readonly property real barHeight: Theme.barHeight
            readonly property real corner: Math.min(22, (width - 2 * edge) / 2,
                                                    (height - barHeight - edge) / 2)
            readonly property var monitor: Hyprland.monitorFor(modelData)

            screen: modelData
            visible: !(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
            color: "transparent"
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "qs-screen-frame"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { x: 0; y: 0; width: 0; height: 0 }

            Shape {
                id: frameShape
                anchors.fill: parent
                visible: false
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: Theme.bgShell
                    fillRule: ShapePath.OddEvenFill
                    strokeColor: "transparent"
                    startX: 0; startY: frame.barHeight
                    PathLine { x: frame.width; y: frame.barHeight }
                    PathLine { x: frame.width; y: frame.height }
                    PathLine { x: 0; y: frame.height }
                    PathLine { x: 0; y: frame.barHeight }

                    PathMove { x: frame.edge + frame.corner; y: frame.barHeight }
                    PathLine { x: frame.width - frame.edge - frame.corner; y: frame.barHeight }
                    PathArc { x: frame.width - frame.edge; y: frame.barHeight + frame.corner; radiusX: frame.corner; radiusY: frame.corner }
                    PathLine { x: frame.width - frame.edge; y: frame.height - frame.edge - frame.corner }
                    PathArc { x: frame.width - frame.edge - frame.corner; y: frame.height - frame.edge; radiusX: frame.corner; radiusY: frame.corner }
                    PathLine { x: frame.edge + frame.corner; y: frame.height - frame.edge }
                    PathArc { x: frame.edge; y: frame.height - frame.edge - frame.corner; radiusX: frame.corner; radiusY: frame.corner }
                    PathLine { x: frame.edge; y: frame.barHeight + frame.corner }
                    PathArc { x: frame.edge + frame.corner; y: frame.barHeight; radiusX: frame.corner; radiusY: frame.corner }
                }
            }

            MultiEffect {
                anchors.fill: frameShape
                source: frameShape
                autoPaddingEnabled: false
                shadowEnabled: true
                shadowColor: "#66000000"
                shadowBlur: 0.8
                shadowVerticalOffset: 2
            }
        }
    }
}
