import QtQuick
import "../../config"

// Surface of a window that hangs directly under the top bar (Config.dockTop):
// the bar's own colour, no top edge, and an entrance that grows downward out
// of the bar (a clip gets taller; the content stays put) and folds back into
// it on close. Set `open`; the host window stays visible while `reveal > 0`.
Item {
  id: root

  property bool open: false
  property color color: Colors.barSurface
  default property alias content: body.data

  property real reveal: open ? 1 : 0
  Behavior on reveal {
    NumberAnimation {
      duration: root.open ? Config.dockRevealDuration : Config.dockCloseDuration
      easing.type: Easing.BezierSpline
      easing.bezierCurve: root.open ? Config.dockOpenCurve : Config.dockCloseCurve
    }
  }

  // The visible panel, for the host window's input mask. Its resting height
  // is the window height minus the overshoot reserve.
  readonly property alias shape: shape
  readonly property real restHeight: root.height - Config.dockOvershoot

  Item {
    id: shape
    anchors { left: parent.left; right: parent.right; top: parent.top }
    height: Math.min(root.height, Math.round(root.restHeight * root.reveal))
    clip: true

    Rectangle { anchors.fill: parent; color: root.color }
    Item { id: body; width: root.width; height: root.restHeight }
    DockedEdges { anchors.fill: parent }
  }

}
