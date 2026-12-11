// Behaviour checks for the control implementations, run by
// scripts/controls-behavior.sh in a config-copy root. Prints one
// "PASS|FAIL <name>" line per check, then "DONE n fail".
import QtQuick
import QtQuick.Layouts
import QtTest
import Quickshell
import "config"
import "bar"
import "bar/primitives"

ShellRoot {
  FloatingWindow {
    id: win
    implicitWidth: 400
    implicitHeight: 260
    color: Colors.surface

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 16
      spacing: 12
      ActionButton { id: action; labelText: "Go"; Layout.preferredWidth: 110; Layout.preferredHeight: 48; accessibleName: "Go button" }
      ActionButton { id: actionOff; labelText: "Off"; enabled: false; Layout.preferredWidth: 110; Layout.preferredHeight: 48 }
      IconButton { id: icon; iconLabel: "settings"; accessibleName: "Icon button"; Layout.preferredWidth: 32; Layout.preferredHeight: 32 }
      IconButton { id: tonalIcon; iconLabel: "settings"; variant: "tonal"; Layout.preferredWidth: 32; Layout.preferredHeight: 32 }
    }

    property int actions: 0
    property int clicks: 0
    property int failures: 0

    Connections { target: action; function onActivated() { win.actions++ } }
    Connections { target: icon; function onClicked() { win.clicks++ } }

    // The facades load their implementation through a Loader; keys go to it.
    function inner(facade) {
      for (var i = 0; i < facade.children.length; i++)
        if (facade.children[i].item) return facade.children[i].item
      return facade
    }

    function check(name, ok) {
      if (!ok) failures++
      console.log((ok ? "PASS " : "FAIL ") + name)
    }

    Timer { id: quitTimer; interval: 100; onTriggered: Qt.quit() }

    Item {
    TestCase {
      id: tc
      name: "controls"
      when: true
      function test_run() {
        wait(800)
        action.forceActiveFocus(); keyClick(Qt.Key_Space)
        win.check("action: space activates", win.actions === 1)
        keyClick(Qt.Key_Return)
        win.check("action: return activates", win.actions === 2)
        mouseClick(action)
        win.check("action: mouse click activates", win.actions === 3)
        mouseClick(actionOff)
        win.check("action: disabled ignores click", win.actions === 3)
        mouseMove(win.contentItem, win.width - 2, win.height - 2)
        wait(300)
        mouseMove(tonalIcon, tonalIcon.width / 2, tonalIcon.height / 2)
        var sample = tonalIcon.mapToItem(win.contentItem, tonalIcon.width / 2, tonalIcon.height / 2 - 10)
        var expectedHover = Colors.openshellPaletteActive ? Colors.surfaceContainerHighest
          : Qt.tint(Colors.surfaceContainer, tonalIcon.hoverColor)
        tryVerify(function() {
          var hovered = grabImage(win.contentItem).pixel(sample.x, sample.y)
          return Math.abs(hovered.r - expectedHover.r) < 0.02
            && Math.abs(hovered.g - expectedHover.g) < 0.02
            && Math.abs(hovered.b - expectedHover.b) < 0.02
        }, 2000, "tonal icon uses the palette hover fill")
        mouseMove(win.contentItem, win.width - 2, win.height - 2)
        tonalIcon.selected = true
        // Sample inside the selected container, clear of its glyph and outline.
        var expectedSelected = Colors.openshellPaletteActive ? Colors.surfaceContainerHighest : Colors.primary
        var selSample = tonalIcon.mapToItem(win.contentItem, tonalIcon.width / 2 - 14, tonalIcon.height / 2)
        var selected = grabImage(win.contentItem).pixel(selSample.x, selSample.y)
        var selectedDeadline = Date.now() + 2000
        // Assert the settled state, not a frame-time-dependent spring midpoint.
        while (Date.now() < selectedDeadline
            && (Math.abs(selected.r - expectedSelected.r) >= 0.02
              || Math.abs(selected.g - expectedSelected.g) >= 0.02
              || Math.abs(selected.b - expectedSelected.b) >= 0.02)) {
          wait(16)
          selected = grabImage(win.contentItem).pixel(selSample.x, selSample.y)
        }
        win.check("selected icon: idle is not pressed",
          Math.abs(selected.r - expectedSelected.r) < 0.02
            && Math.abs(selected.g - expectedSelected.g) < 0.02
            && Math.abs(selected.b - expectedSelected.b) < 0.02)
        // Interrupt an in-flight color effect: reduced motion must snap it.
        tonalIcon.selected = false
        Config.reducedMotion = true
        waitForRendering(tonalIcon)
        var reduced = grabImage(win.contentItem).pixel(sample.x, sample.y)
        win.check("reduced motion: interrupted color settles immediately",
          Math.abs(reduced.r - Colors.surfaceContainer.r) < 0.02
            && Math.abs(reduced.g - Colors.surfaceContainer.g) < 0.02
            && Math.abs(reduced.b - Colors.surfaceContainer.b) < 0.02)
        Config.reducedMotion = false
        win.check("icon: minimum input target", icon.width >= 48 && icon.height >= 48)
        var beforeEdgeClick = win.clicks
        mouseClick(icon, icon.width / 2, 46)
        win.check("icon: click below compact visual activates", win.clicks === beforeEdgeClick + 1)
        win.clicks = 0

        // A click focuses the implementation item inside the facade, so the
        // key checks follow a click.
        mouseClick(icon)
        win.check("icon: mouse click", win.clicks === 1)
        icon.forceActiveFocus(); keyClick(Qt.Key_Space)
        win.check("icon: space clicks", win.clicks === 2)

        var beforeEdgeClick = win.clicks
        mouseClick(icon, icon.width / 2, icon.height - 1)
        win.check("hit target: entire 48px target is interactive",
          icon.width === Config.controlHitSize && win.clicks === beforeEdgeClick + 1)

        icon.tooltipText = "Tooltip visibility check"
        mouseMove(icon, icon.width / 2, icon.height / 2)
        wait(700)
        var iconTip = null
        var iconResources = win.inner(icon).resources
        for (var resourceIndex = 0; resourceIndex < iconResources.length; resourceIndex++) {
          if (iconResources[resourceIndex].text === icon.tooltipText) {
            iconTip = iconResources[resourceIndex]
            break
          }
        }
        win.check("tooltip: hovered control shows its hint", iconTip !== null && iconTip.visible)
        icon.visible = false
        wait(250)
        win.check("tooltip: hidden control removes its hint", iconTip !== null && !iconTip.visible)
        icon.visible = true

        console.log("DONE " + win.failures + " fail")
        quitTimer.start()
      }
    }
    }
  }
}
