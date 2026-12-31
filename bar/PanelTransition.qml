import QtQuick

NumberAnimation {
    duration: 280
    easing.type: Easing.BezierSpline
    easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
}
