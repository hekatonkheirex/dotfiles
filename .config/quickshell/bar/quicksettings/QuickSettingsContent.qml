import QtQuick
import "../../config"
import "../primitives"

// The quick settings panel: battery and shortcuts, three level rows, then a
// grid of toggle tiles. A pure view: the popup feeds it state and handles the
// signals, so the render check can drive it with fixed values.
Item {
  id: root

  property bool active: false
  property real batteryPct: -1
  property bool charging: false
  property real volume: 0            // 0..1
  property bool muted: false
  property real micVolume: 0         // 0..1
  property bool micMuted: false
  property real brightness: -1       // 0..100, -1 hides the row
  property bool wifiOn: false
  property string ssid: ""
  property bool vpnOn: false
  property bool vpnBusy: false
  property bool btOn: false
  property bool airplane: false
  property bool darkStyle: true
  property bool dnd: false

  signal escaped()
  signal settingsRequested()
  signal lockRequested()
  signal powerRequested()
  signal volumeMoved(real value)
  signal muteToggled()
  signal mixerRequested()
  signal micMoved(real value)
  signal micMuteToggled()
  signal brightnessMoved(real value)
  signal wifiToggled()
  signal networksRequested()
  signal vpnToggled()
  signal bluetoothToggled()
  signal bluetoothRequested()
  signal airplaneToggled()
  signal darkToggled()
  signal dndToggled()

  implicitHeight: column.y + column.implicitHeight + Config.dp(16)

  focus: true
  Timer { id: focusTimer; interval: 50; onTriggered: root.forceActiveFocus() }
  onActiveChanged: if (root.active) focusTimer.restart(); else focusTimer.stop()
  Keys.onEscapePressed: root.escaped()

  Column {
    id: column
    x: Config.dp(16)
    y: Config.dp(16)
    width: root.width - 2 * Config.dp(16)
    spacing: Config.dp(10)

    Item {   // battery on the left, shortcuts on the right
      width: parent.width
      height: Config.dp(16)
      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Config.dp(6)
        visible: root.batteryPct >= 0
        Text {
          anchors.verticalCenter: parent.verticalCenter
          text: root.charging ? "\uf0e7" : "\uf240"
          color: Colors.fgSurface
          font.family: IconFonts.glyphFamily
          font.pixelSize: Config.dp(12)
        }
        Text {
          objectName: "batteryText"
          anchors.verticalCenter: parent.verticalCenter
          text: Math.round(root.batteryPct) + "%"
          color: root.batteryPct <= 20 && !root.charging ? Colors.error : Colors.fgSurface
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: Config.dp(8)
        }
      }
      Row {
        anchors.right: parent.right
        spacing: Config.dp(4)
        PadButton {
          objectName: "settingsButton"
          width: Config.compactControlHeight; height: width
          glyph: "\uf013"
          onLeftClicked: root.settingsRequested()
        }
        PadButton {
          objectName: "lockButton"
          width: Config.compactControlHeight; height: width
          glyph: "\uf023"
          onLeftClicked: root.lockRequested()
        }
        PadButton {
          objectName: "powerButton"
          width: Config.compactControlHeight; height: width
          glyph: "\uf011"
          onLeftClicked: root.powerRequested()
        }
      }
    }

    Row {   // volume: mute button, level, mixer
      width: parent.width
      spacing: Config.dp(6)
      PadButton {
        objectName: "volumeMute"
        width: Config.compactControlHeight; height: width
        glyph: root.muted ? "\uf026" : "\uf028"
        glyphColor: root.muted ? Colors.outline : Colors.fgSurface
        onLeftClicked: root.muteToggled()
      }
      SliderRow {
        objectName: "slider_volume"
        width: parent.width - 2 * Config.dp(20)
        name: "volume"
        value: root.volume * 100
        interactive: true
        muted: root.muted
        valueText: String(Math.round(root.volume * 100))
        onMoved: function(v) { root.volumeMoved(v / 100) }
      }
      PadButton {
        objectName: "mixerButton"
        width: Config.compactControlHeight; height: width
        glyph: "\uf054"
        onLeftClicked: root.mixerRequested()
      }
    }

    Row {   // microphone
      width: parent.width
      spacing: Config.dp(6)
      PadButton {
        objectName: "micMute"
        width: Config.compactControlHeight; height: width
        glyph: root.micMuted ? "\uf131" : "\uf130"
        glyphColor: root.micMuted ? Colors.outline : Colors.fgSurface
        onLeftClicked: root.micMuteToggled()
      }
      SliderRow {
        objectName: "slider_mic"
        width: parent.width - 2 * Config.dp(20)
        name: "mic"
        value: root.micVolume * 100
        interactive: true
        muted: root.micMuted
        valueText: String(Math.round(root.micVolume * 100))
        onMoved: function(v) { root.micMoved(v / 100) }
      }
      Item { width: Config.compactControlHeight; height: 1 }   // keeps the level bars aligned with the volume row
    }

    Row {   // brightness
      width: parent.width
      spacing: Config.dp(6)
      visible: root.brightness >= 0
      Text {
        anchors.verticalCenter: parent.verticalCenter
        width: Config.compactControlHeight
        horizontalAlignment: Text.AlignHCenter
        text: "\uf185"
        color: Colors.fgSurface
        font.family: IconFonts.glyphFamily
        font.pixelSize: Config.dp(12)
      }
      SliderRow {
        objectName: "slider_brightness"
        width: parent.width - 2 * Config.dp(20)
        name: "brightness"
        value: root.brightness
        interactive: true
        valueText: String(Math.round(root.brightness))
        onMoved: function(v) { root.brightnessMoved(v) }
      }
      Item { width: Config.compactControlHeight; height: 1 }
    }

    Grid {
      id: tiles
      objectName: "tiles"
      width: parent.width
      columns: 2
      spacing: Config.dp(6)
      readonly property real tileWidth: (width - spacing) / 2

      QuickTile {
        objectName: "tile_wifi"
        width: tiles.tileWidth
        glyph: "\uf1eb"; title: "Wi-Fi"
        subtitle: !root.wifiOn ? "Off" : (root.ssid !== "" ? root.ssid : "On")
        checked: root.wifiOn
        chevron: true
        onToggled: root.wifiToggled()
        onDetailsRequested: root.networksRequested()
      }
      QuickTile {
        objectName: "tile_vpn"
        width: tiles.tileWidth
        glyph: "\uf132"; title: "VPN"
        subtitle: root.vpnBusy ? "Working" : (root.vpnOn ? "On" : "Off")
        checked: root.vpnOn
        onToggled: root.vpnToggled()
      }
      QuickTile {
        objectName: "tile_bluetooth"
        width: tiles.tileWidth
        glyph: "\uf293"; title: "Bluetooth"
        subtitle: root.btOn ? "On" : "Off"
        checked: root.btOn
        chevron: true
        onToggled: root.bluetoothToggled()
        onDetailsRequested: root.bluetoothRequested()
      }
      QuickTile {
        objectName: "tile_airplane"
        width: tiles.tileWidth
        glyph: "\uf072"; title: "Airplane Mode"
        subtitle: root.airplane ? "On" : "Off"
        checked: root.airplane
        onToggled: root.airplaneToggled()
      }
      QuickTile {
        objectName: "tile_dark"
        width: tiles.tileWidth
        glyph: "\uf186"; title: "Dark Style"
        subtitle: root.darkStyle ? "On" : "Off"
        checked: root.darkStyle
        onToggled: root.darkToggled()
      }
      QuickTile {
        objectName: "tile_dnd"
        width: tiles.tileWidth
        glyph: "\uf1f6"; title: "Do Not Disturb"
        subtitle: root.dnd ? "On" : "Off"
        checked: root.dnd
        onToggled: root.dndToggled()
      }
    }
  }
}
