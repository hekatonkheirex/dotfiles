// Gate test: node tests/popovers/wiring.test.mjs (structural)
import { readdirSync, readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
const rd = p => readFileSync(fileURLToPath(new URL(p, import.meta.url)), "utf8")

const fonts = rd("../../config/IconFonts.qml")
assert.match(rd("../../bar/calendar/CalendarPage.qml"), /font\.family: Config\.monoFontFamily/)

assert.match(fonts, /glyphFamily: "OpenMono Nerd"/)
console.log("calendar wiring (fonts): ok")

// The calendar popover follows the clock and fits its content.
const side = rd("../../bar/CalendarPopup.qml")
assert.match(side, /margins\.left: Config\.popupLeft/)
assert.match(side, /margins\.top: Config\.dockTop/)
assert.match(side, /acceptedButtons: Qt\.MiddleButton/)
assert.match(side, /docked: true$/m)
assert.match(side, /surfaceColor: Colors\.barSurface$/m)
assert.match(side, /bg\.radius: 0$/m)
assert.match(side, /onEscaped: root\.dismissed\(\)/)
assert.match(side, /acceptedButtons: Qt\.MiddleButton\s*onClicked: root\.dismissed\(\)/)
assert.doesNotMatch(side, /searchSubmitted|settingsRequested|statusActive/)
const sh = rd("../../shell.qml")
assert.match(sh, /onCalendarRequested: \{\s*if \(lockScreen\.locked \|\| lockScreen\.compositorLocked\) return\s*bar\.togglePopupByName\("calendar"\)\s*\}/)
assert.doesNotMatch(sh, /SidebarActivator\s*\{/)
assert.doesNotMatch(sh, /function sidebarSearch\(/)
assert.doesNotMatch(sh, /onSearchSubmitted/)
const content = rd("../../bar/calendar/CalendarPopupContent.qml")
assert.doesNotMatch(content, /currentPage|pageCount/, "a single page, no navigation")
for (const gone of ["SearchField", "StatsCard", "DashboardPage", "LevelBars", "statusActive", "dashboardActive", "searchSubmitted"])
  assert.doesNotMatch(content, new RegExp(gone), gone + " removed")

// Calendar popover: flat monospace terminal chrome.
const pagesDir = "../../bar/calendar/"
for (const f of readdirSync(new URL(pagesDir, import.meta.url)).filter(n => n.endsWith(".qml"))) {
  const s = rd(pagesDir + f)
  assert.doesNotMatch(s, /IconFonts\.(family|textFamily|materialFamily)\b/, f + " has no stale font families")
  assert.doesNotMatch(s, /SymbolDisc|InfoPill|TextPill|SliderTile/, f + " uses no pills or discs")
}
console.log("calendar wiring: ok")

// Calendar events: service, script and popover wiring.
const cal = rd("../../config/CalendarService.qml")
assert.match(cal, /pragma Singleton/)
assert.match(cal, /scripts\/ics_events\.py/)
assert.match(cal, /running: root\.active/, "refresh timer runs only while the agenda shows")
assert.match(rd("../../config/qmldir"), /singleton CalendarService 1\.0 CalendarService\.qml/)
assert.match(content, /target: CalendarService; property: "active"; value: root\.active\b/)
assert.match(content, /events: CalendarService\.events/)
assert.match(rd("../../scripts/ics_events.py"), /\.local\/state\/quickshell\/calendar-url/, "link stays outside the repo")
console.log("calendar wiring (service): ok")
