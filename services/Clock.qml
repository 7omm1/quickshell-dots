pragma Singleton
import Quickshell
import QtQuick

Singleton {
    readonly property double timestamp: clk.date.getTime()
    readonly property string time:     Qt.formatDateTime(clk.date, "HH:mm")
    readonly property string timeFull: Qt.formatDateTime(clk.date, "HH:mm:ss")
    readonly property string day:      Qt.locale("es_ES").dayName(clk.date.getDay(), Locale.LongFormat)
    readonly property string date:     Qt.formatDateTime(clk.date, "dd MMM yyyy")
    readonly property string dayShort: Qt.locale("es_ES").toString(clk.date, "ddd dd MMM")
    readonly property int    hour:     clk.date.getHours()
    readonly property string greeting: hour < 12 ? "Buenos días" : (hour < 19 ? "Buenas tardes" : "Buenas noches")

    SystemClock { id: clk; precision: SystemClock.Seconds }
}
