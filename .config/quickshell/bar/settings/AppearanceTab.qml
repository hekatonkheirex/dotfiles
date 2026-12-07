import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../"
import "../primitives"
import "../../config"
import "../../config/PaletteCatalog.js" as PaletteCatalog

Flickable {
  id: appearanceTab
  property QtObject root: null
  readonly property bool compactLayout: root ? root.compactLayout : false
  anchors.fill: parent
  clip: true
  contentWidth: width
  contentHeight: mainColumn.implicitHeight
  interactive: contentHeight > height
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: SettingsScrollBar { scrollTarget: appearanceTab }

  property bool paletteSyncPending: false

  function normalizeFixedPaletteSelection() {
    if (Settings.colorSource !== "fixed" || Settings.colorPalette !== "material3") return
    Settings.colorPalette = "catppuccin"
    Settings.colorVariant = "auto"
    Settings.save()
  }

  Component.onCompleted: appearanceTab.normalizeFixedPaletteSelection()

  function themeModeName() {
    return Settings.themePreference === 1 ? "light"
      : (Settings.themePreference === 2 ? "dark" : "auto")
  }

  function requestPaletteSync() {
    if (Settings.colorSource === "fixed") {
      appearanceTab.paletteSyncPending = true
      if (!Colors.writeFixedMatugenPalette()) appearanceTab.paletteSyncPending = false
      return
    }
    appearanceTab.startPaletteSync()
  }

  function startPaletteSync() {
    appearanceTab.paletteSyncPending = false
    // Colors owns the process so it outlives this tab (the panel's Loader
    // destroys the tab when the panel closes).
    Colors.runPaletteSync(appearanceTab.themeModeName())
  }

  Connections {
    target: Colors

    function onFixedPaletteSaved() {
      if (appearanceTab.paletteSyncPending) appearanceTab.startPaletteSync()
    }

    function onFixedPaletteSaveFailed(error) {
      appearanceTab.paletteSyncPending = false
    }
  }

  Connections {
    target: Settings
    function onColorSourceChanged() { appearanceTab.normalizeFixedPaletteSelection() }
    function onColorPaletteChanged() { appearanceTab.normalizeFixedPaletteSelection() }
  }

  ColumnLayout {
    id: mainColumn
    width: Math.max(0, appearanceTab.width - Config.settingsScrollbarGutter)
    spacing: Config.spacingLarge

    SettingsPageHeader {
      pageTitle: "Appearance"
      subtitle: "Wallpaper and colors."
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
            Layout.preferredWidth: 72
            text: "Wallpaper"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
          }
          OptionChip {
            label: "Choose"
            filled: true
            onActivated: Quickshell.execDetached(["qs", "ipc", "call", "shell", "wallpapers"])
          }
          OptionChip {
            label: "Random"
            onActivated: Quickshell.execDetached(["qs", "ipc", "call", "shell", "randomWallpaper"])
          }
          Item { Layout.fillWidth: true }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          Text {
            Layout.preferredWidth: 72
            text: "Mode"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
          }
          Repeater {
            model: [{ value: 0, label: "Auto" }, { value: 1, label: "Light" }, { value: 2, label: "Dark" }]
            OptionChip {
              required property var modelData
              label: modelData.label
              selected: Settings.themePreference === modelData.value
              onActivated: { Settings.themePreference = modelData.value; Settings.save() }
            }
          }
          Item { Layout.fillWidth: true }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          Text {
            Layout.preferredWidth: 72
            text: "Colors"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
          }
          Repeater {
            model: PaletteCatalog.sourceOptions()
            OptionChip {
              required property var modelData
              label: modelData.label
              selected: Settings.colorSource === modelData.value
              onActivated: {
                Settings.colorSource = modelData.value
                if (modelData.value === "fixed" && Settings.colorPalette === "material3") {
                  Settings.colorPalette = "catppuccin"
                  Settings.colorVariant = "auto"
                }
                Settings.save()
                appearanceTab.requestPaletteSync()
              }
            }
          }
          Item { Layout.fillWidth: true }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Config.spacingSmall
          visible: Colors.fixedPaletteActive
          Text {
            Layout.preferredWidth: 72
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 4
            text: "Palette"
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.pixelSize: 12
            font.weight: Font.Bold
          }
          Flow {
            Layout.fillWidth: true
            spacing: Config.spacingCompact
            Repeater {
              model: PaletteCatalog.fixedFamilyOptions()
              OptionChip {
                required property var modelData
                label: modelData.label
                selected: Settings.colorPalette === modelData.value
                onActivated: {
                  Settings.colorPalette = modelData.value
                  Settings.colorVariant = "auto"
                  Settings.save()
                  appearanceTab.requestPaletteSync()
                }
              }
            }
          }
        }
      }
    }
  }
}
