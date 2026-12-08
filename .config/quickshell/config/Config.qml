pragma Singleton
import QtQml
import QtQuick
import Quickshell

// Layout, type and motion constants shared by every surface. Values that
// should survive a restart (and can be edited) live in Settings.qml.
QtObject {
  // Niri is the default; Mango is detected from its session environment.
  readonly property string wmType: {
    var desktop = String(Quickshell.env("XDG_CURRENT_DESKTOP") || "").toLowerCase()
    var sessionDesktop = String(Quickshell.env("XDG_SESSION_DESKTOP") || "").toLowerCase()
    return desktop.indexOf("mango") === 0 || sessionDesktop.indexOf("mango") === 0
      ? "mango"
      : "niri"
  }
  readonly property bool isNiri: wmType === "niri"
  readonly property bool isMango: wmType === "mango"

  function layerNamespace(kind) {
    return "quickshell-" + kind
  }

  // Pixels for a design size on the 1.5x laptop panel.
  function dp(n) { return Math.round(n * 1.5) }

  // The top bar and where popups open beneath it.
  readonly property int barHeight: 30
  readonly property int popupTop: barHeight + spacingSmall
  function popupLeft(outputWidth, panelWidth, widgetCenter) {
    return Math.max(0, Math.min(outputWidth - panelWidth, Math.round(widgetCenter - panelWidth / 2)))
  }
  readonly property int popupWidth: 340

  // Density: Settings.spacingScale scales the steps below.
  property real spacingScale: Settings.spacingScale
  property int spacingCompact: Math.round(4 * spacingScale)
  property int spacingSmall: Math.round(8 * spacingScale)
  property int spacingMedium: Math.round(12 * spacingScale)
  property int spacingLarge: Math.round(16 * spacingScale)
  property int spacingExtraLarge: Math.round(24 * spacingScale)
  property int spacingPage: Math.round(32 * spacingScale)

  // Control sizes: the 48 px input target of icon buttons, the visual height
  // of regular fields, and the height shared by the compact controls.
  readonly property int controlHitSize: 48
  readonly property int controlHeight: 36
  readonly property int compactControlHeight: 24
  // Gap between settings content and the scrollbar overlaid on its edge.
  readonly property int settingsScrollbarGutter: spacingMedium

  // Square everywhere; borders are one pixel, two when focused.
  readonly property int radius: 0
  readonly property int themeBorderWidth: 1
  readonly property int themeFocusBorderWidth: 2

  // Fonts: OpenMono for text; the icon fonts are named where they are used.
  readonly property string monoFontFamily: "OpenMono"
  readonly property string fontFamily: monoFontFamily
  readonly property var monoFontFeatures: Colors.minimalPaletteActive ? ({ calt: 0 }) : ({})
  function readableSize(size, minimum = 12) {
    return Colors.minimalPaletteActive ? Math.max(size, minimum) : size
  }
  readonly property string displayFontFamily: monoFontFamily
  readonly property string iconFont: "Material Symbols Outlined"
  function iconVariableAxes(fill, pixelSize) {
    return {
      "FILL": Math.max(0, Math.min(1, fill)),
      "GRAD": 0,
      "opsz": Math.max(20, Math.min(48, pixelSize)),
      "wght": 400
    }
  }
  property int iconSize: Settings.iconSize

  // The type scale follows the font-size preference (Settings.fontPixelSize).
  readonly property real typeScale: Math.max(0.85, Settings.fontPixelSize / 12)
  readonly property int typeLabelSmallSize: readableSize(Math.round(11 * typeScale))
  readonly property int typeLabelMediumSize: readableSize(Math.round(12 * typeScale))
  readonly property int typeLabelLargeSize: Math.round(14 * typeScale)
  readonly property int typeBodySmallSize: Math.round(12 * typeScale)
  readonly property int typeBodyMediumSize: Math.round(14 * typeScale)
  readonly property int typeBodyLargeSize: Math.round(16 * typeScale)
  readonly property int typeTitleLargeSize: Math.round(22 * typeScale)
  readonly property int typeHeadlineSmallSize: Math.round(24 * typeScale)
  readonly property int typeHeadlineLargeSize: Math.round(32 * typeScale)

  readonly property int typeLabelMediumLineHeight: Math.round(16 * typeScale)
  readonly property int typeBodyLargeLineHeight: Math.round(24 * typeScale)
  readonly property int typeTitleLargeLineHeight: Math.round(28 * typeScale)
  readonly property int typeHeadlineLargeLineHeight: Math.round(40 * typeScale)

  // Tracking is in pixels: tight headlines, neutral body, spaced mono labels.
  readonly property real typeHeadlineTracking: -0.2
  readonly property real typeTitleTracking: 0
  readonly property real typeBodyTracking: 0
  readonly property real typeLabelTracking: 0.1
  readonly property real typeMonoTracking: 0.8
  readonly property int typeMediumWeight: Colors.minimalPaletteActive ? Font.Normal : Font.Medium

  // Motion: reducedMotion mirrors Settings.reduceMotion and zeroes every duration.
  property bool reducedMotion: Settings.reduceMotion
  readonly property int motionShort: reducedMotion ? 0 : 60
  readonly property int motionMedium: reducedMotion ? 0 : 90
  readonly property int transientFadeDuration: reducedMotion ? 0 : 300
  // Selection springs and the shared entrance of popups and menus.
  readonly property real motionSpatialSpring: 8.0
  readonly property real motionSpatialMass: 1.0
  readonly property real motionEffectsSpring: 12.0
  readonly property real surfaceEntryScale: 0.985
  readonly property real surfaceEntryOffset: -6

  readonly property int volumeStep: 5
}
