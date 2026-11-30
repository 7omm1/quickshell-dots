import QtQuick
import "../services"

// Corazón pixel-art fiel a Minecraft, dibujado sobre la rejilla 9x9 de los
// sprites originales (hud/heart/full.png y hud/heart/container.png).
//   full = true  -> corazón lleno (brillo + sombra)       = workspace ocupado
//   full = false -> contenedor vacío (borde + relleno)    = workspace sin ventanas
Canvas {
    id: root

    property bool full: true
    // Todo sale de la paleta: secundario para los workspaces ocupados, acento
    // para el enfocado (se pasa desde Bar.qml) y contenedor atenuado si vacío.
    property color heartColor: Theme.fgDim
    property color shineColor: Qt.lighter(heartColor, 1.25)
    property color shadeColor: Qt.darker(heartColor, 1.3)
    property color emptyColor: Theme.fgSubtle
    property color emptyFillColor: Theme.bgCard

    width: 27   // 9 columnas x 3 px
    height: 27  // 9 filas    x 3 px

    antialiasing: false

    // Rejilla exacta del sprite hud/heart/full.png (9x9).
    // 0 = transparente, 1 = base, 2 = brillo, 3 = sombra.
    readonly property var fullGrid: [
        "000000000",
        "001101100",
        "012111110",
        "011111110",
        "031111130",
        "003111300",
        "000313000",
        "000030000",
        "000000000"
    ]

    // Rejilla exacta del sprite hud/heart/container.png (corazón vacío).
    // 0 = transparente, 1 = borde, 2 = relleno.
    readonly property var emptyGrid: [
        "001101100",
        "012212210",
        "122222221",
        "122222221",
        "122222221",
        "012222210",
        "001222100",
        "000121000",
        "000010000"
    ]

    function cellColor(code) {
        if (code === "1") return root.full ? root.heartColor : root.emptyColor
        if (code === "2") return root.full ? root.shineColor : root.emptyFillColor
        if (code === "3") return root.shadeColor
        return null
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        const grid = root.full ? root.fullGrid : root.emptyGrid

        // Límites redondeados: si el tamaño no es múltiplo de 9, los píxeles
        // siguen quedando nítidos (sin difuminado) en lugar de fraccionarios.
        for (let r = 0; r < grid.length; r++) {
            const y0 = Math.round(r * height / 9)
            const y1 = Math.round((r + 1) * height / 9)
            for (let c = 0; c < 9; c++) {
                const color = cellColor(grid[r][c])
                if (!color) continue
                const x0 = Math.round(c * width / 9)
                const x1 = Math.round((c + 1) * width / 9)
                ctx.fillStyle = color
                ctx.fillRect(x0, y0, x1 - x0, y1 - y0)
            }
        }
    }

    onFullChanged: requestPaint()
    onHeartColorChanged: requestPaint()
    onShineColorChanged: requestPaint()
    onShadeColorChanged: requestPaint()
    onEmptyColorChanged: requestPaint()
    onEmptyFillColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
}
