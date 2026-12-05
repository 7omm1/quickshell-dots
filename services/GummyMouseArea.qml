import QtQuick

// MouseArea con respuesta "gomita". Mientras el cursor está encima el
// elemento se mantiene estirado (hover persistente); al pulsar se aplasta y
// al salir vuelve a su tamaño con un elástico suave.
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

    // Deformación que se mantiene mientras el cursor está encima. El eje Y no
    // se encoge: así el puntero nunca queda fuera del área que lo activó.
    readonly property real hoverX: 1 + 0.055 * intensity
    readonly property real hoverY: 1.0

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
        hoverOut.stop()
        pressAnim.stop()
        releaseAnim.stop()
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
        hoverOut.restart()
    }

    onPressed: {
        stopJelly()
        pressAnim.restart()
    }

    onReleased: {
        stopJelly()
        if (containsMouse) releaseAnim.restart()
        else restAnim.restart()
    }

    // Hover: estirón con rebote y se queda así mientras no salga el cursor.
    ParallelAnimation {
        id: hoverIn
        NumberAnimation {
            target: root.jellyTarget; property: "jellyX"
            to: root.hoverX
            duration: 420; easing.type: Easing.OutElastic
            easing.amplitude: 1.0; easing.period: 0.34
        }
        NumberAnimation {
            target: root.jellyTarget; property: "jellyY"
            to: root.hoverY
            duration: 420; easing.type: Easing.OutElastic
            easing.amplitude: 1.0; easing.period: 0.34
        }
    }

    // Al salir: se recoge un instante y vuelve a la normalidad.
    SequentialAnimation {
        id: hoverOut
        ParallelAnimation {
            NumberAnimation {
                target: root.jellyTarget; property: "jellyX"
                to: 1 - 0.025 * root.intensity
                duration: 70; easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root.jellyTarget; property: "jellyY"
                to: 1 + 0.02 * root.intensity
                duration: 70; easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root.jellyTarget; property: "jellyX"
                to: 1
                duration: 260; easing.type: Easing.OutElastic
            }
            NumberAnimation {
                target: root.jellyTarget; property: "jellyY"
                to: 1
                duration: 260; easing.type: Easing.OutElastic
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

    // ...y al soltar (al abrir el panel) rebota apenas y vuelve al hover si el
    // cursor sigue encima, o a su tamaño normal si ya salió.
    SequentialAnimation {
        id: releaseAnim
        ParallelAnimation {
            NumberAnimation {
                target: root.jellyTarget; property: "jellyX"
                to: 1 + 0.035 * root.intensity
                duration: 90; easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: root.jellyTarget; property: "jellyY"
                to: 1 + 0.025 * root.intensity
                duration: 90; easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root.jellyTarget; property: "jellyX"
                to: root.hoverX
                duration: 300; easing.type: Easing.OutElastic
                easing.amplitude: 1.0; easing.period: 0.38
            }
            NumberAnimation {
                target: root.jellyTarget; property: "jellyY"
                to: root.hoverY
                duration: 300; easing.type: Easing.OutElastic
                easing.amplitude: 1.0; easing.period: 0.38
            }
        }
    }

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
