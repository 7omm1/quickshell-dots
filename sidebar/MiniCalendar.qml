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

    // Reminder dots: { "yyyy-mm-dd": [colorKey, ...] }
    readonly property var dots: ReminderService.dotsForMonth(root.yr, root.mo)
    // Selected day (opens the side tab)
    readonly property string selDate: CalendarState.selectedDate

    function getDaysInMonth(year, month) { return new Date(year, month + 1, 0).getDate() }
    function getFirstDay(year, month) { return new Date(year, month, 1).getDay() }
    function getDaysInPrevMonth(year, month) { return new Date(year, month, 0).getDate() }
    function pad(n) { return (n < 10 ? "0" : "") + n }

    // Cell click: select the day and open the reminders tab
    function selectCell(index) {
        const d = new Date(root.yr, root.mo, 1 - calGrid.firstDay + index)
        root.mo = d.getMonth()
        root.yr = d.getFullYear()
        CalendarState.selectDay(ReminderService.dateKey(d.getFullYear(), d.getMonth(), d.getDate()))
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
                    onClicked: { root.yr = new Date().getFullYear(); root.mo = new Date().getMonth() }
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
                        color: pm.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        Text { anchors.centerIn: parent; text: "󰅁"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 16 }
                        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.mo--; if (root.mo < 0) { root.mo = 11; root.yr-- } } }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (Qt.locale("es_ES").monthName(root.mo, Locale.LongFormat) + " " + root.yr).toUpperCase()
                        color: Theme.fg; font.family: Theme.font; font.pixelSize: 12; font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        width: 28; height: 28; radius: 8
                        color: nm.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                        Text { anchors.centerIn: parent; text: "󰅂"; color: Theme.fgDim; font.family: Theme.font; font.pixelSize: 16 }
                        MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.mo++; if (root.mo > 11) { root.mo = 0; root.yr++ } } }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.borderSep }

        Row {
            Layout.fillWidth: true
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
                         : (ma.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                    border.width: isSelected && !isToday ? 1 : 0
                    border.color: Theme.borderFocus
                    Behavior on color { ColorAnimation { duration: 100 } }

                    Text {
                        anchors.centerIn: parent
                        text: parent.displayNum
                        color: parent.isToday ? "#0b0b10"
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
                                color: cell.isToday ? "#0b0b10" : Theme[modelData || "accent"]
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
    }
}
