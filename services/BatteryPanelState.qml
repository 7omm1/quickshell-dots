pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property bool open: UIState.barPanel === "battery"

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
        UIState.barPanel = "battery"
    }

    function hide() {
        if (open) UIState.barPanel = ""
    }

    function toggle() {
        if (open) hide()
        else      show()
    }
}
