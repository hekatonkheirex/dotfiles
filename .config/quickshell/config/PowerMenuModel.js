.pragma library

// config/PowerMenuModel.js: pure logic for the power menu command list and
// the masked lock prompt.
var IDS = ["poweroff", "reboot", "exit", "hibernate", "suspend", "lock"]
var CONFIRM = ["poweroff", "reboot", "exit"]

function buttons() {
  return IDS.map(function (id) {
    return { id: id, label: id, confirm: CONFIRM.indexOf(id) >= 0 }
  })
}

function maskInput(len) { return "*".repeat(Math.max(0, len)) }

// Up and left step back, down and right step forward, wrapping at both ends.
function step(index, key, count) {
  var d = { left: -1, up: -1, right: 1, down: 1 }[key]
  if (d === undefined || count <= 0) return index
  return (((index + d) % count) + count) % count
}
