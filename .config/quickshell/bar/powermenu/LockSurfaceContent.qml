import QtQuick
import Quickshell
import "../../config"
import "../../config/TopBarModel.js" as TopBarModel

// The lock surface hosts the masked prompt, the time and date above it and a
// status line (battery, network, weather) below it, and keeps focus on a hidden
// password field. LockScreen.qml owns input state and authentication.
Item {
  id: root

  property string password: ""
  property bool authFailed: false
  readonly property alias typed: input.text

  signal submitted()
  signal edited()

  function focusInput() { input.forceActiveFocus() }

  Component.onCompleted: root.focusInput()
  onVisibleChanged: if (visible) root.focusInput()

  Rectangle {
    anchors.fill: parent
    color: Colors.background
  }

  // Swallow every pointer gesture; any press puts focus back on the input.
  PinchHandler { target: null }
  WheelHandler { target: null }
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.AllButtons
    hoverEnabled: true
    onPressed: root.focusInput()
    onWheel: (wheel) => { wheel.accepted = true }
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
    enabled: root.visible
  }

  Column {   // the time and date above the prompt
    objectName: "lockClock"
    anchors { horizontalCenter: parent.horizontalCenter; bottom: lockContent.top; bottomMargin: Config.dp(28) }
    spacing: Config.dp(4)

    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Qt.formatDateTime(clock.date, "HH:mm")
      color: Colors.fgSurface
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.dp(44)
    }
    Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: Qt.formatDateTime(clock.date, "dddd, MMMM d")
      color: Colors.fgSurfaceVariant
      font.family: Config.monoFontFamily
      font.features: Config.monoFontFeatures
      font.pixelSize: Config.readableSize(Config.dp(10))
    }
  }

  PowerMenuContent {
    id: lockContent
    objectName: "lockContent"
    anchors.centerIn: parent
    locked: true
    inputLength: input.text.length
    authFailed: root.authFailed
  }

  Row {   // battery, network and weather below the prompt
    objectName: "lockStatusRow"
    anchors { horizontalCenter: parent.horizontalCenter; top: lockContent.bottom; topMargin: Config.dp(28) }
    spacing: Config.dp(16)

    Row {
      visible: BatteryService.pct >= 0
      spacing: Config.dp(4)
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: BatteryService.charging ? "\uf0e7" : "\uf240"
        color: BatteryService.pct <= 20 && !BatteryService.charging ? Colors.error : Colors.fgSurfaceVariant
        font.family: IconFonts.glyphFamily
        font.pixelSize: Config.readableSize(Config.dp(9))
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(BatteryService.pct) + "%"
        color: BatteryService.pct <= 20 && !BatteryService.charging ? Colors.error : Colors.fgSurfaceVariant
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: Config.readableSize(Config.dp(8))
      }
    }
    Row {
      visible: NetworkStatusService.connected && NetworkStatusService.ssid !== ""
      spacing: Config.dp(4)
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: "\uf1eb"
        color: Colors.fgSurfaceVariant
        font.family: IconFonts.glyphFamily
        font.pixelSize: Config.readableSize(Config.dp(9))
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: NetworkStatusService.ssid
        color: Colors.fgSurfaceVariant
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: Config.readableSize(Config.dp(8))
      }
    }
    Row {
      visible: Settings.weatherEnabled && WeatherService.status === "ok"
      spacing: Config.dp(4)
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: TopBarModel.weatherGlyph(WeatherService.desc)
        color: Colors.fgSurfaceVariant
        font.family: IconFonts.glyphFamily
        font.pixelSize: Config.readableSize(Config.dp(11))
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        text: WeatherService.temp
        color: Colors.fgSurfaceVariant
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: Config.readableSize(Config.dp(8))
      }
    }
  }

  // Hidden field: the prompt shows only the mask, never the text.
  TextInput {
    id: input
    objectName: "lockInput"
    width: 1
    height: 1
    opacity: 0
    focus: true
    text: root.password
    font.family: Config.monoFontFamily
    echoMode: TextInput.Password
    cursorVisible: false
    selectByMouse: false

    onTextChanged: root.edited()

    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        root.submitted()
      }
    }
  }
}
