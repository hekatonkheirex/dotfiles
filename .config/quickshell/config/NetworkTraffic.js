.pragma library

// Download and upload rates for the networks window, from /proc/net/dev.

// Total received and sent bytes over every interface except loopback.
function parseNet(text) {
  var rx = 0, tx = 0, seen = false
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var m = /^\s*([^:\s]+):\s*(.*)$/.exec(lines[i])
    if (!m || m[1] === "lo") continue
    var f = m[2].trim().split(/\s+/).map(Number)
    if (f.length < 9 || !isFinite(f[0]) || !isFinite(f[8])) continue
    rx += f[0]
    tx += f[8]
    seen = true
  }
  return seen ? { rx: rx, tx: tx } : null
}

// Bytes per second between two samples; a counter reset reads as 0.
function netRate(prev, cur, dtSec) {
  if (!prev || !cur || !(dtSec > 0)) return null
  var down = cur.rx - prev.rx
  var up = cur.tx - prev.tx
  return { down: down > 0 ? down / dtSec : 0, up: up > 0 ? up / dtSec : 0 }
}
