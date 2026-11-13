pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton — delegates to UIState for mutual exclusion
Singleton {
    readonly property bool visible: UIState.wallpapersOpen
    function toggle() { UIState.toggleWallpapers() }
    function show()   { UIState.closeAll(); UIState.wallpapersOpen = true }
    function hide()   { UIState.wallpapersOpen = false }
}
