// Copied to the root of a config copy by scripts/tag-strip-render.sh.
// Renders active, occupied, and hovered workspace cells at bar height.
// Also drives the workspace control with pointer events.
import QtQuick
import QtTest
import Quickshell
import "config"
import "bar"

ShellRoot {
  FloatingWindow {
    id: win
    implicitWidth: 144
    implicitHeight: 110
    color: Colors.barSurface

    readonly property var model: [
      { idx: 1, isFocused: false, isOccupied: true },
      { idx: 2, isFocused: true, isOccupied: true },
      { idx: 3, isFocused: false, isOccupied: false },
      { idx: 4, isFocused: false, isOccupied: true },
      { idx: 5, isFocused: false, isOccupied: false },
      { idx: 6, isFocused: true, isOccupied: false }
    ]

    Item {
      id: stage
      width: 144
      height: 90
      Rectangle { anchors.fill: parent; color: Colors.barSurface }
      TagStripBlocks { width: 144; height: 30; workspaces: win.model }
      TagStripBlocks {
        id: interactive
        y: 30; width: 144; height: 30; workspaces: win.model; forceHoverIdx: 3
        onActivated: function(idx) { inputs.focused = idx }
        onMoveRequested: function(idx) { inputs.moved = idx }
        onStepped: function(direction) { inputs.step = direction }
      }
      TagStripBlocks { y: 60; width: 144; height: 30; workspaces: win.model; forceHoverIdx: 1 }
    }

    TestCase {
      id: inputs
      name: "WorkspaceControls"
      when: true
      property int focused: 0
      property int moved: 0
      property int step: 0

      function test_pointerActions() {
        wait(400)
        mouseClick(interactive, 60, 15, Qt.LeftButton)
        compare(focused, 3)
        mouseClick(interactive, 84, 15, Qt.RightButton)
        compare(moved, 4)
        mouseWheel(interactive, 84, 15, 0, 120)
        compare(step, -1)
        mouseWheel(interactive, 84, 15, 0, -120)
        compare(step, 1)
        mouseMove(win.contentItem, 8, 95)
        wait(100)
        console.log("COLOR focused " + Colors.focusAccent)
        console.log("COLOR inactive " + Colors.barText)
        console.log("COLOR surface " + Colors.barSurface)
        console.log("COLOR selection " + Colors.barSelection)
        let saved = false
        stage.grabToImage(function(r) { saved = r.saveToFile(Quickshell.env("GOLDEN_OUT")) })
        tryVerify(function() { return saved })
        console.log("WORKSPACE INPUT OK")
      }
    }

    Component.onCompleted: Config.reducedMotion = true
  }
}
