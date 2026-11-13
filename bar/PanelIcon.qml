import QtQuick
import "../services"

// Icono de la barra que publica su rectángulo global al singleton de estado
// indicado, para que su panel individual se abra al pasar el cursor encima.
Item {
    id: root

    property string icon: ""
    property color  iconColor: Theme.fg
    property color  iconActiveColor: Theme.accent
    property bool   active: false
    property var    state: null

    // Ajustado al glifo del icono (2 px de holgura por lado) para que el
    // hover no se active al pasar por zonas vacías de la cápsula.
    implicitWidth: label.implicitWidth + 4
    implicitHeight: label.implicitHeight + 4

    Text {
        id: label
        anchors.centerIn: parent
        text: root.icon
        color: root.active
            ? root.iconActiveColor
            : (ma.containsMouse ? Theme.fg : root.iconColor)
        font.family: Theme.font
        font.pixelSize: 14
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
    }

    // Mismo criterio que BatteryCapsule: mapToGlobal entrega coordenadas
    // relativas a la ventana de la barra, se suma su margen (10,10).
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
