import QtQuick
import "../../config"
import ".."

// The whole bar surface without a window (the render check loads it directly).
Item {
  id: root

  property var workspaces: []
  property string clockText: "00:00"
  property string dateText: "Jan 01"
  property string weatherGlyph: ""  // condition icon; empty hides the weather
  property string weatherTemp: ""
  property real volume: 0
  property bool muted: false
  property real batteryPct: -1
  property bool charging: false
  property int signal: 0
  property bool connected: false
  property bool vpn: false
  property bool caffeine: false     // idle timers paused
  property string ssid: ""
  property var trayItems: []
  property var trayAnchorWindow: null
  property string forceHover: ""

  signal workspaceActivated(int idx)
  signal workspaceMoveRequested(int idx)
  signal workspaceStepped(int direction)

  signal launcherClicked()
  signal clockClicked()
  signal clockRightClicked()
  signal caffeineClicked()
  signal quickClicked()
  signal quickRightClicked()
  signal quickMiddleClicked()
  signal quickScrolled(int delta)

  function widgetCenter(name) {
    if (name === "clock") return clockButton.x + clockButton.width / 2
    if (name === "caffeine") return right.x + caffeineButton.x + caffeineButton.width / 2
    return right.x + quickButton.x + quickButton.width / 2
  }

  // The clock is centered; the workspaces end at its edge or the right cluster, whichever is first.
  readonly property real freeRight: Math.min(right.x, clockButton.x)

  // Network name (long ones cut at 20 characters), then the vpn state.
  readonly property string networkLabel: {
    const name = !root.connected ? "" : root.ssid.length > 20 ? root.ssid.slice(0, 19) + "…" : root.ssid
    return root.vpn ? (name !== "" ? name + " · vpn" : "vpn") : name
  }

  implicitHeight: Config.barHeight

  Rectangle {
    anchors.fill: parent
    color: Colors.barSurface
  }

  BarButton {
    id: launcherButton
    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
    accessibleName: "Launcher"
    symbol: "\uf002"
    ink: Colors.barText
    forceHover: root.forceHover === "launcher"
    onClicked: root.launcherClicked()
  }

  TagStripBlocks {
    id: tags
    anchors { left: launcherButton.right; leftMargin: 4; verticalCenter: parent.verticalCenter }
    width: Math.min(implicitWidth, Math.max(0, freeRight - x - 8))
    height: parent.height
    visible: width > 0
    workspaces: root.workspaces
    onActivated: function(idx) { root.workspaceActivated(idx) }
    onMoveRequested: function(idx) { root.workspaceMoveRequested(idx) }
    onStepped: function(direction) { root.workspaceStepped(direction) }
  }

  Row {
    id: right
    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }

    BarButton {
      id: caffeineButton
      accessibleName: root.caffeine ? "Caffeine on; click to resume the idle timers" : "Caffeine off; click to pause the idle timers"
      symbol: "\uf0f4"
      ink: root.caffeine ? Colors.barText : Colors.barMuted
      forceHover: root.forceHover === "caffeine"
      onClicked: root.caffeineClicked()
    }
    TrayIcons {
      trayItems: root.trayItems
      anchorWindow: root.trayAnchorWindow
      visible: root.trayItems.length > 0
    }
    BarButton {
      id: quickButton
      readonly property var wifi: ["\udb82\udd2e", "\udb82\udd1f", "\udb82\udd22", "\udb82\udd25", "\udb82\udd28"]
      accessibleName: "Quick settings; scroll for volume, middle click to mute, right click for mixer"
      symbol: wifi[root.connected ? root.signal : 0]
      value: root.networkLabel
      ink: root.connected ? Colors.barText : Colors.barMuted
      forceHover: root.forceHover === "quick"
      onClicked: root.quickClicked()
      onRightClicked: root.quickRightClicked()
      onMiddleClicked: root.quickMiddleClicked()
      onWheel: function(delta) { root.quickScrolled(delta) }

      Row {
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 8
        spacing: 4
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: root.muted ? "\uf026" : "\uf028"
          color: root.muted ? Colors.barMuted : Colors.barText
          font.family: IconFonts.glyphFamily
          font.pixelSize: 15
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: root.muted ? "muted" : root.volume + "%"
          color: root.muted ? Colors.barMuted : Colors.barText
          font.family: Config.monoFontFamily
          font.pixelSize: 12
        }
      }
      Row {
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 8
        spacing: 4
        visible: root.batteryPct >= 0
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: root.charging ? "\uf0e7" : "\uf240"
          color: root.batteryPct <= 20 && !root.charging ? Colors.error : Colors.barText
          font.family: IconFonts.glyphFamily
          font.pixelSize: 15
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: Math.round(root.batteryPct) + "%"
          color: root.batteryPct <= 20 && !root.charging ? Colors.error : Colors.barText
          font.family: Config.monoFontFamily
          font.pixelSize: 12
        }
      }
    }
  }

  BarButton {
    id: clockButton
    anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
    accessibleName: "Clock and calendar; right click to open launcher"
    symbol: ""
    value: root.dateText + ", " + root.clockText
    forceHover: root.forceHover === "clock"
    onClicked: root.clockClicked()
    onRightClicked: root.clockRightClicked()

    Text {
      anchors.verticalCenter: parent.verticalCenter
      anchors.verticalCenterOffset: -1
      visible: root.weatherGlyph !== ""
      text: root.weatherGlyph
      color: clockButton.ink
      font.family: IconFonts.glyphFamily
      font.pixelSize: 18
      verticalAlignment: Text.AlignVCenter
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.weatherGlyph !== ""
      text: root.weatherTemp
      color: clockButton.ink
      font.family: Config.monoFontFamily
      font.pixelSize: 12
    }
  }

  Rectangle {
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    height: 1
    color: Colors.barRule
  }
}
