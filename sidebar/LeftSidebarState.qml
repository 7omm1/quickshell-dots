pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton: delega en UIState
Singleton {
    id: s
    readonly property bool visible: UIState.leftOpen
    function toggle() { UIState.toggleLeft() }
    function show()   { UIState.leftOpen = true }
    function hide()   { UIState.leftOpen = false }

    // Abre el sidebar en una pestaña concreta (0 = Música, 1 = Clima,
    // 2 = Wallpaper, 3 = Traductor).
    signal tabRequested(int index)
    function showTab(index) {
        show()
        tabRequested(index)
    }
}
