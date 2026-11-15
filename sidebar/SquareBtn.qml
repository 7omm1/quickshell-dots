import QtQuick
import QtQuick.Layouts
import "../services"

// Botón cuadrado con cuerpo 3D. Solo icono + nombre: sin descripciones.
// Se activa con un clic (TapHandler), nunca al pasar el mouse.
Item {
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

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        acceptedButtons: Qt.LeftButton
        onTapped: { jelly.restart(); root.act() }
    }

    // ── Canto inferior que da volumen ──
    Rectangle {
        x: 0
        y: root.depth
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: Theme.radiusMd
        color: Qt.rgba(0, 0, 0, 0.40)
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
            x: tap.pressed ? -root.depth / 2 : 0
            y: tap.pressed ? root.depth : 0
            Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        }

        color: root.active
            ? Qt.rgba(1, 1, 1, hover.hovered ? 0.20 : 0.15)
            : (hover.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
        Behavior on color { ColorAnimation { duration: 130 } }

        border.color: Qt.rgba(1, 1, 1, 0.09)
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

    // Rebote sutil al soltar
    SequentialAnimation {
        id: jelly
        NumberAnimation { target: root; property: "scale"; to: 1.04; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "scale"; to: 0.98; duration: 100; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "scale"; to: 1.0;  duration: 130; easing.type: Easing.OutBack }
    }
}
