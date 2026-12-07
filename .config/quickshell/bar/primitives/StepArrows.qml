import QtQuick
import "../../config"

// Month or year steppers: an up chevron (later) over a down chevron (earlier).
Column {
  id: arrows
  property int months: 1
  signal stepped(int months)
  anchors.verticalCenter: parent.verticalCenter
  spacing: Config.dp(2)
  Repeater {
    model: [[1, "\uf077"], [-1, "\uf078"]]
    Text {
      required property int index
      required property var modelData
      objectName: (arrows.months === 1 ? "month" : "year") + (index === 0 ? "Up" : "Down")
      text: modelData[1]
      color: arrow.containsMouse ? Colors.primary : Colors.fgSurfaceVariant
      font.family: IconFonts.glyphFamily
      font.pixelSize: Config.dp(7)
      MouseArea {
        id: arrow
        anchors.fill: parent
        anchors.margins: -Config.dp(3)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: arrows.stepped(parent.modelData[0] * arrows.months)
      }
    }
  }
}
