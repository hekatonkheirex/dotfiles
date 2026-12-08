import QtQuick
import "../../config"

// A flat text choice, or a filled action rather than a choice.
Rectangle {
  id: root

  property string label: ""
  property bool selected: false
  property bool filled: false        // an action rather than a choice
  property bool square: false        // a single glyph, as wide as it is tall
  readonly property bool hovered: mouse.containsMouse

  signal activated()

  implicitHeight: Config.compactControlHeight
  implicitWidth: root.square ? root.implicitHeight : text.implicitWidth + 20
  readonly property bool inkFill: root.filled || (root.selected && !Colors.minimalPaletteActive)
  color: root.inkFill ? Colors.primary
    : root.hovered || root.selected ? Colors.surfaceContainerHighest : Colors.surfaceContainer
  border.width: 1
  border.color: root.activeFocus || (root.selected && Colors.minimalPaletteActive) ? Colors.focusAccent
    : (Colors.minimalPaletteActive ? Colors.fgSurfaceVariant : Colors.outline)

  activeFocusOnTab: true
  Accessible.role: root.filled ? Accessible.Button : Accessible.RadioButton
  Accessible.name: root.label
  Accessible.checked: root.selected
  Accessible.onPressAction: root.activated()
  Keys.onPressed: function(event) {
    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.activated()
      event.accepted = true
    }
  }

  Text {
    id: text
    anchors.centerIn: parent
    text: root.label
    color: root.inkFill ? Colors.fgPrimary : Colors.fgSurface
    font.family: Config.monoFontFamily
    font.pixelSize: Config.readableSize(11)
    font.features: Config.monoFontFeatures
    font.weight: root.selected && !Colors.minimalPaletteActive ? Font.Bold : Font.Normal
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.activated()
  }
}
