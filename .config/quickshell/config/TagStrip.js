.pragma library

// Niri workspaces are dynamic; only show slots that exist.

var OPACITY = { focused: 1.0, occupied: 0.6, empty: 0.35 }
var HOVER_OPACITY = { focused: 1.0, occupied: 1.0, empty: 0.7 }

function stateOf(w) {
  return w.isFocused ? "focused" : (w.isOccupied ? "occupied" : "empty")
}

function opacityFor(state, hovered) {
  var table = hovered ? HOVER_OPACITY : OPACITY
  return table[state] !== undefined ? table[state] : 0
}

function tagStates(workspaces) {
  if (!Array.isArray(workspaces)) return []
  var items = []
  for (var i = 0; i < workspaces.length; i++) {
    var w = workspaces[i]
    if (!w || !Number.isInteger(w.idx)) continue
    items.push({ idx: w.idx, state: stateOf(w) })
  }
  return items
}

// Wheel accumulation: 120 units per notch. Up (positive) is the previous
// workspace as hers; returns the step to take now and the remainder.
function wheelStep(accum, delta) {
  var total = accum + delta
  if (total >= 120) return { step: -1, accum: 0 }
  if (total <= -120) return { step: 1, accum: 0 }
  return { step: 0, accum: total }
}
