import QtQuick
import "../../config"

// Bandwidth row: a down arrow and an up arrow, each half centered, with the
// Mb/s value in mono beside it.
Row {
  id: root
  property string downText: ""
  property string upText: ""

  Repeater {
    model: 2
    Item {
      id: half
      required property int index
      readonly property bool up: half.index === 1
      width: root.width / 2
      height: pair.implicitHeight
      Row {
        id: pair
        anchors.centerIn: parent
        spacing: Config.dp(4)
        Text {
          objectName: half.up ? "bandUpSymbol" : "bandDownSymbol"
          anchors.verticalCenter: parent.verticalCenter
          text: half.up ? "\uf062" : "\uf063"
          color: Colors.fgSurfaceVariant
          font.family: IconFonts.glyphFamily
          font.pixelSize: 13
        }
        Text {
          objectName: half.up ? "bandUpText" : "bandDownText"
          anchors.verticalCenter: parent.verticalCenter
          text: half.up ? root.upText : root.downText
          color: Colors.fgSurface
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: 13
        }
      }
    }
  }
}
