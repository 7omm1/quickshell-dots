pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property bool open: UIState.barPanel === "vpn"
    property real iconX: 0
    property real iconY: 0
    property real iconW: 0
    property real iconH: 0
    property real panelX: 0
    property real panelTop: 0
    property real panelW: 0
    property real panelH: 0
}
