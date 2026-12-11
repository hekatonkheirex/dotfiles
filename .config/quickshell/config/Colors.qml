// Semantic color roles shared by Quickshell surfaces and theme exports.
//
// Roles read the active two-mode Matugen cache. Live palettes come from the
// wallpaper; fixed palettes are exported here before Matugen renders the
// external outputs.
pragma Singleton
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import "PaletteCatalog.js" as PaletteCatalog

QtObject {
  id: colors

  // A fixed palette is also the input for the external Matugen consumers.
  // Keep the write asynchronous, then let the Appearance tab start the
  // generator only after the cache is durable.
  signal fixedPaletteSaved()
  signal fixedPaletteSaveFailed(var error)

  // The desktop synchronizer takes ~30s. It lives here, not in the Appearance
  // tab: that tab sits in a Loader, and closing Settings or changing section
  // destroyed it and killed the script before Niri/kitty were refreshed.
  signal paletteSyncFinished(int exitCode)
  property bool paletteSyncQueued: false
  property string paletteSyncMode: "auto"

  function runPaletteSync(modeName) {
    paletteSyncMode = modeName
    // A change made while the generator runs queues one follow-up so the
    // latest cache wins without surfacing the cancelled run's exit code.
    if (paletteSyncProc.running) {
      paletteSyncQueued = true
      return
    }
    paletteSyncProc.command = [
      Quickshell.env("HOME") + "/.config/quickshell/scripts/sync-active-palette.sh",
      "--source",
      Settings.colorSource,
      paletteSyncMode
    ]
    paletteSyncProc.running = true
  }

  property var paletteSyncProc: Process {
    running: false
    onExited: function(exitCode) {
      if (colors.paletteSyncQueued) {
        colors.paletteSyncQueued = false
        colors.runPaletteSync(colors.paletteSyncMode)
        return
      }
      colors.reloadMatugenPalette()
      colors.paletteSyncFinished(exitCode)
    }
  }

  // Start from the active Matugen cache instead of waiting for a later file
  // change notification. The palette activation helper selects the Live or
  // Fixed cache before the shared desktop synchronizer runs.
  property var initialMatugenLoad: Timer {
    interval: 1
    running: true
    repeat: false
    onTriggered: colors.reloadMatugenPalette()
  }

  // System dark-mode tracking lives here (rather than shell.qml) since Colors
  // owns systemDark and is now the single instance everyone reads from.
  property var systemDarkInitial: Process {
    command: ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"]
    running: true

    stdout: StdioCollector {
      onStreamFinished: colors.systemDark = text.trim() === "'prefer-dark'"
    }
  }

  property var systemDarkMonitor: Process {
    id: darkModeMonitor
    command: ["gsettings", "monitor", "org.gnome.desktop.interface", "color-scheme"]
    running: true

    stdout: SplitParser {
      onRead: function(data) {
        var clean = data.trim()
        var prefix = "color-scheme:"
        var idx = clean.indexOf(prefix)
        if (idx >= 0) {
          var val = clean.substring(idx + prefix.length).trim()
          colors.systemDark = val === "'prefer-dark'"
        }
      }
    }

    onRunningChanged: {
      if (!running) darkModeMonitorRetry.start()
    }
  }

  property var darkModeMonitorRetry: Timer {
    id: darkModeMonitorRetry
    interval: 5000
    onTriggered: darkModeMonitor.running = true
  }

  property var lightPalette: ({})
  property var darkPalette: ({})
  readonly property bool dynamicPaletteLoaded: Object.keys(lightPalette).length > 0 && Object.keys(darkPalette).length > 0
  // 0 = auto, 1 = light, 2 = dark; Settings is the persisted owner.
  property int themePreference: Settings.themePreference
  property bool systemDark: false
  property bool darkMode: themePreference === 1 ? false : (themePreference === 2 ? true : systemDark)

  readonly property bool fixedPaletteActive: Settings.colorSource === "fixed"
  readonly property bool openshellPaletteActive: fixedPaletteActive && Settings.colorPalette === "openshell"
  readonly property string resolvedPaletteVariant: PaletteCatalog.resolveVariant(
    Settings.colorPalette,
    Settings.colorVariant,
    darkMode
  )

  // OpenShell uses the same neutral roles on the clock bar and its popovers.
  readonly property color barSurface: openshellPaletteActive ? background : (darkMode ? "#141414" : "#f4f3ef")
  readonly property color barSelection: openshellPaletteActive ? surfaceContainerHighest : (darkMode ? "#292929" : "#e2e0da")
  readonly property color barText: openshellPaletteActive ? tertiary : (darkMode ? "#e6e5e0" : "#242422")
  readonly property color barMuted: openshellPaletteActive ? fgSurfaceVariant : (darkMode ? "#a6a5a0" : "#5e5d59")
  readonly property color barRule: openshellPaletteActive ? outlineVariant : (darkMode ? "#313131" : "#d4d2cc")


  function applyContrast(palette) {
    if (!palette || !palette.on_surface || Settings.colorContrast === "standard") return palette

    var adjusted = {}
    for (var key in palette) adjusted[key] = palette[key]

    if (Settings.colorContrast === "medium" || Settings.colorContrast === "high") {
      adjusted.on_surface_variant = palette.on_surface
      adjusted.outline = palette.on_surface_variant
      adjusted.outline_variant = palette.outline
    }
    if (Settings.colorContrast === "high") {
      adjusted.outline = palette.on_surface
      adjusted.outline_variant = palette.on_surface_variant
    }
    return adjusted
  }

  function colorChannelHex(channel) {
    var value = Math.round(Math.max(0, Math.min(1, Number(channel))) * 255)
    var encoded = value.toString(16)
    return encoded.length === 1 ? "0" + encoded : encoded
  }

  // QML promotes palette strings to color values when they pass through a
  // QObject. Keep the shared Matugen cache a portable hex-color document so
  // shell scripts and other generators do not receive QML's expanded color
  // object representation.
  function serializePaletteColor(value) {
    if (typeof value === "string") return value
    if (value && value.r !== undefined && value.g !== undefined && value.b !== undefined) {
      var hex = "#" + colorChannelHex(value.r)
        + colorChannelHex(value.g) + colorChannelHex(value.b)
      if (value.a !== undefined && Number(value.a) < 0.999) {
        hex += colorChannelHex(value.a)
      }
      return hex
    }
    return value
  }

  function selectedPalette(mode) {
    var palette
    if (Settings.colorSource === "fixed") {
      palette = PaletteCatalog.palette(Settings.colorPalette, Settings.colorVariant, mode === "dark")
    } else {
      palette = mode === "dark" ? darkPalette : lightPalette
    }
    return applyContrast(palette)
  }

  // Matugen's JSON renderer consumes the same two-mode semantic role maps
  // that the shared desktop generators read. The source_color marker is
  // required by Matugen even though fixed palettes already contain every
  // resolved role.
  function matugenPaletteForMode(mode) {
    var palette = selectedPalette(mode)
    if (!palette) return null

    var normalized = {}
    for (var key in palette) normalized[key] = serializePaletteColor(palette[key])
    if (!normalized.source_color) normalized.source_color = normalized.primary
    return normalized
  }

  function fixedPaletteDocument() {
    if (!fixedPaletteActive) return ""

    var light = matugenPaletteForMode("light")
    var dark = matugenPaletteForMode("dark")
    if (!light || !dark || !light.source_color || !dark.source_color) return ""

    return JSON.stringify({
      _seed: "fixed:" + Settings.colorPalette + ":" + resolvedPaletteVariant
        + ":" + Settings.colorContrast,
      "scheme-expressive": {
        light: light,
        dark: dark
      }
    })
  }

  function writeFixedMatugenPalette() {
    var document = fixedPaletteDocument()
    if (!document) return false

    fixedMatugenPalette.setText(document)
    return true
  }

  function paletteRole(mode, key, fallback) {
    var palette = selectedPalette(mode)
    var value = palette ? palette[key] : null
    return value !== undefined && value !== null && value !== "" ? value : fallback
  }

  function loadMatugenPalette() {
    var raw = matugenPalette.text()
    if (!raw) return

    try {
      var document = JSON.parse(raw)
      var scheme = document["scheme-expressive"] || document
      if (!scheme.light || !scheme.dark) {
        lightPalette = ({})
        darkPalette = ({})
        return
      }

      // Copy the role maps before publishing them. This keeps the resolved
      // bindings dependent on one complete light/dark snapshot instead of a
      // partially updated FileView object while Matugen is writing its cache.
      lightPalette = Object.assign({}, scheme.light)
      darkPalette = Object.assign({}, scheme.dark)
    } catch (error) {
      lightPalette = ({})
      darkPalette = ({})
    }
  }

  function reloadMatugenPalette() {
    matugenPalette.reload()
  }

  property var matugenPalette: FileView {
    path: Quickshell.env("HOME") + "/.cache/matugen/current_palette.json"
    watchChanges: true
    preload: true
    printErrors: false
    onLoaded: colors.loadMatugenPalette()
    onTextChanged: colors.loadMatugenPalette()
    onFileChanged: colors.loadMatugenPalette()
  }

  property var fixedMatugenPalette: FileView {
    path: Quickshell.env("HOME") + "/.cache/matugen/fixed_palette.json"
    atomicWrites: true
    printErrors: false
    onSaved: {
      colors.fixedPaletteSaved()
    }
    onSaveFailed: function(error) {
      colors.fixedPaletteSaveFailed(error)
    }
  }

  // Light Material roles.
  readonly property color l_background:                 "#fff8f7"
  readonly property color l_surface:                   "#fff8f7"
  readonly property color l_surfaceDim:                "#ead5d8"
  readonly property color l_surfaceBright:             "#fff8f7"
  readonly property color l_surfaceContainerLowest:    "#ffffff"
  readonly property color l_surfaceContainerLow:       "#fff1f2"
  readonly property color l_surfaceContainer:           "#fee9ec"
  readonly property color l_surfaceContainerHigh:       "#f9e3e6"
  readonly property color l_surfaceContainerHighest:    "#f3dde0"
  readonly property color l_surfaceVariant:            "#fadbe0"
  readonly property color l_primary:                   "#006684"
  readonly property color l_onPrimary:                 "#ffffff"
  readonly property color l_primaryContainer:          "#bee9ff"
  readonly property color l_onPrimaryContainer:        "#001f2a"
  readonly property color l_secondary:                 "#825245"
  readonly property color l_onSecondary:               "#ffffff"
  readonly property color l_secondaryContainer:        "#ffdbd1"
  readonly property color l_onSecondaryContainer:      "#321208"
  readonly property color l_tertiary:                  "#636121"
  readonly property color l_onTertiary:                "#ffffff"
  readonly property color l_tertiaryContainer:         "#eae698"
  readonly property color l_onTertiaryContainer:       "#1e1d00"
  readonly property color l_error:                     "#ba1a1a"
  readonly property color l_onError:                   "#ffffff"
  readonly property color l_errorContainer:            "#ffdad6"
  readonly property color l_onErrorContainer:          "#410002"
  readonly property color l_onSurface:                 "#24191b"
  readonly property color l_onSurfaceVariant:          "#564146"
  readonly property color l_outline:                   "#8a7175"
  readonly property color l_outlineVariant:            "#ddbfc4"
  readonly property color l_inverseSurface:            "#3a3032"
  readonly property color l_inverseOnSurface:          "#fff0f1"
  readonly property color l_inversePrimary:            "#80d1f5"
  readonly property color l_shadow:                    "#000000"
  readonly property color l_scrim:                     "#000000"

  // Dark Material roles.
  readonly property color d_background:                 "#1b1013"
  readonly property color d_surface:                   "#1b1013"
  readonly property color d_surfaceDim:                "#1b1013"
  readonly property color d_surfaceBright:             "#433638"
  readonly property color d_surfaceContainerLowest:    "#150b0e"
  readonly property color d_surfaceContainerLow:       "#23181b"
  readonly property color d_surfaceContainer:           "#281d1f"
  readonly property color d_surfaceContainerHigh:       "#332729"
  readonly property color d_surfaceContainerHighest:    "#3f3134"
  readonly property color d_surfaceVariant:            "#564146"
  readonly property color d_primary:                   "#80d1f5"
  readonly property color d_onPrimary:                 "#003546"
  readonly property color d_primaryContainer:          "#004d64"
  readonly property color d_onPrimaryContainer:        "#bee9ff"
  readonly property color d_secondary:                 "#f5b8a8"
  readonly property color d_onSecondary:               "#4c261b"
  readonly property color d_secondaryContainer:        "#663c30"
  readonly property color d_onSecondaryContainer:      "#ffdbd1"
  readonly property color d_tertiary:                  "#ceca7e"
  readonly property color d_onTertiary:                "#343200"
  readonly property color d_tertiaryContainer:         "#4b4909"
  readonly property color d_onTertiaryContainer:       "#eae698"
  readonly property color d_error:                     "#ffb4ab"
  readonly property color d_onError:                   "#690005"
  readonly property color d_errorContainer:            "#93000a"
  readonly property color d_onErrorContainer:          "#ffdad6"
  readonly property color d_onSurface:                 "#f3dde0"
  readonly property color d_onSurfaceVariant:          "#ddbfc4"
  readonly property color d_outline:                   "#a58a8f"
  readonly property color d_outlineVariant:            "#564146"
  readonly property color d_inverseSurface:            "#f3dde0"
  readonly property color d_inverseOnSurface:          "#3a3032"
  readonly property color d_inversePrimary:            "#006684"
  readonly property color d_shadow:                    "#000000"
  readonly property color d_scrim:                     "#000000"

  // Resolved surface and content roles: Matugen or the fixed palette, with
  // authored fallbacks.
  property color background:                 paletteRole(darkMode ? "dark" : "light", "background", darkMode ? d_background : l_background)
  property color surface:                   paletteRole(darkMode ? "dark" : "light", "surface", darkMode ? d_surface : l_surface)
  property color surfaceContainerLow:       paletteRole(darkMode ? "dark" : "light", "surface_container_low", darkMode ? d_surfaceContainerLow : l_surfaceContainerLow)
  property color surfaceContainer:          paletteRole(darkMode ? "dark" : "light", "surface_container", darkMode ? d_surfaceContainer : l_surfaceContainer)
  readonly property color panelSurface: openshellPaletteActive ? surfaceContainer : surface
  property color surfaceContainerHigh:      paletteRole(darkMode ? "dark" : "light", "surface_container_high", darkMode ? d_surfaceContainerHigh : l_surfaceContainerHigh)
  property color surfaceContainerHighest:   paletteRole(darkMode ? "dark" : "light", "surface_container_highest", darkMode ? d_surfaceContainerHighest : l_surfaceContainerHighest)
  property color primary:                   paletteRole(darkMode ? "dark" : "light", "primary", darkMode ? d_primary : l_primary)
  readonly property color focusAccent: paletteRole(darkMode ? "dark" : "light", "focus_accent", primary)
  property color fgPrimary:                 paletteRole(darkMode ? "dark" : "light", "on_primary", darkMode ? d_onPrimary : l_onPrimary)
  property color secondary:                 paletteRole(darkMode ? "dark" : "light", "secondary", darkMode ? d_secondary : l_secondary)
  property color tertiary:                  paletteRole(darkMode ? "dark" : "light", "tertiary", darkMode ? d_tertiary : l_tertiary)
  property color error:                    paletteRole(darkMode ? "dark" : "light", "error", darkMode ? d_error : l_error)
  property color fgSurface:                paletteRole(darkMode ? "dark" : "light", "on_surface", darkMode ? d_onSurface : l_onSurface)
  property color fgSurfaceVariant:         paletteRole(darkMode ? "dark" : "light", "on_surface_variant", darkMode ? d_onSurfaceVariant : l_onSurfaceVariant)
  property color outline:                 paletteRole(darkMode ? "dark" : "light", "outline", darkMode ? d_outline : l_outline)
  property color outlineVariant:          paletteRole(darkMode ? "dark" : "light", "outline_variant", darkMode ? d_outlineVariant : l_outlineVariant)
  property color shadow:                  paletteRole(darkMode ? "dark" : "light", "shadow", darkMode ? d_shadow : l_shadow)
  property color scrim:                   paletteRole(darkMode ? "dark" : "light", "scrim", darkMode ? d_scrim : l_scrim)

  // State layers, derived from the active semantic colors.
  property color hoverOverlay:             Qt.rgba(fgSurface.r, fgSurface.g, fgSurface.b, 0.08)
  property color pressOverlay:             Qt.rgba(fgSurface.r, fgSurface.g, fgSurface.b, 0.12)
  property color focusOverlay:             Qt.rgba(focusAccent.r, focusAccent.g, focusAccent.b, 0.12)
}
