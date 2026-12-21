pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property bool open: UIState.barPanel === "bluetooth"

    // Rectángulo global del icono en la barra.
    property real iconX: 0
    property real iconY: 0
    property real iconW: 0
    property real iconH: 0

    // Rectángulo final del panel desplegado.
    property real panelX: 0
    property real panelTop: 0
    property real panelW: 0
    property real panelH: 0

    function show() {
        UIState.barPanel = "bluetooth"
    }

    function hide() {
        if (open) UIState.barPanel = ""
    }

    function toggle() {
        if (open) hide()
        else      show()
    }
}
