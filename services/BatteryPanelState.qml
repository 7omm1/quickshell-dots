pragma Singleton
import Quickshell
import QtQuick

// Estado del panel flotante de batería.
//
// El hover se resuelve consultando la posición real del puntero (CursorPos),
// no con eventos de hover: al desmapear una superficie de capa Hyprland
// reenvía el puntero a la barra con coordenadas viejas y los MouseArea
// pueden quedar con estados inconsistentes.
Singleton {
    id: s

    property bool open: false
    // Abierto por IPC: se mantiene hasta que el puntero entre al panel o
    // hasta que se cierre con click.
    property bool pinned: false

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

    // El panel solo se abre cuando el puntero está sobre la cápsula, sin margen.
    readonly property bool overBattery:
        batW > 0 && batH > 0 &&
        CursorPos.x >= batX && CursorPos.x <= batX + batW &&
        CursorPos.y >= batY && CursorPos.y <= batY + batH

    // Una vez abierto, la zona del panel llega hasta la base de la cápsula para
    // que el cursor pueda bajar de la cápsula al panel sin que se cierre.
    readonly property real panelHitTop: batH > 0 ? Math.min(panelTop, batY + batH) : panelTop

    readonly property bool overPanel:
        open && CursorPos.x >= panelX && CursorPos.x <= panelX + panelW &&
        CursorPos.y >= panelHitTop && CursorPos.y <= panelTop + panelH

    function show(byIpc) {
        closeDelay.stop()
        pinned = byIpc === true
        if (!open) {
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
            if (overBattery) {
                closeDelay.stop()
                pinned = false
                VolumePanelState.hide()
                open = true
            }
            return
        }

        if (overBattery || overPanel) {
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

    onOverBatteryChanged: evaluate()
    onOverPanelChanged: evaluate()
    onBatXChanged: evaluate()
    onBatYChanged: evaluate()
    onBatWChanged: evaluate()
    onBatHChanged: evaluate()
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
