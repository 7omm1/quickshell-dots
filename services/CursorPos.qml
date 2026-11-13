pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Posición global del cursor, sondeada una sola vez y compartida por todos
// los paneles flotantes que se abren al pasar el cursor sobre la barra.
//
// Se consulta hyprctl en vez de usar eventos de hover porque, al desmapear
// una superficie de capa, Hyprland reenvía el puntero a la barra con
// coordenadas viejas y los MouseArea pueden quedar en estados inconsistentes.
Singleton {
    id: s

    property real x: -99999
    property real y: -99999

    Timer {
        interval: 100
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!p.running) p.running = true
        }
    }

    Process {
        id: p
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = this.text.trim().match(/(-?\d+)\s*,\s*(-?\d+)/)
                if (!m) return
                s.x = parseInt(m[1])
                s.y = parseInt(m[2])
            }
        }
    }
}
