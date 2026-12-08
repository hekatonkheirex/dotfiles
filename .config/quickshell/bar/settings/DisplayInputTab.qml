// bar/settings/DisplayInputTab.qml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../primitives"
import "../../config"

Flickable {
  id: displayInputTab
  property QtObject root: null
  readonly property bool compactLayout: root ? root.compactLayout : false
  // The rows read their values only while the panel is open.
  readonly property bool rowsLive: displayInputTab.visible && displayInputTab.root && displayInputTab.root.visible
  anchors.fill: parent
  clip: true
  contentWidth: width
  contentHeight: mainColumn.implicitHeight
  interactive: contentHeight > height
  boundsBehavior: Flickable.StopAtBounds
  ScrollBar.vertical: SettingsScrollBar { scrollTarget: displayInputTab }

  property string statusMessage: ""
  property bool outputsLoaded: false

  function onFieldFailed(message) {
    displayInputTab.statusMessage = message
  }

  Process {
    id: listOutputsProc
    command: ["niri", "msg", "-j", "outputs"]
    running: displayInputTab.rowsLive && Config.isNiri
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var names = Object.keys(JSON.parse(text))
          names.sort()
          outputsRepeater.model = names
        } catch (e) {
          outputsRepeater.model = []
        }
        displayInputTab.outputsLoaded = true
      }
    }
  }

  ColumnLayout {
    id: mainColumn
    width: Math.max(0, displayInputTab.width - Config.settingsScrollbarGutter)
    spacing: Config.spacingLarge

    SettingsPageHeader {
      pageTitle: "Display & Input"
      subtitle: "Resolution, scale and the touchpad."
    }

    SettingsCard {
      visible: Config.isNiri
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

        Repeater {
          id: outputsRepeater
          model: []

          delegate: ColumnLayout {
            required property string modelData
            Layout.fillWidth: true
            spacing: Config.spacingSmall

            Text {
              text: modelData
              color: Colors.fgSurface
              font.family: Config.monoFontFamily
              font.features: Config.monoFontFeatures
              font.pixelSize: 12
            }
            RemoteTextRow {
              live: displayInputTab.rowsLive
              cliFile: "outputs"; cliField: "mode"; extraArgs: [modelData]
              label: "Mode"
              onWriteFailed: displayInputTab.onFieldFailed(message)
            }
            RemoteSliderRow {
              live: displayInputTab.rowsLive
              cliFile: "outputs"; cliField: "scale"; extraArgs: [modelData]
              label: "Scale"; min: 0.5; max: 3.0; decimals: 2
              onWriteFailed: displayInputTab.onFieldFailed(message)
            }
          }
        }

        Text {
          visible: displayInputTab.outputsLoaded && outputsRepeater.count === 0
          text: "No displays detected"
          color: Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: Config.readableSize(11)
        }

        Rectangle {   // rule between displays and the touchpad
          Layout.fillWidth: true
          Layout.preferredHeight: 1
          color: Colors.outlineVariant
        }

        Text {
          text: "Touchpad"
          color: Colors.fgSurface
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: 12
          font.capitalization: Font.AllUppercase
          font.letterSpacing: Config.typeMonoTracking
        }
        RemoteSwitchRow {
          live: displayInputTab.rowsLive
          cliFile: "inputs"; cliField: "touchpad-tap"
          title: "Tap to click"
          onWriteFailed: displayInputTab.onFieldFailed(message)
        }
        RemoteSwitchRow {
          live: displayInputTab.rowsLive
          cliFile: "inputs"; cliField: "touchpad-natural-scroll"
          title: "Natural scrolling"
          onWriteFailed: displayInputTab.onFieldFailed(message)
        }

        Text {
          visible: displayInputTab.statusMessage !== ""
          Layout.fillWidth: true
          text: displayInputTab.statusMessage
          color: Colors.error
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: Config.readableSize(11)
          wrapMode: Text.WordWrap
        }
      }
    }

    SettingsCard {
      visible: Config.isMango
      variant: "filled"
      Layout.fillWidth: true
      Layout.preferredHeight: mangoNote.implicitHeight + Config.spacingMedium * 2
      radius: Config.radius
      surfaceColor: Colors.surfaceContainer
      outlineColor: Colors.outlineVariant
      outlineWidth: Config.themeBorderWidth

      Text {
        id: mangoNote
        anchors.fill: parent
        anchors.margins: Config.spacingMedium
        text: "Mango display and input settings are managed in ~/.config/mango/*.conf. Reload with Mod + Shift + Alt + R after an edit."
        color: Colors.fgSurfaceVariant
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        lineHeight: 1.5
        lineHeightMode: Text.ProportionalHeight
        font.pixelSize: Config.readableSize(11)
        wrapMode: Text.WordWrap
      }
    }
  }
}
