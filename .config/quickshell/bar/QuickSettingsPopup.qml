import QtQuick
import Quickshell
import "../config"
import "quicksettings"

// The quick settings panel under the bar's status button: levels, radios and
// shortcuts in one place. Services run only while it is shown.
PopupBase {
  id: root

  required property real widgetCenter
  property string mixerCommand: ""

  signal settingsRequested()
  signal lockRequested()
  signal powerRequested()
  signal networksRequested()
  signal bluetoothRequested()

  surfaceWidth: Math.min(Config.dp(276), root.screen ? root.screen.width : Config.dp(276))
  surfaceHeight: Math.max(1, Math.min(content.implicitHeight, root.screenH - Config.dockTop - Config.spacingSmall))
  margins.left: Config.popupLeft(root.screen ? root.screen.width : root.surfaceWidth, root.surfaceWidth, root.widgetCenter)
  margins.top: Config.dockTop
  docked: true
  surfaceColor: Colors.barSurface

  Binding { target: AudioService; property: "popupActive"; value: root.visible }
  Binding { target: BrightnessService; property: "popupActive"; value: root.visible }
  Binding { target: QuickSettingsService; property: "active"; value: root.visible }

  QuickSettingsContent {
    id: content
    anchors.fill: parent
    active: root.visible
    batteryPct: BatteryService.pct
    charging: BatteryService.charging
    volume: AudioService.volume
    muted: AudioService.muted
    micVolume: AudioService.micVolume
    micMuted: AudioService.micMuted
    brightness: BrightnessService.initialized ? BrightnessService.pct : -1
    wifiOn: QuickSettingsService.wifiOn
    ssid: NetworkStatusService.ssid
    vpnOn: NetworkStatusService.datasystemsVpn
    vpnBusy: NetworkStatusService.vpnBusy
    btOn: QuickSettingsService.btOn
    airplane: QuickSettingsService.airplane
    darkStyle: Colors.darkMode
    dnd: Settings.doNotDisturb

    onEscaped: root.dismissed()
    onSettingsRequested: root.settingsRequested()
    onLockRequested: root.lockRequested()
    onPowerRequested: root.powerRequested()
    onNetworksRequested: root.networksRequested()
    onBluetoothRequested: root.bluetoothRequested()
    onVolumeMoved: function(v) { AudioService.setVolume(v) }
    onMuteToggled: AudioService.toggleMute()
    onMixerRequested: {
      Quickshell.execDetached(["sh", "-c", root.mixerCommand])
      root.dismissed()
    }
    onMicMoved: function(v) { AudioService.setMicVolume(v) }
    onMicMuteToggled: AudioService.toggleMicMute()
    onBrightnessMoved: function(v) { BrightnessService.setBrightness(v) }
    onWifiToggled: QuickSettingsService.toggleWifi()
    onVpnToggled: NetworkListService.toggleVpn()
    onBluetoothToggled: QuickSettingsService.toggleBluetooth()
    onAirplaneToggled: QuickSettingsService.toggleAirplane()
    onDarkToggled: {
      Settings.themePreference = Colors.darkMode ? 1 : 2
      Settings.save()
    }
    onDndToggled: {
      Settings.doNotDisturb = !Settings.doNotDisturb
      Settings.save()
    }
  }

  // Middle click dismisses without acting on a control.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.MiddleButton
    onClicked: root.dismissed()
  }
}
