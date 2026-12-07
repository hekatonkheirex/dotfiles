// Gate test: node tests/toast/launcher-layout.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
const src = readFileSync(fileURLToPath(new URL("../../config/LauncherLayout.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const L = new Function('"use strict";\n' + src + "; return { windowWidth, listHeight, centered }")()

assert.equal(L.windowWidth(1920, 660, 16), 660)
assert.equal(L.windowWidth(2560, 660, 16), 660, "does not stretch on a wide display")
assert.equal(L.windowWidth(500, 660, 16), 468, "leaves room for both edge gaps")
assert.equal(L.windowWidth(20, 660, 16), 0)
assert.equal(L.listHeight(0, 40, 3), 0)
assert.equal(L.listHeight(1, 40, 3), 40, "a single result gets no extra rows")
assert.equal(L.listHeight(2, 40, 3), 83)
assert.equal(L.listHeight(20, 40, 3), 8 * 40 + 7 * 3)
assert.equal(L.centered(1080, 740), 170)
assert.equal(L.centered(600, 900), 0, "taller than the screen pins to the edge")
console.log("launcher-layout: ok")
