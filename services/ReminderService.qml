pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import "AlarmSchedule.js" as Schedule

// Calendar reminders: JSON persistence, recurrence expansion and
// one-shot alarm notifications. Items are { id, title, note,
// date ("yyyy-mm-dd"), time ("HH:mm"|""), allday, alarm,
// repeat ("none"|"daily"|"weekly"|"monthly"|"yearly"), repeatInterval, color (palette key) }.
Singleton {
    id: root

    property var items: []
    property var history: []
    property var activeAlarms: []
    property var testAlarm: null
    property bool alarmPanelOpen: false
    readonly property var currentAlarm: activeAlarms.length ? activeAlarms[0] : null

    function ring(ev, time, due, key) {
        const day = due ? Qt.formatDate(new Date(due), "yyyy-MM-dd") : todayKey()
        const when = day === todayKey() ? "Hoy" : day
        activeAlarms = activeAlarms.concat([{ event: ev, time: when === "Hoy" ? time : day + " " + time, key: key }])
        alarmPanelOpen = true
        const body = ev.title + "\n" + when + " · " + time + (ev.note ? "\n" + ev.note : "")
        Quickshell.execDetached(["notify-send", "-u", "critical", "-t", "9000", "Recordatorio", body])
        if (!alarmSound.running) alarmSound.running = true
    }

    Connections {
        target: UIState
        function onDndChanged() { root.checkAlarms() }
    }

    function dismissAlarm() {
        if (!currentAlarm) return
        activeAlarms = activeAlarms.slice(1)
        if (!currentAlarm) {
            alarmPanelOpen = false
            alarmSound.running = false
        }
    }

    function snoozeAlarm() {
        if (!currentAlarm) return
        if (currentAlarm.key)
            saveHistory(Schedule.snooze(history, currentAlarm.key, Date.now()))
        else
            testAlarm = { alarm: currentAlarm, due: Date.now() + 600000 }
        dismissAlarm()
    }

    Process {
        id: alarmSound
        command: ["bash", "-c", 'for f in /run/current-system/sw/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga /usr/share/sounds/freedesktop/stereo/bell.oga; do if [ -f "$f" ]; then if command -v paplay >/dev/null; then exec paplay "$f"; else exec pw-play "$f"; fi; fi; done']
    }
    Timer {
        interval: 3000
        repeat: true
        running: root.currentAlarm !== null
        onTriggered: if (!alarmSound.running) alarmSound.running = true
    }
    readonly property var colorKeys: ["accent", "gold", "rose", "pine", "foam", "iris"]
    readonly property var colors: ({
        accent: "#3b82f6",
        gold: "#eab308",
        rose: "#f43f5e",
        pine: "#22c55e",
        foam: "#06b6d4",
        iris: "#a855f7"
    })

    function reminderColor(key) { return colors[key] || colors.accent }

    function dateKey(y, m, d) { return Schedule.dateKey(y, m, d) }
    function parseKey(ds) { return Schedule.parseKey(ds) }
    function occursOn(ev, ds) { return Schedule.occursOn(ev, ds) }

    function todayKey() {
        const n = new Date()
        return dateKey(n.getFullYear(), n.getMonth(), n.getDate())
    }

    // Reminders for one day, sorted by time (all-day entries last).
    function forDate(ds) {
        const res = []
        for (let i = 0; i < root.items.length; i++) {
            const ev = root.items[i]
            if (occursOn(ev, ds)) {
                const copy = Object.assign({}, ev)
                copy.key = ev.id + "@" + ds
                res.push(copy)
            }
        }
        res.sort(function (a, b) {
            const ta = a.time || "", tb = b.time || ""
            if (ta === "" && tb !== "") return 1
            if (tb === "" && ta !== "") return -1
            if (ta !== tb) return (ta < tb) ? -1 : 1
            return (a.title || "").localeCompare(b.title || "")
        })
        return res
    }

    // ISO date -> color keys, used to paint the calendar dots.
    function dotsForMonth(yr, mo) {
        const map = {}
        const days = new Date(yr, mo + 1, 0).getDate()
        for (let d = 1; d <= days; d++) {
            const ds = dateKey(yr, mo, d)
            const list = forDate(ds)
            if (list.length > 0) {
                const colors = []
                for (let j = 0; j < Math.min(4, list.length); j++) colors.push(list[j].color || "accent")
                map[ds] = colors
            }
        }
        return map
    }

    function save() {
        storage.save(root.items)
    }

    function addReminder(ev) {
        if (!storage.canEdit()) return
        const now = Date.now()
        const copy = root.items.slice()
        copy.push({
            id: "ev" + now.toString(36) + Math.floor(Math.random() * 1e6).toString(36),
            alarmFrom: Math.floor(now / 60000) * 60000,
            title: (ev.title || "").trim(),
            note: (ev.note || "").trim(),
            date: ev.date,
            time: ev.time || "",
            allday: !!ev.allday,
            alarm: !!ev.alarm,
            repeat: ev.repeat || "none",
            repeatInterval: Math.max(1, Math.floor(Number(ev.repeatInterval) || 1)),
            color: ev.color || "accent"
        })
        root.items = copy
        save()
    }

    function updateReminder(id, patch) {
        if (!storage.canEdit()) return
        const copy = root.items.slice()
        for (let i = 0; i < copy.length; i++) {
            if (copy[i].id === id) {
                const updated = Object.assign({}, copy[i], patch)
                if (Schedule.changed(copy[i], updated))
                    updated.alarmFrom = Math.floor(Date.now() / 60000) * 60000
                copy[i] = updated
                root.items = copy
                save()
                return
            }
        }
    }

    function removeReminder(id) {
        if (!storage.canEdit()) return
        root.items = root.items.filter(ev => ev.id !== id)
        save()
    }

    function scheduleAlarmCheck() {
        alarmCheck.interval = Math.max(1, 1000 - Date.now() % 1000)
        alarmCheck.restart()
    }

    Component.onCompleted: {
        checkAlarms()
        scheduleAlarmCheck()
    }

    // Align checks with wall-clock seconds so minute alarms start promptly.
    Timer {
        id: alarmCheck
        onTriggered: {
            root.checkAlarms()
            root.scheduleAlarmCheck()
        }
    }

    function saveHistory(next) {
        history = next
        if (journal.ready) journal.save(next)
    }

    function checkAlarms() {
        if (testAlarm && testAlarm.due <= Date.now()) {
            ring(testAlarm.alarm.event, testAlarm.alarm.time, testAlarm.due)
            testAlarm = null
        }
        if (!loaded || (!journal.ready && !journal.failed)) return
        const plan = Schedule.check(items, history, Date.now(), UIState.dnd)
        if (plan.changed) saveHistory(plan.history)
        for (const entry of plan.deliver) {
            if (entry.missed) {
                const when = Qt.formatDateTime(new Date(entry.due), "dd/MM/yyyy HH:mm")
                const body = entry.event.title + "\nProgramada para " + when
                    + (entry.event.note ? "\n" + entry.event.note : "")
                Quickshell.execDetached(["notify-send", "-u", "critical", "-t", "9000", "Alarma pasada", body])
            } else {
                ring(entry.event, entry.time, entry.due, entry.key)
            }
        }
    }

    PersistentList {
        id: journal
        filename: "calendar_alarm_history.json"
        validate: Schedule.validHistory
        onLoaded: function(entries) { root.history = entries; root.checkAlarms() }
    }

    PersistentList {
        id: storage
        filename: "calendar_reminders.json"
        validate: Schedule.validReminders
        onLoaded: function(items) { root.items = items; root.loaded = true; root.checkAlarms() }
    }
    property bool loaded: false
}
