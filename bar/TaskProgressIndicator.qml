import QtQuick
import "../services"

Item {
    id: root
    property var progress: null
    readonly property bool active: progress !== null && progress !== undefined
    width: 20
    height: 3
    opacity: active ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180 } }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.fgDim
        opacity: 0.35
    }
    Item {
        anchors.fill: parent
        clip: true
        Rectangle {
            id: fill
            height: parent.height
            width: root.progress < 0 ? parent.width * 0.4 : parent.width * Math.max(0, Math.min(1, Number(root.progress) || 0))
            x: root.progress < 0 ? travel.position * (parent.width + width) - width : 0
            radius: height / 2
            color: Theme.accent
            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            SequentialAnimation {
                id: travel
                property real position: 0
                running: root.active && root.progress < 0
                loops: Animation.Infinite
                NumberAnimation { target: travel; property: "position"; from: 0; to: 1; duration: 1100 }
            }
        }
    }
}
