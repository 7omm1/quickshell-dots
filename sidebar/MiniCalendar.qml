import QtQuick
import QtQuick.Layouts
import "../services"

Item {
    id: root
    implicitHeight: mainLayout.implicitHeight
    implicitWidth: 320

    property int yr: new Date().getFullYear()
    property int mo: new Date().getMonth()
    property int td: new Date().getDate()
    property date focusDate: new Date()
    readonly property string viewMode: CalendarState.viewMode

    // Reminder dots: { "yyyy-mm-dd": [colorKey, ...] }
    readonly property var dots: ReminderService.dotsForMonth(root.yr, root.mo)
    // Selected day (opens the side tab)
    readonly property string selDate: CalendarState.selectedDate

    function getDaysInMonth(year, month) { return new Date(year, month + 1, 0).getDate() }
    function getFirstDay(year, month) { return new Date(year, month, 1).getDay() }
    function getDaysInPrevMonth(year, month) { return new Date(year, month, 0).getDate() }
    function pad(n) { return (n < 10 ? "0" : "") + n }

    function focusOn(d, openDay) {
        focusDate = d
        yr = d.getFullYear()
        mo = d.getMonth()
        if (openDay) CalendarState.selectDay(ReminderService.dateKey(yr, mo, d.getDate()))
    }

    function navigate(direction) {
        let d = new Date(focusDate.getFullYear(), focusDate.getMonth(), focusDate.getDate())
        if (viewMode === "month") {
            const target = new Date(yr, mo + direction, 1)
            d = new Date(target.getFullYear(), target.getMonth(), Math.min(d.getDate(), getDaysInMonth(target.getFullYear(), target.getMonth())))
        } else {
            d.setDate(d.getDate() + direction * (viewMode === "week" ? 7 : 1))
        }
        focusOn(d, CalendarState.sideOpen)
    }

    function viewDate(index) {
        const d = new Date(focusDate.getFullYear(), focusDate.getMonth(), focusDate.getDate())
        if (viewMode === "week") d.setDate(d.getDate() - d.getDay() + index)
        return d
    }

    function dateLabel(d) {
        return d.getDate() + " " + Qt.locale("es_ES").monthName(d.getMonth(), Locale.ShortFormat)
    }

    // Cell click: select the day and open the reminders tab
    function selectCell(index) {
        const d = new Date(root.yr, root.mo, 1 - calGrid.firstDay + index)
        focusOn(d, true)
    }

    ColumnLayout {
        id: mainLayout
        anchors { left: parent.left; right: parent.right }
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                width: 62; height: 62
                radius: Theme.radiusMd
                color: todayMa.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                border.color: Theme.borderFocus
                border.width: 1
                Behavior on color { ColorAnimation { duration: 150 } }

                MouseArea {
                    id: todayMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.focusOn(new Date(), CalendarState.sideOpen)
                }

                Column {
                    anchors.centerIn: parent
                    Text {
                        text: Qt.locale("es_ES").dayName(new Date().getDay(), Locale.ShortFormat).toUpperCase()
                        color: Theme.accent; font.family: Theme.font; font.pixelSize: 10; font.bold: true
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                    Text {
                        text: root.td
                        color: Theme.fg; font.family: Theme.font; font.pixelSize: 24; font.bold: true
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                    Text {
                        visible: todayMa.containsMouse
                        text: "HOY"
                        color: Theme.accent; font.family: Theme.font; font.pixelSize: 8; font.bold: true
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Rectangle {
                        width: 28; height: 28; radius: 8
                        color: pm.containsMouse ? Theme.tintHover : "transparent"
                        Text { anchors.centerIn: parent; text: "󰅁"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 16 }
                        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: root.navigate(-1) }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (root.viewMode === "month" ? Qt.locale("es_ES").monthName(root.mo, Locale.LongFormat) + " " + root.yr
                               : root.viewMode === "week" ? root.dateLabel(root.viewDate(0)) + " – " + root.dateLabel(root.viewDate(6)) + " " + root.viewDate(6).getFullYear()
                               : root.dateLabel(root.focusDate) + " " + root.yr).toUpperCase()
                        color: Theme.fg; font.family: Theme.font; font.pixelSize: 12; font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        width: 28; height: 28; radius: 8
                        color: nm.containsMouse ? Theme.tintHover : "transparent"
                        Text { anchors.centerIn: parent; text: "󰅂"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 16 }
                        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: root.navigate(1) }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: [{ label: "Día", value: "day" }, { label: "Semana", value: "week" }, { label: "Mes", value: "month" }]
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 7
                    color: root.viewMode === modelData.value ? Theme.tintSoft : (viewMouse.containsMouse ? Theme.tintHover : "transparent")
                    Text { anchors.centerIn: parent; text: modelData.label; color: root.viewMode === modelData.value ? Theme.accent : Theme.fgDim; font.family: Theme.font; font.pixelSize: 11; font.bold: root.viewMode === modelData.value }
                    MouseArea { id: viewMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: CalendarState.viewMode = modelData.value }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSep }

        Row {
            Layout.fillWidth: true
            visible: root.viewMode === "month"
            Repeater {
                model: ["Do", "Lu", "Ma", "Mi", "Ju", "Vi", "Sa"]
                Text {
                    width: root.width / 7
                    text: modelData
                    color: (index === 0 || index === 6) ? Theme.rose : Theme.fgMute
                    font.family: Theme.font; font.pixelSize: 11; font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        Grid {
            id: calGrid
            Layout.fillWidth: true; columns: 7
            visible: root.viewMode === "month"
            property int firstDay: root.getFirstDay(root.yr, root.mo)
            property int daysInMonth: root.getDaysInMonth(root.yr, root.mo)
            property int daysInPrevMonth: root.getDaysInPrevMonth(root.yr, root.mo)

            Repeater {
                model: 42
                Rectangle {
                    id: cell

                    property int relDay: index - calGrid.firstDay + 1
                    property var cellDate: new Date(root.yr, root.mo, relDay)
                    property string ds: ReminderService.dateKey(cellDate.getFullYear(), cellDate.getMonth(), cellDate.getDate())
                    property bool isPrevMonth: relDay < 1
                    property bool isNextMonth: relDay > calGrid.daysInMonth
                    property bool isCurrentMonth: !isPrevMonth && !isNextMonth
                    property bool isToday: ds === ReminderService.todayKey()
                    property int displayNum: cellDate.getDate()
                    property var dayDots: (root.dots[ds] !== undefined) ? root.dots[ds] : []
                    property bool isSelected: root.selDate !== "" && ds === root.selDate

                    width: root.width / 7; height: 34; radius: 8
                    color: isToday ? Theme.accent
                         : isSelected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                         : (ma.containsMouse ? Theme.tint : "transparent")
                    border.width: isSelected && !isToday ? 1 : 0
                    border.color: Theme.borderFocus
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        anchors.centerIn: parent
                        text: parent.displayNum
                        color: parent.isToday ? Theme.onAccent
                             : parent.isSelected ? Theme.accent
                             : (parent.isCurrentMonth ? Theme.fg : Theme.fgSubtle)
                        font.family: Theme.font; font.pixelSize: 12; font.bold: parent.isToday || parent.isSelected || parent.isCurrentMonth
                    }

                    // Reminder dots inside the cell
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 26
                        spacing: 3
                        Repeater {
                            model: cell.dayDots
                            Rectangle {
                                width: 3; height: 3; radius: 1.5
                                color: ReminderService.reminderColor(modelData)
                            }
                        }
                    }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectCell(index)
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: root.viewMode !== "month"
            spacing: 4

            Repeater {
                model: root.viewMode === "week" ? 7 : 1
                Rectangle {
                    id: agendaDay
                    required property int index
                    readonly property var date: root.viewDate(index)
                    readonly property string dateKey: ReminderService.dateKey(date.getFullYear(), date.getMonth(), date.getDate())
                    readonly property var reminders: ReminderService.forDate(dateKey)
                    Layout.fillWidth: true
                    implicitHeight: root.viewMode === "week" ? 42 : Math.max(90, dayContent.implicitHeight + 20)
                    radius: 8
                    color: agendaMouse.containsMouse ? Theme.bgCardHover : Theme.bgCard
                    border.width: dateKey === root.selDate ? 1 : 0
                    border.color: Theme.borderFocus

                    ColumnLayout {
                        id: dayContent
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 10 }
                        spacing: 2
                        Text {
                            Layout.fillWidth: true
                            text: Qt.locale("es_ES").dayName(agendaDay.date.getDay(), Locale.ShortFormat).toUpperCase() + "  " + root.dateLabel(agendaDay.date)
                            color: agendaDay.dateKey === ReminderService.todayKey() ? Theme.accent : Theme.fg
                            font.family: Theme.font; font.pixelSize: 11; font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            text: agendaDay.reminders.length ? agendaDay.reminders.map(function(ev) { return (ev.allday ? "Todo el día" : ev.time) + "  " + ev.title }).join("  ·  ") : "Sin recordatorios"
                            color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 10
                            elide: Text.ElideRight
                            maximumLineCount: root.viewMode === "day" ? 4 : 1
                            wrapMode: root.viewMode === "day" ? Text.Wrap : Text.NoWrap
                        }
                    }
                    MouseArea { id: agendaMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.focusOn(agendaDay.date, true) }
                }
            }
        }
    }
}
