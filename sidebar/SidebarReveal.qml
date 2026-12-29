import QtQuick
import "../services"

Rectangle {
    id: root

    property bool open: false
    property real progress: 0

    visible: open || progress > 0.001
    clip: true
    opacity: progress
    radius: Theme.radiusMd
    color: Theme.bgInput
    border.width: 1
    border.color: Theme.borderCard

    DropReveal { target: root; open: root.open }
}
