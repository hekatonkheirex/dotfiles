// Shared symbol glyph for controls and indicators. Ligature names render in the
// Material Symbols font; Private Use Area codepoints render in the OpenMono Nerd
// glyph font.
import QtQuick
import "../../config"

Item {
  id: root

  property string iconLabel: ""
  readonly property bool privateUseGlyph: {
    const cp = root.iconLabel.codePointAt(0)
    return (cp >= 0xe000 && cp <= 0xf8ff)
      || (cp >= 0xf0000 && cp <= 0xffffd)
      || (cp >= 0x100000 && cp <= 0x10fffd)
  }
  property string iconFont: root.privateUseGlyph ? IconFonts.glyphFamily : Config.iconFont
  property bool iconVariableAxes: true
  property color iconColor: Colors.fgSurface
  property real iconSize: Config.iconSize
  property real iconOpacity: 1.0
  property bool filled: false

  implicitWidth: root.iconSize
  implicitHeight: root.iconSize

  Text {
    anchors.fill: parent
    text: root.iconLabel
    textFormat: Text.PlainText
    color: root.iconColor
    opacity: root.iconOpacity
    font.family: root.iconFont
    font.pixelSize: root.iconSize
    font.weight: Font.Normal
    font.variableAxes: root.iconVariableAxes && root.iconFont === Config.iconFont
      ? Config.iconVariableAxes(root.filled ? 1 : 0, root.iconSize)
      : ({})
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }
}
