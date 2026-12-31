import QtQuick
import QtQuick.Layouts
import "../services"

// Control de volumen de la barra. El hover se publica al contenedor, el
// clic central silencia/restaura y la rueda ajusta el volumen.
Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root

    property var state: null
    property bool framed: true
    signal hovered()
    signal unhovered()

    implicitWidth: content.implicitWidth + (framed ? 20 : 8)
    implicitHeight: framed ? 34 : 24

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    Rectangle {
        anchors.fill: parent
        visible: root.framed
        radius: height / 2
        color: ma.containsMouse ? Theme.bgCardHover : Theme.bgCard
        border.width: 1
        border.color: Theme.borderCard
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: 5

        Text {
            text: Audio.volumeIcon(Audio.outputVolume, Audio.outputMuted)
            color: (ma.containsMouse || (root.state && root.state.open)) ? Theme.accent : Theme.fg
            font.family: Theme.font
            font.pixelSize: 14
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        Text {
            text: Audio.outputMuted ? "Mute" : Math.round(Audio.outputVolume * 100) + "%"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: Theme.fontSm
            font.bold: true
        }
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        onEntered: root.hovered()
        onExited: root.unhovered()
        acceptedButtons: Qt.MiddleButton
        onClicked: System.toggleMute()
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
        running: root.state !== null && !System.visualsPaused
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reportRect()
    }
}
