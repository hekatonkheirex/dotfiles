import QtQuick
import QtQuick.Controls
import "../../config"
import "."
import "../primitives"

IconButtonBase {
  id: root

  property color iconColor: root.selected
    ? Colors.fgPrimary
    : (root.variant === "filled" || root.variant === "tonal" ? Colors.fgSurface : Colors.fgSurfaceVariant)
  property color hoverColor: Qt.tint("transparent", Colors.hoverOverlay)
  property color pressColor: Qt.tint("transparent", Colors.pressOverlay)
  property color backgroundColor: root.selected
    ? Colors.primary
    : (root.variant === "filled"
      ? Colors.surfaceContainerHighest
      : (root.variant === "tonal" ? Colors.surfaceContainer : "transparent"))
  property color borderColor: Colors.outline
  property bool outlined: root.variant === "outlined" && !root.selected
  property real radius: 0

  Rectangle {
    anchors.centerIn: parent
    width: root.size
    height: root.size
    radius: root.radius
    ColorSpring {
      id: containerEffect
      targetColor: Colors.openshellPaletteActive && root.enabled
        ? (root.pressed && root.selected ? Colors.surfaceContainerHigh
          : (root.hovered || root.pressed ? Colors.surfaceContainerHighest : root.backgroundColor))
        : Qt.tint(root.backgroundColor, !root.enabled ? "transparent"
          : (root.pressed ? root.pressColor
            : (root.hovered ? root.hoverColor
              : (root.activeFocus ? Colors.focusOverlay : "transparent"))))
    }
    color: containerEffect.color
    border.width: root.outlined || (Colors.openshellPaletteActive && root.selected) ? 1 : 0
    border.color: Colors.openshellPaletteActive && root.selected ? Colors.focusAccent : root.borderColor
  }

  Rectangle {
    anchors.centerIn: parent
    width: root.size + 4
    height: root.size + 4
    color: "transparent"
    border.width: root.activeFocus ? 2 : 0
    border.color: Colors.focusAccent
    visible: border.width > 0
  }

  IconGlyph {
    anchors.centerIn: parent
    iconLabel: root.iconLabel
    iconColor: root.iconColor
    iconSize: root.iconSize
    iconOpacity: root.enabled ? 1.0 : 0.38
    filled: root.selected
  }
}
