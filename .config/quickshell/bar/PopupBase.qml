import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._WlrLayerShell
import "../config"
import "primitives"

// Shared chrome for bar-anchored popups: layer-shell window setup, edge
// anchoring, escape/focus-loss dismissal, and the shared entry transform/fade.
// Each popup supplies its own content as children (forwarded into `bg`) and
// still owns its own `surfaceHeight` binding, since the padding and cap vary
// per popup.
PanelWindow {
  id: root

  property bool dismissOnAppInactive: true
  // Child popups provide the surface dimensions.
  property real surfaceWidth: Config.popupWidth
  property real surfaceHeight: 0
  // Scale origin of the entry animation: 0 grows from the left edge.
  property real entryOriginX: 0
  // Hangs from the top bar: bar colour, no top edge, slides down out of it.
  property bool docked: false
  // Set by the host. A docked popup stays visible while it folds back.
  property bool open: false
  visible: root.open || (root.docked && root.reveal > 0)
  // 0..1: how much of a docked surface has grown out of the bar.
  property real reveal: open ? 1 : 0
  Behavior on reveal {
    NumberAnimation {
      duration: root.open ? Config.dockRevealDuration : Config.dockCloseDuration
      easing.type: Easing.BezierSpline
      easing.bezierCurve: root.open ? Config.dockOpenCurve : Config.dockCloseCurve
    }
  }

  property color surfaceColor: Colors.panelSurface
  readonly property alias bg: bg
  default property alias content: bg.data

  signal dismissed()
  signal shown()

  implicitWidth: surfaceWidth
  implicitHeight: surfaceHeight + (docked ? Config.dockOvershoot : 0)
  mask: Region { item: revealClip }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: Config.layerNamespace("popup")
  // Docked popups must paint over the bar's bottom rule, so they sit above it.
  WlrLayershell.layer: root.docked ? WlrLayer.Overlay : WlrLayer.Top
  WlrLayershell.focusable: true

  anchors.left: true

  margins.left: Config.spacingMedium
  property int screenH: root.screen ? root.screen.height : Screen.desktopAvailableHeight

  anchors.top: true

  onVisibleChanged: {
    if (visible) {
      if (root.docked) {
        // The reveal animation owns the entrance.
      } else if (Config.reducedMotion) {
        materialEntryAnimation.stop()
        scaleTransform.xScale = 1.0
        scaleTransform.yScale = 1.0
        transX.x = 0
        bg.opacity = 1.0
      } else {
        materialEntryAnimation.restart()
      }
      shown()
    }
  }

  function dismissIfApplicationInactive() {
    if (root.dismissOnAppInactive && popupFocus.focusAcquired
        && !Qt.application.active && root.visible) root.dismissed()
  }

  Connections {
    target: Qt.application
    function onActiveChanged() {
      if (!Qt.application.active) Qt.callLater(root.dismissIfApplicationInactive)
    }
  }

  FocusScope {
    anchors.fill: parent
    focus: true
    Keys.onEscapePressed: root.dismissed()

    FocusDismiss {
      id: popupFocus
      target: root
      onDismissed: root.dismissed()
    }

    // A docked surface grows downward out of the bar: this clip gets taller
    // while the content stays put, so nothing slides or squashes.
    Item {
      id: revealClip
      anchors { left: parent.left; right: parent.right; top: parent.top }
      height: root.docked ? Math.min(parent.height, Math.round(root.surfaceHeight * root.reveal)) : parent.height
      clip: root.docked

      // Fills the overshoot, where the panel is taller than its content.
      Rectangle { anchors.fill: parent; color: root.surfaceColor; visible: root.docked }

      Rectangle {
        id: bg
        width: root.width
        height: root.surfaceHeight
        radius: Config.radius
        color: root.surfaceColor
        clip: true
        border.width: root.docked ? 0 : Config.themeBorderWidth
        border.color: Colors.outlineVariant

        transform: [
          Translate { id: transX; x: 0 },
          Scale { id: scaleTransform; origin.x: root.entryOriginX; origin.y: bg.height / 2; xScale: 1.0; yScale: 1.0 }
        ]

        SurfaceEntrance {
          id: materialEntryAnimation
          surfaceTarget: bg
          scaleTarget: scaleTransform
          translationTarget: transX
        }
      }

      DockedEdges { anchors.fill: parent; visible: root.docked }
    }

  }
}
