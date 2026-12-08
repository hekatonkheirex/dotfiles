import QtQuick
import "../../config"
import "../../config/NetworkList.js" as NetworkList

// Inline passphrase entry for a new secured network: masked, Enter submits,
// Esc cancels. Opening it takes focus; opening and hiding both clear the
// field, so no passphrase stays in memory after the row closes.
Rectangle {
  id: root
  property string name: ""
  signal submitted(string password)
  signal cancelled()

  implicitHeight: Config.dp(24)
  color: Colors.surfaceContainer

  onVisibleChanged: {
    field.text = ""
    if (visible) field.forceActiveFocus()
  }
  onNameChanged: field.text = ""

  Text {
    id: prompt
    anchors.left: parent.left
    anchors.leftMargin: Config.dp(8)
    anchors.verticalCenter: parent.verticalCenter
    text: NetworkList.shortName(root.name) + " >"
    color: Colors.focusAccent
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 12
  }

  TextInput {
    id: field
    objectName: "passInput"
    anchors.left: prompt.right
    anchors.leftMargin: Config.dp(6)
    anchors.right: parent.right
    anchors.rightMargin: Config.dp(8)
    anchors.verticalCenter: parent.verticalCenter
    echoMode: TextInput.Password
    clip: true
    color: Colors.fgSurface
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 13
    Keys.onReturnPressed: root.submitted(field.text)
    Keys.onEnterPressed: root.submitted(field.text)
    Keys.onEscapePressed: function(event) { event.accepted = true; root.cancelled() }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: field.text === ""
      text: "passphrase"
      color: Colors.fgSurfaceVariant
      font: field.font
    }
  }
}
