import QtQuick
import "../../config"

// Outline for a surface that hangs from the top bar: left, right and bottom
// only, so the top edge melts into the bar. Fill the parent; sits above content.
Item {
  z: 1000
  readonly property real w: Config.themeBorderWidth

  Rectangle { anchors { left: parent.left; top: parent.top; bottom: parent.bottom } width: parent.w; color: Colors.outlineVariant }
  Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: parent.w; color: Colors.outlineVariant }
  Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.w; color: Colors.outlineVariant }
}
