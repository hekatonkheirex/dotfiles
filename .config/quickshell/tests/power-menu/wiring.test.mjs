// Gate test: node tests/power-menu/wiring.test.mjs
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
const rd = p => readFileSync(fileURLToPath(new URL(p, import.meta.url)), "utf8")
// Task 3: the overlay replaces the QuickMenu; route name stays "quickmenu".
import { existsSync } from "node:fs"
const shell = rd("../../shell.qml")
const menu = rd("../../bar/PowerMenu.qml")
assert.ok(!existsSync(fileURLToPath(new URL("../../bar/QuickMenu.qml", import.meta.url))), "bar/QuickMenu.qml is gone")
assert.doesNotMatch(shell, /\bQuickMenu\s*\{|quickMenu\./, "shell.qml no longer uses QuickMenu")
assert.match(shell, /PowerMenu \{\s*id: powerMenu/)
assert.match(shell, /visible: bar\.openPopup === "quickmenu" && !lockScreen\.locked && !lockScreen\.compositorLocked/)
assert.match(shell, /onPowerRequested: bar\.openPopup = "quickmenu"/, "the quick settings power button opens the power menu")
assert.match(shell, /PowerMenu \{[^}]*widgetCenter: bar\.content\.widgetCenter\("quick"\)/, "the power menu opens under the status button")
assert.match(shell, /"qsquickmenu-trigger": "quickmenu"/)
assert.match(shell, /function quickmenu\(\) \{\s*if \(lockScreen\.locked\) return\s*bar\.openPopup = bar\.openPopup === "quickmenu" \? "" : "quickmenu"/)
const confirm = shell.match(/id: powerConfirmationWindow[\s\S]*?\n  \}\n/)[0]
assert.match(confirm, /visible: powerMenu\.pendingIndex >= 0 && !lockScreen\.locked && !lockScreen\.compositorLocked/)
for (const k of ["actionLabel", "actionDescription", "actionIcon"])
  assert.match(confirm, new RegExp(`${k}: powerMenu\\.`), `${k} reads the PowerMenu pending button`)
assert.match(confirm, /onConfirmed: powerMenu\.confirmPending\(\)/)
assert.match(confirm, /onCancelled: powerMenu\.cancelPending\(\)/)
// Window contract.
assert.match(menu, /WlrLayershell\.layer: WlrLayer\.Overlay/)
assert.match(menu, /exclusionMode: ExclusionMode\.Ignore/)
assert.match(menu, /keyboardFocus: root\.visible \? WlrKeyboardFocus\.OnDemand : WlrKeyboardFocus\.None/)
assert.match(menu, /Config\.layerNamespace\("powermenu"\)/)
for (const e of ["top", "left"]) assert.match(menu, new RegExp(`anchors\\.${e}: true`))
assert.doesNotMatch(menu, /anchors\.(right|bottom): true/)
assert.match(menu, /PowerMenuContent \{[\s\S]*locked: false/)
assert.match(menu, /property int pendingIndex: -1/)
assert.match(menu, /signal dismissed\(\)/)
assert.match(menu, /signal lockRequested\(\)/)
// Commands: exit via safe-logout, hibernate/suspend via systemctl.
assert.match(menu, /scripts\/safe-logout\.sh/)
for (const c of ["poweroff", "reboot", "hibernate", "suspend"]) assert.match(menu, new RegExp(`\\["systemctl", "${c}"\\]`))
assert.match(menu, /FocusDismiss \{[\s\S]*?onDismissed: root\.dismissed\(\)/)
console.log("power-menu task 3 wiring ok")

// Flat terminal design: no Elena palette, scale or icon-font artifacts in the owned files.
const owned = ["../../bar/PowerMenu.qml", "../../bar/PowerConfirmation.qml", "../../config/PowerMenuModel.js",
  "../../bar/powermenu/PowerButton.qml", "../../bar/powermenu/PowerMenuContent.qml", "../../bar/powermenu/LockSurfaceContent.qml"]
for (const f of owned) {
  const s = rd(f)
  assert.doesNotMatch(s, /elenaAccent|elenaScale|IconFonts\.(family|textFamily|materialFamily)\b|icomoon|IcoMoon|ElenaIcons|\\ue[0-9a-f]{3}/i, f + " has no Elena or IcoMoon artifacts")
}
console.log("power-menu flat design ok")

// Logout safety routing (Task 3 review): exit goes through safe-logout.sh,
// confirm ids park in pendingIndex before any immediate run, and only
// confirmPending() executes a detached command.
assert.match(menu, /exit: \["sh", root\.home \+ "\/\.config\/quickshell\/scripts\/safe-logout\.sh"\]/, "exit maps to safe-logout.sh")
const activate = menu.match(/function activate\(id\) \{[\s\S]*?\n  \}\n/)[0]
const iConfirm = activate.search(/if \(root\.buttons\[i\]\.confirm\) \{\s*root\.pendingIndex = i/)
const iRunner = activate.indexOf("runner.command")
assert.ok(iConfirm >= 0 && iRunner > iConfirm, "confirm ids set pendingIndex before the runner branch")
assert.equal((menu.match(/execDetached/g) || []).length, 1, "one execDetached call site")
assert.match(menu, /function confirmPending\(\) \{[^}]*Quickshell\.execDetached\(cmd\)/, "it lives in confirmPending")
// Stale pending is cleared on open; lock cancels a pending confirmation.
assert.match(menu, /onVisibleChanged: \{\s*if \(!visible\) return[\s\S]*?root\.pendingIndex = -1/)
assert.match(shell, /function requestLock\(\) \{[^}]*powerMenu\.cancelPending\(\)/)
console.log("power-menu logout safety ok")

assert.doesNotMatch(menu, /revealed:/, "the overlay has no reveal state")
console.log("power-menu final review ok")
