import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../"
import "../primitives"
import "../../config"

Flickable {
  id: lockPowerTab
  property QtObject root: null
  readonly property bool compactLayout: root ? root.compactLayout : false
  readonly property var lockTimeoutOptions: [0, 60, 120, 180, 300, 600, 900, 1800, 3600]
  readonly property var suspendTimeoutOptions: [0, 300, 600, 900, 1200, 1800, 3600, 7200]
  anchors.fill: parent
  clip: true
  contentWidth: width
  contentHeight: mainColumn.implicitHeight
  interactive: contentHeight > height
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: SettingsScrollBar { scrollTarget: lockPowerTab }

  function applyIdleSettings() {
    Settings.save()
    idleSettingsApplyTimer.restart()
  }

  Timer {
    id: idleSettingsApplyTimer
    interval: 150
    repeat: false
    onTriggered: Quickshell.execDetached([
      Quickshell.env("HOME") + "/.config/quickshell/scripts/idle.sh",
      "restart"
    ])
  }

  ColumnLayout {
    id: mainColumn
    width: Math.max(0, lockPowerTab.width - Config.settingsScrollbarGutter)
    spacing: Config.spacingLarge

    SettingsPageHeader {
      pageTitle: "Lock & Power"
      subtitle: "Idle timers and the power profile."
    }

    SettingsCard {
      variant: "filled"
      Layout.fillWidth: true
      Layout.preferredHeight: idleCol.implicitHeight + Config.spacingSmall * 2
      radius: Config.radius
      surfaceColor: Colors.surfaceContainer
      outlineColor: Colors.outlineVariant
      outlineWidth: Config.themeBorderWidth

      ColumnLayout {
        id: idleCol
        anchors.fill: parent
        anchors.margins: Config.spacingSmall
        spacing: Config.spacingSmall

        TimeoutRow {
          label: "Lock after"
          options: lockPowerTab.lockTimeoutOptions
          seconds: Settings.idleLockTimeoutSeconds
          onPicked: function(value) {
            Settings.idleLockTimeoutSeconds = value
            lockPowerTab.applyIdleSettings()
          }
        }

        TimeoutRow {
          label: "Suspend after"
          options: lockPowerTab.suspendTimeoutOptions
          seconds: Settings.idleSuspendTimeoutSeconds
          onPicked: function(value) {
            Settings.idleSuspendTimeoutSeconds = value
            lockPowerTab.applyIdleSettings()
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall

          Text {
            Layout.fillWidth: true
            text: "Caffeine (pause the idle timers)"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: 12
            elide: Text.ElideRight
          }
          CompactToggle {
            checked: CaffeineService.on
            accessibleName: "Caffeine mode"
            onToggled: CaffeineService.toggle()
          }
        }
      }
    }

    PowerProfileCard {
      compactLayout: lockPowerTab.compactLayout
      active: lockPowerTab.visible
    }
  }
}
