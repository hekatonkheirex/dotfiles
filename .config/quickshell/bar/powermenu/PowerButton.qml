import QtQuick
import "../../config"

// One command. Hover and arrow keys both select it.
Item {
  id: root
  property string buttonId: ""
  property bool selected: false
  // Minimal only: the selected row gets the neutral hover surface.
  Rectangle {
    anchors.fill: parent
    color: root.selected && Colors.minimalPaletteActive ? Colors.surfaceContainerHighest : "transparent"
    Rectangle {
      width: 2
      height: parent.height
      visible: root.selected && Colors.minimalPaletteActive
      color: Colors.focusAccent
    }
  }

  signal entered()
  signal exited()
  signal clicked()

  implicitWidth: label.implicitWidth
  implicitHeight: Math.max(Config.dp(24), label.implicitHeight)

  Text {
    id: label
    anchors.verticalCenter: parent.verticalCenter
    text: (root.selected ? "> " : "  ") + root.buttonId
    color: root.selected && !Colors.minimalPaletteActive ? Colors.primary : Colors.fgSurface
    font.family: Config.monoFontFamily
    font.features: Config.monoFontFeatures
    font.pixelSize: Config.typeBodyLargeSize
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onEntered: root.entered()
    onExited: root.exited()
    onClicked: root.clicked()
  }
}
