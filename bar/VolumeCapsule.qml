import QtQuick
import QtQuick.Layouts
import "../services"

// Control de volumen de la barra. Publica su rectángulo global para que el
// módulo de audio se abra al pasar el cursor; la rueda ajusta el volumen y
// el clic izquierdo silencia/restaura.
Item {
    id: root

    property var state: null

    implicitWidth: content.implicitWidth + 8
    implicitHeight: 24

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: 5

        Text {
            text: Audio.volumeIcon(Audio.outputVolume, Audio.outputMuted)
            color: Audio.outputMuted ? Theme.rose : Theme.foam
            font.family: Theme.font
            font.pixelSize: 14
        }

        Text {
            text: Audio.outputMuted ? "Mute" : Math.round(Audio.outputVolume * 100) + "%"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Theme.fontSm
            font.bold: true
        }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        // Hover abre el panel individual (mismo esquema que wifi/bt).
        onEntered: if (root.state) root.state.show()
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) {
                if (root.state) root.state.toggle()
            } else {
                System.toggleMute()
            }
        }
        onWheel: (wheel) => {
            System.changeVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05)
        }
    }

    // Igual que PanelIcon: mapToGlobal entrega coordenadas relativas a la
    // ventana de la barra; se suma su margen (10,10).
    function reportRect() {
        if (!root.state) return
        const p = root.mapToGlobal(Qt.point(0, 0))
        root.state.iconX = p.x + 10
        root.state.iconY = p.y + 10
        root.state.iconW = root.width
        root.state.iconH = root.height
    }

    Component.onCompleted: Qt.callLater(reportRect)
    onWidthChanged: reportRect()
    onHeightChanged: reportRect()
    onXChanged: reportRect()
    onYChanged: reportRect()

    // La barra puede recolocarse al aparecer/desaparecer bandeja o taskbar.
    Timer {
        interval: 250
        running: root.state !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reportRect()
    }
}
