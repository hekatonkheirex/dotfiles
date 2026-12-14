import QtQuick
import Quickshell
import "../config"
import "calendar"

// The calendar popover (route "calendar"), opened under the clock.
PopupBase {
  id: root

  required property real widgetCenter
  surfaceWidth: Math.min(Config.dp(276), root.screen ? root.screen.width : Config.dp(276))
  surfaceHeight: Math.max(1, Math.min(content.implicitHeight, root.screenH - Config.dockTop - Config.spacingSmall))

  margins.left: Config.popupLeft(root.screen ? root.screen.width : root.surfaceWidth, root.surfaceWidth, root.widgetCenter)
  margins.top: Config.dockTop
  docked: true
  surfaceColor: Colors.barSurface
  bg.radius: 0

  CalendarPopupContent {
    id: content
    anchors.fill: parent
    active: root.visible
    onEscaped: root.dismissed()
  }

  // Middle click dismisses without acting on a control.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.MiddleButton
    onClicked: root.dismissed()
  }
}
