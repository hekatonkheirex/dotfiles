import QtQuick
import "../../config"

// One flat status cell. Keep the input target the full height of the bar.
Item {
  id: root

  required property string accessibleName
  required property string symbol
  property string value: ""
  property color ink: Colors.barText
  property bool forceHover: false
  property bool interactive: true      // false: a readout without hover or clicks
  readonly property bool hovered: mouse.containsMouse || root.forceHover

  signal clicked()
  signal rightClicked()
  signal middleClicked()
  signal wheel(int delta)

  implicitWidth: Math.max(32, contentRow.implicitWidth + 16)
  implicitHeight: Config.barHeight

  Accessible.role: Accessible.Button
  Accessible.name: root.accessibleName
  Accessible.description: root.value
  Accessible.onPressAction: root.clicked()

  Rectangle {
    anchors.fill: parent
    visible: root.hovered && root.interactive
    color: Colors.barSelection
  }

  // Extra items join the same cell, after the value.
  default property alias trailing: contentRow.data

  Row {
    id: contentRow
    anchors.centerIn: parent
    spacing: 6

    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.symbol !== ""
      text: root.symbol
      color: root.ink
      font.family: IconFonts.glyphFamily
      font.pixelSize: 15
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.value !== ""
      text: root.value
      color: root.ink
      font.family: Config.monoFontFamily
      font.pixelSize: 12
      font.features: Config.monoFontFeatures
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: root.interactive
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(m) {
      if (m.button === Qt.RightButton) root.rightClicked()
      else if (m.button === Qt.MiddleButton) root.middleClicked()
      else root.clicked()
    }
    onWheel: function(w) { root.wheel(w.angleDelta.y) }
  }
}
