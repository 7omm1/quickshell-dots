pragma Singleton
import Quickshell
import QtQuick

// Estado del panel flotante de Bluetooth.
//
// Mismo esquema que el panel de batería/Wi-Fi: el icono de la barra publica
// su rectángulo global y el hover se resuelve con CursorPos.
Singleton {
    id: s

    property bool open: false
    property bool pinned: false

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

    // El panel solo se abre cuando el puntero está sobre el icono, sin margen.
    readonly property bool overIcon:
        iconW > 0 && iconH > 0 &&
        CursorPos.x >= iconX && CursorPos.x <= iconX + iconW &&
        CursorPos.y >= iconY && CursorPos.y <= iconY + iconH

    // Una vez abierto, la zona del panel llega hasta la base del icono para
    // que el cursor pueda bajar del icono al panel sin que se cierre.
    readonly property real panelHitTop: iconH > 0 ? Math.min(panelTop, iconY + iconH) : panelTop

    readonly property bool overPanel:
        open && CursorPos.x >= panelX && CursorPos.x <= panelX + panelW &&
        CursorPos.y >= panelHitTop && CursorPos.y <= panelTop + panelH

    function show(byIpc) {
        closeDelay.stop()
        pinned = byIpc === true
        if (!open) {
            // Solo un panel flotante a la vez.
            BatteryPanelState.hide()
            WifiPanelState.hide()
            VolumePanelState.hide()
            open = true
        }
        evaluate()
    }

    function hide() {
        closeDelay.stop()
        pinned = false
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
                VolumePanelState.hide()
                open = true
            }
            return
        }

        if (overIcon || overPanel) {
            closeDelay.stop()
            pinned = false
        } else if (!pinned) {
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

    Timer {
        id: closeDelay
        interval: 20
        onTriggered: s.hide()
    }
}
