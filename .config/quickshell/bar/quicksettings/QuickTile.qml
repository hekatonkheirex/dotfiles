import QtQuick
import "../../config"

// One flat toggle tile: glyph, title and a state line. A chevron on the right
// (when `chevron` is set) opens that setting's details instead of toggling.
Rectangle {
  id: tile

  property string glyph: ""
  property string title: ""
  property string subtitle: ""
  property bool checked: false
  property bool chevron: false
  readonly property color ink: tile.checked ? Colors.fgPrimary : Colors.fgSurface
  readonly property color inkMuted: tile.checked ? Colors.fgPrimary : Colors.fgSurfaceVariant

  signal toggled()
  signal detailsRequested()

  implicitHeight: Config.dp(30)
  color: tile.checked ? Colors.primary
    : (main.containsMouse || details.containsMouse) ? Colors.surfaceContainerHighest : Colors.surfaceContainer

  Accessible.role: Accessible.CheckBox
  Accessible.name: tile.title
  Accessible.description: tile.subtitle
  Accessible.checked: tile.checked
  Accessible.onPressAction: tile.toggled()

  Row {
    anchors { left: parent.left; leftMargin: Config.dp(8); right: chevronArea.left; verticalCenter: parent.verticalCenter }
    spacing: Config.dp(7)
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Config.dp(16)
      horizontalAlignment: Text.AlignHCenter
      text: tile.glyph
      color: tile.ink
      font.family: IconFonts.glyphFamily
      font.pixelSize: Config.dp(12)
    }
    Column {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - Config.dp(23)
      Text {
        width: parent.width
        text: tile.title
        elide: Text.ElideRight
        color: tile.ink
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: Config.dp(8)
      }
      Text {
        width: parent.width
        visible: tile.subtitle !== ""
        text: tile.subtitle
        elide: Text.ElideRight
        color: tile.inkMuted
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: Config.readableSize(Config.dp(7))
      }
    }
  }

  MouseArea {
    id: main
    anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: chevronArea.left }
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: tile.toggled()
  }

  Item {
    id: chevronArea
    anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
    width: tile.chevron ? Config.dp(22) : 0
    visible: tile.chevron
    Text {
      anchors.centerIn: parent
      text: "\uf054"
      color: tile.ink
      font.family: IconFonts.glyphFamily
      font.pixelSize: Config.readableSize(Config.dp(10))
    }
    MouseArea {
      id: details
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: tile.detailsRequested()
    }
  }
}
