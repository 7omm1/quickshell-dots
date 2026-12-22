pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Calendar reminders: JSON persistence, recurrence expansion and
// one-shot alarm notifications. Items are { id, title, note,
// date ("yyyy-mm-dd"), time ("HH:mm"|""), allday, alarm,
// repeat ("none"|"daily"|"weekly"|"monthly"|"yearly"), repeatInterval, color (palette key) }.
Singleton {
    id: root

    property var items: []
    property var _fired: ({})
    property var activeAlarms: []
    property var snoozedAlarms: []
    property var missedAlarms: []
    property bool alarmPanelOpen: false
    readonly property var currentAlarm: activeAlarms.length ? activeAlarms[0] : null

    function ring(ev, time, due) {
        if (UIState.dnd) {
            missedAlarms = missedAlarms.concat([{ event: ev, due: due || Date.now() }])
            return
        }
        activeAlarms = activeAlarms.concat([{ event: ev, time: time }])
        alarmPanelOpen = true
        notify(ev, time)
        if (!alarmSound.running) alarmSound.running = true
    }

    Connections {
        target: UIState
        function onDndChanged() {
            if (UIState.dnd) return
            const missed = root.missedAlarms
            root.missedAlarms = []
            for (let i = 0; i < missed.length; i++) {
                const entry = missed[i]
                const when = Qt.formatDateTime(new Date(entry.due), "dd/MM/yyyy HH:mm")
                const body = entry.event.title + "\nProgramada para " + when
                    + (entry.event.note ? "\n" + entry.event.note : "")
                Quickshell.execDetached(["notify-send", "-u", "critical", "-t", "9000",
                                         "Alarma pasada", body])
            }
        }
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
        snoozedAlarms = snoozedAlarms.concat([{ alarm: currentAlarm, due: Date.now() + 10 * 60000 }])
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

    function pad(n) { return (n < 10 ? "0" : "") + n }
    function dateKey(y, m, d) { return y + "-" + pad(m + 1) + "-" + pad(d) }

    function todayKey() {
        const n = new Date()
        return dateKey(n.getFullYear(), n.getMonth(), n.getDate())
    }

    function parseKey(ds) {
        if (!ds) return new Date()
        const p = ds.split("-")
        return new Date(parseInt(p[0], 10), parseInt(p[1], 10) - 1, parseInt(p[2], 10))
    }

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }

    // Whether the reminder occurs on the given ISO date (recurrence-aware).
    function occursOn(ev, ds) {
        const start = parseKey(ev.date)
        const q = parseKey(ds)
        if (q.getTime() < start.getTime()) return false
        if (sameDay(start, q)) return true
        const interval = Math.max(1, Math.floor(Number(ev.repeatInterval) || 1))
        // Calendar-day arithmetic in UTC avoids daylight-saving time shifts.
        const days = Math.round((Date.UTC(q.getFullYear(), q.getMonth(), q.getDate())
                               - Date.UTC(start.getFullYear(), start.getMonth(), start.getDate())) / 86400000)
        const months = (q.getFullYear() - start.getFullYear()) * 12 + q.getMonth() - start.getMonth()
        switch (ev.repeat) {
        case "daily":   return days % interval === 0
        case "weekly":  return days % (interval * 7) === 0
        case "monthly": return q.getDate() === start.getDate() && months % interval === 0
        case "yearly":  return q.getMonth() === start.getMonth() && q.getDate() === start.getDate()
                                && (q.getFullYear() - start.getFullYear()) % interval === 0
        default:        return false
        }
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
                copy[i] = Object.assign({}, copy[i], patch)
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

    function checkAlarms() {
        const now = new Date()
        const pending = []
        for (let j = 0; j < snoozedAlarms.length; j++) {
            const entry = snoozedAlarms[j]
            if (entry.due <= now.getTime()) ring(entry.alarm.event, entry.alarm.time, entry.due)
            else pending.push(entry)
        }
        snoozedAlarms = pending
        const ds = dateKey(now.getFullYear(), now.getMonth(), now.getDate())
        for (let i = 0; i < root.items.length; i++) {
            const ev = root.items[i]
            if (!ev.alarm || !occursOn(ev, ds)) continue
            // all-day alarms default to 09:00
            const t = ev.allday ? "09:00" : ev.time
            if (!t) continue
            const tp = t.split(":")
            const due = new Date(now.getFullYear(), now.getMonth(), now.getDate(),
                                 parseInt(tp[0], 10) || 0, parseInt(tp[1], 10) || 0, 0)
            // fire only within the 2 min window after the due time
            const dt = now.getTime() - due.getTime()
            if (dt < 0 || dt > 120000) continue
            const k = ev.id + "@" + ds
            if (root._fired[k]) continue
            const mark = {}
            mark[k] = true
            root._fired = Object.assign({}, root._fired, mark)
            ring(ev, t, due.getTime())
        }
    }

    function notify(ev, t) {
        const when = ev.allday ? "Hoy · todo el día" : "Hoy a las " + t
        const body = ev.title + "\n" + when + (ev.note !== "" ? "\n" + ev.note : "")
        Quickshell.execDetached(["notify-send", "-u", "critical", "-t", "9000",
                                 "Recordatorio", body])
    }

    PersistentList {
        id: storage
        filename: "calendar_reminders.json"
        onLoaded: function(items) { root.items = items; root.loaded = true }
    }
    property bool loaded: false
}
