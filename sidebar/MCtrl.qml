import QtQuick
import "../services"

Item {
    id: root
    property string icon: ""
    property bool   big:  false
    // Tamaño personalizado del botón (por defecto 44, o 54 si big)
    property real   size: -1
    // Tamaño de fuente personalizado (por defecto 20, o 24 si big)
    property int    fontSize: -1
    signal p

    // Aseguramos un tamaño base para que la animación de escala no corte el botón
    implicitWidth: big ? 54 : (size > 0 ? size : 44)
    implicitHeight: big ? 54 : (size > 0 ? size : 44)

    Rectangle {
        id: bgRect
        anchors.centerIn: parent
        // Hacemos el círculo ligeramente más pequeño que el Item padre para dejarle espacio para crecer
        width: parent.width - 8
        height: parent.height - 8
        radius: width / 2
        property real jellyX: 1
        property real jellyY: 1

        transform: Scale {
            origin.x: bgRect.width / 2
            origin.y: bgRect.height / 2
            xScale: bgRect.jellyX
            yScale: bgRect.jellyY
        }

        color: root.big ? (ma.containsMouse ? Theme.tintActive : Theme.tintHover)
                        : (ma.containsMouse ? Theme.tintHover : "transparent")

        border.color: root.big ? (ma.containsMouse ? Theme.tintStrong : Theme.borderCard) : "transparent"
        border.width: 1

        Behavior on color { 
            ColorAnimation { duration: 150 } 
        }

        Text { 
            anchors.centerIn: parent
            text: root.icon
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: root.fontSize > 0 ? root.fontSize : (root.big ? 24 : 20) 
        }
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        jellyTarget: bgRect
        onClicked: root.p()
    }
}
