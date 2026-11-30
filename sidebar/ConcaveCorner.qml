import QtQuick
import QtQuick.Shapes
import "../services"

// Esquina cóncava: rellena el hueco entre la barra y el lateral del panel
Shape {
    id: c
    property color color: Theme.bgShell
    property real r: 20
    property bool mirror: false   // false = aleta izquierda, true = derecha

    width: r
    height: r
    preferredRendererType: Shape.CurveRenderer
    transform: Scale { origin.x: c.width / 2; xScale: c.mirror ? -1 : 1 }

    ShapePath {
        fillColor: c.color
        strokeColor: "transparent"
        startX: 0; startY: 0
        PathLine { x: c.r; y: 0 }
        PathLine { x: c.r; y: c.r }
        PathArc {
            x: 0; y: 0
            radiusX: c.r; radiusY: c.r
            direction: PathArc.Counterclockwise
        }
    }
}
