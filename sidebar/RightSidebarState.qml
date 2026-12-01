pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton: delega en UIState
Singleton {
    id: s
    readonly property bool visible: UIState.rightOpen
    function toggle() { UIState.toggleRight() }
    function show()   { UIState.rightOpen = true }
    function hide()   { UIState.rightOpen = false }

}
