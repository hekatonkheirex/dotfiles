import QtQuick
import "../../config"
import "../../config/PowerMenuModel.js" as Model

// Shared panel for the power command list and the masked lock prompt.
// The host paints the backdrop. While locked, the password field owns focus.
Item {
  id: root

  property bool locked: false
  property string selected: ""
  property int inputLength: 0
  property bool authFailed: false

  signal activated(string id)
  signal dismissRequested()
  signal hovered(string id)

  readonly property var buttons: Model.buttons()

  function indexOf(id) {
    for (var i = 0; i < root.buttons.length; i++) if (root.buttons[i].id === id) return i
    return -1
  }

  implicitWidth: panel.implicitWidth
  implicitHeight: panel.implicitHeight

  Keys.enabled: !root.locked
  Keys.onPressed: function(e) {
    if (e.key === Qt.Key_Escape) {
      root.dismissRequested()
    } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
      if (root.selected !== "") root.activated(root.selected)
    } else {
      var dir = e.key === Qt.Key_Left ? "left" : e.key === Qt.Key_Right ? "right"
        : e.key === Qt.Key_Up ? "up" : e.key === Qt.Key_Down ? "down" : ""
      if (dir === "") return
      var i = root.indexOf(root.selected)
      root.selected = root.buttons[i < 0 ? 0 : Model.step(i, dir, root.buttons.length)].id
    }
    e.accepted = true
  }

  // Click outside the command list or middle click anywhere dismisses (not locked).
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: if (!root.locked) root.dismissRequested()
  }

  Rectangle {
    id: panel
    objectName: "menuPanel"
    readonly property int padding: Config.dp(24)
    implicitWidth: Config.dp(320)
    implicitHeight: column.implicitHeight + 2 * padding
    width: Math.min(root.width, implicitWidth)
    height: implicitHeight
    anchors.centerIn: parent
    color: Colors.surface
    border.width: 1
    border.color: Colors.outlineVariant

    Column {
      id: column
      x: panel.padding
      y: panel.padding
      width: panel.width - 2 * panel.padding
      Column {
        objectName: "buttonList"
        width: parent.width
        visible: !root.locked
        Repeater {
          model: root.buttons
          PowerButton {
            required property var modelData
            objectName: "button_" + modelData.id
            width: parent.width
            buttonId: modelData.id
            selected: root.selected === modelData.id
            onEntered: { root.selected = modelData.id; root.hovered(modelData.id) }
            // A previous row can exit after the next one has entered.
            onExited: {
              if (root.selected !== modelData.id) return
              root.selected = ""
              root.hovered("")
            }
            onClicked: root.activated(modelData.id)
          }
        }
      }

      Column {
        objectName: "lockPrompt"
        width: parent.width
        visible: root.locked
        spacing: Config.dp(8)

        Row {
          Text {
            text: "> "
            color: Colors.fgSurfaceVariant
            font.family: Config.monoFontFamily
            font.pixelSize: Config.typeBodyLargeSize
          }
          Text {
            objectName: "maskedInput"
            text: Model.maskInput(root.inputLength)
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.pixelSize: Config.typeBodyLargeSize
          }
        }

        Text {
          objectName: "lockStatus"
          width: parent.width
          wrapMode: Text.Wrap
          text: root.authFailed ? "Authentication failed. Try again." : "Locked. Enter your password."
          color: root.authFailed ? Colors.error : Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.pixelSize: Config.typeLabelMediumSize
        }
      }
    }
  }
}
