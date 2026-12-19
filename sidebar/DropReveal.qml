import QtQuick

// Smooth drop reveal for panels that hang from the bar.
//
// Host is any Item with a real `progress` property in [0..1] whose width/height
// bindings derive from `progress`, so this component alone drives the whole
// reveal. Both directions can be interrupted and reversed from their current
// position.
//
// Usage:
//   Item { id: panel; property real progress: 0; width: f(progress) ... }
//   DropReveal { target: panel; open: SomeState.visible }
Item {
    id: drop

    required property Item target
    property bool open: false
    property int openMs: 260
    property int closeMs: 190

    onOpenChanged: {
        if (open) { closeAnim.stop(); openAnim.restart() }
        else      { openAnim.stop(); closeAnim.restart() }
    }

    NumberAnimation {
        id: openAnim
        target: drop.target
        property: "progress"
        to: 1
        duration: drop.openMs
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
    }

    NumberAnimation {
        id: closeAnim
        target: drop.target
        property: "progress"
        to: 0
        duration: drop.closeMs
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.4, 0, 0.8, 0.4, 1, 1]
    }
}
