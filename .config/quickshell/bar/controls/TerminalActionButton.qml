import QtQuick
import QtQuick.Controls
import "../../config"
import "."
import "../primitives"

ActionButtonBase {
  id: root

  property bool horizontalContent: true
  readonly property bool segmented: root.grouped && root.groupPosition !== "single"
  readonly property bool textVariant: root.variant === "text" || root.variant === "quiet"
  readonly property string renderedIconLabel: root.segmented && root.selected && root.checkable
    ? "check"
    : root.iconLabel
  // Content always uses the paired role of its container, so every variant
  // stays readable when the palette changes.
  property color iconColor: {
    if (root.segmented) return root.selected ? Colors.fgPrimary : Colors.fgSurfaceVariant
    if (root.filled) return Colors.fgPrimary
    return root.variant === "tonal" ? Colors.fgSurface : Colors.primary
  }
  property real radius: 0
  property color color: {
    var overlay = root.pressed ? Colors.pressOverlay
      : (root.hovered ? Colors.hoverOverlay
        : (root.activeFocus ? Colors.focusOverlay : Qt.rgba(0, 0, 0, 0)))
    var base = root.segmented
      ? (root.selected ? Colors.primary : Colors.surfaceContainer)
      : (root.filled
        ? Colors.primary
        : (root.textVariant || root.variant === "outlined"
          ? "transparent"
          : (root.variant === "elevated" ? Colors.surfaceContainer : Colors.surfaceContainerHigh)))
    return Qt.tint(base, overlay)
  }
  property color borderColor: root.segmented || (root.variant === "outlined" && !root.filled)
    ? Colors.outline
    : "transparent"
  property real borderWidth: 1

  Accessible.description: root.accessibleDescription !== ""
    ? root.accessibleDescription
    : (root.selected ? (root.grouped ? "Selected option" : "Selected")
      : (root.grouped ? "Option" : ""))

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    ColorSpring { id: containerEffect; targetColor: root.color }
    color: containerEffect.color
    border.color: root.borderColor
    border.width: root.segmented ? 0 : root.borderWidth
  }

  // Segmented buttons share one outline: every segment draws its top, bottom
  // and leading edge, and the last segment also closes the trailing edge.
  Rectangle {
    visible: root.segmented
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    height: root.borderWidth
    color: root.borderColor
  }
  Rectangle {
    visible: root.segmented
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: root.borderWidth
    color: root.borderColor
  }
  Rectangle {
    visible: root.segmented
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: root.borderWidth
    color: root.borderColor
  }
  Rectangle {
    visible: root.segmented && root.groupPosition === "last"
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: root.borderWidth
    color: root.borderColor
  }

  Rectangle {
    anchors.fill: parent
    color: "transparent"
    visible: Colors.openshellPaletteActive && (root.activeFocus
      || (root.selected && (root.checkable || root.variant !== "filled")))
    border.width: root.activeFocus ? Config.themeFocusBorderWidth : Config.themeBorderWidth
    border.color: Colors.focusAccent
    z: 1
  }

  Row {
    id: horizontalContentRow
    visible: root.horizontalContent
      && root.labelText !== ""
      && (root.iconLabel !== "" || root.segmented)
    anchors.centerIn: parent
    width: Math.min(implicitWidth, Math.max(0, root.width - Config.spacingMedium * 2))
    spacing: Math.min(root.contentSpacing, Config.spacingSmall)

    IconGlyph {
      id: horizontalIconText
      iconLabel: root.renderedIconLabel
      iconColor: root.iconColor
      iconSize: root.iconSize
      filled: root.filled
      anchors.verticalCenter: parent.verticalCenter
    }

    Text {
      width: Math.min(implicitWidth, Math.max(0,
        root.width - horizontalIconText.width
          - horizontalContentRow.spacing - Config.spacingMedium * 2))
      text: root.labelText
      color: root.iconColor
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.typeLabelMediumSize
      font.weight: Config.typeMediumWeight
      font.letterSpacing: Config.typeMonoTracking
      lineHeight: Config.typeLabelMediumLineHeight
      lineHeightMode: Text.FixedHeight
      elide: Text.ElideRight
      maximumLineCount: 1
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  Column {
    id: verticalContentColumn
    visible: !horizontalContentRow.visible
    anchors.centerIn: parent
    spacing: root.labelText !== "" && root.renderedIconLabel !== "" ? root.contentSpacing : 0

    IconGlyph {
      anchors.horizontalCenter: parent.horizontalCenter
      visible: root.renderedIconLabel !== ""
      iconLabel: root.renderedIconLabel
      iconColor: root.iconColor
      iconSize: root.iconSize
      filled: root.filled
    }

    Text {
      visible: root.labelText !== ""
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.labelText
      color: root.iconColor
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.typeLabelMediumSize
      font.weight: Config.typeMediumWeight
      font.letterSpacing: Config.typeMonoTracking
      lineHeight: Config.typeLabelMediumLineHeight
      lineHeightMode: Text.FixedHeight
    }
  }
}
