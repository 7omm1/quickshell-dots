import QtQuick
import QtQuick.Layouts
import "../services"

// Botón cápsula con cuerpo 3D: canto sólido inferior que da volumen (sin
// sombra desplazada), cara que se hunde sobre ese canto al pulsar y rebote
// sutil al soltar. Hover neutral (blanco translúcido) para no alterar el
// color propio de cada acción.
Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root
    property string icon: ""
    property string label: ""
    property string detail: ""
    property color  ink:  Theme.foam
    property bool   active: false
    // Radio del cuerpo: 21 = cápsula completa; 12 = rectángulo redondeado
    property real   bodyRadius: 21
    // Altura del canto inferior (volumen)
    readonly property real depth: 3
    signal act

    implicitHeight: 42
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

    // ── Sombra dura desplazada abajo-izquierda (cuerpo del botón) ──
    Rectangle {
        x: 0
        y: root.depth
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: root.bodyRadius
        color: Theme.shadow
    }

    // ── Cara superior: se hunde hasta apoyarse en la sombra al pulsar ──
    Rectangle {
        id: face
        x: root.depth
        y: 0
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: root.bodyRadius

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

        RowLayout {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
            spacing: 9

            Text {
                text: root.icon
                color: root.ink
                font.family: Theme.font
                font.pixelSize: 15
            }
            Text {
                Layout.fillWidth: true
                text: root.label
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                visible: root.detail !== ""
                text: root.detail
                color: root.active ? root.ink : Theme.fgMute
                font.family: Theme.font
                font.pixelSize: 9
                font.bold: true
            }
        }
    }
}
