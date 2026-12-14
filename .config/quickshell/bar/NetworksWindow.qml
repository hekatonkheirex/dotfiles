import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._WlrLayerShell
import "networks"
import "primitives"
import "../config"
import "../config/NetworkList.js" as NetworkList

// The networks window (route "networks") opens below the right side of the
// bar without reserving space. Dismiss paths: Esc and
// middle click (NetworksContent), click outside (shell.qml's PopupShield),
// focus moving to another window (FocusDismiss), the bar button again.
// The services run only while it is shown.
PanelWindow {
  id: root

  signal dismissed()
  required property real widgetCenter

  // IPC forgetPrompt sets this before opening; the hide reset clears it.
  property alias forgetFor: content.forgetFor

  property bool open: false
  visible: root.open || dock.reveal > 0
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  // Match the existing popup no-blur rule, including the transparent corners.
  WlrLayershell.namespace: Config.layerNamespace("popup-networks")
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  anchors.left: true
  anchors.top: true
  margins.left: Config.popupLeft(root.screen ? root.screen.width : implicitWidth, implicitWidth, root.widgetCenter)
  margins.top: Config.dockTop
  implicitWidth: Config.dp(300)
  implicitHeight: content.implicitHeight + Config.dockOvershoot
  mask: Region { item: dock.shape }

  Binding { target: NetworkListService; property: "active"; value: root.visible }
  Binding { target: NetworkTrafficService; property: "active"; value: root.visible }

  onVisibleChanged: {
    if (visible) { content.forceActiveFocus(); return }
    // A reopen starts clean; hiding the passphrase row also clears its text.
    content.passphraseFor = ""
    content.forgetFor = ""
  }

  FocusScope {
    anchors.fill: parent
    focus: true

    FocusDismiss {
      target: root
      onDismissed: root.dismissed()
    }

    DockedSurface {
      id: dock
      anchors.fill: parent
      open: root.open

      NetworksContent {
        id: content
        anchors.fill: parent
        networksModel: NetworkListService.networks
        scanning: NetworkListService.scanning
        pingText: NetworkListService.pingText
        vpnOn: NetworkStatusService.datasystemsVpn
        vpnBusy: NetworkStatusService.vpnBusy
        downText: NetworkList.formatRate(NetworkTrafficService.netDown)
        upText: NetworkList.formatRate(NetworkTrafficService.netUp)
        onConnectRequested: function(name, password) { NetworkListService.connect(name, password) }
        onDisconnectRequested: NetworkListService.disconnect()
        onForgetConfirmed: function(name) { NetworkListService.forget(name) }
        onScanRequested: NetworkListService.scan()
        onSpeedtestRequested: NetworkListService.speedtest()
        onPingRequested: NetworkListService.ping()
        onVpnRequested: NetworkListService.toggleVpn()
        onDismissRequested: root.dismissed()
      }
    }
  }
}
