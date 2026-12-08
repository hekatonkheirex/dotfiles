// Bluetooth content for the Settings Bluetooth section: power, connected
// devices (disconnect) and a scan with pairing.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "primitives"
import "../config"

Item {
  id: root

  implicitHeight: contentColumn.implicitHeight

  property bool btOn: false
  property bool scanning: false
  property string statusMessage: ""
  property bool statusKnown: false
  property bool unavailable: false

  ListModel {
    id: scanListModel
  }

  function refresh() {
    statusQuery.running = true
    root.statusKnown = false
    root.unavailable = false
    root.statusMessage = "Checking Bluetooth..."
  }

  function setUnavailable(message) {
    root.statusKnown = true
    root.unavailable = true
    root.btOn = false
    root.scanning = false
    root.statusMessage = message
    btListModel.clear()
    scanListModel.clear()
  }

  Process {
    id: statusQuery
    command: ["bluetoothctl", "show"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        var out = text.trim()
        var poweredYes = out.indexOf("Powered: yes") >= 0
        var poweredNo = out.indexOf("Powered: no") >= 0
        if (!poweredYes && !poweredNo) {
          root.setUnavailable("Bluetooth controls unavailable. No controller status was returned.")
          return
        }

        root.statusKnown = true
        root.unavailable = false
        root.statusMessage = ""
        root.btOn = poweredYes
        if (root.btOn) {
          listQuery.running = true
        } else {
          btListModel.clear()
          scanListModel.clear()
        }
      }
    }
    onExited: (exitCode) => {
      if (exitCode !== 0) root.setUnavailable("Bluetooth controls unavailable. bluetoothctl is not responding.")
    }
  }

  Process {
    id: listQuery
    command: ["sh", "-c", "bluetoothctl devices Connected 2>/dev/null | while read -r line; do MAC=$(echo \"$line\" | cut -d' ' -f2); NAME=$(echo \"$line\" | cut -d' ' -f3-); BATT=$(bluetoothctl info \"$MAC\" 2>/dev/null | grep \"Battery Percentage:\" | awk -F '[()]' '{print $2}'); if [ -n \"$BATT\" ]; then echo \"$MAC|||$NAME|||$BATT\"; else echo \"$MAC|||$NAME|||\"; fi; done"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        var out = text.trim()
        btListModel.clear()
        if (out.length > 0) {
          var lines = out.split("\n")
          for (var i = 0; i < lines.length; i++) {
            var parts = lines[i].split("|||")
            if (parts.length >= 2) {
              var macVal = parts[0]
              var nameVal = parts[1]
              var battVal = parts.length > 2 ? parts[2].trim() : ""
              btListModel.append({ mac: macVal, name: nameVal, battery: battVal })
            }
          }
        }
      }
    }
    onExited: (exitCode) => {
      if (exitCode !== 0 && root.statusKnown && !root.unavailable) {
        btListModel.clear()
        root.statusMessage = "Could not read connected Bluetooth devices."
      }
    }
  }

  Process {
    id: scanProcess
    command: ["sh", "-c", "timeout 8 bluetoothctl scan on >/dev/null 2>&1; bluetoothctl devices 2>/dev/null"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        root.scanning = false
        scanListModel.clear()
        var lines = text.trim().split("\n")
        var seen = {}
        for (var i = 0; i < lines.length; i++) {
          var parts = lines[i].trim().split(" ")
          if (parts.length < 3 || parts[0] !== "Device") continue
          var mac = parts[1]
          if (seen[mac]) continue
          seen[mac] = true
          scanListModel.append({ mac: mac, name: parts.slice(2).join(" ") })
        }
        root.statusMessage = scanListModel.count > 0
          ? "Found " + scanListModel.count + " nearby device(s)."
          : "No nearby Bluetooth devices found."
      }
    }
    onExited: (exitCode) => {
      root.scanning = false
      if (exitCode !== 0 && root.statusKnown && !root.unavailable) root.statusMessage = "Bluetooth scan failed."
    }
  }

  Process {
    id: pairProcess
    running: false
    onExited: (exitCode) => {
      root.statusMessage = exitCode === 0 ? "Pairing completed." : "Pairing failed. Check the device and try again."
      refreshTimer.start()
    }
  }

  Timer {
    id: refreshTimer
    interval: 1000
    repeat: false
    onTriggered: statusQuery.running = true
  }

  function scanDevices() {
    if (!root.btOn || root.scanning) return
    root.scanning = true
    root.statusMessage = "Scanning for Bluetooth devices..."
    scanProcess.running = false
    scanProcess.running = true
  }

  function pairDevice(mac) {
    if (!mac || pairProcess.running) return
    root.statusMessage = "Pairing with " + mac + "..."
    pairProcess.command = ["bluetoothctl", "pair", mac]
    pairProcess.running = true
  }

  ListModel { id: btListModel }

  Column {
    id: contentColumn
    width: parent.width
    spacing: Config.spacingSmall

    RowLayout {
      width: parent.width
      spacing: Config.spacingSmall

      Text {
        Layout.fillWidth: true
        text: "Bluetooth"
        color: Colors.fgSurface
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: 12
        font.capitalization: Font.AllUppercase
        font.letterSpacing: Config.typeMonoTracking
      }
      OptionChip {
        visible: root.btOn
        label: root.scanning ? "Scanning…" : "Scan"
        enabled: !root.scanning
        onActivated: root.scanDevices()
      }
      CompactToggle {
        checked: root.btOn
        enabled: root.statusKnown && !root.unavailable
        accessibleName: "Bluetooth enabled"
        onToggled: {
          var newState = !root.btOn
          Quickshell.execDetached(["bluetoothctl", "power", newState ? "on" : "off"])
          root.btOn = newState
          refreshTimer.start()
        }
      }
    }

    Text {
      width: parent.width
      visible: !root.statusKnown || root.unavailable || !root.btOn
      text: !root.statusKnown ? "Checking…"
        : root.unavailable ? "Bluetooth unavailable"
        : "Turned off"
      color: root.unavailable ? Colors.error : Colors.fgSurfaceVariant
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.readableSize(11)
    }

    Repeater {
      model: root.btOn ? btListModel : null
      delegate: RowLayout {
        required property string name
        required property string mac
        required property string battery
        width: contentColumn.width
        spacing: Config.spacingSmall

        Text {
          Layout.fillWidth: true
          text: name
          elide: Text.ElideRight
          color: Colors.fgSurface
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: 12
        }
        Text {
          visible: battery !== ""
          text: battery + "%"
          color: parseInt(battery) <= 20 ? Colors.error : Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: Config.readableSize(11)
        }
        OptionChip {
          label: "Disconnect"
          onActivated: {
            Quickshell.execDetached(["bluetoothctl", "disconnect", mac])
            refreshTimer.start()
          }
        }
      }
    }

    Text {
      width: parent.width
      visible: root.btOn && btListModel.count === 0 && !listQuery.running
      text: "No connected devices"
      color: Colors.fgSurfaceVariant
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.readableSize(11)
    }

    Repeater {
      model: root.btOn ? scanListModel : null
      delegate: RowLayout {
        required property string name
        required property string mac
        width: contentColumn.width
        spacing: Config.spacingSmall

        Text {
          Layout.fillWidth: true
          text: name
          elide: Text.ElideRight
          color: Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: 12
        }
        OptionChip {
          label: "Pair"
          onActivated: root.pairDevice(mac)
        }
      }
    }

    Text {
      width: parent.width
      visible: root.statusMessage !== "" && root.statusKnown && !root.unavailable
      text: root.statusMessage
      color: Colors.fgSurfaceVariant
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.readableSize(11)
      wrapMode: Text.Wrap
    }
  }
}
