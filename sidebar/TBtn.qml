import QtQuick
import QtQuick.Layouts
import "../services"

// Botón con cuerpo 3D: canto sólido inferior que da volumen (sin sombra
// desplazada), cara que se hunde sobre ese canto al pulsar y rebote sutil
// al soltar. Sin rellenos de colores llamativos: el tono solo aparece en
// el icono.
Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root
    property string icon: ""
    property string lbl:  ""
    property bool   on:   false
    property bool   hot:  false
    // Color del tono cuando está activado (rose si es acción crítica)
    readonly property color tone: root.hot ? Theme.rose : Theme.foam
    // Altura del canto inferior (volumen)
    readonly property real depth: 5
    signal t

    implicitWidth: 76
    implicitHeight: 66
    transformOrigin: Item.Bottom

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    // ── Sombra dura desplazada abajo-izquierda (cuerpo del botón) ──
    Rectangle {
        x: 0
        y: root.depth
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: Theme.radiusMd
        color: Theme.shadow
    }

    // ── Cara superior: se hunde hasta apoyarse en la sombra al pulsar ──
    Rectangle {
        id: face
        x: root.depth
        y: 0
        width: parent.width - root.depth
        height: parent.height - root.depth
        radius: Theme.radiusMd

        transform: Translate {
            x: faceMa.pressed ? -root.depth / 2 : 0
            y: faceMa.pressed ? root.depth : 0
            Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        }

        color: root.on
            ? (faceMa.containsMouse ? Theme.tintStrong : Theme.tintActive)
            : (faceMa.containsMouse ? Theme.tintHover : Theme.tint)
        Behavior on color { ColorAnimation { duration: 130 } }

        border.color: Theme.borderCard
        border.width: 1

        ColumnLayout {
            anchors.centerIn: parent; spacing: 4
            Text {
                text: root.icon
                color: root.on ? root.tone : Theme.fgMute
                font.family: Theme.font; font.pixelSize: 20
                Layout.alignment: Qt.AlignHCenter
            }
            Text {
                text: root.lbl
                color: root.on ? Theme.fg : Theme.fgMute
                font.family: Theme.font; font.pixelSize: 10; font.bold: true
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }

    GummyMouseArea {
        id: faceMa
        anchors.fill: parent
        onClicked: root.t()
    }
}
