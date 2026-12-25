import QtQuick
import "../services"

Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root
    property string icon: ""
    property int    iconSize: 16
    property color  iconColor: Theme.fgDim
    property bool   active: false
    property bool   hoverOnly: false
    property bool   backgroundVisible: true
    property int    leftPadding:  10
    property int    rightPadding: 10
    signal clicked()
    signal hoveredChangedByPointer(bool hovered)

    HoverHandler {
        onHoveredChanged: root.hoveredChangedByPointer(hovered)
    }

    implicitWidth:  lbl.implicitWidth + leftPadding + rightPadding
    implicitHeight: Theme.barH - 8

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    Rectangle {
        visible: root.backgroundVisible
        anchors.fill: parent
        anchors.margins: 2
        radius: height / 2
        color: (ma.containsMouse || root.active) ? Theme.bgCardHover : Theme.bgCard
        border.width: 1
        border.color: Theme.borderCard
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Text {
        id: lbl
        anchors.centerIn: parent
        text: root.icon
        color: root.active ? Theme.accent : (ma.containsMouse ? Theme.fg : root.iconColor)
        font.family: Theme.font
        font.pixelSize: root.iconSize
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        acceptedButtons: root.hoverOnly ? Qt.NoButton : Qt.LeftButton
        onClicked: root.clicked()
    }
}
