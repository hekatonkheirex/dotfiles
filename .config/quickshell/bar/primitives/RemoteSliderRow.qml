// bar/primitives/RemoteSliderRow.qml
// Label + a flat draggable bar backed by a niri_config CLI field, for a bounded
// numeric range. `min`/`max` define the slider's real-value range;
// `unit` is cosmetic display text (e.g. "px", "ms", "%").
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../config"

RowLayout {
  id: root

  property string cliFile: ""
  property string cliField: ""
  property var extraArgs: []
  property string label: ""
  property bool live: true
  property real min: 0
  property real max: 100
  property real value: min
  property bool hasValue: false
  property string unit: ""
  property int decimals: 0
  signal writeFailed(string message)

  Layout.fillWidth: true
  spacing: Config.spacingSmall

  Text {
    text: root.label
    color: Colors.fgSurface
    font.family: Config.monoFontFamily
    font.pixelSize: 12
    font.features: Config.monoFontFeatures
    Layout.preferredWidth: 72
  }

  Item {   // press or drag sets the value; the bar writes it on release
    id: track
    Layout.fillWidth: true
    Layout.preferredHeight: 20
    readonly property real fraction: root.max > root.min ? (root.value - root.min) / (root.max - root.min) : 0
    opacity: writeProc.running ? 0.5 : 1
    Accessible.role: Accessible.Slider
    Accessible.name: root.label

    Rectangle {
      anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
      height: 4
      color: Colors.surfaceContainerHighest
      Rectangle {
        width: parent.width * track.fraction
        height: parent.height
        color: root.hasValue ? Colors.primary : Colors.outline
      }
    }
    Rectangle {
      x: Math.max(0, Math.min(parent.width - width, parent.width * track.fraction - width / 2))
      anchors.verticalCenter: parent.verticalCenter
      width: 4
      height: 12
      color: bar.pressed ? Colors.primary : Colors.fgSurface
    }
    MouseArea {
      id: bar
      anchors.fill: parent
      enabled: !writeProc.running
      preventStealing: true
      cursorShape: Qt.PointingHandCursor
      function setFrom(m) {
        var f = Math.max(0, Math.min(1, m.x / width))
        var step = Math.pow(10, -root.decimals)
        root.hasValue = true
        root.value = Math.round((root.min + f * (root.max - root.min)) / step) * step
      }
      onPressed: function(m) { setFrom(m) }
      onPositionChanged: function(m) { if (pressed) setFrom(m) }
      onReleased: root.commit()
    }
  }

  Text {
    Layout.preferredWidth: 52
    horizontalAlignment: Text.AlignRight
    text: !root.hasValue ? "default"
      : (root.decimals > 0 ? root.value.toFixed(root.decimals) + root.unit : Math.round(root.value) + root.unit)
    color: Colors.fgSurfaceVariant
    font.family: Config.monoFontFamily
    font.pixelSize: Config.readableSize(11)
    font.features: Config.monoFontFeatures
  }

  Process {
    id: readProc
    running: false
    workingDirectory: Quickshell.env("HOME") + "/.config/quickshell"
    stdout: StdioCollector {
      onStreamFinished: {
        var raw = text.trim()
        if (raw === "unset") {
          root.hasValue = false
          return
        }
        var v = parseFloat(raw)
        if (!isNaN(v)) {
          root.hasValue = true
          root.value = Math.max(root.min, Math.min(root.max, v))
        }
      }
    }
    stderr: StdioCollector { id: readError }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) root.writeFailed(root.processError(readError.text, exitCode))
    }
  }

  Process {
    id: writeProc
    running: false
    workingDirectory: Quickshell.env("HOME") + "/.config/quickshell"
    stderr: StdioCollector { id: writeError }
    onExited: (exitCode, exitStatus) => {
      if (exitCode !== 0) {
        root.reload()
        root.writeFailed(root.processError(writeError.text, exitCode))
      }
    }
  }

  function processError(raw, exitCode) {
    var message = (raw || "").trim()
    return message !== "" ? message : "Niri config command failed (exit " + exitCode + ")"
  }

  function reload() {
    if (!root.live) return
    readProc.command = ["python3", "-m", "scripts.niri_config", root.cliFile, "read", root.cliField].concat(root.extraArgs)
    readProc.running = false
    readProc.running = true
  }

  function commit() {
    if (!root.live || writeProc.running) return
    readProc.running = false
    var formatted = root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value))
    writeProc.command = ["python3", "-m", "scripts.niri_config", root.cliFile, "write", root.cliField, formatted].concat(root.extraArgs)
    writeProc.running = false
    writeProc.running = true
  }

  onLiveChanged: if (root.live) root.reload()
  Component.onCompleted: if (root.live) root.reload()
}
