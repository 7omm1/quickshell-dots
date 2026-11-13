pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton: visibility is delegated to UIState for mutual exclusion
Singleton {
    id: s
    readonly property bool visible: UIState.calendarOpen
    function toggle() { UIState.toggleCalendar() }
    function show()   { UIState.closeAll(); UIState.calendarOpen = true }
    function hide() {
        UIState.calendarOpen = false
        s.clearSelection()
    }

    // Reminders tab: currently selected day (ISO yyyy-mm-dd)
    property string selectedDate: ""       // "yyyy-mm-dd"
    readonly property bool sideOpen: selectedDate !== ""
    function selectDay(dateStr) { if (dateStr !== "") s.selectedDate = dateStr }
    function clearSelection() { s.selectedDate = "" }

    // Hover-driven open: bar button (hover count) + panel
    property int btnCount: 0
    readonly property bool btnHover: btnCount > 0
    property bool panelHover: false
    onBtnHoverChanged: sync()
    onPanelHoverChanged: sync()

    function sync() {
        if (btnHover || panelHover) {
            closeDelay.stop()
            if (!UIState.calendarOpen) show()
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
