import QtQuick
import "../services"

// Icono clicable de la barra. Publica su rectángulo global al singleton de
// estado indicado y emite `clicked` cuando se pulsa con el botón izquierdo.
Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root

    property string icon: ""
    property color  iconColor: Theme.fg
    property color  iconActiveColor: Theme.accent
    property color  iconHoverColor: Theme.fg
    property bool   active: false
    property var    state: null
    property bool   framed: true
    property bool   clickEnabled: true

    signal clicked()
    signal hovered()
    signal unhovered()

    // En modo framed es una píldora de 34 px; si no, se ajusta al glifo.
    implicitWidth: framed ? label.implicitWidth + 24 : label.implicitWidth + 4
    implicitHeight: framed ? 34 : label.implicitHeight + 4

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
        color: root.active
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
            : (ma.containsMouse ? Theme.bgCardHover : Theme.bgCard)
        border.width: 1
        border.color: root.active ? Theme.borderFocus : Theme.borderCard
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.icon
        color: root.active
            ? root.iconActiveColor
            : (ma.containsMouse ? root.iconHoverColor : root.iconColor)
        font.family: Theme.font
        font.pixelSize: 14
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    GummyMouseArea {
        id: ma
        anchors.fill: parent
        onEntered: root.hovered()
        onExited: root.unhovered()
        acceptedButtons: root.clickEnabled ? Qt.LeftButton : Qt.NoButton
        onClicked: root.clicked()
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
        running: root.state !== null && !System.visualsPaused
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reportRect()
    }
}
