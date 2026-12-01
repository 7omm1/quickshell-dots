import QtQuick
import QtQuick.Layouts
import "../services"

// Botón cuadrado con cuerpo 3D. Solo icono + nombre: sin descripciones.
// Se activa con un clic (TapHandler), nunca al pasar el mouse.
Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root
    property string icon: ""
    property string label: ""
    property color ink: Theme.foam
    property bool active: false
    property real size: 78
    readonly property real depth: 3
    signal act

    implicitWidth: size
    implicitHeight: size
    transformOrigin: Item.Bottom

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        onClicked: root.act()
    }

    // ── Canto inferior que da volumen ──
    Rectangle {
        x: 0
        y: root.depth
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: Theme.radiusMd
        color: Theme.shadow
    }

    // ── Cara superior: se hunde al pulsar ──
    Rectangle {
        id: face
        x: root.depth
        y: 0
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: Theme.radiusMd

        transform: Translate {
            x: ma.pressed ? -root.depth / 2 : 0
            y: ma.pressed ? root.depth : 0
            Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        }

        color: root.active
            ? (hover.hovered ? Theme.tintStrong : Theme.tintActive)
            : (hover.hovered ? Theme.tintHover : Theme.tint)
        Behavior on color { ColorAnimation { duration: 130 } }

        border.color: Theme.borderCard
        border.width: 1

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 5

            Text {
                text: root.icon
                color: root.active ? root.ink : Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 21
                Layout.alignment: Qt.AlignHCenter
            }
            Text {
                text: root.label
                color: root.active ? Theme.fg : Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 10
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }
}
