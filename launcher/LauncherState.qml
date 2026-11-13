pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton — delegates to UIState for mutual exclusion
Singleton {
    readonly property bool visible: UIState.launcherOpen
    function toggle() { UIState.toggleLauncher() }
    function show()   { UIState.closeAll(); UIState.launcherOpen = true }
    function hide()   { UIState.launcherOpen = false }
}
