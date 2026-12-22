pragma Singleton
import Quickshell
import QtQuick
import QtCore

Singleton {
    property alias use24Hour: clockPrefs.use24Hour
    property alias worldZones: clockPrefs.worldZones
    Settings {
        id: clockPrefs
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-clock.ini"
        property bool use24Hour: true
        property string worldZones: "[]"
    }

    readonly property var now: {
        const current = clk.date
        return current instanceof Date && !isNaN(current.getTime()) ? current : new Date()
    }

    readonly property double timestamp: (now || new Date()).getTime()
    readonly property string time:     Qt.formatDateTime(now || new Date(), use24Hour ? "HH:mm" : "h:mm AP")
    readonly property string timeFull: Qt.formatDateTime(now || new Date(), use24Hour ? "HH:mm:ss" : "h:mm:ss AP")
    readonly property string day:      Qt.locale("es_ES").dayName((now || new Date()).getDay(), Locale.LongFormat)
    readonly property string date:     Qt.formatDateTime(now || new Date(), "dd MMM yyyy")
    readonly property string dayShort: Qt.locale("es_ES").toString(now || new Date(), "ddd dd MMM")
    readonly property int    hour:     (now || new Date()).getHours()
    readonly property string greeting: hour < 12 ? "Buenos días" : (hour < 19 ? "Buenas tardes" : "Buenas noches")

    SystemClock { id: clk; precision: SystemClock.Seconds }
}
