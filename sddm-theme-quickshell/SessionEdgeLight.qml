pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

Shape {
    id: light

    required property real cornerRadius
    preferredRendererType: Shape.CurveRenderer

    function outline(inset) {
        const left = inset
        const top = inset
        const right = width - inset
        const bottom = height - inset
        const r = Math.max(0, cornerRadius - inset)
        const arc = " A " + r + " " + r + " 0 0 1 "
        return "M " + (left + r) + " " + top
             + " H " + (right - r) + arc + right + " " + (top + r)
             + " V " + (bottom - r) + arc + (right - r) + " " + bottom
             + " H " + (left + r) + arc + left + " " + (bottom - r)
             + " V " + (top + r) + arc + (left + r) + " " + top + " Z"
    }

    PathInterpolator {
        id: orbit
        path: Path {
            PathSvg { path: light.outline(1.5) }
        }

        NumberAnimation on progress {
            running: light.visible
            loops: Animation.Infinite
            from: 0
            to: 1
            duration: 8500
        }
    }

    ShapePath {
        strokeWidth: -1
        fillRule: ShapePath.OddEvenFill
        fillGradient: RadialGradient {
            centerX: orbit.x
            centerY: orbit.y
            focalX: centerX
            focalY: centerY
            centerRadius: 73
            GradientStop { position: 0; color: "#52c3a0ff" }
            GradientStop { position: 0.5; color: "#16a97aef" }
            GradientStop { position: 1; color: "#00a97aef" }
        }
        PathSvg { path: light.outline(0.5) + " " + light.outline(5) }
    }

    ShapePath {
        strokeWidth: -1
        fillRule: ShapePath.OddEvenFill
        fillGradient: RadialGradient {
            centerX: orbit.x
            centerY: orbit.y
            focalX: centerX
            focalY: centerY
            centerRadius: 88
            GradientStop { position: 0; color: "#f9f0e0ff" }
            GradientStop { position: 0.23; color: "#b9d7b8ff" }
            GradientStop { position: 0.62; color: "#39c098ff" }
            GradientStop { position: 1; color: "#00c098ff" }
        }
        PathSvg { path: light.outline(0.5) + " " + light.outline(2) }
    }
}
