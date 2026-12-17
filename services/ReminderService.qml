pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Calendar reminders: JSON persistence, recurrence expansion and
// one-shot alarm notifications. Items are { id, title, note,
// date ("yyyy-mm-dd"), time ("HH:mm"|""), allday, alarm,
// repeat ("none"|"daily"|"weekly"|"monthly"|"yearly"), color (palette key) }.
Singleton {
    id: root

    property var items: []
    property var _fired: ({})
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
        switch (ev.repeat) {
        case "daily":   return true
        case "weekly":  return q.getDay() === start.getDay()
        case "monthly": return q.getDate() === start.getDate()
        case "yearly":  return q.getMonth() === start.getMonth() && q.getDate() === start.getDate()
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
        Quickshell.execDetached(["bash", "-c",
            'f="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/calendar_reminders.json"; mkdir -p "$(dirname "$f")"; printf "%s" "$1" > "$f"',
            "bash", JSON.stringify(root.items)])
    }

    function addReminder(ev) {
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
            color: ev.color || "accent"
        })
        root.items = copy
        save()
    }

    function updateReminder(id, patch) {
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
        root.items = root.items.filter(ev => ev.id !== id)
        save()
    }

    // Alarms fire once per occurrence, checked on a fixed interval.
    Timer {
        interval: 20000
        running: true
        repeat: true
        onTriggered: root.checkAlarms()
    }

    function checkAlarms() {
        const now = new Date()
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
            notify(ev, t)
        }
    }

    function notify(ev, t) {
        const when = ev.allday ? "Hoy · todo el día" : "Hoy a las " + t
        const body = ev.title + "\n" + when + (ev.note !== "" ? "\n" + ev.note : "")
        Quickshell.execDetached(["notify-send", "-u", "critical", "-t", "9000",
                                 "Recordatorio", body])
    }

    Process {
        id: loadProc
        command: ["bash", "-c", 'cat "${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/calendar_reminders.json" 2>/dev/null']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim()
                if (raw !== "") {
                    try {
                        const parsed = JSON.parse(raw)
                        if (Array.isArray(parsed)) { root.items = parsed; return }
                    } catch (e) {}
                }
                root.items = []
                root.save()
            }
        }
    }
    property bool loaded: false
    onItemsChanged: root.loaded = true
    Component.onCompleted: loadProc.running = true
}
