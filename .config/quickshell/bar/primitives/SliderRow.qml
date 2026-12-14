import QtQuick
import "../../config"

// One system readout as a terminal row: glyph, name, a flat bar 0..100 and the
// value. Interactive rows (volume, brightness) set the value from a press or a
// drag along the bar. An unavailable value (-1) dims the row and reads `--`.
Item {
  id: root

  property string name: ""
  property real value: 0            // 0..100, -1 = unavailable
  property color accent: Colors.primary
  property string glyph: ""
  property string valueText: ""
  property bool interactive: false
  property bool muted: false

  signal moved(real value)

  readonly property real level: root.value < 0 ? 0 : Math.max(0, Math.min(100, root.value))
  implicitWidth: Config.dp(200)
  height: Config.dp(14)
  opacity: root.value < 0 ? 0.45 : 1

  Text {
    id: icon
    anchors.verticalCenter: parent.verticalCenter
    width: Config.dp(14)
    horizontalAlignment: Text.AlignHCenter
    text: root.glyph
    color: Colors.fgSurfaceVariant
    font.family: IconFonts.glyphFamily
    font.pixelSize: Config.dp(11)
  }

  Text {
    id: nameText
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: icon.right
    anchors.leftMargin: Config.dp(6)
    width: Config.dp(70)
    text: root.name
    color: Colors.fgSurfaceVariant
    font.family: Config.monoFontFamily
    font.pixelSize: Config.dp(8)
    font.features: Config.monoFontFeatures
    elide: Text.ElideRight
  }

  Text {
    id: readout
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    width: Config.dp(34)
    horizontalAlignment: Text.AlignRight
    text: root.valueText
    color: root.muted ? Colors.fgSurfaceVariant : Colors.fgSurface
    font.family: Config.monoFontFamily
    font.pixelSize: Config.dp(8)
    font.features: Config.monoFontFeatures
  }

  Item {   // the bar: press or drag sets the level; the fill grows from the left
    id: track
    objectName: "track_" + root.name
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: nameText.right
    anchors.leftMargin: Config.dp(8)
    anchors.right: readout.left
    anchors.rightMargin: Config.dp(8)
    height: Config.dp(4)

    Rectangle {
      anchors.fill: parent
      color: Colors.surfaceContainerHighest
    }
    Rectangle {
      objectName: "fill_" + root.name
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: parent.width * root.level / 100
      color: root.muted ? Colors.outline : root.accent
      Behavior on width {
        enabled: !Config.reducedMotion && !area.pressed
        NumberAnimation { duration: 300 }
      }
    }
    Rectangle {   // drag handle on interactive rows
      visible: root.interactive && root.value >= 0
      x: Math.max(0, Math.min(parent.width - width, parent.width * root.level / 100 - width / 2))
      anchors.verticalCenter: parent.verticalCenter
      width: Config.dp(4)
      height: Config.dp(10)
      color: area.pressed ? Colors.primary : Colors.fgSurface
    }
    MouseArea {
      id: area
      anchors.fill: parent
      anchors.topMargin: -Config.dp(8)
      anchors.bottomMargin: -Config.dp(8)
      anchors.leftMargin: -Config.dp(4)
      anchors.rightMargin: -Config.dp(4)
      preventStealing: true
      enabled: root.interactive && root.value >= 0
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      function setFrom(mouse) {
        root.moved(Math.max(0, Math.min(100, 100 * area.mapToItem(track, mouse.x, 0).x / track.width)))
      }
      onPressed: function(m) { setFrom(m) }
      onPositionChanged: function(m) { if (pressed) setFrom(m) }
    }
  }
}
