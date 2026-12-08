import QtQuick
import "../../config"

// A flat text choice: bordered box, filled with the accent when selected.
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
  color: (root.selected || root.filled) ? Colors.primary
    : root.hovered ? Colors.surfaceContainerHighest : Colors.surfaceContainer
  border.width: 1
  border.color: root.activeFocus ? Colors.focusAccent : Colors.outline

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
    color: (root.selected || root.filled) ? Colors.fgPrimary : Colors.fgSurface
    font.family: Config.monoFontFamily
    font.pixelSize: 11
    font.weight: root.selected ? Font.Bold : Font.Normal
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.activated()
  }
}
