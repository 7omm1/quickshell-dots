import QtQuick
import QtQuick.Layouts
import "../services"

// Cápsula horizontal de batería con "agua" animada.
// El agua avanza/retrocede de izquierda a derecha y el frente ondula en vertical.
// Con framed: false se incrusta dentro de otra cápsula (sin color ni borde propio).
Rectangle {
    property real jellyX: 1
    property real jellyY: 1
    id: root

    readonly property bool  low:        System.batPercent < 20
    readonly property color liquid:     low ? Theme.rose : Theme.accent
    readonly property color liquidDeep: Qt.darker(liquid, 1.75)

    property bool framed: true
    property bool batteryFocus: BatteryPanelState.open

    property bool surging: false
    property real phase: 0

    implicitWidth: content.implicitWidth + (framed ? 18 : 0)
    implicitHeight: 34

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.jellyX
        yScale: root.jellyY
    }

    radius: framed ? 17 : 0
    color: framed ? Theme.bgCard : "transparent"
    border.color: framed
        ? (low
            ? Qt.rgba(liquid.r, liquid.g, liquid.b, 0.45)
            : (batteryFocus ? Theme.borderFocus : Theme.borderCard))
        : "transparent"
    border.width: 1

    Behavior on border.color { ColorAnimation { duration: 300 } }

    function rgba(c, alpha) {
        return "rgba(" + Math.round(c.r * 255) + ","
                      + Math.round(c.g * 255) + ","
                      + Math.round(c.b * 255) + ","
                      + alpha + ")"
    }

    Connections {
        target: System
        function onBatPercentChanged() {
            if (!System.hasBattery) return
            root.surging = true
            surgeTimer.restart()
        }
    }

    Timer {
        id: surgeTimer
        interval: 1500
        onTriggered: root.surging = false
    }

    Timer {
        interval: 33
        running: System.hasBattery && !System.visualsPaused
        repeat: true
        onTriggered: {
            // La corriente se acelera al cargar o justo después de cambiar el nivel.
            root.phase += root.surging ? 0.30 : (System.batCharging ? 0.20 : 0.11)
            if (root.phase > 1000) root.phase -= 1000
            waterCanvas.requestPaint()
        }
    }

    RowLayout {
        id: content
        anchors.centerIn: parent
        spacing: 8

        // ── Tanque de agua con el porcentaje dentro ───────────────────
        Item {
            id: tank
            implicitWidth: percentLabel.implicitWidth + (System.batCharging ? 45 : 31)
            implicitHeight: 20
            Layout.alignment: Qt.AlignVCenter
            onWidthChanged: root.reportRect()
            onHeightChanged: root.reportRect()

            Behavior on implicitWidth {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }

            property real level: Math.max(0, Math.min(1, System.batPercent / 100))

            Behavior on level {
                NumberAnimation {
                    duration: 1100
                    easing.type: Easing.InOutCubic
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Theme.shadowSoft
                border.color: Theme.tintHover
                border.width: 1
            }

            Canvas {
                id: waterCanvas
                anchors.fill: parent
                antialiasing: true
                renderTarget: Canvas.FramebufferObject

                onPaint: {
                    const ctx = getContext("2d")
                    const w = width
                    const h = height
                    ctx.clearRect(0, 0, w, h)

                    if (!System.hasBattery || tank.level <= 0) return

                    // Recorte con forma de cápsula.
                    ctx.save()
                    const r = h / 2
                    ctx.beginPath()
                    ctx.moveTo(r, 0)
                    ctx.lineTo(w - r, 0)
                    ctx.arc(w - r, r, r, -Math.PI / 2, Math.PI / 2)
                    ctx.lineTo(r, h)
                    ctx.arc(r, r, r, Math.PI / 2, Math.PI * 1.5)
                    ctx.closePath()
                    ctx.clip()

                    const lvl    = Math.max(0.006, Math.min(1, tank.level))
                    const edge   = lvl * w
                    const ph     = root.phase
                    const boost  = root.surging ? 1.35 : 1
                    const amp    = Math.min(3, w * 0.038) * boost * (lvl > 0.97 ? 0.35 : 1)
                    const step   = 2

                    // Frente del agua: se desplaza en X y ondula en vertical (Y).
                    function surfaceX(y, phaseOffset, ampScale) {
                        return edge
                            + Math.sin((y / h) * Math.PI * 2 + ph + phaseOffset) * amp * ampScale
                            + Math.sin((y / h) * Math.PI * 4 - ph * 1.35) * amp * 0.42 * ampScale
                    }

                    // Onda trasera (da profundidad al agua).
                    ctx.beginPath()
                    ctx.moveTo(0, 0)
                    ctx.lineTo(surfaceX(0, 1.4, 0.80) - 1.4, 0)
                    for (let y = step; y <= h; y += step)
                        ctx.lineTo(surfaceX(y, 1.4, 0.80) - 1.4, y)
                    ctx.lineTo(0, h)
                    ctx.closePath()
                    ctx.fillStyle = root.rgba(root.liquidDeep, 0.55)
                    ctx.fill()

                    // Onda frontal con degradado neón de izquierda a derecha.
                    ctx.beginPath()
                    ctx.moveTo(0, 0)
                    ctx.lineTo(surfaceX(0, 0, 1), 0)
                    for (let y = step; y <= h; y += step)
                        ctx.lineTo(surfaceX(y, 0, 1), y)
                    ctx.lineTo(0, h)
                    ctx.closePath()

                    const grad = ctx.createLinearGradient(0, 0, edge, 0)
                    grad.addColorStop(0, root.rgba(root.liquidDeep, 0.92))
                    grad.addColorStop(0.65, root.rgba(root.liquid, 0.82))
                    grad.addColorStop(1, root.rgba(root.liquid, 0.98))
                    ctx.fillStyle = grad
                    ctx.fill()

                    // Brillo del frente vertical del agua.
                    ctx.beginPath()
                    ctx.moveTo(surfaceX(0, 0, 1), 0)
                    for (let y = step; y <= h; y += step)
                        ctx.lineTo(surfaceX(y, 0, 1), y)
                    ctx.strokeStyle = root.rgba(Qt.lighter(root.liquid, 1.45), 0.85)
                    ctx.lineWidth = 1
                    ctx.stroke()

                    // Burbujas al cargar.
                    if (System.batCharging) {
                        const span = Math.max(1, edge - 4)
                        for (let i = 0; i < 5; i++) {
                            const bx = 4 + ((i * 19.7 + 5) % span)
                            const travel = (ph * 12 + i * 7.5) % Math.max(1, h - 4)
                            const by = h - 2 - travel
                            if (bx >= edge - 1.5) continue
                            const br = 0.7 + (i % 3) * 0.35
                            ctx.beginPath()
                            ctx.arc(bx, by, br, 0, Math.PI * 2)
                            ctx.fillStyle = root.rgba(Theme.fg, 0.55)
                            ctx.fill()
                        }
                    }

                    ctx.restore()
                }
            }

            // Borde nítido por encima del agua.
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: "transparent"
                border.color: root.low
                    ? Qt.rgba(root.liquid.r, root.liquid.g, root.liquid.b, 0.70)
                    : Theme.tintActive
                border.width: 1
                Behavior on border.color { ColorAnimation { duration: 300 } }
            }

            // Rayito dentro del agua: solo mientras carga (tolado a la izq del número)
            Text {
                id: chargeBolt
                anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 8 }
                visible: System.batCharging
                text: "\uf0e7"
                color: Theme.onAccent
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
                style: Text.Outline
                styleColor: Theme.shadow

                SequentialAnimation on opacity {
                    running: System.batCharging && !System.visualsPaused
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 700; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                }
            }

            // Porcentaje dentro de la píldora (sin el símbolo %)
            Text {
                id: percentLabel
                anchors.centerIn: parent
                text: System.batPercent
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 11
                font.bold: true
            }
        }
    }

    // Se publica el rectángulo del tanque (el icono visible) como información
    // de geometría. mapToGlobal devuelve coordenadas relativas a la ventana de
    // la barra; se suma su margen (10,10) para obtener las globales.
    function reportRect() {
        const p = tank.mapToGlobal(Qt.point(0, 0))
        BatteryPanelState.batX = p.x + 10
        BatteryPanelState.batY = p.y + 10
        BatteryPanelState.batW = tank.width
        BatteryPanelState.batH = tank.height
    }

    Component.onCompleted: Qt.callLater(reportRect)
    onWidthChanged: reportRect()
    onHeightChanged: reportRect()

    Timer {
        interval: 250
        running: root.visible && !System.visualsPaused
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reportRect()
    }

    GummyMouseArea {
        id: batMa
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onEntered: UIState.enterBarPanel("battery")
        onExited: UIState.leaveBarPanel("battery")
    }
}
