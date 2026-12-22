import QtQuick
import "../services"

Item {
    id: panel

    readonly property real calendarWidth: 300
    readonly property real remindersWidth: 290
    required property real contentHeight

    implicitWidth: calendarWidth + (CalendarState.sideOpen ? remindersWidth : 0)
    implicitHeight: calendar.implicitHeight + worldClocks.implicitHeight + 20

    MiniCalendar {
        id: calendar
        x: 0
        y: 4
        width: panel.calendarWidth - 28
    }

    WorldClocks {
        id: worldClocks
        x: 0
        y: calendar.y + calendar.implicitHeight + 12
        width: panel.calendarWidth - 28
    }

    Rectangle {
        x: panel.calendarWidth - 14
        y: -14
        width: 1
        height: panel.contentHeight + 28
        color: Theme.borderSep
        opacity: reminders.opacity
    }

    ReminderPanel {
        id: reminders
        x: panel.calendarWidth
        y: 4
        width: panel.remindersWidth - 28
        height: Math.max(0, panel.contentHeight - 14)
        enabled: CalendarState.sideOpen
        visible: opacity > 0
        opacity: CalendarState.sideOpen ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
    }
}
