// Gate test: node tests/popovers/calendar.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"

const src = readFileSync(fileURLToPath(new URL("../../config/CalendarLogic.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const M = new Function('"use strict";\n' + src + "; return { buildMonthGrid, dateKey, addDays, gridRange, eventsOn, daysWithEvents }")()

const days = g => g.map(c => c.day).join(",")
// October 2026: starts on Thursday (4), 31 days.
const oct = M.buildMonthGrid(new Date(2026, 9, 15))
assert.equal(oct.length, 42)
assert.equal(days(oct.slice(0, 5)), "27,28,29,30,1")     // Sunday-first: Sep 27..30 then Oct 1
assert.deepEqual(oct.slice(0, 4).map(c => c.other), [true, true, true, true])
assert.equal(oct[4].other, false)
assert.equal(oct[4 + 30].day, 31)
assert.equal(oct[4 + 31].day, 1)                          // Nov 1
assert.equal(oct[4 + 31].other, true)
// Cell keys, the fetch range and event lookups.
assert.equal(oct[0].key, "2026-09-27")
assert.equal(oct[4].key, "2026-10-01")
assert.equal(oct[41].key, "2026-11-07")
assert.equal(M.buildMonthGrid(new Date(NaN))[0].key, "")
assert.equal(M.dateKey(new Date(2026, 0, 5)), "2026-01-05")
assert.equal(M.addDays("2026-12-31", 1), "2027-01-01")
assert.equal(M.addDays("2028-02-28", 1), "2028-02-29")
assert.equal(M.addDays("2026-03-01", -1), "2026-02-28")
assert.deepEqual(M.gridRange(oct), { start: "2026-09-27", end: "2026-11-08" })
assert.deepEqual(M.gridRange(M.buildMonthGrid(new Date(NaN))), { start: "", end: "" })
const evs = [{ date: "2026-10-25", title: "a" }, { date: "2026-10-25", title: "b" }, { date: "2026-10-26", title: "c" }]
assert.deepEqual(M.eventsOn(evs, "2026-10-25").map(e => e.title), ["a", "b"])
assert.deepEqual(M.eventsOn(evs, "2026-10-27"), [])
assert.deepEqual(M.eventsOn(undefined, "2026-10-25"), [])
assert.deepEqual(M.daysWithEvents(evs), { "2026-10-25": [""], "2026-10-26": [""] })
const colored = [{ date: "d", color: "#111111" }, { date: "d", color: "#222222" }, { date: "d", color: "#111111" }, { date: "d" }]
assert.deepEqual(M.daysWithEvents(colored), { d: ["#111111", "#222222", ""] })
assert.deepEqual(M.daysWithEvents(undefined), {})
console.log("sidebar calendar: ok")
