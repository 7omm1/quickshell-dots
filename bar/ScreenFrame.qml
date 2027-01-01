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
            readonly property real tabWidth: 32
            readonly property real leftEdge: tabWidth + 2
            readonly property real barHeight: Theme.barHeight
            readonly property real corner: Math.min(22, (width - 2 * edge) / 2,
                                                    (height - barHeight - edge) / 2)
            readonly property var alertGeometry: UIState.alertPanelGeometry[modelData.name] || null
            readonly property real alertCorner: alertGeometry ? alertGeometry.corner : 0
            readonly property real alertTop: alertGeometry ? alertGeometry.top : height - edge - corner
            readonly property real alertLeft: alertGeometry ? alertGeometry.left : width - edge
            readonly property var sidebarGeometry: UIState.rightSidebarGeometry[modelData.name] || null
            readonly property bool sidebarOsdOverlap: sidebarGeometry && rawOsdGeometry && sidebarGeometry.bottom + sidebarGeometry.corner >= rawOsdGeometry.top - rawOsdGeometry.corner
            readonly property real sidebarLeft: sidebarGeometry ? (sidebarOsdOverlap ? Math.min(sidebarGeometry.left, rawOsdGeometry.left) : sidebarGeometry.left) : width - edge
            readonly property real sidebarBottom: sidebarGeometry ? (sidebarOsdOverlap ? Math.max(sidebarGeometry.bottom, rawOsdGeometry.bottom) : sidebarGeometry.bottom) : barHeight + corner
            readonly property real sidebarCorner: sidebarGeometry ? sidebarGeometry.corner : corner
            readonly property var rawOsdGeometry: UIState.osdGeometry[modelData.name] || null
            readonly property var osdGeometry: rawOsdGeometry && !sidebarOsdOverlap && rawOsdGeometry.left < width - edge ? rawOsdGeometry : null
            readonly property bool rightPanelsOverlap: osdGeometry && alertGeometry && osdGeometry.bottom + osdGeometry.corner >= alertGeometry.top - alertGeometry.corner
            readonly property real rightTop: osdGeometry ? osdGeometry.top : alertTop
            readonly property real rightBottom: osdGeometry ? osdGeometry.bottom : rightTop
            readonly property real rightLeft: osdGeometry ? (rightPanelsOverlap ? Math.min(osdGeometry.left, alertLeft) : osdGeometry.left) : width - edge
            readonly property real rightCorner: osdGeometry ? osdGeometry.corner : 0
            readonly property var popoutGeometry: UIState.barPopoutGeometry[modelData.name] || null
            readonly property real popoutLeft: popoutGeometry ? Math.max(leftEdge + corner, Math.min(popoutGeometry.left, sidebarLeft)) : leftEdge + corner
            readonly property real popoutRight: popoutGeometry ? Math.max(popoutLeft, Math.min(popoutGeometry.right, sidebarLeft)) : popoutLeft
            readonly property real popoutBottom: popoutGeometry ? popoutGeometry.bottom : barHeight
            readonly property real popoutShoulder: popoutGeometry ? Math.min(popoutGeometry.shoulder, Math.max(0, (sidebarLeft - popoutRight) / 2), Math.max(0, (popoutLeft - leftEdge - corner) / 2)) : 0
            readonly property real popoutCorner: popoutGeometry ? Math.min(popoutGeometry.corner, (popoutRight - popoutLeft) / 2) : 0
            readonly property var leftPanelGeometry: UIState.leftPanelGeometry[modelData.name] || null
            readonly property real leftTop: leftPanelGeometry ? leftPanelGeometry.top : height / 2
            readonly property real leftBottom: leftPanelGeometry ? leftPanelGeometry.bottom : height / 2
            readonly property real leftRight: leftPanelGeometry ? leftPanelGeometry.right : leftEdge
            readonly property real leftCorner: leftPanelGeometry ? leftPanelGeometry.corner : 0
            readonly property var monitor: Hyprland.monitorFor(modelData)
            readonly property bool monitorFullscreen: !!(monitor && monitor.activeWorkspace && monitor.activeWorkspace.hasFullscreen)

            screen: modelData
            visible: popoutGeometry || sidebarGeometry || osdGeometry || leftPanelGeometry || !monitorFullscreen
            color: "transparent"
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "qs-screen-frame"
            // Keep the shared background below the panel content surfaces.
            WlrLayershell.layer: WlrLayer.Top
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
                    startX: 0; startY: frame.monitorFullscreen ? frame.barHeight : 0
                    PathLine { x: frame.width; y: frame.monitorFullscreen ? frame.barHeight : 0 }
                    PathLine { x: frame.width; y: frame.height }
                    PathLine { x: 0; y: frame.height }
                    PathLine { x: 0; y: frame.monitorFullscreen ? frame.barHeight : 0 }

                    PathMove { x: frame.leftEdge + frame.corner; y: frame.barHeight }
                    PathLine { x: frame.popoutLeft - frame.popoutShoulder; y: frame.barHeight }
                    PathArc { x: frame.popoutLeft; y: frame.barHeight + frame.popoutShoulder; radiusX: frame.popoutShoulder; radiusY: frame.popoutShoulder; direction: PathArc.Clockwise }
                    PathLine { x: frame.popoutLeft; y: frame.popoutBottom - frame.popoutCorner }
                    PathArc { x: frame.popoutLeft + frame.popoutCorner; y: frame.popoutBottom; radiusX: frame.popoutCorner; radiusY: frame.popoutCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.popoutRight - frame.popoutCorner; y: frame.popoutBottom }
                    PathArc { x: frame.popoutRight; y: frame.popoutBottom - frame.popoutCorner; radiusX: frame.popoutCorner; radiusY: frame.popoutCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.popoutRight; y: frame.barHeight + frame.popoutShoulder }
                    PathArc { x: frame.popoutRight + frame.popoutShoulder; y: frame.barHeight; radiusX: frame.popoutShoulder; radiusY: frame.popoutShoulder; direction: PathArc.Clockwise }
                    PathLine { x: frame.sidebarLeft - frame.sidebarCorner; y: frame.barHeight }
                    PathArc { x: frame.sidebarLeft; y: frame.barHeight + frame.sidebarCorner; radiusX: frame.sidebarCorner; radiusY: frame.sidebarCorner; direction: PathArc.Clockwise }
                    PathLine { x: frame.sidebarLeft; y: frame.sidebarBottom - frame.sidebarCorner }
                    PathArc { x: frame.sidebarGeometry ? frame.sidebarLeft + frame.sidebarCorner : frame.width - frame.edge; y: frame.sidebarBottom; radiusX: frame.sidebarGeometry ? frame.sidebarCorner : 0; radiusY: frame.sidebarGeometry ? frame.sidebarCorner : 0; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.width - frame.edge - (frame.sidebarGeometry ? frame.sidebarCorner : 0); y: frame.sidebarBottom }
                    PathArc { x: frame.width - frame.edge; y: frame.sidebarBottom + (frame.sidebarGeometry ? frame.sidebarCorner : 0); radiusX: frame.sidebarGeometry ? frame.sidebarCorner : 0; radiusY: frame.sidebarGeometry ? frame.sidebarCorner : 0; direction: PathArc.Clockwise }
                    PathLine { x: frame.width - frame.edge; y: frame.rightTop - frame.rightCorner }
                    PathArc { x: frame.width - frame.edge - frame.rightCorner; y: frame.rightTop; radiusX: frame.rightCorner; radiusY: frame.rightCorner; direction: PathArc.Clockwise }
                    PathLine { x: frame.rightLeft + frame.rightCorner; y: frame.rightTop }
                    PathArc { x: frame.rightLeft; y: frame.rightTop + frame.rightCorner; radiusX: frame.rightCorner; radiusY: frame.rightCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.rightLeft; y: frame.rightPanelsOverlap ? frame.alertTop : frame.rightBottom - frame.rightCorner }
                    PathArc { x: frame.rightPanelsOverlap ? frame.rightLeft : frame.rightLeft + frame.rightCorner; y: frame.rightPanelsOverlap ? frame.alertTop : frame.rightBottom; radiusX: frame.rightPanelsOverlap ? 0 : frame.rightCorner; radiusY: frame.rightPanelsOverlap ? 0 : frame.rightCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.rightPanelsOverlap ? frame.alertLeft + frame.alertCorner : frame.width - frame.edge - frame.rightCorner; y: frame.rightPanelsOverlap ? frame.alertTop : frame.rightBottom }
                    PathArc { x: frame.rightPanelsOverlap ? frame.alertLeft : frame.width - frame.edge; y: frame.rightPanelsOverlap ? frame.alertTop + frame.alertCorner : frame.rightBottom + frame.rightCorner; radiusX: frame.rightPanelsOverlap ? frame.alertCorner : frame.rightCorner; radiusY: frame.rightPanelsOverlap ? frame.alertCorner : frame.rightCorner; direction: frame.rightPanelsOverlap ? PathArc.Counterclockwise : PathArc.Clockwise }
                    PathLine { x: frame.rightPanelsOverlap ? frame.alertLeft : frame.width - frame.edge; y: frame.rightPanelsOverlap ? frame.alertTop + frame.alertCorner : frame.alertTop - frame.alertCorner }
                    PathArc {
                        x: frame.rightPanelsOverlap ? frame.alertLeft : frame.width - frame.edge - frame.alertCorner; y: frame.rightPanelsOverlap ? frame.alertTop + frame.alertCorner : frame.alertTop
                        radiusX: frame.rightPanelsOverlap ? 0 : frame.alertCorner; radiusY: frame.rightPanelsOverlap ? 0 : frame.alertCorner
                        direction: PathArc.Clockwise
                    }
                    PathLine { x: frame.rightPanelsOverlap ? frame.alertLeft : frame.alertLeft + frame.alertCorner; y: frame.rightPanelsOverlap ? frame.alertTop + frame.alertCorner : frame.alertTop }
                    PathArc {
                        x: frame.alertLeft; y: frame.alertTop + frame.alertCorner
                        radiusX: frame.rightPanelsOverlap ? 0 : frame.alertCorner; radiusY: frame.rightPanelsOverlap ? 0 : frame.alertCorner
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
                    PathLine { x: frame.leftEdge; y: frame.leftBottom + frame.leftCorner }
                    PathArc { x: frame.leftEdge + frame.leftCorner; y: frame.leftBottom; radiusX: frame.leftCorner; radiusY: frame.leftCorner; direction: PathArc.Clockwise }
                    PathLine { x: frame.leftRight - frame.leftCorner; y: frame.leftBottom }
                    PathArc { x: frame.leftRight; y: frame.leftBottom - frame.leftCorner; radiusX: frame.leftCorner; radiusY: frame.leftCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.leftRight; y: frame.leftTop + frame.leftCorner }
                    PathArc { x: frame.leftRight - frame.leftCorner; y: frame.leftTop; radiusX: frame.leftCorner; radiusY: frame.leftCorner; direction: PathArc.Counterclockwise }
                    PathLine { x: frame.leftEdge + frame.leftCorner; y: frame.leftTop }
                    PathArc { x: frame.leftEdge; y: frame.leftTop - frame.leftCorner; radiusX: frame.leftCorner; radiusY: frame.leftCorner; direction: PathArc.Clockwise }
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
                width: frame.tabWidth - 4
                height: edgeTabLabels.height + 8
                radius: width / 2
                color: Theme.bgCard
                border.width: 1
                border.color: Theme.borderCard
            }

            Column {
                id: edgeTabLabels
                y: UIState.leftEdgeTabsTop(frame.height)
                width: frame.tabWidth
                Repeater {
                    model: UIState.leftEdgeTabs
                    Item {
                        id: tabLabel
                        required property int index
                        required property var modelData
                        width: frame.tabWidth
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
