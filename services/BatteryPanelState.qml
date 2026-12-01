pragma Singleton
import Quickshell
import QtQuick

// Estado del panel flotante de batería.
//
// Se abre y se cierra únicamente con clic: no hay apertura ni cierre por
// hover. Los rectángulos de cápsula y panel se mantienen como información de
// geometría.
Singleton {
    id: s

    property bool open: false

    // Rectángulo de la cápsula en coordenadas globales.
    property real batX: 0
    property real batY: 0
    property real batW: 0
    property real batH: 0

    // Rectángulo final del panel desplegado.
    property real panelX: 0
    property real panelTop: 0
    property real panelW: 0
    property real panelH: 0

    function show() {
        if (!open) {
            // Exclusión mutua global: también cierra portapapeles y sidebars.
            UIState.closeAll()
            open = true
        }
    }

    function hide() {
        open = false
    }

    function toggle() {
        if (open) hide()
        else      show()
    }
}
