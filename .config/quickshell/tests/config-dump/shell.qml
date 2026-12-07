// Probe the loaded retired settings and the palette they actually resolve to.
import QtQuick
import Quickshell
import "config"

ShellRoot {
  property int ticks: 0
  Timer {
    interval: 100
    running: true
    repeat: true
    onTriggered: {
      parent.ticks++
      if (Settings.initialLoadComplete && parent.ticks >= 5) {
        console.log("DUMP " + JSON.stringify({
          palette: Settings.colorPalette,
          dark: Colors.darkMode,
          surface: String(Colors.surface),
          barHeight: Config.barHeight
        }))
        Qt.quit()
      } else if (parent.ticks >= 50) Qt.quit()
    }
  }
}
