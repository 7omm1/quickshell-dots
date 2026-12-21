import QtQuick

Item {
    id: root

    property var current
    property real blend: 1
    property var pending

    function select(value, animate) {
        if (!animate) {
            transition.stop()
            current = value
            blend = 1
            return
        }
        if (current === value && !transition.running) return
        pending = value
        transition.restart()
    }

    SequentialAnimation {
        id: transition
        NumberAnimation {
            target: root
            property: "blend"
            to: 0
            duration: 75
            easing.type: Easing.InQuad
        }
        ScriptAction { script: root.current = root.pending }
        NumberAnimation {
            target: root
            property: "blend"
            to: 1
            duration: 135
            easing.type: Easing.OutCubic
        }
    }
}
