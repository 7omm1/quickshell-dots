function pad(n) { return (n < 10 ? "0" : "") + n }
function dateKey(y, m, d) { return y + "-" + pad(m + 1) + "-" + pad(d) }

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

// Local calendar keys survive DST folds. The rolling window itself is elapsed time.
const dayMs = 86400000

function changed(a, b) {
    return a.date !== b.date || a.time !== b.time || !!a.allday !== !!b.allday
        || !!a.alarm !== !!b.alarm || (a.repeat || "none") !== (b.repeat || "none")
        || Number(a.repeatInterval || 1) !== Number(b.repeatInterval || 1)
}

function validTime(t) {
    return typeof t === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(t)
}

function validDate(ds) {
    if (typeof ds !== "string" || !/^\d{4}-\d\d-\d\d$/.test(ds)) return false
    const d = parseKey(ds)
    return dateKey(d.getFullYear(), d.getMonth(), d.getDate()) === ds
}

function keyOf(entry) {
    return JSON.stringify([entry.id, entry.date, entry.time])
}

function validReminders(entries) {
    const ids = new Set()
    for (const ev of entries) {
        if (!ev || (typeof ev.id !== "string" && typeof ev.id !== "number")
                || ids.has(ev.id) || !validDate(ev.date)) return false
        ids.add(ev.id)
    }
    return true
}

function validHistory(entries) {
    return entries.every(e => e && (typeof e.id === "string" || typeof e.id === "number")
        && validDate(e.date) && validTime(e.time) && Number.isFinite(e.due)
        && ["sent", "snoozed", "missed"].indexOf(e.status) >= 0)
}

function snooze(history, key, now) {
    if (!key) return history
    return history.map(e => keyOf(e) === key
        ? Object.assign({}, e, { status: "snoozed", due: now + 600000 }) : e)
}

function check(items, history, now, dnd) {
    const events = new Map()
    for (const ev of items) {
        if (ev && ev.alarm && ev.id != null && validDate(ev.date)
                && (ev.allday || validTime(ev.time))) events.set(ev.id, ev)
    }

    const next = []
    const seen = new Set()
    const deliver = []
    let dirty = false
    function process(entry, ev) {
        const key = keyOf(entry)
        seen.add(key)
        if (entry.status === "due" || (entry.status === "missed" && !dnd)
                || (entry.status === "snoozed" && entry.due <= now)) {
            if (!dnd) deliver.push({ event: ev, time: entry.time, due: entry.due,
                                    key: key, missed: entry.status === "missed" })
            entry = Object.assign({}, entry, { status: dnd ? "missed" : "sent" })
            dirty = true
        }
        next.push(entry)
    }

    for (const entry of history) {
        const ev = events.get(entry.id)
        if (!ev || entry.due < now - 7 * dayMs || entry.time !== (ev.allday ? "09:00" : ev.time)
                || !occursOn(ev, entry.date) || entry.due < ev.alarmFrom) {
            dirty = true
            continue
        }
        process(entry, ev)
    }

    // A short DST day can put three calendar dates in a 24-hour window.
    const today = new Date(now)
    for (let offset = 2; offset >= 0; --offset) {
        const day = new Date(today.getFullYear(), today.getMonth(), today.getDate() - offset)
        const date = dateKey(day.getFullYear(), day.getMonth(), day.getDate())
        for (const ev of events.values()) {
            if (!occursOn(ev, date)) continue
            const time = ev.allday ? "09:00" : ev.time
            const due = new Date(day.getFullYear(), day.getMonth(), day.getDate(),
                                 Number(time.slice(0, 2)), Number(time.slice(3))).getTime()
            if (due > now || due <= now - dayMs || due < ev.alarmFrom) continue
            const entry = { id: ev.id, date: date, time: time, due: due, status: "due" }
            if (!seen.has(keyOf(entry))) process(entry, ev)
        }
    }
    deliver.sort((a, b) => a.due - b.due)
    return { history: next, deliver: deliver, changed: dirty }
}
