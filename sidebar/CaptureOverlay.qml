import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../services"

// Capa transparente a pantalla completa para dibujar a mano alzada la zona
// que se quiere capturar. Al soltar el botón se calcula el rectángulo que
// engloba el trazo y se lanza grim sobre esa región.
Scope {
    id: root

    Variants {
        model: UIState.realScreens

        PanelWindow {
            id: win
            required property var modelData

            readonly property bool primary: UIState.realScreens.length === 0
                || UIState.realScreens[0].name === modelData.name

            screen: modelData
            visible: UIState.freehandCapture
            color: "transparent"
            WlrLayershell.namespace: "qs-capture-freehand"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.primary
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            // Puntos del trazo en coordenadas locales de esta pantalla.
            property var points: []
            property bool drawing: false

            onVisibleChanged: {
                if (!visible) {
                    win.points = []
                    win.drawing = false
                    canvas.requestPaint()
                } else if (win.primary) {
                    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.45)
            }

            Canvas {
                id: canvas
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    const pts = win.points
                    if (pts.length === 0) return

                    // Rectángulo envolvente
                    let minX = pts[0].x, maxX = pts[0].x
                    let minY = pts[0].y, maxY = pts[0].y
                    for (let i = 1; i < pts.length; i++) {
                        if (pts[i].x < minX) minX = pts[i].x
                        if (pts[i].x > maxX) maxX = pts[i].x
                        if (pts[i].y < minY) minY = pts[i].y
                        if (pts[i].y > maxY) maxY = pts[i].y
                    }

                    // Zona seleccionada más clara
                    ctx.fillStyle = Qt.rgba(1, 1, 1, 0.06)
                    ctx.fillRect(minX, minY, maxX - minX, maxY - minY)

                    // Trazo
                    ctx.lineWidth = 2
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    ctx.strokeStyle = Theme.foam
                    ctx.beginPath()
                    ctx.moveTo(pts[0].x, pts[0].y)
                    for (let i = 1; i < pts.length; i++)
                        ctx.lineTo(pts[i].x, pts[i].y)
                    ctx.stroke()

                    // Marco del rectángulo
                    ctx.lineWidth = 1
                    ctx.setLineDash([6, 5])
                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.55)
                    ctx.strokeRect(minX, minY, maxX - minX, maxY - minY)
                    ctx.setLineDash([])
                }
            }

            ColumnLayout {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: Theme.barH + 18
                spacing: 4

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: hintRow.implicitWidth + 28
                    implicitHeight: 34
                    radius: 17
                    color: Qt.rgba(0, 0, 0, 0.62)
                    border.width: 1
                    border.color: Theme.borderCard

                    RowLayout {
                        id: hintRow
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            text: "󰆿"
                            color: Theme.foam
                            font.family: Theme.font
                            font.pixelSize: 14
                        }
                        Text {
                            text: "Dibuja la zona que quieres capturar"
                            color: Theme.fg
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Text {
                            text: "Esc para cancelar"
                            color: Theme.fgMute
                            font.family: Theme.font
                            font.pixelSize: 9
                        }
                    }
                }
            }

            MouseArea {
                id: drawArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.CrossCursor

                onPressed: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                        UIState.freehandCapture = false
                        return
                    }
                    win.points = [{ x: mouse.x, y: mouse.y }]
                    win.drawing = true
                    canvas.requestPaint()
                }

                onPositionChanged: function(mouse) {
                    if (!win.drawing) return
                    const pts = win.points.slice()
                    pts.push({ x: mouse.x, y: mouse.y })
                    win.points = pts
                    canvas.requestPaint()
                }

                onReleased: function(mouse) {
                    if (mouse.button === Qt.RightButton) return
                    if (!win.drawing) return
                    win.drawing = false

                    const pts = win.points
                    if (pts.length < 2) {
                        win.points = []
                        canvas.requestPaint()
                        return
                    }

                    let minX = pts[0].x, maxX = pts[0].x
                    let minY = pts[0].y, maxY = pts[0].y
                    for (let i = 1; i < pts.length; i++) {
                        if (pts[i].x < minX) minX = pts[i].x
                        if (pts[i].x > maxX) maxX = pts[i].x
                        if (pts[i].y < minY) minY = pts[i].y
                        if (pts[i].y > maxY) maxY = pts[i].y
                    }

                    const gx = win.modelData.x + minX
                    const gy = win.modelData.y + minY
                    const w = maxX - minX
                    const h = maxY - minY

                    win.points = []
                    canvas.requestPaint()
                    UIState.finishFreehandCapture(gx, gy, w, h)
                }
            }

            Item {
                id: keyCatcher
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: UIState.freehandCapture = false
            }
        }
    }
}
