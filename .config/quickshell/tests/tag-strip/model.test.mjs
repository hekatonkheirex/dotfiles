// Gate test: node tests/tag-strip/model.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
const src = readFileSync(fileURLToPath(new URL("../../config/TagStrip.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const T = new Function('"use strict";\n' + src + "; return { opacityFor, tagStates, wheelStep }")()

// opacity table: focused 1, occupied .3, empty 0; hover .6 / .2, focused stays 1
assert.equal(T.opacityFor("focused", false), 1)
assert.equal(T.opacityFor("occupied", false), 0.6)
assert.equal(T.opacityFor("empty", false), 0.35)
assert.equal(T.opacityFor("occupied", true), 1)
assert.equal(T.opacityFor("empty", true), 0.7)
assert.equal(T.opacityFor("focused", true), 1)
assert.equal(T.opacityFor("bogus", true), 0)

// Workspaces preserve their indices and occupancy.
const ws = [
  { idx: 1, isFocused: false, isOccupied: true },
  { idx: 2, isFocused: true, isOccupied: true },
  { idx: 3, isFocused: false, isOccupied: false },
]
assert.deepEqual(T.tagStates(ws), [
  { idx: 1, state: "occupied" },
  { idx: 2, state: "focused" },
  { idx: 3, state: "empty" },
])
// junk input
assert.deepEqual(T.tagStates(null), [])
assert.deepEqual(T.tagStates([null, { idx: "x" }, { idx: 2, isFocused: true }]).map(x => x.idx), [2])

// wheel: 120 per notch, up is previous (-1), remainder kept, sign flip resets by sum
assert.deepEqual(T.wheelStep(0, 120), { step: -1, accum: 0 })
assert.deepEqual(T.wheelStep(0, -120), { step: 1, accum: 0 })
assert.deepEqual(T.wheelStep(0, 30), { step: 0, accum: 30 })
assert.deepEqual(T.wheelStep(90, 30), { step: -1, accum: 0 })
assert.deepEqual(T.wheelStep(-100, -20), { step: 1, accum: 0 })
assert.deepEqual(T.wheelStep(60, -30), { step: 0, accum: 30 })
console.log("tag-strip model: ok")
