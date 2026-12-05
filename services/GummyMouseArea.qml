import QtQuick

// MouseArea con respuesta "gomita". Al entrar hace un pequeño rebote y vuelve
// a su tamaño normal (no se queda estirado mientras el cursor está encima);
// al pulsar se aplasta y al soltar/salir vuelve con un elástico suave.
//
// El elemento que lo contiene (o `jellyTarget`) debe declarar las propiedades
// `jellyX` y `jellyY` y aplicarlas con un transform Scale:
//
//   property real jellyX: 1
//   property real jellyY: 1
//   transform: Scale {
//       origin.x: miItem.width / 2
//       origin.y: miItem.height / 2
//       xScale: miItem.jellyX
//       yScale: miItem.jellyY
//   }
//   GummyMouseArea { anchors.fill: parent }
MouseArea {
    id: root

    // Elemento que se deforma. Debe exponer las propiedades reales
    // `jellyX` y `jellyY` (inicializadas a 1) y aplicarlas con un Scale.
    property Item jellyTarget: parent
    // Permite suavizar el efecto en elementos muy pequeños o muy grandes.
    property real intensity: 1

    // Pico del rebote al entrar. Después vuelve a 1, así el botón no se queda
    // ensanchado ni recorta sus bordes laterales contra el contenedor.
    readonly property real hoverX: 1 + 0.04 * intensity
    readonly property real hoverY: 1 + 0.015 * intensity

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    // El elemento visible se deforma, pero el área sensible NO debe seguirlo:
    // si se escalara con él, al pulsar (o cerca de un borde) el cursor podría
    // quedar fuera y el hover se perdería. Este Scale inverso mantiene el
    // rectángulo de hit-testing en su tamaño original.
    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: {
            const s = root.jellyTarget && root.jellyTarget.jellyX !== undefined
                ? root.jellyTarget.jellyX : 1
            return s > 0.001 ? 1 / s : 1
        }
        yScale: {
            const s = root.jellyTarget && root.jellyTarget.jellyY !== undefined
                ? root.jellyTarget.jellyY : 1
            return s > 0.001 ? 1 / s : 1
        }
    }

    // Al pasar por encima, el control se dibuja sobre sus vecinos para que el
    // rebote no quede recortado/escondido detrás de ellos.
    property real _savedZ: 0

    function stopJelly() {
        hoverIn.stop()
        pressAnim.stop()
        restAnim.stop()
    }

    onEntered: {
        stopJelly()
        if (jellyTarget) {
            _savedZ = jellyTarget.z
            jellyTarget.z = 10
        }
        hoverIn.restart()
    }

    onExited: {
        stopJelly()
        if (jellyTarget) jellyTarget.z = _savedZ
        restAnim.restart()
    }

    onPressed: {
        stopJelly()
        pressAnim.restart()
    }

    onReleased: {
        stopJelly()
        restAnim.restart()
    }

    // Hover: pequeño rebote al entrar y vuelta inmediata al tamaño normal.
    SequentialAnimation {
        id: hoverIn
        ParallelAnimation {
            NumberAnimation {
                target: root.jellyTarget; property: "jellyX"
                to: root.hoverX
                duration: 140; easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root.jellyTarget; property: "jellyY"
                to: root.hoverY
                duration: 140; easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root.jellyTarget; property: "jellyX"
                to: 1
                duration: 340; easing.type: Easing.OutElastic
                easing.amplitude: 0.7; easing.period: 0.42
            }
            NumberAnimation {
                target: root.jellyTarget; property: "jellyY"
                to: 1
                duration: 340; easing.type: Easing.OutElastic
                easing.amplitude: 0.7; easing.period: 0.42
            }
        }
    }

    // Click: se hunde un poco (sin exagerar)...
    ParallelAnimation {
        id: pressAnim
        NumberAnimation {
            target: root.jellyTarget; property: "jellyX"
            to: 1 - 0.045 * root.intensity
            duration: 70; easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root.jellyTarget; property: "jellyY"
            to: 1 - 0.035 * root.intensity
            duration: 70; easing.type: Easing.OutQuad
        }
    }

    // Al soltar vuelve a su tamaño normal con un rebote suave.
    ParallelAnimation {
        id: restAnim
        NumberAnimation {
            target: root.jellyTarget; property: "jellyX"
            to: 1; duration: 240; easing.type: Easing.OutElastic
        }
        NumberAnimation {
            target: root.jellyTarget; property: "jellyY"
            to: 1; duration: 240; easing.type: Easing.OutElastic
        }
    }
}
