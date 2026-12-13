pragma Singleton
import Quickshell
import QtQuick
import QtCore

Singleton {
    property alias use24Hour: clockPrefs.use24Hour
    Settings {
        id: clockPrefs
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-clock.ini"
        property bool use24Hour: true
    }

    readonly property var now: {
        const current = clk.date
        return current instanceof Date && !isNaN(current.getTime()) ? current : new Date()
    }

    readonly property double timestamp: now.getTime()
    readonly property string time:     Qt.formatDateTime(now, use24Hour ? "HH:mm" : "h:mm AP")
    readonly property string timeFull: Qt.formatDateTime(now, use24Hour ? "HH:mm:ss" : "h:mm:ss AP")
    readonly property string day:      Qt.locale("es_ES").dayName(now.getDay(), Locale.LongFormat)
    readonly property string date:     Qt.formatDateTime(now, "dd MMM yyyy")
    readonly property string dayShort: Qt.locale("es_ES").toString(now, "ddd dd MMM")
    readonly property int    hour:     now.getHours()
    readonly property string greeting: hour < 12 ? "Buenos días" : (hour < 19 ? "Buenas tardes" : "Buenas noches")

    SystemClock { id: clk; precision: SystemClock.Seconds }
}
