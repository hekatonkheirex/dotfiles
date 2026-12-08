import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../"
import "../primitives"
import "../../config"

Flickable {
  id: notificationsTab
  property QtObject root: null
  readonly property bool compactLayout: root ? root.compactLayout : false
  anchors.fill: parent
  clip: true
  contentWidth: width
  contentHeight: mainColumn.implicitHeight
  interactive: contentHeight > height
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: SettingsScrollBar { scrollTarget: notificationsTab }

  ColumnLayout {
    id: mainColumn
    width: Math.max(0, notificationsTab.width - Config.settingsScrollbarGutter)
    spacing: Config.spacingLarge

    SettingsPageHeader {
      pageTitle: "Notifications"
      subtitle: "Do Not Disturb, toast position and quiet hours."
    }

    SettingsCard {
      variant: "filled"
      Layout.fillWidth: true
      Layout.preferredHeight: rows.implicitHeight + Config.spacingSmall * 2
      radius: Config.radius
      surfaceColor: Colors.surfaceContainer
      outlineColor: Colors.outlineVariant
      outlineWidth: Config.themeBorderWidth

      ColumnLayout {
        id: rows
        anchors.fill: parent
        anchors.margins: Config.spacingSmall
        spacing: Config.spacingSmall

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          Text {
            Layout.fillWidth: true
            text: "Do Not Disturb"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: 12
          }
          CompactToggle {
            checked: Settings.doNotDisturb
            accessibleName: "Do Not Disturb"
            onToggled: { Settings.doNotDisturb = !Settings.doNotDisturb; Settings.save() }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          Text {
            Layout.fillWidth: true
            text: "Toast position"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: 12
          }
          OptionChip {
            label: "Top right"
            selected: Settings.notificationToastPosition === "top-right"
            onActivated: { Settings.notificationToastPosition = "top-right"; Settings.save() }
          }
          OptionChip {
            label: "Bottom right"
            selected: Settings.notificationToastPosition === "bottom-right"
            onActivated: { Settings.notificationToastPosition = "bottom-right"; Settings.save() }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          Text {
            Layout.fillWidth: true
            text: "Quiet hours"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: 12
          }
          CompactToggle {
            checked: Settings.notificationQuietHoursEnabled
            accessibleName: "Quiet hours"
            onToggled: {
              Settings.notificationQuietHoursEnabled = !Settings.notificationQuietHoursEnabled
              Settings.save()
            }
          }
        }

        TimeStepRow {
          visible: Settings.notificationQuietHoursEnabled
          label: "Starts"
          minutes: Settings.notificationQuietHoursStart
          onPicked: function(value) { Settings.notificationQuietHoursStart = value; Settings.save() }
        }
        TimeStepRow {
          visible: Settings.notificationQuietHoursEnabled
          label: "Ends"
          minutes: Settings.notificationQuietHoursEnd
          onPicked: function(value) { Settings.notificationQuietHoursEnd = value; Settings.save() }
        }
      }
    }
  }
}
