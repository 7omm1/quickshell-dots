pragma Singleton
import Quickshell
import QtQuick
import "../services"

// Proxy singleton: visibility is delegated to UIState
Singleton {
    id: s
    readonly property bool visible: UIState.calendarOpen
    function toggle() { UIState.toggleCalendar() }
    function show()   { UIState.barPanel = "calendar" }
    function hide() {
        if (visible) UIState.barPanel = ""
    }

    onVisibleChanged: if (!visible) clearSelection()

    // Reminders tab: currently selected day (ISO yyyy-mm-dd)
    property string selectedDate: ""       // "yyyy-mm-dd"
    property string viewMode: "month"
    readonly property bool sideOpen: selectedDate !== ""
    function selectDay(dateStr) { if (dateStr !== "") s.selectedDate = dateStr }
    function clearSelection() { s.selectedDate = "" }

}
