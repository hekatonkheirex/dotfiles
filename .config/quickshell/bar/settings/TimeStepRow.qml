import QtQuick
import QtQuick.Layouts
import "../primitives"
import "../../config"

// A time of day in minutes since midnight, stepped by half hours with the
// ‹ and › buttons (wrapping around midnight).
RowLayout {
  id: row

  property string label: ""
  property int minutes: 0
  readonly property int step: 30

  signal picked(int minutes)

  function format(value) {
    var m = Math.max(0, Math.min(1439, Math.round(value)))
    return String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0")
  }

  function stepped(direction) {
    // Snap to the grid first so a stored 22:10 steps to 22:00 or 22:30.
    var snapped = direction > 0 ? Math.floor(row.minutes / row.step) + 1 : Math.ceil(row.minutes / row.step) - 1
    return ((snapped * row.step) % 1440 + 1440) % 1440
  }

  Layout.fillWidth: true
  spacing: Config.spacingSmall

  Text {
    Layout.fillWidth: true
    text: row.label
    color: Colors.fgSurfaceVariant
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 12
  }
  OptionChip {
    label: "‹"
    square: true
    onActivated: row.picked(row.stepped(-1))
  }
  Text {
    Layout.preferredWidth: 60
    horizontalAlignment: Text.AlignHCenter
    text: row.format(row.minutes)
    color: Colors.fgSurface
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 12
  }
  OptionChip {
    label: "›"
    square: true
    onActivated: row.picked(row.stepped(1))
  }
}
