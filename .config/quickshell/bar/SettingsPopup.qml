import QtQuick
import Quickshell
import "../config"
import "settings"

// One settings panel with every section on a scrolling page, reached by its existing shortcut and launcher action.
PopupBase {
  id: root

  surfaceWidth: Math.min(860, root.screen ? root.screen.width : 860)
  surfaceHeight: Math.max(1, Math.min(680, root.screenH - Config.popupTop - Config.spacingSmall))
  entryOriginX: root.surfaceWidth / 2

  readonly property int currentSection: content.currentSection
  readonly property int sectionCount: content.sectionCount
  function showSection(n, instant) { content.showSection(n, instant) }

  margins.left: Math.max(0, Math.round(((root.screen ? root.screen.width : root.surfaceWidth) - root.surfaceWidth) / 2))
  margins.top: Config.popupTop + Math.max(0, Math.round((root.screenH - Config.popupTop - root.surfaceHeight) / 2))
  surfaceColor: Colors.panelSurface

  SettingsPopupContent {
    id: content
    anchors.fill: parent
    active: root.visible
    onEscaped: root.dismissed()
  }

  // Middle click on the surface hides it.
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.MiddleButton
    onClicked: root.dismissed()
  }
}
