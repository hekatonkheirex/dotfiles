.pragma library

var LINES = 8
var WIDTH_DP = 440

function windowWidth(screenW, preferredPx, gapPx) {
  return Math.max(0, Math.min(preferredPx, screenW - 2 * gapPx))
}

function listHeight(count, rowPx, spacingPx) {
  var rows = Math.min(count, LINES)
  return rows * rowPx + Math.max(0, rows - 1) * spacingPx
}

// Centered position along one axis.
function centered(screenPx, sizePx) {
  return Math.max(0, Math.round((screenPx - sizePx) / 2))
}
