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
            readonly property real leftEdge: 32
            readonly property real barHeight: Theme.barHeight
            readonly property real corner: Math.min(22, (width - 2 * edge) / 2,
                                                    (height - barHeight - edge) / 2)
            readonly property var alertGeometry: UIState.alertPanelGeometry[modelData.name] || null
            readonly property real alertCorner: alertGeometry ? alertGeometry.corner : 0
            readonly property real alertTop: alertGeometry ? alertGeometry.top : height - edge - corner
            readonly property real alertLeft: alertGeometry ? alertGeometry.left : width - edge
            readonly property var rawOsdGeometry: UIState.osdGeometry[modelData.name] || null
            readonly property var osdGeometry: rawOsdGeometry && rawOsdGeometry.right > leftEdge ? rawOsdGeometry : null
            readonly property var leftPanelGeometry: UIState.leftPanelGeometry[modelData.name] || null
            readonly property real osdTop: leftPanelGeometry && osdGeometry ? Math.min(leftPanelGeometry.top, osdGeometry.top)
                : leftPanelGeometry ? leftPanelGeometry.top : osdGeometry ? osdGeometry.top : height / 2
            readonly property real osdBottom: leftPanelGeometry && osdGeometry ? Math.max(leftPanelGeometry.bottom, osdGeometry.bottom)
                : leftPanelGeometry ? leftPanelGeometry.bottom : osdGeometry ? osdGeometry.bottom : height / 2
            readonly property real osdRight: Math.max(leftPanelGeometry ? leftPanelGeometry.right : leftEdge, osdGeometry ? osdGeometry.right : leftEdge)
            readonly property real osdCorner: Math.max(leftPanelGeometry ? leftPanelGeometry.corner : 0, osdGeometry ? osdGeometry.corner : 0)
            readonly property var monitor: Hyprland.monitorFor(modelData)

            screen: modelData
            visible: osdGeometry || leftPanelGeometry || !(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)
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

                    PathMove { x: frame.leftEdge + frame.corner; y: frame.barHeight }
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
                        direction: PathArc.Clockwise
                    }
                    PathLine { x: frame.leftEdge + frame.corner; y: frame.height - frame.edge }
                    PathArc { x: frame.leftEdge; y: frame.height - frame.edge - frame.corner; radiusX: frame.corner; radiusY: frame.corner }
                    PathLine { x: frame.leftEdge; y: frame.osdBottom + frame.osdCorner }
                    PathArc { x: frame.leftEdge + frame.osdCorner; y: frame.osdBottom; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Clockwise }
                    PathLine { x: frame.osdRight - frame.osdCorner; y: frame.osdBottom }
                    PathArc { x: frame.osdRight; y: frame.osdBottom - frame.osdCorner; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.osdRight; y: frame.osdTop + frame.osdCorner }
                    PathArc { x: frame.osdRight - frame.osdCorner; y: frame.osdTop; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.leftEdge + frame.osdCorner; y: frame.osdTop }
                    PathArc { x: frame.leftEdge; y: frame.osdTop - frame.osdCorner; radiusX: frame.osdCorner; radiusY: frame.osdCorner; direction: PathArc.Clockwise }
                    PathLine { x: frame.leftEdge; y: frame.barHeight + frame.corner }
                    PathArc { x: frame.leftEdge + frame.corner; y: frame.barHeight; radiusX: frame.corner; radiusY: frame.corner }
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

            Rectangle {
                x: 2
                y: edgeTabLabels.y - 4
                width: frame.leftEdge - 4
                height: edgeTabLabels.height + 8
                radius: width / 2
                color: Theme.bgCard
                border.width: 1
                border.color: Theme.borderCard
            }

            Column {
                id: edgeTabLabels
                y: Math.max(Theme.barHeight + 22, (frame.height - height) / 2)
                width: frame.leftEdge
                Repeater {
                    model: UIState.leftEdgeTabs
                    Item {
                        id: tabLabel
                        required property int index
                        required property var modelData
                        width: frame.leftEdge
                        height: tabLabel.modelData.height
                        Text {
                            anchors.centerIn: parent
                            width: tabLabel.height
                            height: tabLabel.width
                            rotation: 90
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: tabLabel.modelData.icon + " " + tabLabel.modelData.label
                            color: UIState.leftOpen && UIState.leftSelectedTab === tabLabel.index ? Theme.accent : Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.bold: UIState.leftOpen && UIState.leftSelectedTab === tabLabel.index
                        }
                    }
                }
            }
        }
    }
}
