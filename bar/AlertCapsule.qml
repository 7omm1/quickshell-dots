import QtQuick
import QtQuick.Layouts
import "../services"

// Carrusel de alertas de la barra. Muestra la alerta actual y rota entre
// todas las que haya; al hacer clic abre AlertPanel.
Item {
    id: root

    readonly property var list: AlertCenter.barAlerts
    readonly property int total: list.length
    readonly property var current: total > 0 ? list[Math.min(idx, total - 1)] : null

    property int idx: 0
    property int pendingDir: 1
    property real fade: 1

    visible: total > 0
    implicitWidth: visible ? 300 : 0
    implicitHeight: 34

    function colorFor(severity) {
        if (severity === "critical") return Theme.rose
        return Theme.foam
    }

    function step(dir) {
        if (total < 2 || fadeOut.running || fadeIn.running) return
        pendingDir = dir
        fadeOut.restart()
    }

    onTotalChanged: {
        if (idx >= total) idx = 0
        if (!hover.hovered) idx = 0
        fade = 0
        fadeIn.restart()
    }

    // Publica la posición global del carrusel para que AlertPanel caiga debajo.
    // mapToGlobal devuelve coordenadas relativas a la ventana de la barra;
    // se suma su margen (10) para obtener las globales.
    function reportPos() {
        if (!visible || width <= 0) return
        const p = mapToGlobal(Qt.point(width / 2, 0))
        AlertCenter.capsuleCX = p.x + 10
    }

    Component.onCompleted: Qt.callLater(reportPos)
    onVisibleChanged: Qt.callLater(reportPos)
    onWidthChanged: reportPos()
    onXChanged: reportPos()

    // Rotación automática; se pausa al pasar el ratón o con el panel abierto
    Timer {
        interval: 4200
        running: root.total > 1 && !hover.hovered && !AlertCenter.open
        repeat: true
        onTriggered: root.step(1)
    }

    HoverHandler { id: hover }

    // Fundido al cambiar de alerta
    NumberAnimation {
        id: fadeOut
        target: root; property: "fade"
        to: 0; duration: 110; easing.type: Easing.InQuad
        onFinished: {
            if (root.total > 0)
                root.idx = (root.idx + root.pendingDir + root.total) % root.total
            fadeIn.restart()
        }
    }

    NumberAnimation {
        id: fadeIn
        target: root; property: "fade"
        to: 1; duration: 190; easing.type: Easing.OutQuad
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 0
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 9
        spacing: 8
        opacity: root.fade

        // Campana simple, coloreada según la severidad de la alerta actual
        Text {
            Layout.alignment: Qt.AlignVCenter
            text: root.current ? root.current.icon : "󰂚"
            color: root.colorFor(root.current ? root.current.severity : "low")
            font.family: Theme.font
            font.pixelSize: 15

            // Pulso solo para alertas críticas
            SequentialAnimation on opacity {
                running: root.current !== null && root.current.severity === "critical"
                loops: Animation.Infinite
                NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 700; easing.type: Easing.InOutSine }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            Text {
                Layout.fillWidth: true
                text: root.current ? root.current.appName : ""
                color: root.colorFor(root.current ? root.current.severity : "low")
                font.family: Theme.font
                font.pixelSize: 9
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.current ? root.current.title : ""
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: AlertCenter.open ? "󰅃" : "󰅀"
            color: Theme.fgMute
            font.family: Theme.font
            font.pixelSize: 10
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            // Abre el panel mostrando directamente el detalle de la alerta visible
            if (!AlertCenter.open && root.current)
                AlertCenter.expandedId = root.current.id
            AlertCenter.toggle()
        }
        onWheel: (wheel) => root.step(wheel.angleDelta.y > 0 ? -1 : 1)
    }
}
