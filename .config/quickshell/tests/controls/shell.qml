// Copied to the root of a config copy by scripts/controls-render.sh.
// Renders the square terminal controls at fixed positions, saves $GOLDEN_OUT and
// prints "CHECK name x y r g b" lines (expected colors come from Colors) for
// the script to compare against the saved pixels.
import QtQuick
import Quickshell
import "config"
import "bar"
import "bar/controls"
import "bar/primitives"

ShellRoot {
  FloatingWindow {
    id: win
    implicitWidth: 760
    implicitHeight: 560
    color: Colors.surface
    // Input-transparent so the real pointer cannot add a hover overlay.
    mask: Region {}

    Item {
      id: stage
      width: 760
      height: 560

      Rectangle { anchors.fill: parent; color: Colors.surface }

      function expect(name, x, y, c) {
        console.log("CHECK " + name + " " + x + " " + y + " "
          + Math.round(c.r * 255) + " " + Math.round(c.g * 255) + " " + Math.round(c.b * 255))
      }

      IconButton { x: 20; y: 20; width: 48; height: 48; size: 40; iconLabel: "settings"; selected: true }
      ActionButton { x: 20; y: 80; width: 160; height: 48; labelText: "Filled"; variant: "filled" }
    }

    Timer {
      interval: 900
      running: true
      onTriggered: stage.grabToImage(function(r) {
        r.saveToFile(Quickshell.env("GOLDEN_OUT"))
        // Selection has a neutral fill and blue outline in OpenShell.
        stage.expect("icon-selected-fill", 44 - 12, 44,
          Colors.openshellPaletteActive ? Colors.surfaceContainerHighest : Colors.primary)
        stage.expect("icon-selected-outline", 24, 44,
          Colors.openshellPaletteActive ? Colors.focusAccent : Colors.primary)
        stage.expect("action-filled-body", 24, 104, Colors.primary)
        // The 1px inside corner of the 160x48 box is filled: the button is square.
        stage.expect("action-filled-corner-square", 21, 81, Colors.primary)
        Qt.quit()
      })
    }
  }
}
