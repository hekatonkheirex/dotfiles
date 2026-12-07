import QtQuick
import "../../config"

// One command in the list. The selected row gets a "> " marker and the
// primary color; hover and arrow keys both select it.
Item {
  id: root
  property string buttonId: ""
  property bool selected: false

  signal entered()
  signal exited()
  signal clicked()

  implicitWidth: label.implicitWidth
  implicitHeight: Config.dp(28)

  Text {
    id: label
    anchors.verticalCenter: parent.verticalCenter
    text: (root.selected ? "> " : "  ") + root.buttonId
    color: root.selected ? Colors.primary : Colors.fgSurface
    font.family: Config.monoFontFamily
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
