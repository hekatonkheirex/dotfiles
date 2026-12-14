// Gate test: node tests/top-bar/wiring.test.mjs (structural)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"

const rd = p => readFileSync(fileURLToPath(new URL(p, import.meta.url)), "utf8")

assert.match(rd("../../config/BatteryService.qml"), /readonly property bool charging:/)
const audio = rd("../../config/AudioService.qml")
assert.match(audio, /property bool barActive: false/)
assert.match(audio, /sinkActive: popupActive \|\| barActive/)

const net = rd("../../config/NetworkStatusService.qml")
assert.match(net, /pragma Singleton/)
assert.match(net, /"nmcli -t -f ACTIVE,SIGNAL,SSID dev wifi list --rescan no"/, "cached scan; default rescan auto rescans every ~30 s")
assert.match(net, /property int restartDelay: 2000/)
assert.match(net, /onRead: \{\s*root\.restartDelay = 2000/, "back-off resets once the monitor reads")
assert.match(net, /restart\.interval = root\.restartDelay\s*restart\.start\(\)\s*root\.restartDelay = Math\.min\(60000, root\.restartDelay \* 2\)/, "2 s doubling to 60 s")
assert.match(net, /nmcli -t -f TYPE,STATE con show --active/)
assert.match(net, /running: root\.active/, "polls only while a consumer is active")
assert.match(net, /TopBarModel\.parseWifi/)
const qmldir = rd("../../config/qmldir")
assert.match(qmldir, /singleton NetworkStatusService 1\.0 NetworkStatusService\.qml/)
assert.match(qmldir, /singleton IconFonts 1\.0 IconFonts\.qml/)
assert.match(net, /root\.monitor\.running = Qt\.binding\(/, "restart must re-bind, not assign true")
assert.doesNotMatch(net, /monitor\.running = true/, "plain true drops the active gate")
assert.match(rd("../../config/BatteryService.qml"), /charging: !!batteryDevice/)
const content = rd("../../bar/topbar/TopBarContent.qml")
assert.doesNotMatch(content, /dock|Dock/, "the bar has no dock")
console.log("top bar wiring (config): ok")

const bar = rd("../../bar/TopBar.qml")
assert.match(bar, /exclusionMode: ExclusionMode\.Normal/)
assert.match(bar, /exclusiveZone: root\.implicitHeight/, "reserves the bar height")
assert.match(bar, /anchors\s*\{\s*left: true\s*right: true\s*top: true\s*\}/)
assert.match(bar, /Config\.layerNamespace\("topbar"\)/)
assert.match(bar, /TopBarContent \{/)
assert.match(bar, /Binding \{[^}]*target: AudioService; property: "barActive"; value: root\.visible/, "volume polling flag")
assert.match(bar, /Binding \{[^}]*target: NetworkStatusService; property: "active"; value: root\.visible/)
assert.doesNotMatch(bar, /HoverHandler|revealed|holdTimer/, "no auto-hide logic")
// pavucontrol: focus the running window, else spawn; never both, never neither.
assert.match(bar, /ls -t \/run\/user\/\$\(id -u\)\/niri\.\*\.sock/, "socket discovery like shell.niriAction")
assert.match(bar, /org\.pulseaudio\.pavucontrol\\" or \.app_id==\\"pavucontrol/)
assert.match(bar, /if \[ -n \\"\$id\\" \]; then niri msg action focus-window --id \\"\$id\\"; else exec pavucontrol; fi/)
// Wheel volume step is Config.volumeStep %.
assert.match(bar, /onQuickScrolled:[\s\S]*?Config\.volumeStep \/ 100/)

const shell = rd("../../shell.qml")
assert.doesNotMatch(shell, /\n  Bar \{/, "no separate top panel")
assert.match(shell, /\n  TopBar \{\n    id: bar\n    visible: bar\.surfaceReady && Settings\.initialLoadComplete\n      && !lockScreen\.locked && !lockScreen\.compositorLocked/)
assert.doesNotMatch(shell, /dock/i, "shell.qml has no dock")
assert.match(shell, /function barState\(\): string/)
assert.match(shell, /import "config\/TopBarModel\.js" as TopBarModel/)
assert.match(shell, /CalendarPopup \{\n    id: calendarPopup\n/)
const inst = shell.slice(shell.indexOf("\n  TopBar {"))
assert.match(inst, /onCalendarRequested: \{\s*if \(lockScreen\.locked \|\| lockScreen\.compositorLocked\) return\s*bar\.togglePopupByName\("calendar"\)\s*\}/)
assert.match(inst, /onLauncherRequested:[^}]*bar\.togglePopupByName\("launcher"\)/)
assert.match(inst, /onQuickSettingsRequested: \{\s*if \(lockScreen\.locked\) return\s*bar\.togglePopupByName\("quicksettings"\)\s*\}/, "the status button toggles the quick settings panel")
assert.match(shell, /function launcher\(\) \{\s*bar\.openPopup = bar\.openPopup === "launcher" \? "" : "launcher"/)
assert.match(shell, /onPowerRequested: bar\.openPopup = "quickmenu"/, "the panel's power button opens the power menu")
assert.match(shell, /onNetworksRequested: bar\.openPopup = "networks"/, "the Wi-Fi chevron opens the networks window")
assert.match(shell, /onSettingsRequested: bar\.openPopup = "settings"/)
assert.match(shell, /onBluetoothRequested: bar\.openPopup = "bluetooth"/, "the Bluetooth chevron opens the Bluetooth window")
assert.match(shell, /BluetoothWindow \{\s*id: bluetoothWindow\s*open: bar\.openPopup === "bluetooth"/)
for (const h of ["onLauncherRequested", "onQuickSettingsRequested"])
  assert.match(inst, new RegExp(h + ": \\{\\s*if \\(lockScreen\\.locked\\) return"), h + " locked guard")
// the network button no longer opens Settings.
assert.doesNotMatch(inst, /settingsPanel\.currentTab/)

const sb = rd("../../bar/CalendarPopup.qml")
// Button to action table (spec): which signal calls what.
const wire = bar.slice(bar.indexOf("TopBarContent {"))
assert.match(wire, /onClockClicked: root\.calendarRequested\(\)/)
assert.match(wire, /onQuickClicked: root\.quickSettingsRequested\(\)/)
assert.match(wire, /onCaffeineClicked: CaffeineService\.toggle\(\)/, "the caffeine icon toggles the idle watcher")
assert.match(bar, /Binding \{[^}]*target: CaffeineService; property: "active"; value: root\.visible/)
assert.match(wire, /onQuickMiddleClicked:[^\n]*AudioService\.toggleMute\(\)/)
assert.match(wire, /onQuickRightClicked:[^\n]*pavucontrol/)
assert.match(wire, /onClockRightClicked:[^\n]*launcher/)
assert.match(wire, /onLauncherClicked: root\.launcherRequested\(\)/)

const fn = name => {
  const m = shell.match(new RegExp("function " + name + "\\([^)]*\\) \\{[\\s\\S]*?\\n  \\}"))
  assert.ok(m, name + " body")
  return m[0]
}
assert.match(rd("../../scripts/qmllint-gate.sh"), /bar\/topbar\/\*\.qml/)
assert.doesNotMatch(rd("../../scripts/qmllint-gate.sh"), /bar\/dock\//)
assert.match(sb, /margins\.top: Config\.dockTop/, "popover docks under the top bar")
const scroll = bar.slice(bar.indexOf("onQuickScrolled"), bar.indexOf("onQuickRightClicked"))
assert.match(scroll, /const r = TopBarModel\.notchSteps\(root\.wheelAccum, delta\)\s*root\.wheelAccum = r\.accum/)
assert.match(scroll, /if \(r\.steps !== 0\) AudioService\.setVolume\(AudioService\.volume \+ r\.steps \* Config\.volumeStep \/ 100\)/)
assert.match(bar, /property real wheelAccum: 0/)
assert.match(bar, /SystemClock \{[^}]*enabled: root\.visible/, "no ticking while hidden")
assert.match(rd("../../bar/NotificationToast.qml"),
  /margins\.top: anchors\.top \? Config\.barHeight \+ Config\.spacingLarge : 0/, "top toast clears the bar")
console.log("top bar wiring: ok")
// The dock option and its settings are gone.
{
  const s = rd("../../config/Settings.qml")
  assert.doesNotMatch(s, /dockEnabled|dockPinned|DockModel|clock24h|calendarWeekStartsMonday/)
  assert.doesNotMatch(rd("../../bar/settings/AppearanceTab.qml"), /DockSection/)
  assert.doesNotMatch(rd("../../bar/settings/GeneralTab.qml"), /clock24h|calendarWeekStartsMonday/)
}
