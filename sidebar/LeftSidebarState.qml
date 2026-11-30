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

    // Abre el sidebar en una pestaña concreta (0 = Música, 1 = Clima,
    // 2 = Wallpaper, 3 = Traductor).
    signal tabRequested(int index)
    function showTab(index) {
        show()
        tabRequested(index)
    }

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

    onVisibleChanged: if (!visible) paletteOpen = false
}
