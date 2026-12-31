import Quickshell
import QtQuick

QtObject {
    id: geometry

    required property Item target
    required property var panelState
    property var bar: target.QsWindow.window
    readonly property var screen: bar?.screen ?? null

    // Follow layout offsets through every ancestor, ignoring temporary press transforms.
    readonly property rect bounds: {
        if (!bar || !target) return Qt.rect(0, 0, 0, 0)
        let x = bar.margins.left
        let y = bar.margins.top
        for (let item = target; item && item !== bar.contentItem; item = item.parent) {
            x += item.x
            y += item.y
        }
        return Qt.rect(x, y, target.width, target.height)
    }

    Component.onCompleted: if (panelState) panelState.registerIcon(geometry)
    Component.onDestruction: if (panelState) panelState.unregisterIcon(geometry)
}
