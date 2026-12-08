import QtQuick
import QtQuick.Layouts
import "../primitives"
import "../../config"

// One idle-timer row: label, the current value, and buttons to step to the
// previous or next option. `options` is a list of seconds (0 = never).
RowLayout {
  id: row

  property string label: ""
  property var options: []
  property int seconds: 0

  signal picked(int seconds)

  // The option closest to the stored value.
  readonly property int index: {
    var best = 0
    for (var i = 1; i < row.options.length; i++)
      if (Math.abs(row.options[i] - row.seconds) < Math.abs(row.options[best] - row.seconds)) best = i
    return best
  }

  function valueText(value) {
    if (value <= 0) return "Never"
    if (value % 3600 === 0) return (value / 3600) + " hour" + (value === 3600 ? "" : "s")
    return Math.round(value / 60) + " min"
  }

  Layout.fillWidth: true
  spacing: Config.spacingSmall

  Text {
    Layout.fillWidth: true
    text: row.label
    color: Colors.fgSurface
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 12
  }
  OptionChip {
    label: "‹"
    square: true
    enabled: row.index > 0
    opacity: enabled ? 1 : 0.4
    onActivated: row.picked(row.options[row.index - 1])
  }
  Text {
    Layout.preferredWidth: 60
    horizontalAlignment: Text.AlignHCenter
    text: row.valueText(row.options[row.index])
    color: Colors.fgSurface
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 12
  }
  OptionChip {
    label: "›"
    square: true
    enabled: row.index < row.options.length - 1
    opacity: enabled ? 1 : 0.4
    onActivated: row.picked(row.options[row.index + 1])
  }
}
