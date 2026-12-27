const assert = require("node:assert/strict")
const fs = require("node:fs")
const vm = require("node:vm")
const schedule = {}
vm.runInNewContext(fs.readFileSync("services/AlarmSchedule.js", "utf8"), schedule)
const event = { id: "ev1", date: "2024-02-28", time: "23:55", alarm: true, title: "legacy" }
const now = new Date(2024, 1, 29, 3).getTime()
const check = (events = [event], history = [], at = now, dnd = false) =>
    schedule.check(events, JSON.parse(JSON.stringify(history)), at, dnd)
const first = check()
assert.equal(first.deliver.length, 1)
assert.equal(first.deliver[0].due, new Date(2024, 1, 28, 23, 55).getTime())
assert.equal(check(undefined, first.history).deliver.length, 0)
assert.equal(check(undefined, first.history).changed, false)
assert.equal(check(undefined, [], first.deliver[0].due - 1).deliver.length, 0)
assert.equal(check(undefined, [], first.deliver[0].due + 86400000).deliver.length, 0)
assert.equal(check(undefined, first.history, now + 8 * 86400000).history.length, 0)
assert.equal(check([{ ...event, alarmFrom: now }]).deliver.length, 0)
assert.equal(check([{ ...event, alarm: false }]).deliver.length, 0)
assert.equal(check([{ ...event, time: "24:10" }, { ...event, date: "2024-02-31" }]).deliver.length, 0)
assert.equal(check([{ ...event, title: "edited" }], first.history).deliver.length, 0)
assert.equal(check([{ ...event, time: "23:59" }], first.history).deliver.length, 1)
assert.equal(check([{ ...event, id: "other" }, event]).deliver.length, 2)
assert.equal(check([{ ...event, allday: true, time: "" }]).deliver[0].due,
             new Date(2024, 1, 28, 9).getTime())
assert.ok(schedule.validHistory(first.history))
assert.ok(!schedule.validHistory([{}]))
assert.ok(!schedule.validHistory([{ ...first.history[0], status: "bad" }]))

for (const [repeat, date, interval, yes, no] of [
    ["daily", "2024-02-28", 2, "2024-03-01", "2024-02-29"],
    ["weekly", "2024-03-03", 2, "2024-03-17", "2024-03-10"],
    ["monthly", "2024-01-31", 1, "2024-03-31", "2024-02-29"],
    ["monthly", "2024-12-01", 3, "2025-03-01", "2025-02-01"],
    ["yearly", "2024-02-29", 1, "2028-02-29", "2025-02-28"]
]) {
    const ev = { ...event, date, repeat, repeatInterval: interval }
    assert.ok(schedule.occursOn(ev, yes))
    assert.ok(!schedule.occursOn(ev, no))
    assert.ok(!schedule.occursOn(ev, "2023-01-01"))
    assert.equal(check([ev], [], schedule.parseKey(yes).setHours(23, 56)).deliver.length, 1)
}
const daily = [{ ...event, repeat: "daily" }]
assert.equal(check(daily, first.history, now + 86400000).deliver.length, 1)
const quiet = check(undefined, [], now, true)
assert.equal(quiet.deliver.length, 0)
assert.ok(check(undefined, quiet.history).deliver[0].missed)
const snoozed = schedule.snooze(first.history, first.deliver[0].key, now)
assert.equal(check(undefined, snoozed, now + 599999).deliver.length, 0)
const again = check(undefined, snoozed, now + 600000)
assert.equal(again.deliver.length, 1)
assert.equal(check(undefined, again.history, now + 700000).deliver.length, 0)
assert.equal(check([], snoozed, now + 600000).history.length, 0)

if (process.env.TZ === "America/New_York") {
    const dst = [{ ...event, repeat: "daily", time: "01:30" }]
    const fold = check(dst, [], Date.parse("2024-11-03T01:31:00-04:00"))
    assert.equal(fold.deliver.length, 1)
    assert.equal(check(dst, fold.history, Date.parse("2024-11-03T01:31:00-05:00")).deliver.length, 0)
    const short = check(daily, [], new Date(2024, 2, 11, 0, 5).getTime())
    assert.equal(short.deliver.length, 2)
}
console.log("Alarm tests passed", process.env.TZ)
