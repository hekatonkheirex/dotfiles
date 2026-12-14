import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._WlrLayerShell
import "../config"
import "primitives"

// Bluetooth devices (route "bluetooth"), opened from the quick settings
// Bluetooth tile's chevron like the networks window is from Wi-Fi's. It opens
// under the status button without reserving space. Esc, middle click, a click
// outside (shell.qml's PopupShield) and focus moving away all dismiss it.
PanelWindow {
  id: root

  signal dismissed()
  required property real widgetCenter

  property bool open: false
  visible: root.open || dock.reveal > 0
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: Config.layerNamespace("popup-bluetooth")
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

  anchors.left: true
  anchors.top: true
  margins.left: Config.popupLeft(root.screen ? root.screen.width : implicitWidth, implicitWidth, root.widgetCenter)
  margins.top: Config.dockTop
  implicitWidth: Config.dp(260)
  implicitHeight: panel.implicitHeight + 2 * Config.dp(12) + Config.dockOvershoot
  mask: Region { item: dock.shape }

  // Checking the controller and listing devices only happens while shown.
  onVisibleChanged: if (root.visible) panel.refresh()

  FocusScope {
    anchors.fill: parent
    focus: true
    Keys.onEscapePressed: root.dismissed()

    FocusDismiss {
      target: root
      onDismissed: root.dismissed()
    }

    DockedSurface {
      id: dock
      anchors.fill: parent
      open: root.open

      BtPanel {
        id: panel
        x: Config.dp(12)
        y: Config.dp(12)
        width: parent.width - 2 * Config.dp(12)
      }

      MouseArea {   // middle click dismisses without acting on a control
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton
        onClicked: root.dismissed()
      }
    }
  }
}
