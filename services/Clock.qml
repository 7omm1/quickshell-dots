pragma Singleton
import Quickshell
import QtQuick
import QtCore

Singleton {
    id: root

    property alias use24Hour: clockPrefs.use24Hour
    property alias worldZones: clockPrefs.worldZones
    Settings {
        id: clockPrefs
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-clock.ini"
        property bool use24Hour: true
        property string worldZones: "[]"
    }

    // Retain the last valid tick while Quickshell tears down the previous clock on reload.
    property date _tick: new Date()
    readonly property alias now: root._tick
    readonly property double timestamp: now.getTime()
    readonly property string time: Qt.formatDateTime(now, use24Hour ? "HH:mm" : "h:mm AP")
    readonly property string timeFull: Qt.formatDateTime(now, use24Hour ? "HH:mm:ss" : "h:mm:ss AP")
    readonly property string day: Qt.locale("es_ES").dayName(now.getDay(), Locale.LongFormat)
    readonly property string date: Qt.formatDateTime(now, "dd MMM yyyy")
    readonly property string dayShort: Qt.locale("es_ES").toString(now, "ddd dd MMM")
    readonly property int hour: now.getHours()
    readonly property string greeting: hour < 12 ? "Buenos días" : (hour < 19 ? "Buenas tardes" : "Buenas noches")

    SystemClock {
        precision: SystemClock.Seconds
        onDateChanged: if (date instanceof Date && !isNaN(date.getTime())) root._tick = date
    }
}
