pragma Singleton
import Quickshell
import QtQuick

// Estado del panel flotante de audio (volumen, salida y micrófono).
//
// Se abre y se cierra únicamente con clic: no hay apertura ni cierre por
// hover. Los rectángulos de icono y panel se mantienen como información de
// geometría.
Singleton {
    id: s

    property bool open: false

    // Rectángulo global del control de volumen en la barra.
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
        if (!open) {
            // Solo un panel flotante a la vez.
            BatteryPanelState.hide()
            WifiPanelState.hide()
            BluetoothPanelState.hide()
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
