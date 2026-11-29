pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton: delega en UIState para la exclusión mutua
Singleton {
    id: s
    readonly property bool visible: UIState.leftOpen
    function toggle() { UIState.toggleLeft() }
    function show()   { UIState.closeAll(); UIState.leftOpen = true }
    function hide()   { paletteOpen = false; UIState.leftOpen = false }

    // Abre el sidebar en una pestaña concreta (0 = Música, 2 = Wallpaper).
    signal tabRequested(int index)
    function showTab(index) {
        show()
        tabRequested(index)
    }

    // Apertura por hover: botones de la barra (contador) + panel
    property int btnCount: 0
    readonly property bool btnHover: btnCount > 0
    property bool panelHover: false

    // Selector de paletas desplegado dentro del sidebar: la card crece al
    // pasar el cursor y se queda fija si se hace clic en la cabecera.
    property bool paletteOpen: false

    function openPalette() {
        if (!UIState.leftOpen) show()
        paletteOpen = true
    }
    function togglePalette() {
        if (paletteOpen) closePalette()
        else openPalette()
    }
    function closePalette() {
        paletteOpen = false
    }

    onBtnHoverChanged: sync()
    onPanelHoverChanged: sync()
    onVisibleChanged: if (!visible) paletteOpen = false

    function sync() {
        // El sidebar se mantiene solo mientras el cursor esté sobre el botón
        // o sobre el panel (el selector expandido vive dentro del panel).
        if (btnHover || panelHover) {
            closeDelay.stop()
            if (!UIState.leftOpen) show()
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
