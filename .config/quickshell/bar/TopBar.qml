import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._WlrLayerShell
import "../config"
import "../config/TopBarModel.js" as TopBarModel
import "topbar"

// The shell's only persistent bar. It owns its workspace controls and
// provides the output and popup routing state used by shell.qml.
PanelWindow {
  id: root

  property alias content: content
  property bool surfaceReady: false
  property string openPopup: ""

  function togglePopupByName(name) {
    if (["calendar", "settings", "networks", "quickmenu", "quicksettings", "bluetooth", "launcher"].indexOf(name) < 0) return false
    openPopup = openPopup === name ? "" : name
    return true
  }

  // Focus a running pavucontrol, else start one. The shell service may not
  // export NIRI_SOCKET, so pick the newest socket like shell.niriAction.
  readonly property string pavucontrolCommand:
    "export NIRI_SOCKET=$(ls -t /run/user/$(id -u)/niri.*.sock 2>/dev/null | head -1); "
    + "id=$(niri msg -j windows | jq -r '[.[] | select(.app_id==\"org.pulseaudio.pavucontrol\" or .app_id==\"pavucontrol\")][0].id // empty'); "
    + "if [ -n \"$id\" ]; then niri msg action focus-window --id \"$id\"; else exec pavucontrol; fi"

  signal calendarRequested()
  signal launcherRequested()
  signal quickSettingsRequested()

  anchors {
    left: true
    right: true
    top: true
  }
  implicitHeight: Config.barHeight
  color: "transparent"
  exclusionMode: ExclusionMode.Normal
  exclusiveZone: root.implicitHeight
  WlrLayershell.namespace: Config.layerNamespace("topbar")
  WlrLayershell.layer: WlrLayer.Top

  // Map after the old surface has been released on a hot reload.
  Timer { interval: 0; running: true; onTriggered: root.surfaceReady = true }

  WorkspaceIndicator {
    id: workspaceIndicator
    visible: root.visible
  }

  // Own writer flags: the bar is the only consumer of these services' slow
  // paths while it is visible.
  Binding { target: AudioService; property: "barActive"; value: root.visible }
  Binding { target: CaffeineService; property: "active"; value: root.visible }
  Binding { target: WeatherService; property: "barActive"; value: root.visible }
  Binding { target: NetworkStatusService; property: "active"; value: root.visible }

  SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.visible }

  // Touchpads send many small deltas: one volume step per full 120 notch
  // (TopBarModel.notchSteps).
  property real wheelAccum: 0

  TopBarContent {
    id: content
    anchors.fill: parent
    workspaces: workspaceIndicator.workspaces
    clockText: TopBarModel.clockText(clock.date)
    dateText: TopBarModel.dateText(clock.date)
    weatherGlyph: Settings.weatherEnabled && WeatherService.status === "ok" ? TopBarModel.weatherGlyph(WeatherService.desc) : ""
    weatherTemp: WeatherService.temp
    volume: Math.round(AudioService.volume * 100)
    muted: AudioService.muted
    batteryPct: BatteryService.pct
    charging: BatteryService.charging
    signal: NetworkStatusService.signal
    connected: NetworkStatusService.connected
    vpn: NetworkStatusService.vpn
    ssid: NetworkStatusService.ssid
    caffeine: CaffeineService.on
    trayItems: TrayService.items
    trayAnchorWindow: root

    onWorkspaceActivated: function(idx) { workspaceIndicator.focusWorkspace(idx) }
    onWorkspaceMoveRequested: function(idx) { workspaceIndicator.moveFocusedWindowTo(idx) }
    onWorkspaceStepped: function(direction) { workspaceIndicator.stepWorkspace(direction) }
    onClockClicked: root.calendarRequested()
    onLauncherClicked: root.launcherRequested()
    onClockRightClicked: root.launcherRequested()
    onCaffeineClicked: CaffeineService.toggle()
    onQuickClicked: root.quickSettingsRequested()
    onQuickMiddleClicked: AudioService.toggleMute()
    // One notch steps the volume by Config.volumeStep %.
    onQuickScrolled: function(delta) {
      const r = TopBarModel.notchSteps(root.wheelAccum, delta)
      root.wheelAccum = r.accum
      if (r.steps !== 0) AudioService.setVolume(AudioService.volume + r.steps * Config.volumeStep / 100)
    }
    onQuickRightClicked: Quickshell.execDetached(["sh", "-c", root.pavucontrolCommand])
  }
}
