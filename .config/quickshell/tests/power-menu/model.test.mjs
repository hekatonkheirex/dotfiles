// Gate test: node tests/power-menu/model.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"

const src = readFileSync(fileURLToPath(new URL("../../config/PowerMenuModel.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const M = new Function('"use strict";\n' + src +
  "; return { buttons, maskInput, step }")()

const b = M.buttons()
assert.deepEqual(b.map(x => x.id), ["poweroff", "reboot", "exit", "hibernate", "suspend", "lock"])
assert.deepEqual(b.map(x => x.label), ["poweroff", "reboot", "exit", "hibernate", "suspend", "lock"])
assert.deepEqual(b.map(x => x.confirm), [true, true, true, false, false, false])

assert.equal(M.maskInput(0), "")
assert.equal(M.maskInput(4), "****")
assert.equal(M.maskInput(-3), "")

// The list is one column: up/left step back, down/right step forward, both wrap.
assert.equal(M.step(0, "right", 6), 1)
assert.equal(M.step(5, "right", 6), 0)
assert.equal(M.step(0, "left", 6), 5)
assert.equal(M.step(2, "down", 6), 3)
assert.equal(M.step(5, "down", 6), 0)
assert.equal(M.step(2, "up", 6), 1)
assert.equal(M.step(0, "up", 6), 5)
assert.equal(M.step(2, "other", 6), 2)
assert.equal(M.step(2, "down", 0), 2)
console.log("power-menu model ok")
