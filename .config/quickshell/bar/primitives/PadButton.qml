import QtQuick
import "../../config"

// A square transport control: left and right click signals, and the wheel
// (raw angleDelta.y) for the caller to turn into steps.
Rectangle {
  id: pad
  property string glyph: ""
  property color baseColor: Colors.surfaceContainer
  property color glyphColor: Colors.fgSurface
  signal leftClicked()
  signal rightClicked()
  signal wheeled(int delta)
  color: area.containsMouse ? Colors.surfaceContainerHighest : pad.baseColor

  Text {
    anchors.centerIn: parent
    text: pad.glyph
    color: pad.glyphColor
    font.family: IconFonts.glyphFamily
    font.pixelSize: Config.dp(12)
  }
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(m) { if (m.button === Qt.RightButton) pad.rightClicked(); else pad.leftClicked() }
    onWheel: function(w) { pad.wheeled(w.angleDelta.y) }
  }
}
