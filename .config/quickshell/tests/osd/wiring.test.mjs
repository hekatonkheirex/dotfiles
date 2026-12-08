// Gate test: node tests/osd/wiring.test.mjs
// OSD states and triggers are independent of the visual treatment.
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
const rd = p => readFileSync(fileURLToPath(new URL(p, import.meta.url)), "utf8")
const osd = rd("../../bar/OsdOverlay.qml")

assert.match(osd, /color: Colors\.panelSurface\b/, "solid surface, no translucent chrome")
assert.match(osd, /margins\.bottom: Config\.dp\(20\)/, "leaves a gap at the bottom edge")
assert.match(osd, /Config\.layerNamespace\("osd"\)/, "namespace keeps the niri blur rule")
assert.match(osd, /enabled: !Config\.reducedMotion/, "meter honors reduced motion")
// Delivery path is unchanged: five triggers plus the kbdlight watcher.
const shell = rd("../../shell.qml")
for (const k of ["volume", "brightness", "mic", "airplane", "bluetooth"])
  assert.ok(shell.includes(`osd.show("${k}")`), `shell shows ${k}`)
console.log("osd wiring ok")
