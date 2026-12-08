import QtQuick
import "../../config"

// A small flat on/off switch: the word in a bordered box, filled with the
// accent when on.
Rectangle {
  id: root

  property bool checked: false
  property string accessibleName: "Switch"

  signal toggled()

  implicitWidth: 40
  implicitHeight: Config.compactControlHeight
  color: root.checked ? Colors.primary : Colors.surfaceContainerHighest
  border.width: 1
  border.color: root.activeFocus ? Colors.focusAccent : Colors.outline
  opacity: root.enabled ? 1 : 0.45

  activeFocusOnTab: true
  Accessible.role: Accessible.CheckBox
  Accessible.name: root.accessibleName
  Accessible.checkable: true
  Accessible.checked: root.checked
  Accessible.onPressAction: root.toggled()
  Keys.onPressed: function(event) {
    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.toggled()
      event.accepted = true
    }
  }

  Text {
    anchors.centerIn: parent
    text: root.checked ? "on" : "off"
    color: root.checked ? Colors.fgPrimary : Colors.fgSurfaceVariant
    font.family: Config.monoFontFamily
    font.pixelSize: 11
    font.weight: root.checked ? Font.Bold : Font.Normal
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggled()
  }
}
