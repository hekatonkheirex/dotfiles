pragma Singleton
import QtQml
import Quickshell
import Quickshell.Io

// Radio state for the quick settings panel. Reads Wi-Fi and Bluetooth only
// while `active` (the panel is open); toggles flip the state at once and the
// next read confirms it. Airplane mode is both radios off, as
// scripts/toggle-airplane.sh defines it.
QtObject {
  id: root

  property bool active: false
  property bool wifiOn: false
  property bool btOn: false
  readonly property bool airplane: !root.wifiOn && !root.btOn
  readonly property string scripts: Quickshell.env("HOME") + "/.config/quickshell/scripts/"

  function refresh() {
    if (!root.active) return
    if (!wifiQuery.running) wifiQuery.running = true
    if (!btQuery.running) btQuery.running = true
  }

  function toggleWifi() {
    Quickshell.execDetached(["nmcli", "radio", "wifi", root.wifiOn ? "off" : "on"])
    root.wifiOn = !root.wifiOn
    settle.restart()
  }

  function toggleBluetooth() {
    Quickshell.execDetached([root.scripts + "toggle-bluetooth.sh"])
    root.btOn = !root.btOn
    settle.restart()
  }

  function toggleAirplane() {
    var on = root.airplane
    Quickshell.execDetached([root.scripts + "toggle-airplane.sh"])
    root.wifiOn = on
    root.btOn = on
    settle.restart()
  }

  onActiveChanged: if (root.active) root.refresh()

  property Process wifiQuery: Process {
    command: ["nmcli", "radio", "wifi"]
    stdout: StdioCollector { onStreamFinished: root.wifiOn = String(text).trim() === "enabled" }
  }

  property Process btQuery: Process {
    command: ["sh", "-c", "bluetoothctl show | grep -q 'Powered: yes' && echo yes || echo no"]
    stdout: StdioCollector { onStreamFinished: root.btOn = String(text).trim() === "yes" }
  }

  property Timer settle: Timer {
    interval: 900
    onTriggered: root.refresh()
  }

  property Timer poll: Timer {
    interval: 4000
    repeat: true
    running: root.active
    onTriggered: root.refresh()
  }
}
