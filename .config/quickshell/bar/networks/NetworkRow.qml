import QtQuick
import "../../config"
import "../../config/NetworkList.js" as NetworkList

// One network as a flat terminal row: a primary bar at the left edge when it
// is connected, the saved (bookmark) or new (circle) type glyph, the name cut
// at 22 characters, a four-bar signal meter, then text buttons at the right:
// [forget] for saved networks, and [disconnect] when connected or [connect].
Item {
  id: row
  property string name: ""
  property int signal: 0
  property bool active: false
  property bool saved: false

  signal connectClicked()
  signal disconnectClicked()
  signal forgetClicked()

  readonly property int level: ({ excellent: 4, good: 3, ok: 2, bad: 1 })[NetworkList.signalBucket(row.signal)]
  readonly property var buttons: (row.saved ? ["forget"] : []).concat([row.active ? "disconnect" : "connect"])

  implicitHeight: Config.dp(24)

  Rectangle {
    objectName: "activeMark"
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: Config.dp(2)
    visible: row.active
    color: Colors.focusAccent
  }

  Text {
    id: typeGlyph
    objectName: "typeDisc"
    property string glyph: row.saved ? "\uf02e" : "\uf10c"
    anchors.left: parent.left
    anchors.leftMargin: Config.dp(8)
    anchors.verticalCenter: parent.verticalCenter
    text: typeGlyph.glyph
    color: Colors.fgSurfaceVariant
    font.family: IconFonts.glyphFamily
    font.pixelSize: 12
  }

  Text {
    objectName: "nameText"
    anchors.left: typeGlyph.right
    anchors.leftMargin: Config.dp(6)
    anchors.right: meter.left
    anchors.rightMargin: Config.dp(8)
    anchors.verticalCenter: parent.verticalCenter
    text: NetworkList.shortName(row.name)
    color: Colors.fgSurface
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: 13
    elide: Text.ElideRight
  }

  Item {
    id: meter
    objectName: "signalMeter"
    readonly property int barWidth: Config.dp(2)
    readonly property int gap: Config.dp(1)
    width: 4 * meter.barWidth + 3 * meter.gap
    height: 15
    anchors.right: buttonRow.left
    anchors.rightMargin: Config.dp(8)
    anchors.verticalCenter: parent.verticalCenter
    Repeater {
      model: 4
      Rectangle {
        required property int index
        x: index * (meter.barWidth + meter.gap)
        width: meter.barWidth
        height: 6 + 3 * index
        y: meter.height - height
        visible: index < row.level
        color: Colors.fgSurface
      }
    }
  }

  Row {
    id: buttonRow
    anchors.right: parent.right
    anchors.rightMargin: Config.dp(8)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Config.dp(6)
    Repeater {
      model: row.buttons
      Rectangle {
        id: btn
        required property string modelData
        objectName: btn.modelData + "Button"
        readonly property color ink: btn.modelData === "forget" ? Colors.fgSurfaceVariant : Colors.primary
        width: label.implicitWidth + 2 * Config.dp(4)
        height: Config.dp(14)
        color: "transparent"
        border.width: 1
        border.color: btn.modelData === "forget" ? Colors.outlineVariant : Colors.primary
        Text {
          id: label
          anchors.centerIn: parent
          text: btn.modelData
          color: btn.ink
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: 12
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (btn.modelData === "forget") row.forgetClicked()
            else if (btn.modelData === "disconnect") row.disconnectClicked()
            else row.connectClicked()
          }
        }
      }
    }
  }

  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: 1
    color: Colors.outlineVariant
  }
}
