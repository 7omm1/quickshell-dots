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
            readonly property var alertGeometry: UIState.alertPanelGeometry[modelData.name] || null
            readonly property real alertCorner: alertGeometry ? alertGeometry.corner : 0
            readonly property real alertTop: alertGeometry ? alertGeometry.top : height - edge - corner
            readonly property real alertLeft: alertGeometry ? alertGeometry.left : width - edge
            readonly property var osdGeometry: UIState.osdGeometry[modelData.name] || null
            readonly property real osdTop: osdGeometry ? osdGeometry.top : height / 2
            readonly property real osdBottom: osdGeometry ? osdGeometry.bottom : height / 2
            readonly property real osdRight: osdGeometry ? osdGeometry.right : edge
            readonly property real osdCorner: osdGeometry ? osdGeometry.corner : 0
            readonly property var monitor: Hyprland.monitorFor(modelData)

            screen: modelData
            visible: osdGeometry || !(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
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
                    PathLine { x: frame.width - frame.edge; y: frame.alertTop - frame.alertCorner }
                    PathArc {
                        x: frame.width - frame.edge - frame.alertCorner; y: frame.alertTop
                        radiusX: frame.alertCorner; radiusY: frame.alertCorner
                        direction: PathArc.Clockwise
                    }
                    PathLine { x: frame.alertLeft + frame.alertCorner; y: frame.alertTop }
                    PathArc {
                        x: frame.alertLeft; y: frame.alertTop + frame.alertCorner
                        radiusX: frame.alertCorner; radiusY: frame.alertCorner
                        direction: PathArc.Counterclockwise
                    }
                    PathLine { x: frame.alertLeft; y: frame.height - frame.edge - (frame.alertGeometry ? frame.alertCorner : frame.corner) }
                    PathArc {
                        x: frame.alertLeft - (frame.alertGeometry ? frame.alertCorner : frame.corner)
                        y: frame.height - frame.edge
                        radiusX: frame.alertGeometry ? frame.alertCorner : frame.corner
                        radiusY: frame.alertGeometry ? frame.alertCorner : frame.corner
                        direction: frame.alertGeometry ? PathArc.Clockwise : PathArc.Counterclockwise
                    }
                    PathLine { x: frame.edge + frame.corner; y: frame.height - frame.edge }
                    PathArc { x: frame.edge; y: frame.height - frame.edge - frame.corner; radiusX: frame.corner; radiusY: frame.corner }
                    PathLine { x: frame.edge; y: frame.osdBottom + frame.osdCorner }
                    PathArc { x: frame.edge + frame.osdCorner; y: frame.osdBottom; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Clockwise }
                    PathLine { x: frame.osdRight - frame.osdCorner; y: frame.osdBottom }
                    PathArc { x: frame.osdRight; y: frame.osdBottom - frame.osdCorner; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.osdRight; y: frame.osdTop + frame.osdCorner }
                    PathArc { x: frame.osdRight - frame.osdCorner; y: frame.osdTop; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.edge + frame.osdCorner; y: frame.osdTop }
                    PathArc { x: frame.edge; y: frame.osdTop - frame.osdCorner; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Clockwise }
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
