pragma Singleton
import Quickshell
import QtQuick

// Estado del panel flotante de audio (volumen, salida y micrófono).
//
// Mismo esquema que el resto de paneles: el control de volumen de la barra
// publica su rectángulo global y el hover se resuelve con CursorPos.
Singleton {
    id: s

    property bool open: false
    // Abierto por IPC: se mantiene hasta que el puntero entre al panel o
    // hasta que se cierre con click.
    property bool pinned: false
    // El panel pide mantenerse abierto (p. ej. mientras se despliega una
    // lista de dispositivos) aunque el puntero salga un momento.
    property bool holdOpen: false

    // Rectángulo global del control de volumen en la barra.
    property real iconX: 0
    property real iconY: 0
    property real iconW: 0
    property real iconH: 0
    readonly property real iconPadX: 4
    readonly property real iconPadY: 20

    // Rectángulo final del panel desplegado.
    property real panelX: 0
    property real panelTop: 0
    property real panelW: 0
    property real panelH: 0

    readonly property bool overIcon:
        iconW > 0 && iconH > 0 &&
        CursorPos.x >= iconX - iconPadX && CursorPos.x <= iconX + iconW + iconPadX &&
        CursorPos.y >= iconY - iconPadY && CursorPos.y <= iconY + iconH + iconPadY

    readonly property bool overPanel:
        open && CursorPos.x >= panelX && CursorPos.x <= panelX + panelW &&
        CursorPos.y >= panelTop && CursorPos.y <= panelTop + panelH

    function show(byIpc) {
        closeDelay.stop()
        pinned = byIpc === true
        if (!open) {
            // Solo un panel flotante a la vez.
            BatteryPanelState.hide()
            WifiPanelState.hide()
            BluetoothPanelState.hide()
            open = true
        }
        evaluate()
    }

    function hide() {
        closeDelay.stop()
        pinned = false
        holdOpen = false
        open = false
    }

    function toggle() {
        if (open) hide()
        else      show(true)
    }

    function evaluate() {
        if (!open) {
            if (overIcon) {
                closeDelay.stop()
                pinned = false
                BatteryPanelState.hide()
                WifiPanelState.hide()
                BluetoothPanelState.hide()
                open = true
            }
            return
        }

        if (overIcon || overPanel) {
            closeDelay.stop()
            pinned = false
        } else if (!pinned && !holdOpen) {
            closeDelay.restart()
        }
    }

    Connections {
        target: CursorPos
        function onXChanged() { s.evaluate() }
        function onYChanged() { s.evaluate() }
    }

    onOverIconChanged: evaluate()
    onOverPanelChanged: evaluate()
    onIconXChanged: evaluate()
    onIconYChanged: evaluate()
    onIconWChanged: evaluate()
    onIconHChanged: evaluate()
    onPanelXChanged: evaluate()
    onPanelTopChanged: evaluate()
    onPanelWChanged: evaluate()
    onPanelHChanged: evaluate()
    onHoldOpenChanged: evaluate()

    Timer {
        id: closeDelay
        interval: 20
        onTriggered: s.hide()
    }
}
