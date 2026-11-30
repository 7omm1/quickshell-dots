import QtQuick
import "../services"

Item {
    id: root
    property string icon: ""
    property color  iconColor: Theme.fgDim
    property bool   active: false
    property int    leftPadding:  10
    property int    rightPadding: 10
    signal clicked()

    implicitWidth:  lbl.implicitWidth + leftPadding + rightPadding
    implicitHeight: Theme.barH - 8

    Rectangle {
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
        font.pixelSize: 16
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
