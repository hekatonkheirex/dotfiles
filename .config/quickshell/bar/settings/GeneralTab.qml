import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../"
import "../primitives"
import "../../config"

Flickable {
  id: generalTab
  property QtObject root: null
  readonly property bool compactLayout: root ? root.compactLayout : false

  anchors.fill: parent
  clip: true
  contentWidth: width
  contentHeight: mainColumn.implicitHeight
  interactive: contentHeight > height
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: SettingsScrollBar { scrollTarget: generalTab }

  function saveWeatherLocation() {
    var value = weatherLocationField.input.text.trim()
    if (Settings.weatherLocation !== value) {
      Settings.weatherLocation = value
      Settings.save()
    }
  }

  ColumnLayout {
    id: mainColumn
    width: Math.max(0, generalTab.width - Config.settingsScrollbarGutter)
    spacing: Config.spacingLarge

    SettingsPageHeader {
      pageTitle: "General"
      subtitle: "Weather."
    }

    // Weather: on/off, the location and the IP fallback in one compact card.
    SettingsCard {
      variant: "filled"
      Layout.fillWidth: true
      Layout.preferredHeight: weatherCol.implicitHeight + Config.spacingSmall * 2
      radius: Config.radius
      surfaceColor: Colors.surfaceContainer
      outlineColor: Colors.outlineVariant
      outlineWidth: Config.themeBorderWidth

      ColumnLayout {
        id: weatherCol
        anchors.fill: parent
        anchors.margins: Config.spacingSmall
        spacing: Config.spacingCompact

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall

          Text {
            Layout.fillWidth: true
            text: "Weather"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: 12
            font.capitalization: Font.AllUppercase
            font.letterSpacing: Config.typeMonoTracking
          }
          CompactToggle {
            checked: Settings.weatherEnabled
            accessibleName: "Weather"
            onToggled: { Settings.weatherEnabled = !Settings.weatherEnabled; Settings.save() }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          enabled: Settings.weatherEnabled
          opacity: enabled ? 1 : 0.45

          TextFieldControl {
            id: weatherLocationField
            compact: true
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredHeight: Config.compactControlHeight
            placeholder: "City or town (e.g. Asunción)"
            accessibleName: "Manual weather location"
            accessibleDescription: "City or town used for the weather lookup. Leave blank to use IP geolocation only when enabled."
            Component.onCompleted: input.text = Settings.weatherLocation
            onAccepted: generalTab.saveWeatherLocation()

            Connections {
              target: weatherLocationField.input
              function onActiveFocusChanged() {
                if (!weatherLocationField.input.activeFocus) generalTab.saveWeatherLocation()
              }
            }
          }

          OptionChip {
            label: "Apply"
            filled: true
            onActivated: generalTab.saveWeatherLocation()
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          enabled: Settings.weatherEnabled
          opacity: enabled ? 1 : 0.45

          Text {
            Layout.fillWidth: true
            text: "Use IP location when the field is blank"
            color: Colors.fgSurfaceVariant
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: Config.readableSize(11)
            elide: Text.ElideRight
          }
          CompactToggle {
            checked: Settings.weatherAllowIpGeolocation
            accessibleName: "Use IP geolocation"
            onToggled: {
              Settings.weatherAllowIpGeolocation = !Settings.weatherAllowIpGeolocation
              Settings.save()
            }
          }
        }
      }
    }
  }
}
