import QtQuick
import QtQuick.Layouts
import "../services"

// Botón compacto para acciones dentro de los paneles. Borde neutro, sin
// resaltado celeste de hover.
Rectangle {
    id: root
    property string icon: ""
    property string label: ""
    property color ink: Theme.foam
    property bool active: false
    signal act

    implicitHeight: 30
    implicitWidth: row.implicitWidth + 20
    radius: 15
    color: root.active
        ? Qt.rgba(1, 1, 1, 0.15)
        : (ma.containsMouse ? Theme.bgCardHover : Theme.bgSurface)
    border.width: 1
    border.color: Theme.borderCard
    Behavior on color { ColorAnimation { duration: 130 } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 5

        Text {
            visible: root.icon !== ""
            text: root.icon
            color: root.active ? root.ink : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 13
        }
        Text {
            visible: root.label !== ""
            text: root.label
            color: root.active ? Theme.fg : Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 10
            font.bold: true
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.act()
    }
}
