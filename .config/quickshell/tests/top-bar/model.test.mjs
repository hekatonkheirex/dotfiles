// Gate test: node tests/top-bar/model.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"

const src = readFileSync(fileURLToPath(new URL("../../config/TopBarModel.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const M = new Function('"use strict";\n' + src +
  "; return { clockText, dateText, parseWifi, parseVpn, weatherGlyph, notchSteps }")()

// clock and date
const d = new Date(2026, 9, 7, 9, 5)
assert.equal(M.clockText(d), "09:05")
assert.equal(M.dateText(d), "Oct 07")

// weatherGlyph: Weather Icons by condition.
assert.equal(M.weatherGlyph("Clear"), "\ue30d")
assert.equal(M.weatherGlyph("Mainly clear"), "\ue302")
assert.equal(M.weatherGlyph("Partly cloudy"), "\ue302")
assert.equal(M.weatherGlyph("Overcast"), "\ue312")
assert.equal(M.weatherGlyph("Light drizzle"), "\ue318")
assert.equal(M.weatherGlyph("Thunderstorm"), "\ue31d")
assert.equal(M.weatherGlyph("Snow showers"), "\ue31a")

// parseWifi: nmcli -t output "yes:78:Name"; the SSID unescapes \: and \\.
assert.deepEqual(M.parseWifi("no:90:Other\nyes:78:Home Net\nno:40:Far\n"), { connected: true, signal: 4, ssid: "Home Net" })
assert.deepEqual(M.parseWifi("yes:55:Cafe\\:Guest\n"), { connected: true, signal: 3, ssid: "Cafe:Guest" })
assert.deepEqual(M.parseWifi("yes:30:a\\\\b\n"), { connected: true, signal: 2, ssid: "a\\b" })
assert.deepEqual(M.parseWifi("yes:10:\n"), { connected: true, signal: 1, ssid: "" })
assert.deepEqual(M.parseWifi("no:90:Other\n"), { connected: false, signal: 0, ssid: "" })
assert.deepEqual(M.parseWifi(""), { connected: false, signal: 0, ssid: "" })
assert.deepEqual(M.parseWifi("yes:oops:Net\n"), { connected: true, signal: 1, ssid: "Net" })
assert.equal(M.parseWifi("yes:25:x").signal, 1)
assert.equal(M.parseWifi("yes:26").signal, 2)
assert.equal(M.parseWifi("yes:75").signal, 3)
assert.equal(M.parseWifi("yes:76").signal, 4)

// parseVpn: any activated vpn or wireguard connection
assert.equal(M.parseVpn("802-11-wireless:activated\nvpn:activated\n"), true)
assert.equal(M.parseVpn("wireguard:activated\n"), true)
assert.equal(M.parseVpn("802-11-wireless:activated\n"), false)
assert.equal(M.parseVpn("vpn:activating\n"), false)
assert.equal(M.parseVpn(""), false)

// notchSteps: one signed step per full 120, remainder kept, flip resets.
const run = deltas => deltas.reduce((st, d) => {
  const r = M.notchSteps(st.accum, d)
  return { accum: r.accum, steps: st.steps.concat(r.steps) }
}, { accum: 0, steps: [] })
assert.deepEqual(M.notchSteps(0, 120), { accum: 0, steps: 1 }, "single notch")
assert.deepEqual(run([40, 40, 40]), { accum: 0, steps: [0, 0, 1] }, "three touchpad deltas make one notch")
assert.deepEqual(M.notchSteps(0, 240), { accum: 0, steps: 2 }, "two notches in one event")
assert.deepEqual(run([130, 10]), { accum: 20, steps: [1, 0] }, "remainder kept")
assert.deepEqual(run([60, -120]), { accum: 0, steps: [0, -1] }, "flip drops the old remainder")
assert.deepEqual(M.notchSteps(50, 0), { accum: 50, steps: 0 }, "zero delta ignored")
assert.deepEqual(M.notchSteps(0, -120), { accum: 0, steps: -1 }, "negative notch")
assert.deepEqual(run([-100, -50]), { accum: -30, steps: [0, -1] }, "negative remainder kept")
console.log("top bar model: ok")
