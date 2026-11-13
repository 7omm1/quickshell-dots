import QtQuick

// Rubber-band drop reveal for panels that hang from the bar.
//
// Host is any Item with a real `progress` property in [0..1] whose width/height
// bindings derive from `progress`, so this component alone drives the whole
// reveal. Overshoot > 1.0 produces the rubber snap on open; close collapses
// straight toward the bar.
//
// Usage:
//   Item { id: panel; property real progress: 0; width: f(progress) ... }
//   DropReveal { target: panel; open: SomeState.visible }
Item {
    id: drop

    required property Item target
    property bool open: false
    property real overshoot: 1.06
    property int openMs: 260
    property int settleMs: 180
    property int closeMs: 240

    onOpenChanged: {
        if (open) { closeAnim.stop(); openAnim.restart() }
        else      { openAnim.stop(); closeAnim.restart() }
    }

    SequentialAnimation {
        id: openAnim

        NumberAnimation {
            target: drop.target
            property: "progress"
            to: drop.overshoot
            duration: drop.openMs
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: drop.target
            property: "progress"
            to: 1.0
            duration: drop.settleMs
            easing.type: Easing.InOutQuad
        }
    }

    NumberAnimation {
        id: closeAnim
        target: drop.target
        property: "progress"
        to: 0
        duration: drop.closeMs
        easing.type: Easing.InCubic
    }
}
