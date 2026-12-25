import QtQuick
import QtQuick.Shapes
import "../services"

Shape {
    id: background
    required property real panelWidth
    required property real panelHeight
    required property real cornerRadius
    property bool mirrored: false

    readonly property real r: Math.max(0, Math.min(cornerRadius, panelWidth / 2, panelHeight / 2))
    width: panelWidth + r
    height: panelHeight + r
    preferredRendererType: Shape.CurveRenderer
    transform: Scale { origin.x: background.width / 2; xScale: background.mirrored ? -1 : 1 }

    ShapePath {
        fillColor: Theme.bgShell
        strokeWidth: 0
        startX: 0; startY: 0
        PathLine { x: background.width; y: 0 }
        PathArc {
            x: background.panelWidth; y: background.r
            radiusX: background.r; radiusY: background.r
            direction: PathArc.Counterclockwise
        }
        PathLine { x: background.panelWidth; y: background.panelHeight - background.r }
        PathArc {
            x: background.panelWidth - background.r; y: background.panelHeight
            radiusX: background.r; radiusY: background.r
            direction: PathArc.Clockwise
        }
        PathLine { x: background.r; y: background.panelHeight }
        PathArc {
            x: 0; y: background.panelHeight + background.r
            radiusX: background.r; radiusY: background.r
            direction: PathArc.Counterclockwise
        }
        PathLine { x: 0; y: 0 }
    }
}
