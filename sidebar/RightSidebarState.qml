pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton: delega en UIState para la exclusión mutua
Singleton {
    id: s
    readonly property bool visible: UIState.rightOpen
    function toggle() { UIState.toggleRight() }
    function show()   { UIState.closeAll(); UIState.rightOpen = true }
    function hide()   { UIState.rightOpen = false }

    // Apertura por hover: botones de la barra (contador) + panel
    property int btnCount: 0
    readonly property bool btnHover: btnCount > 0
    property bool panelHover: false
    onBtnHoverChanged: sync()
    onPanelHoverChanged: sync()

    function sync() {
        if (btnHover || panelHover) {
            closeDelay.stop()
            if (!UIState.rightOpen) show()
        } else {
            closeDelay.restart()
        }
    }

    Timer {
        id: closeDelay
        interval: 200
        onTriggered: s.hide()
    }
}
