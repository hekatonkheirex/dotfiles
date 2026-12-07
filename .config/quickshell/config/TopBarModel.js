.pragma library

// Pure decisions for the top bar. No QML types, no I/O.

function pad2(n) { return (n < 10 ? "0" : "") + n }

function clockText(d) { return pad2(d.getHours()) + ":" + pad2(d.getMinutes()) }
var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
function dateText(d) { return MONTHS[d.getMonth()] + " " + pad2(d.getDate()) }

// Weather Icons glyph (OpenMono Nerd) for a condition description from weather.py.
function weatherGlyph(desc) {
  var d = String(desc || "").toLowerCase()
  if (d.indexOf("thunder") >= 0) return "\ue31d"
  if (d.indexOf("snow") >= 0) return "\ue31a"
  if (d.indexOf("rain") >= 0 || d.indexOf("shower") >= 0 || d.indexOf("drizzle") >= 0) return "\ue318"
  if (d.indexOf("fog") >= 0) return "\ue313"
  if (d.indexOf("partly") >= 0 || d.indexOf("mainly") >= 0) return "\ue302"
  if (d.indexOf("cloud") >= 0 || d.indexOf("overcast") >= 0) return "\ue312"
  return "\ue30d"
}

// nmcli -t -f ACTIVE,SIGNAL dev wifi -> active network and 1..4 bucket.
function parseWifi(text) {
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    // ACTIVE:SIGNAL:SSID, with ':' and '\\' in the SSID escaped by nmcli -t.
    var m = /^yes:([^:]*):?(.*)$/.exec(lines[i])
    if (!m) continue
    var pct = parseInt(m[1], 10)
    var bucket = isNaN(pct) ? 1 : Math.max(1, Math.min(4, Math.ceil(pct / 25)))
    var ssid = m[2].replace(/\\([:\\])/g, "$1")
    return { connected: true, signal: bucket, ssid: ssid }
  }
  return { connected: false, signal: 0, ssid: "" }
}

// nmcli -t -f TYPE,STATE con show --active -> any activated vpn/wireguard.
function parseVpn(text) {
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var f = lines[i].split(":")
    if ((f[0] === "vpn" || f[0] === "wireguard") && f[1] === "activated") return true
  }
  return false
}

// Wheel notches: one signed step per full 120 of angleDelta, remainder kept.
// A direction flip drops the old remainder; delta 0 changes nothing. Touchpads
// send many small deltas, so stepping per event would race through values.
function notchSteps(accum, delta) {
  var a = Number(accum) || 0
  var d = Number(delta) || 0
  if (d === 0) return { accum: a, steps: 0 }
  if ((d > 0) !== (a > 0)) a = 0
  a += d
  var steps = Math.trunc(a / 120) || 0   // `|| 0` turns -0 into 0
  return { accum: a - steps * 120, steps: steps }
}
