pragma Singleton
import QtQml
import Quickshell
import Quickshell.Io

// Caffeine: the idle watcher (lock, display off, suspend timers) is stopped.
// `on` is read from scripts/idle.sh status while `active` (the bar is shown)
// and flips at once on a toggle; the next read confirms it.
QtObject {
  id: root

  property bool active: false
  property bool on: false
  readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/scripts/idle.sh"

  function refresh() {
    if (root.active && !query.running) query.running = true
  }

  function toggle() {
    Quickshell.execDetached(root.on ? [root.script] : [root.script, "stop"])
    root.on = !root.on
    settle.restart()
  }

  onActiveChanged: if (root.active) root.refresh()

  property Process query: Process {
    command: [root.script, "status"]
    stdout: StdioCollector { onStreamFinished: root.on = String(text).trim() !== "active" }
  }

  property Timer settle: Timer {
    interval: 700
    onTriggered: root.refresh()
  }

  property Timer poll: Timer {
    interval: 15000
    repeat: true
    running: root.active
    onTriggered: root.refresh()
  }
}
