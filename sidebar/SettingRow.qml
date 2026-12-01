import QtQuick
import QtQuick.Layouts
import "../services"

// Fila de ajuste con interruptor. Descripción secundaria siempre en gris
// pequeño. El borde no cambia de color al pasar el mouse.
Rectangle {
    property real jellyX: 1
    property real jellyY: 1
    id: root
    property string icon: ""
    property string title: ""
    property bool on: false
    property bool available: true
    signal toggled

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight + 14

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    radius: Theme.radiusMd
    color: ma.containsMouse ? Theme.bgCardHover : Theme.bgSurface
    border.width: 1
    border.color: Theme.borderCard
    opacity: root.available ? 1.0 : 0.65
    Behavior on color { ColorAnimation { duration: 130 } }

    RowLayout {
        id: row
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: 10
            rightMargin: 8
        }
        spacing: 8

        Text {
            text: root.icon
            color: root.on ? Theme.foam : Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 15
        }

        Text {
            Layout.fillWidth: true
            text: root.title
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
        }

        Rectangle {
            width: 38
            height: 20
            radius: 10
            color: root.on ? Theme.foam : Theme.bgInput
            border.width: 1
            border.color: Theme.borderCard

            Rectangle {
                width: 14
                height: 14
                radius: 7
                anchors.verticalCenter: parent.verticalCenter
                x: root.on ? (parent.width - width - 3) : 3
                color: root.on ? Theme.onAccent : Theme.fgMute
                Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
            }
        }
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        intensity: 0.7
        onClicked: root.toggled()
    }
}
