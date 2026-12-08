import QtQuick
import "../../config"

// A flat square network-toolbar cell: a glyph over a short mono label. `loading`
// dims the glyph and pulses it (still under reduced motion).
Rectangle {
  id: root
  property string glyph: ""
  property string label: ""
  property color accent: Colors.fgSurface
  property bool loading: false
  signal clicked()

  implicitWidth: Config.dp(48)
  color: Colors.panelSurface
  border.width: 1
  border.color: Colors.outlineVariant

  Column {
    anchors.centerIn: parent
    spacing: Config.dp(3)
    Text {
      id: symbol
      objectName: "symbol"
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.glyph
      color: root.loading ? Colors.fgSurfaceVariant : root.accent
      font.family: IconFonts.glyphFamily
      font.pixelSize: 14
      SequentialAnimation on opacity {
        running: root.loading && !Config.reducedMotion
        loops: Animation.Infinite
        NumberAnimation { to: 0.3; duration: 750 }
        NumberAnimation { to: 1; duration: 750 }
        onRunningChanged: if (!running) symbol.opacity = 1
      }
    }
    Text {
      objectName: "label"
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.label
      color: Colors.fgSurface
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: 12
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }
}
