// Gate test: node tests/networks/traffic.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"

const src = readFileSync(fileURLToPath(new URL("../../config/NetworkTraffic.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const M = new Function('"use strict";\n' + src + "; return { parseNet, netRate }")()

// Sum every interface but loopback; rates; a counter reset gives 0.
const nd = "Inter-|   Receive\n face |bytes packets\n    lo: 500 5 0 0 0 0 0 0 600 6 0 0 0 0 0 0\n wlan0: 1000 10 0 0 0 0 0 0 2000 20 0 0 0 0 0 0\n  eth0: 300 3 0 0 0 0 0 0 100 1 0 0 0 0 0 0\n"
assert.deepEqual(M.parseNet(nd), { rx: 1300, tx: 2100 })
assert.deepEqual(M.netRate({ rx: 1000, tx: 1000 }, { rx: 3000, tx: 1500 }, 2), { down: 1000, up: 250 })
assert.deepEqual(M.netRate({ rx: 5000, tx: 5000 }, { rx: 100, tx: 100 }, 2), { down: 0, up: 0 })
assert.equal(M.netRate(null, { rx: 1, tx: 1 }, 2), null)
assert.equal(M.netRate({ rx: 1, tx: 1 }, { rx: 2, tx: 2 }, 0), null)
assert.equal(M.parseNet(""), null)

// The service samples only while the networks window is shown.
const svc = readFileSync(fileURLToPath(new URL("../../config/NetworkTrafficService.qml", import.meta.url)), "utf8")
assert.match(svc, /path: root\.active \? "\/proc\/net\/dev" : ""/)
assert.match(svc, /running: root\.active/)
assert.match(readFileSync(fileURLToPath(new URL("../../config/qmldir", import.meta.url)), "utf8"),
  /singleton NetworkTrafficService 1\.0 NetworkTrafficService\.qml/)
console.log("network traffic: ok")
