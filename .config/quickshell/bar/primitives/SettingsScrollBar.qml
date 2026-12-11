import QtQuick
import QtQuick.Controls
import "../../config"

ScrollBar {
  id: root

  property var scrollTarget: null
  readonly property bool overflowing: root.scrollTarget !== null
    && root.scrollTarget.contentHeight > root.scrollTarget.height

  width: 4
  z: 10
  policy: ScrollBar.AlwaysOn
  minimumSize: Math.min(1, Config.spacingExtraLarge / Math.max(1, root.height))
  hoverEnabled: false
  interactive: root.opacity > 0
  opacity: root.overflowing && root.active ? 1 : 0

  Behavior on opacity {
    SequentialAnimation {
      PauseAnimation { duration: root.active ? 0 : 300 }
      NumberAnimation { duration: root.active || Config.reducedMotion ? 0 : 150 }
    }
  }

  background: Rectangle {
    anchors.fill: parent
    implicitWidth: 4
    color: "transparent"
  }

  contentItem: Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    y: root.visualPosition * root.height
    height: root.visualSize * root.height
    visible: root.overflowing
    implicitWidth: 4
    implicitHeight: Config.spacingExtraLarge
    radius: Colors.openshellPaletteActive ? 0 : width / 2
    color: Colors.openshellPaletteActive ? Colors.fgSurfaceVariant : Colors.primary
    opacity: root.pressed ? 1.0 : 0.78
  }
}
