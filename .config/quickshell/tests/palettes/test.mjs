// Gate test: node tests/palettes/test.mjs
// Every fixed family/variant must resolve, define every Material role as a
// hex color, and keep readable text and accent contrast. These palettes feed
// Matugen's cache, so a missing role breaks GTK/Kvantum/kitty/nvim output.
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"

const src = readFileSync(fileURLToPath(new URL("../../config/PaletteCatalog.js", import.meta.url)), "utf8")
  .replace(/^\.pragma library$/m, "")
const P = new Function(src + "; return { palette, resolveVariant, fixedFamilyOptions, variantOptions }")()

const lum = hex => {
  const c = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map(v => v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
  return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
}
const ratio = (a, b) => {
  const [x, y] = [lum(a), lum(b)].sort((m, n) => n - m)
  return (x + 0.05) / (y + 0.05)
}

const roles = Object.keys(P.palette("tokyonight", "night", true))
const families = P.fixedFamilyOptions().map(f => f.value)
for (const f of ["catppuccin", "gruvbox", "tokyonight", "openshell",
                 "nord", "dracula", "rosepine", "everforest", "kanagawa", "solarized",
                 "vapourwave", "synthwave", "monokai", "oxocarbon", "claude"]) {
  assert.ok(families.includes(f), `fixedFamilyOptions lacks ${f}`)
}
assert.ok(!families.includes("material3"))

// The fixed family value is "openshell" for persisted settings and generated
// output names; the display label is OpenShell.
const openshellFamily = P.fixedFamilyOptions().find(f => f.value === "openshell")
assert.ok(openshellFamily, "fixedFamilyOptions lacks openshell")
assert.equal(openshellFamily.value, "openshell")
assert.equal(openshellFamily.label, "OpenShell")

assert.equal(P.resolveVariant("openshell", "auto", false), "light")
assert.equal(P.resolveVariant("openshell", "auto", true), "dark")

for (const fam of families) {
  const variants = P.variantOptions(fam).map(v => v.value)
  assert.ok(variants.length > 0, `${fam} has no variants`)
  for (const v of [...variants, "junk"]) {
    for (const dark of [true, false]) {
      const p = P.palette(fam, v, dark)
      assert.ok(p, `${fam}/${v}/${dark} missing`)
      for (const r of roles) {
        assert.match(p[r], /^#[0-9a-f]{6}$/i, `${fam}/${v} role ${r} = ${p[r]}`)
      }
      assert.ok(ratio(p.on_surface, p.surface) >= 4.5, `${fam}/${v} text contrast ${ratio(p.on_surface, p.surface).toFixed(2)}`)
      for (const c of ["primary", "secondary", "tertiary"]) {
        assert.ok(ratio(p[c], p.surface) >= 3, `${fam}/${v} ${c} on surface ${ratio(p[c], p.surface).toFixed(2)}`)
        assert.ok(ratio(p["on_" + c], p[c]) >= 3, `${fam}/${v} on_${c} ${ratio(p["on_" + c], p[c]).toFixed(2)}`)
      }
    }
  }
}

// Auto picks by mode; explicit variants win; unknown falls back to mode.
assert.equal(P.resolveVariant("rosepine", "auto", true), "main")
assert.equal(P.resolveVariant("rosepine", "auto", false), "dawn")
assert.equal(P.resolveVariant("rosepine", "moon", false), "moon")
assert.equal(P.resolveVariant("everforest", "auto", false), "light")
assert.equal(P.resolveVariant("solarized", "dark", false), "dark")
assert.equal(P.resolveVariant("solarized", "junk", true), "dark")
assert.equal(P.resolveVariant("claude", "auto", true), "dark")
assert.equal(P.resolveVariant("claude", "auto", false), "light")
assert.equal(P.resolveVariant("claude", "dark", false), "dark")
for (const f of ["nord", "dracula", "vapourwave", "synthwave", "monokai", "oxocarbon"]) assert.equal(P.resolveVariant(f, "auto", false), "dark")
assert.equal(P.resolveVariant("kanagawa", "auto", true), "wave")

for (const dark of [false, true]) {
  const variant = dark ? "dark" : "light"
  const auto = P.palette("openshell", "auto", dark)
  assert.deepEqual(auto, P.palette("openshell", variant, !dark))
  assert.notEqual(auto.surface, P.palette("openshell", "auto", !dark).surface)
  assert.equal(lum(auto.surface) < lum(auto.on_surface), dark)
  assert.deepEqual(
    [auto.surface, auto.surface_container, auto.surface_container_highest, auto.primary, auto.focus_accent],
    dark ? ["#0c0c0c", "#161616", "#242424", "#fafafa", "#6b8fff"]
         : ["#fbfbfb", "#ffffff", "#eeeeee", "#161616", "#3b5cf6"],
    `OpenShell ${variant} interface colors`
  )
  for (const [role, color] of Object.entries(auto)) {
    if (!role.includes("error") && role !== "focus_accent") {
      assert.match(color, /^#([0-9a-f]{2})\1\1$/i, `OpenShell ${variant}/${role}`)
    }
  }
  assert.ok(ratio(auto.on_surface_variant, auto.surface_container_highest) >= 4.5, `OpenShell ${variant} muted text on raised surface`)
  assert.ok(ratio(auto.on_primary_container, auto.primary_container) >= 4.5, `OpenShell ${variant} text on selected surface`)
  assert.ok(ratio(auto.primary, auto.on_primary) >= 4.5, `OpenShell ${variant} primary button text`)
  assert.ok(ratio(auto.focus_accent, auto.surface_container_highest) >= 3, `OpenShell ${variant} focus on hover fill`)
  assert.ok(ratio(auto.error, auto.on_error) >= 4.5, `OpenShell ${variant} error text`)
  assert.ok(ratio(auto.error_container, auto.on_error_container) >= 4.5, `OpenShell ${variant} error container text`)
}

// Anchor colors from the upstream palettes.
assert.equal(P.palette("nord", "dark", true).primary, "#88c0d0")
assert.equal(P.palette("nord", "dark", true).surface, "#2e3440")
assert.equal(P.palette("dracula", "dark", true).primary, "#bd93f9")
assert.equal(P.palette("dracula", "dark", true).surface, "#282a36")
assert.equal(P.palette("kanagawa", "wave", true).surface, "#1f1f28")
assert.equal(P.palette("rosepine", "main", true).surface, "#191724")
assert.equal(P.palette("rosepine", "dawn", false).surface, "#faf4ed")
assert.equal(P.palette("everforest", "dark", true).surface, "#2d353b")
assert.equal(P.palette("solarized", "dark", true).surface, "#002b36")
assert.equal(P.palette("solarized", "light", false).surface, "#fdf6e3")
assert.equal(P.palette("vapourwave", "dark", true).primary, "#ff71ce")
assert.equal(P.palette("synthwave", "dark", true).surface, "#262335")
assert.equal(P.palette("synthwave", "dark", true).primary, "#ff7edb")
assert.equal(P.palette("monokai", "dark", true).surface, "#272822")
assert.equal(P.palette("monokai", "dark", true).primary, "#a6e22e")
assert.equal(P.palette("oxocarbon", "dark", true).surface, "#161616")
assert.equal(P.palette("oxocarbon", "dark", true).primary, "#78a9ff")
assert.equal(P.palette("claude", "light", false).surface, "#eeece2")
assert.equal(P.palette("claude", "light", false).primary, "#bd5d3a")
assert.equal(P.palette("claude", "dark", true).surface, "#000000")
assert.equal(P.palette("claude", "dark", true).primary, "#da7756")
console.log("palettes: ok")
