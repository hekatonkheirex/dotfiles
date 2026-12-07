// Gate test: node tests/settings-tabs/test.mjs
// Settings opens as one centered panel with five sections on a single scrolling
// page (no hidden pages); the retired pages and sections stay removed.
import assert from "node:assert/strict"
import { existsSync, readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"

const path = p => fileURLToPath(new URL(p, import.meta.url))
const read = p => readFileSync(path(p), "utf8")
const content = read("../../bar/settings/SettingsPopupContent.qml")

// Section order: switch case N -> component -> bar/settings/<Name>.qml.
const order = ["GeneralTab", "AppearanceTab", "DisplayInputTab", "LockPowerTab", "NotificationsTab"]
assert.match(content, /readonly property var sectionNames: \["General", "Appearance", "Display & Input", "Lock & Power", "Notifications"\]/)
assert.match(content, /model: host\.sectionCount\b/, "every section is stacked")
const comps = Object.fromEntries([...content.matchAll(/Component \{ id: (\w+); (\w+) \{ root: host \} \}/g)].map(m => [m[1], m[2]]))
const cases = [...content.matchAll(/case (\d+): return (\w+)/g)].map(m => [+m[1], comps[m[2]]])
const byIndex = [comps.generalPage, ...cases.sort((a, b) => a[0] - b[0]).map(c => c[1])]
assert.deepEqual(byIndex, order, "sections in order (default case is General)")
order.forEach((name, i) => {
  const src = read(`../../bar/settings/${name}.qml`)
  assert.doesNotMatch(src, /root\.currentTab/, `${name} no longer hides itself behind a page index`)
})

// Retired pages and sections are gone.
for (const f of ["AccountTab", "MediaTab", "SystemTab", "ShortcutsTab", "AccentSwatch"])
  assert.ok(!existsSync(path(`../../bar/settings/${f}.qml`)), f + ".qml removed")
assert.ok(!existsSync(path("../../bar/SettingsPanel.qml")), "floating SettingsPanel removed")
const general = read("../../bar/settings/GeneralTab.qml")
assert.doesNotMatch(general, /text: "Behavior"|Show uptime|Reduced motion/, "General has no Behavior section")
const appearance = read("../../bar/settings/AppearanceTab.qml")
assert.doesNotMatch(appearance, /AccentSwatch|AccentPalette|Interface sizing|sizingCard|Active accent/, "Appearance has no accent or scaling cards")

// A bounded centered popup, no edge sidebar.
const panel = read("../../bar/SettingsPopup.qml")
assert.doesNotMatch(panel, /anchors\.right: true|anchors\.bottom: true/)
assert.match(panel, /margins\.top: Config\.popupTop \+ Math\.max/)
const shell = read("../../shell.qml")
assert.match(shell, /SettingsPopup \{\n\s+id: settingsPopup\n/)
assert.match(shell, /visible: bar\.openPopup === "settings" && !lockScreen\.locked && !lockScreen\.compositorLocked/)
assert.match(shell, /function settings\(\) \{\s*bar\.togglePopupByName\("settings"\)/)
assert.match(read("../../bar/TopBar.qml"), /"settings"/)

// The appearance page still owns the wallpaper entry point and the shell exposes both actions.
assert.ok(/text: "Wallpaper"/.test(appearance), "wallpaper row exists")
assert.ok(/"call", "shell", "wallpapers"/.test(appearance) && /"call", "shell", "randomWallpaper"/.test(appearance), "Choose and Random buttons")
assert.ok(/function randomWallpaper\(\)/.test(shell) && /random-wallpaper\.sh/.test(shell), "randomWallpaper IPC")
const film = read("../../bar/WallpaperFilmstrip.qml")
assert.ok(/generate-thumbnails\.sh/.test(film) && /thumbScript/.test(film), "the filmstrip generates thumbnails")
assert.ok(/Qt\.Key_R && \(event\.modifiers & Qt\.ControlModifier\)/.test(film), "Ctrl+R applies a random wallpaper")
console.log("PASS settings-tabs")

// Regression: the palette synchronizer (~30s) must outlive the Appearance tab.
// The page Loader destroys the tab when the sidebar closes or the page changes;
// a Process owned by the tab was killed before Niri/kitty colors refreshed.
assert.doesNotMatch(appearance, /sync-active-palette\.sh|reloadThemeProc|\bProcess \{/, "Appearance tab owns no sync process")
const colors = read("../../config/Colors.qml")
assert.match(colors, /property var paletteSyncProc: Process \{/, "Colors owns the palette sync process")
assert.match(colors, /sync-active-palette\.sh/, "Colors runs sync-active-palette.sh")
assert.match(appearance, /Colors\.runPaletteSync\(/, "Appearance tab delegates to Colors.runPaletteSync")
