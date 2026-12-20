import QtQuick
import QtQuick.Layouts
import "../services"

// Carrusel de alertas de la barra. Muestra la alerta actual y rota entre
// todas las que haya; al hacer clic abre AlertPanel.
Item {
    property real jellyX: 1
    property real jellyY: 1
    id: root

    readonly property var list: AlertCenter.barAlerts
    readonly property int total: list.length
    readonly property var current: total > 0 ? list[Math.min(idx, total - 1)] : null

    property int idx: 0
    property int pendingDir: 1
    property real fade: 1

    // Siempre visible: con alertas muestra el carrusel y, sin ellas, una
    // campana compacta que da acceso al historial del Centro de alertas.
    readonly property int badgeCount: AlertCenter.unread > 0 ? AlertCenter.unread : AlertCenter.count
    readonly property real compactWidth: idleRow.implicitWidth + 22

    visible: true
    implicitWidth: total > 0 ? 300 : compactWidth
    implicitHeight: 34

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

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
        radius: 17
        color: Theme.bgCard
        border.width: 1
        border.color: Theme.borderCard
    }

    // ── Estado sin alertas: campana fija para abrir el centro ──
    Item {
        id: idleBell
        anchors.fill: parent
        visible: root.total === 0

        Rectangle {
            id: bellBg
            anchors.centerIn: parent
            width: idleRow.implicitWidth + 22
            height: 30
            radius: 15
            color: AlertCenter.open
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                : (hover.hovered ? Theme.bgCardHover : "transparent")
            Behavior on color { ColorAnimation { duration: 150 } }

            Row {
                id: idleRow
                anchors.centerIn: parent
                spacing: 12

                Item {
                    id: bellSlot
                    width: 15
                    height: 15

                    Text {
                        id: bellIcon
                        anchors.centerIn: parent
                        text: "󰂚"
                        color: AlertCenter.open ? Theme.accent : (hover.hovered ? Theme.fg : Theme.fgDim)
                        font.family: Theme.font
                        font.pixelSize: 15
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    // Contador de notificaciones guardadas; en rosa si hay sin leer.
                    Rectangle {
                        visible: root.badgeCount > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.horizontalCenterOffset: 6
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -8
                        width: Math.max(15, badgeLabel.implicitWidth + 7)
                        height: 15
                        radius: 7.5
                        color: AlertCenter.unread > 0 ? Theme.rose : Theme.bgCardHover
                        border.width: 1
                        border.color: Theme.bgShell

                        Text {
                            id: badgeLabel
                            anchors.centerIn: parent
                            text: root.badgeCount > 99 ? "99+" : root.badgeCount
                            color: AlertCenter.unread > 0 ? Theme.bgShell : Theme.fgDim
                            font.family: Theme.font
                            font.pixelSize: 8
                            font.bold: true
                        }
                    }
                }

                Item {
                    id: labelSlot
                    width: labelText.implicitWidth
                    height: 15

                    Text {
                        id: labelText
                        anchors.centerIn: parent
                        text: "Notificaciones"
                        color: AlertCenter.open ? Theme.accent : (hover.hovered ? Theme.fg : Theme.fgDim)
                        font.family: Theme.font
                        font.pixelSize: 11
                        font.bold: true
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 9
        spacing: 8
        opacity: root.fade
        visible: root.total > 0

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
            visible: root.current && root.current.repetitions > 1
            text: root.current ? "×" + root.current.repetitions : ""
            color: Theme.fgDim
            font.family: Theme.font
            font.pixelSize: 10
            font.bold: true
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

    GummyMouseArea {
        id: alertMa
        anchors.fill: parent
        onClicked: {
            // Abre el panel mostrando directamente el detalle de la alerta visible
            if (!AlertCenter.open && root.current)
                AlertCenter.expandedId = root.current.id
            AlertCenter.toggle()
        }
        onWheel: (wheel) => root.step(wheel.angleDelta.y > 0 ? -1 : 1)
    }
}
