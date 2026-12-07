pragma Singleton
import QtQml
import Quickshell
import Quickshell.Io
import "NetworkTraffic.js" as NetworkTraffic

// Bandwidth for the networks window, sampled every 2 s from /proc/net/dev
// while `active` (the window is shown). -1 means unavailable.
QtObject {
  id: root

  property bool active: false
  property real netDown: -1   // bytes/s, all interfaces
  property real netUp: -1

  property var prevNet: null
  property real prevNetAt: 0

  // A fresh baseline on every open, so the first rate is not a stale delta.
  onActiveChanged: {
    if (root.active) return
    root.prevNet = null
    root.prevNetAt = 0
    root.netDown = -1
    root.netUp = -1
    root.firstTick = true
  }

  property bool firstTick: true

  function tick() {
    if (!root.active) return
    // Setting `path` already loads the file on activation; that first read is
    // the baseline, so skip the explicit reload to avoid a zero-length delta.
    if (root.firstTick) root.firstTick = false
    else netFile.reload()
  }

  property FileView netFile: FileView {
    path: root.active ? "/proc/net/dev" : ""
    onLoaded: {
      var cur = NetworkTraffic.parseNet(text())
      var now = Date.now() / 1000
      var rate = NetworkTraffic.netRate(root.prevNet, cur, now - root.prevNetAt)
      if (cur) { root.prevNet = cur; root.prevNetAt = now }
      if (rate === null) return
      root.netDown = rate.down
      root.netUp = rate.up
    }
    onLoadFailed: { root.netDown = -1; root.netUp = -1 }
  }

  property Timer timer: Timer {
    interval: 2000
    repeat: true
    running: root.active
    triggeredOnStart: true
    onTriggered: root.tick()
  }
}
