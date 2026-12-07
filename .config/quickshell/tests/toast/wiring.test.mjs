// Gate test: node tests/toast/wiring.test.mjs
// Static wiring for the toasts: toast stack, launcher layout.
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
const rd = p => readFileSync(fileURLToPath(new URL(p, import.meta.url)), "utf8")

const settings = rd("../../config/Settings.qml")
assert.doesNotMatch(settings, /micIndicator/, "the mic indicator setting is gone")
const shell = rd("../../shell.qml")

// R6b
const toast = rd("../../bar/NotificationToast.qml")
assert.match(toast, /ToastModel\.plan\(root\.keys\(\), key, ToastModel\.LIMIT\)/)
assert.match(toast, /Qt\.RightButton\) root\.closeAll\(\)/)
assert.match(toast, /Qt\.MiddleButton\) root\.activateUid\(card\.uid\)/)
assert.match(toast, /margins\.right: Config\.dp\(20\)/)
assert.match(shell, /notificationToast\.show\(notif\)/)
assert.match(shell, /notificationToast\.suppress\(\)/)
assert.match(settings, /notificationToastDurationMs: 8000/)
assert.match(settings, /stored\.schemaVersion < 3 && stored\.notificationToastDurationMs === 5000/)

// R6c
const launcher = rd("../../bar/LauncherPopup.qml")
for (const seq of ["Ctrl+N", "Alt+J", "Tab", "Ctrl+P", "Alt+K", "Backtab", "Ctrl+M", "Alt+M", "Alt+A"])
  assert.ok(launcher.includes(`"${seq}"`), `launcher key ${seq}`)
assert.match(shell, /margins\.left: LauncherLayout\.centered\(bar\.screen\.width, implicitWidth\)/, "the launcher is always centered")
assert.match(shell, /margins\.top: LauncherLayout\.centered\(bar\.screen\.height, implicitHeight\)/)
assert.doesNotMatch(shell, /launcherFromBar/, "no bar-anchored launcher mode")
// providers and hand-offs stay
for (const kept of ["wallpapersRequested", "actionMode", "clipboardMode"])
  assert.ok(launcher.includes(kept), `launcher keeps ${kept}`)
console.log("toast wiring: ok")

