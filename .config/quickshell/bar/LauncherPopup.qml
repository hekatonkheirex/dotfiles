import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._WlrLayerShell
import Quickshell.Io
import "primitives"
import "../config"
import "../config/LauncherLayout.js" as LauncherLayout
import "../config/launcher/Calc.js" as Calc
import "../config/launcher/Rank.js" as Rank
import "../config/launcher/Frecency.js" as Frecency
import "../config/launcher/Quicklinks.js" as Quicklinks
import "../config/launcher/Snippets.js" as Snippets
import "../config/launcher/Windows.js" as LauncherWindows
import "../config/launcher/Emoji.js" as Emoji
import "../config/launcher/EmojiData.js" as EmojiData
import "../config/launcher/Root.js" as LauncherRoot
import "../config/launcher/ActionPanel.js" as ActionPanel

PanelWindow {
  id: root

  signal dismissed()
  // "@" hands off to the full-width wallpaper filmstrip; the text typed after
  // it travels along as the initial jump query.
  signal wallpapersRequested(string query)

  // Compact command rows; shell.qml centers the surrounding Wayland surface.
  readonly property int textPx: Config.dp(10)
  readonly property int rowHeight: Math.round(textPx * 1.5) + 2 * Config.dp(5)
  readonly property int frameInset: Config.spacingMedium
  implicitWidth: LauncherLayout.windowWidth(Screen.width, Config.dp(LauncherLayout.WIDTH_DP), Config.spacingPage)
  visible: false
  // Keep the Wayland surface still while search results resize the visible panel.
  implicitHeight: screenH - Config.spacingPage
  mask: Region { item: bg }

  Behavior on implicitWidth {
    NumberAnimation {
      duration: Config.motionMedium
      easing.type: Easing.OutCubic
    }
  }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: Config.layerNamespace("popup")
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.focusable: true
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

  property int screenH: Screen.desktopAvailableHeight

  readonly property var selectedResult: filteredModel.count > 0
    && selectedIndex >= 0 && selectedIndex < filteredModel.count ? filteredModel.get(selectedIndex) : null
  readonly property var panelActions: ActionPanel.actionsFor(selectedResult ? {
    kind: selectedResult.kind, terminal: selectedResult.terminal, name: selectedResult.name
  } : null, { canType: true })

  function activateSelection() {
    if (!root.selectedResult || root.panelActions.length === 0) return
    root.runPanelAction(root.panelActions[0].id)
  }

  function payloadOf(result) {
    try { return JSON.parse(result.payload || "{}") } catch (e) { return {} }
  }

  function copyText(text) {
    Quickshell.execDetached(["wl-copy", "--", text])
  }

  // Types the text into whatever window regains focus once the launcher hides.
  function typeText(text) {
    Quickshell.execDetached(["sh", "-c", "sleep 0.25; exec wtype -- \"$1\"", "launcher-type", text])
  }

  function runPanelAction(id) {
    var result = root.selectedResult
    if (!result) return
    var data = root.payloadOf(result)
    switch (id) {
      case "open":
        root.remember(result.itemId)
        root.launchApp(result.argv, result.terminal)
        return
      case "open-terminal":
        root.remember(result.itemId)
        root.launchApp(result.argv, true)
        return
      case "copy-command":
        root.copyText(root.launchCommandText(result.argv))
        break
      case "copy":
        root.remember(result.itemId)
        root.copyText(data.text || "")
        break
      case "copy-expression":
        root.copyText(data.expression || "")
        break
      case "paste":
        root.remember(result.itemId)
        root.typeText(data.text || "")
        break
      case "open-url":
        root.remember(result.itemId)
        Quickshell.execDetached(["xdg-open", data.url || ""])
        break
      case "copy-url":
        root.copyText(data.url || "")
        break
      case "focus-window":
        Quickshell.execDetached(data.focusArgv || [])
        break
      case "close-window":
        Quickshell.execDetached(data.closeArgv || [])
        break
      case "restore":
        root.restoreClipboardEntry(result.clipboardLine)
        return
      case "delete-clipboard":
        root.deleteClipboardEntry(result.clipboardLine)
        return
      case "run-action":
        root.remember(result.itemId)
        root.runAction(result.actionId)
        return
      case "run-command":
        root.remember(result.itemId)
        Quickshell.execDetached(data.argv || [])
        break
      default:
        return
    }
    dismissed()
  }

  function launchCommandText(argv) {
    // Copy runnable arguments, not the desktop file's %U/%F template.
    return root.normalizeArgv(argv).map(function(arg) {
      return "'" + arg.replace(/'/g, "'\\''") + "'"
    }).join(" ")
  }

  ListModel {
    id: filteredModel

    // Keep one stable role schema while switching between apps, actions, and
    // wallpapers. Without this, roles introduced by a later append can be
    // unavailable to existing delegates and resolve as undefined.
    ListElement {
      kind: "app"
      actionId: ""
      name: ""
      comment: ""
      keywords: ""
      generic_name: ""
      categories: ""
      icon: ""
      path: ""
      exec: ""
      terminal: false
      // ListModel roles are type-stable. QML converts arrays retrieved through
      // ListModel.get() to QObject values, so keep the transport form as JSON
      // text and decode it only at the process-launch boundary.
      argv: ""
      clipboardLine: ""
      clipboardPreview: ""
      clipboardMime: ""
      itemId: ""
      tag: ""
      glyph: ""
      // JSON text for the same reason as argv: provider-specific data
      // (URL, text, window id, argv) crosses the ListModel as a string.
      payload: ""
    }
  }
  ListModel {
    id: actionModel

    ListElement {
      kind: "action"
      actionId: "quickmenu"
      name: "Power Options"
      comment: "Log out, restart, sleep, or shut down"
      keywords: "quick menu power options logout restart sleep shutdown"
      icon: "power_settings_new"
    }
    ListElement {
      kind: "action"
      actionId: "settings"
      name: "Settings"
      comment: "Appearance, account, and general preferences"
      keywords: "settings preferences appearance account general dashboard"
      icon: "settings"
    }
    ListElement {
      kind: "action"
      actionId: "lock"
      name: "Lock session"
      comment: "Lock the desktop"
      keywords: "lock screen security"
      icon: "lock"
    }
    ListElement {
      kind: "action"
      actionId: "theme-auto"
      name: "Automatic theme"
      comment: "Follow the wallpaper brightness"
      keywords: "theme mode light dark system"
      icon: "brightness_auto"
    }
    ListElement {
      kind: "action"
      actionId: "theme-light"
      name: "Light theme"
      comment: "Use the light desktop theme"
      keywords: "theme mode light"
      icon: "light_mode"
    }
    ListElement {
      kind: "action"
      actionId: "theme-dark"
      name: "Dark theme"
      comment: "Use the dark desktop theme"
      keywords: "theme mode dark"
      icon: "dark_mode"
    }
    ListElement {
      kind: "action"
      actionId: "clipboard-open"
      name: "Clipboard history"
      comment: "Search and restore copied entries"
      keywords: "clipboard copy paste history provider"
      icon: "content_paste"
    }
    ListElement {
      kind: "action"
      actionId: "capture-screen"
      name: "Capture screen"
      comment: "Save a screenshot and copy it to the clipboard"
      keywords: "screenshot capture screen clipboard image"
      icon: "screenshot_monitor"
    }
    ListElement {
      kind: "action"
      actionId: "capture-region"
      name: "Capture region"
      comment: "Select a region, save it, and copy it to the clipboard"
      keywords: "screenshot capture region select clipboard image"
      icon: "crop"
    }
  }
  ListModel { id: clipboardModel }

  // Launcher providers. Plain JS arrays, not ListModels: they are rebuilt
  // wholesale and ranked in config/launcher/*.js.
  property var appEntries: []
  property var commandEntries: []
  property var windowEntries: []
  readonly property var emojiEntries: Emoji.toItems(EmojiData.EMOJI)
  property var userData: ({ aliases: {}, quicklinks: [], snippets: [] })
  readonly property var linkList: Quicklinks.merge(userData.quicklinks)
  readonly property var snippetList: Snippets.normalize(userData.snippets)
  property var desktopEntries: []
  property var historyStore: ({})
  property var boostMap: ({})
  property string clipText: ""
  readonly property bool needsClipboardText: JSON.stringify(userData.snippets).indexOf("{clipboard}") !== -1
    || JSON.stringify(userData.quicklinks).indexOf("{clipboard}") !== -1

  property string searchText: ""
  property int selectedIndex: 0
  property bool clipboardLoaded: false
  property bool clipboardLoading: false
  property bool clipboardWipeArmed: false
  property bool clipboardWipeRunning: false
  property string clipboardStatus: ""
  readonly property bool actionMode: searchText.trim().startsWith(">")
  readonly property bool wallpaperMode: searchText.trim().startsWith("@")
  readonly property bool clipboardMode: searchText.trim().startsWith(";")
  readonly property bool emojiMode: searchText.trim().startsWith(":")

  onWallpaperModeChanged: {
    if (!root.wallpaperMode) return
    root.wallpapersRequested(root.searchText.trim().substring(1).trim())
    root.dismissed()
  }
  Process {
    id: desktopProc
    command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/bin/desktop-parser.py"]
    running: false

    stdout: StdioCollector {
      id: stdoutCollector
      onStreamFinished: {
        var txt = text
        if (txt.length > 0) {
          try {
            root.desktopEntries = JSON.parse(txt)
            root.rebuildApps()
            if (visible) filterApps()
          } catch (e) { print("LauncherPopup parse error:", e) }
        }
      }
    }
  }

  Process {
    id: clipboardProc
    command: ["sh", "-c", "if command -v cliphist >/dev/null 2>&1; then cliphist list; fi"]
    running: false

    stdout: StdioCollector {
      onStreamFinished: {
        clipboardModel.clear()
        var lines = (text || "").split(/\r?\n/)
        for (var i = 0; i < lines.length; i++) {
          var rawLine = lines[i].replace(/\r$/, "")
          if (rawLine === "") continue

          var separator = rawLine.indexOf("\t")
          var preview = separator >= 0 ? rawLine.substring(separator + 1) : rawLine
          clipboardModel.append({
            kind: "clipboard",
            actionId: "",
            name: root.clipboardDisplayText(preview),
            comment: "Press Enter to restore this entry",
            keywords: "clipboard copy paste " + preview,
            generic_name: "",
            categories: "",
            icon: root.clipboardMime(preview) === "image" ? "image" : "content_paste",
            path: "",
            exec: "",
            terminal: false,
            clipboardLine: rawLine,
            clipboardPreview: root.clipboardDisplayText(preview),
            clipboardMime: root.clipboardMime(preview)
          })
        }
        root.clipboardLoaded = true
        root.clipboardLoading = false
        if (root.visible && root.clipboardMode) root.filterApps()
      }
    }

    onRunningChanged: {
      if (running) root.clipboardLoading = true
    }
  }

  Process {
    id: clipboardWipeProc
    command: ["sh", "-c", "if command -v cliphist >/dev/null 2>&1; then exec cliphist wipe; else exit 127; fi"]
    running: false

    onExited: (exitCode) => {
      root.clipboardWipeRunning = false
      if (exitCode === 0) {
        clipboardModel.clear()
        root.clipboardLoaded = false
        root.clipboardLoading = false
        root.clipboardStatus = "Clipboard history cleared"
        root.filterApps()
        clipboardRefreshTimer.restart()
      } else {
        root.clipboardStatus = "Could not clear clipboard history"
        root.filterApps()
      }
    }
  }

  FileView {
    id: userFile
    path: Quickshell.env("HOME") + "/.config/quickshell/launcher.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      root.userData = LauncherRoot.parseUserData(text())
      root.rebuildApps()
    }
    // No launcher.json is the normal state: defaults only.
  }

  FileView {
    id: historyFile
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell/launcher-history.json"
    atomicWrites: true
    printErrors: false
    onLoaded: {
      root.historyStore = Frecency.parse(text())
      root.boostMap = Frecency.boosts(root.historyStore, Date.now())
    }
  }

  Process {
    id: windowsProc
    command: ["sh", "-c", "NIRI_SOCKET=$(ls -t /run/user/$(id -u)/niri.*.sock 2>/dev/null | head -1) exec niri msg -j windows"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: {
        root.buildWindowEntries(LauncherWindows.parse(text))
        if (root.visible && root.searchText !== "") root.filterApps()
      }
    }
  }

  // Only read when a snippet or quicklink uses {clipboard}.
  Process {
    id: clipTextProc
    command: ["sh", "-c", "wl-paste --no-newline --type text 2>/dev/null | head -c 2000"]
    running: false
    stdout: StdioCollector {
      onStreamFinished: root.clipText = text
    }
  }

  Component.onCompleted: {
    filteredModel.clear()
    root.commandEntries = root.buildCommandEntries()
    Quickshell.execDetached(["mkdir", "-p", (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell"])
    Qt.application.activeChanged.connect(function() {
      if (!Qt.application.active && root.visible && Config.isNiri) root.dismissed()
    })
  }

  function launchApp(argv, terminal) {
    var args = root.normalizeArgv(argv)
    if (args.length === 0) {
      root.dismissed()
      return
    }
    var command = terminal ? ["kitty", "-e"].concat(args) : args
    Quickshell.execDetached(command)
    dismissed()
  }

  function normalizeArgv(value) {
    var args = value
    if (typeof args === "string") {
      try {
        args = JSON.parse(args)
      } catch (e) {
        return []
      }
    }
    if (!Array.isArray(args)) return []

    var normalized = []
    for (var i = 0; i < args.length; i++) {
      if (typeof args[i] === "string") normalized.push(args[i])
    }
    return normalized
  }

  function serializeArgv(value) {
    return JSON.stringify(root.normalizeArgv(value))
  }

  function runLauncherScript(name) {
    Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/quickshell/scripts/" + name])
  }

  function setThemeMode(preference) {
    Settings.themePreference = preference
    Settings.save()
  }

  function appendFilteredResult(item, fallbackKind) {
    filteredModel.append({
      kind: item.kind || fallbackKind,
      actionId: item.actionId || "",
      name: item.name || "",
      comment: item.comment || "",
      keywords: item.keywords || "",
      generic_name: item.generic_name || "",
      categories: item.categories || "",
      icon: item.icon || "",
      path: item.path || "",
      exec: item.exec || "",
      terminal: item.terminal === true,
      argv: root.serializeArgv(item.argv),
      clipboardLine: item.clipboardLine || "",
      clipboardPreview: item.clipboardPreview || "",
      clipboardMime: item.clipboardMime || "",
      itemId: item.id || "",
      tag: item.tag || "",
      glyph: item.glyph || "",
      payload: JSON.stringify(item.payload || {})
    })
  }

  function rebuildApps() {
    root.appEntries = LauncherRoot.appItems(root.desktopEntries, root.userData.aliases)
  }

  function buildCommandEntries() {
    var out = []
    for (var i = 0; i < actionModel.count; i++) {
      var a = actionModel.get(i)
      out.push({
        id: "cmd:" + a.actionId, kind: "action", actionId: a.actionId, name: a.name, comment: a.comment,
        keywords: a.keywords, icon: a.icon, tag: "Command", payload: {}
      })
    }
    return out
  }

  function remember(id) {
    if (!LauncherRoot.shouldRemember(id)) return
    root.historyStore = Frecency.record(root.historyStore, id, Date.now())
    root.boostMap = Frecency.boosts(root.historyStore, Date.now())
    historyFile.setText(JSON.stringify(root.historyStore))
  }

  function buildWindowEntries(windows) {
    var names = {}
    for (var i = 0; i < root.desktopEntries.length; i++) {
      var d = root.desktopEntries[i]
      names[String(d.name).toLowerCase()] = d.name
    }
    var focused = WindowService.focusedWindowId
    root.windowEntries = LauncherWindows.toItems(windows, names).concat(LauncherWindows.layoutItems(focused))
  }

  function keywordLinkFor(text) {
    var m = Quicklinks.matchKeyword(root.linkList, text)
    return m ? Quicklinks.keywordItem(m, root.clipText) : null
  }

  function clipboardDisplayText(value) {
    var clean = String(value || "").replace(/\s+/g, " ").trim()
    if (clean === "") return "(empty clipboard entry)"
    return clean.length > 120 ? clean.substring(0, 117) + "…" : clean
  }

  function clipboardMime(value) {
    var clean = String(value || "").toLowerCase()
    return clean.indexOf("image/") === 0 || clean.indexOf("[image") === 0 ? "image" : "text"
  }

  function refreshClipboard() {
    if (!root.clipboardMode || clipboardProc.running) return
    root.clipboardLoaded = false
    root.clipboardLoading = true
    clipboardModel.clear()
    clipboardProc.running = true
  }

  function requestClipboardWipe() {
    if (root.clipboardWipeRunning) return

    if (root.clipboardWipeArmed) {
      root.clipboardWipeArmed = false
      root.clipboardStatus = "Clearing clipboard history…"
      root.clipboardWipeRunning = true
      clipboardWipeProc.running = true
      root.filterApps()
      return
    }

    root.clipboardStatus = ""
    root.clipboardWipeArmed = true
    clipboardWipeTimer.restart()
    root.filterApps()
  }

  function deleteClipboardEntry(line) {
    if (!line) return
    Quickshell.execDetached(["sh", "-c",
      "if command -v cliphist >/dev/null 2>&1; then printf '%s\\n' \"$1\" | cliphist delete; fi",
      "clipboard-delete", line])
    clipboardModel.clear()
    root.clipboardLoaded = false
    root.filterApps()
    clipboardRefreshTimer.restart()
  }

  function restoreClipboardEntry(line) {
    if (!line) return
    Quickshell.execDetached(["sh", "-c",
      "if command -v cliphist >/dev/null 2>&1 && command -v wl-copy >/dev/null 2>&1; then printf '%s\\n' \"$1\" | cliphist decode | wl-copy; fi",
      "clipboard-restore", line])
    dismissed()
  }

  function clipboardPreviewForSelection() {
    if (!root.clipboardMode) return ""
    if (root.clipboardStatus !== "") return root.clipboardStatus
    if (filteredModel.count === 0) {
      return root.clipboardLoading ? "Loading clipboard history…" : "No clipboard history available"
    }
    if (root.selectedIndex < 0 || root.selectedIndex >= filteredModel.count) return ""
    var item = filteredModel.get(root.selectedIndex)
    if (item.kind === "clipboard-action") {
      return root.clipboardWipeArmed
        ? "Press Enter again to remove every saved clipboard entry"
        : "Remove every saved clipboard entry"
    }
    return item.kind === "clipboard" ? item.clipboardPreview : ""
  }

  function filterClipboardResults(query) {
    var matches = []
    for (var i = 0; i < clipboardModel.count; i++) {
      var item = clipboardModel.get(i)
      var score = scoreSpecialResult(item, query)
      if (score > 0) matches.push({ item: item, score: score })
    }

    var wipeAction = {
      kind: "clipboard-action",
      actionId: "clipboard-wipe",
      name: root.clipboardWipeRunning
        ? "Clearing clipboard history…"
        : (root.clipboardWipeArmed ? "Confirm clear clipboard history" : "Clear clipboard history"),
      comment: root.clipboardWipeRunning
        ? "Waiting for cliphist to finish"
        : (root.clipboardWipeArmed
        ? "Press Enter again to remove all saved entries"
        : "Remove all saved clipboard entries"),
      keywords: "clipboard clear wipe history delete",
      icon: root.clipboardWipeRunning ? "sync" : (root.clipboardWipeArmed ? "warning" : "delete_sweep")
    }
    var wipeScore = scoreSpecialResult(wipeAction, query)
    // Keep the destructive action available in the normal `;` view even when
    // the history is empty or the user has not typed a filter yet. A previous
    // score adjustment reduced the empty-query score to zero, which removed
    // the action from the model entirely.
    if (!query) {
      // Keep the action above the history entries so it remains reachable in
      // the constrained launcher viewport without requiring a long scroll.
      matches.push({ item: wipeAction, score: 2 })
    } else if (wipeScore > 0) {
      matches.push({ item: wipeAction, score: wipeScore })
    }

    matches.sort(function(a, b) {
      if (b.score !== a.score) return b.score - a.score
      return a.item.name.localeCompare(b.item.name)
    })

    for (var j = 0; j < matches.length; j++) appendFilteredResult(matches[j].item, matches[j].item.kind)
    selectedIndex = Math.max(0, Math.min(selectedIndex, filteredModel.count - 1))
  }

  function runAction(actionId) {
    switch (actionId) {
      case "quickmenu":
        runLauncherScript("quickmenu")
        break
      case "settings":
        runLauncherScript("settings")
        break
      case "lock":
        runLauncherScript("lock")
        break
      case "theme-auto":
        setThemeMode(0)
        break
      case "theme-light":
        setThemeMode(1)
        break
      case "theme-dark":
        setThemeMode(2)
        break
      case "clipboard-open":
        searchInputControl.text = ";"
        return
      case "capture-screen":
        runCaptureScript("screen")
        break
      case "capture-region":
        runCaptureScript("region")
        break
      case "clipboard-wipe":
        requestClipboardWipe()
        return
      default:
        return
    }
    dismissed()
  }

  function runCaptureScript(mode) {
    Quickshell.execDetached([
      "bash",
      Quickshell.env("HOME") + "/.config/quickshell/scripts/capture-screen.sh",
      mode
    ])
  }

  function scoreSpecialResult(item, query) {
    var name = (item.name || "").toLowerCase()
    var comment = (item.comment || "").toLowerCase()
    var keywords = (item.keywords || "").toLowerCase()
    var score = 0

    if (!query) return 1
    if (name === query) score += 500
    else if (name.indexOf(query) === 0) score += 300
    else if (name.indexOf(query) !== -1) score += 150
    if (comment.indexOf(query) !== -1) score += 80
    if (keywords.indexOf(query) !== -1) score += 60

    var terms = query.split(/\s+/)
    for (var i = 0; i < terms.length; i++) {
      var term = terms[i]
      if (!term) continue
      if (name.indexOf(term) !== -1) score += 25
      else if (comment.indexOf(term) !== -1 || keywords.indexOf(term) !== -1) score += 10
      else return 0
    }
    return score
  }

  function filterSpecialResults(model, query) {
    var matches = []
    for (var i = 0; i < model.count; i++) {
      var item = model.get(i)
      var score = scoreSpecialResult(item, query)
      if (score > 0) matches.push({ item: item, score: score })
    }

    matches.sort(function(a, b) {
      if (b.score !== a.score) return b.score - a.score
      return a.item.name.localeCompare(b.item.name)
    })

    for (var j = 0; j < matches.length; j++) {
      appendFilteredResult(matches[j].item, "action")
    }
    selectedIndex = Math.max(0, Math.min(selectedIndex, filteredModel.count - 1))
  }

  function filterApps() {
    filteredModel.clear()
    var q = searchText.toLowerCase().trim()
    if (q.startsWith(">")) {
      filterSpecialResults(actionModel, q.substring(1).trim())
      return
    }
    if (q.startsWith(";")) {
      filterClipboardResults(q.substring(1).trim())
      if (!clipboardLoaded && !clipboardProc.running) refreshClipboard()
      return
    }
    root.clipboardWipeArmed = false
    root.clipboardLoaded = false
    var typed = searchText.trim()
    var items = LauncherRoot.build({
      query: typed,
      apps: root.appEntries,
      commands: root.commandEntries,
      windows: root.windowEntries,
      snippets: Snippets.toItems(root.snippetList, { now: new Date(), clipboard: root.clipText }),
      links: Quicklinks.toItems(root.linkList),
      emoji: root.emojiEntries,
      calc: Calc.evaluate(typed),
      keywordLink: root.keywordLinkFor(typed),
      fallbacks: Quicklinks.fallbackItems(root.linkList, typed),
      boosts: root.boostMap
    }, Rank.rank)
    for (var j = 0; j < items.length; j++) appendFilteredResult(items[j], items[j].kind)
    selectedIndex = Math.max(0, Math.min(selectedIndex, filteredModel.count - 1))
  }

  Timer {
    id: focusTimer
    interval: 1
    running: visible
    onTriggered: searchInputControl.input.forceActiveFocus()
  }

  Timer {
    id: focusCheck
    interval: 300
    running: visible
    repeat: true
    onTriggered: {
      var window = searchInputControl.Window.window
      if (window && !window.active && !resultMenu.opened) {
        stop()
        dismissed()
      }
    }
  }

  onVisibleChanged: {
    if (visible) {
      searchInputControl.text = ""
      searchText = ""
      selectedIndex = 0
      filteredModel.clear()
      clipboardModel.clear()
      clipboardLoaded = false
      clipboardLoading = false
      clipboardWipeArmed = false
      clipboardWipeRunning = false
      clipboardStatus = ""
      root.boostMap = Frecency.boosts(root.historyStore, Date.now())
      root.appEntries = []
      desktopProc.running = true
      windowsProc.running = true
      if (root.needsClipboardText) clipTextProc.running = true
      root.filterApps()
      if (Config.reducedMotion) {
        materialEntryAnimation.stop()
        scaleTransform.xScale = 1.0
        scaleTransform.yScale = 1.0
        transX.x = 0
        bg.opacity = 1.0
      } else {
        materialEntryAnimation.restart()
      }
    } else {
      resultMenu.close()
      if (clipboardProc.running) clipboardProc.running = false
      clipboardWipeTimer.stop()
      clipboardRefreshTimer.stop()
    }
  }

  Timer {
    id: clipboardWipeTimer
    interval: 5000
    repeat: false
    onTriggered: {
      root.clipboardWipeArmed = false
      if (root.clipboardMode) root.filterApps()
    }
  }

  Timer {
    id: clipboardRefreshTimer
    interval: 180
    repeat: false
    onTriggered: root.refreshClipboard()
  }

  Rectangle {
    id: bg
    anchors.centerIn: parent
    width: parent.width
    height: Math.min(parent.height, clipItem.implicitHeight + 2 * root.frameInset)
    clip: true

    Behavior on height {
      enabled: root.visible && !Config.reducedMotion
      SmoothedAnimation {
        duration: 2 * Config.motionMedium
        velocity: -1
      }
    }
    color: Colors.panelSurface
    border.width: 1
    border.color: Colors.outlineVariant

    transform: [
      Translate { id: transX; x: 0 },
      Scale { id: scaleTransform; origin.x: bg.width / 2; origin.y: bg.height / 2; xScale: 1.0; yScale: 1.0 }
    ]

    SurfaceEntrance {
      id: materialEntryAnimation
      surfaceTarget: bg
      scaleTarget: scaleTransform
      translationTarget: transX
    }

    ColumnLayout {
      id: clipItem
      anchors { fill: parent; margins: root.frameInset }
      spacing: 0

      Shortcut {
        sequence: "Ctrl+F"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: {
          searchInputControl.input.forceActiveFocus()
          searchInputControl.input.selectAll()
        }
      }
      Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: {
          if (resultMenu.opened) {
            resultMenu.close()
            searchInputControl.input.forceActiveFocus()
          } else root.dismissed()
        }
      }
      Shortcut {
        sequences: ["Ctrl+K", "Shift+F10", "Menu"]
        context: Qt.WindowShortcut
        enabled: root.visible && root.selectedResult !== null
        onActivated: resultMenu.popup(appList, appList.width / 2, appList.height / 2)
      }
      // Existing next/previous and accept aliases.
      Shortcut {
        sequences: ["Ctrl+N", "Alt+J", "Tab"]
        context: Qt.WindowShortcut
        enabled: root.visible && !resultMenu.opened
        onActivated: root.moveSelection(1)
      }
      Shortcut {
        sequences: ["Ctrl+P", "Alt+K", "Backtab"]
        context: Qt.WindowShortcut
        enabled: root.visible && !resultMenu.opened
        onActivated: root.moveSelection(-1)
      }
      Shortcut {
        sequences: ["Ctrl+M", "Alt+M", "Alt+A"]
        context: Qt.WindowShortcut
        enabled: root.visible && !resultMenu.opened
        onActivated: root.activateSelection()
      }

      Menu {
        id: resultMenu
        width: Math.min(280, bg.width - Config.spacingMedium * 2)
        topMargin: bg.y
        bottomMargin: bg.y
        background: Rectangle {
          radius: Config.radius
          color: Colors.surfaceContainerHigh
          border.width: 1
          border.color: Colors.outlineVariant
        }
        Instantiator {
          model: root.panelActions
          delegate: DesktopMenuItem {
            required property var modelData
            text: modelData.label
            onTriggered: root.runPanelAction(modelData.id)
          }
          onObjectAdded: function(index, object) { resultMenu.insertItem(index, object) }
          onObjectRemoved: function(index, object) { resultMenu.removeItem(object) }
        }
      }

      // The prompt carries the accent; result rows stay quiet until selected.
      TextFieldControl {
        id: searchInputControl
        objectName: "inputbar"
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        Layout.minimumHeight: implicitHeight
        Layout.margins: 0
        plain: true
        color: Colors.openshellPaletteActive ? "transparent" : Colors.surfaceContainer
        leadingGlyph: ">"
        leadingGlyphColor: Colors.primary
        leadingGlyphSize: root.textPx
        textPixelSize: root.textPx
        fontFamily: Config.monoFontFamily
        sidePadding: Config.spacingMedium
        verticalPadding: Config.spacingSmall
        captureHorizontalArrows: false
        onLeftPressed: root.moveSelection(-1)
        onRightPressed: root.moveSelection(1)
        placeholder: root.actionMode ? "Run a shell action..."
          : (root.clipboardMode ? "Search clipboard history..."
          : (root.emojiMode ? "Search emoji..." : "Search apps, windows, snippets, links…"))
        showPlaceholderOnFocus: true
        accessibleName: "Search applications and launcher providers"

        onAccepted: root.activateSelection()
        onEscapePressed: root.dismissed()
        onUpPressed: root.moveSelection(-1)
        onDownPressed: root.moveSelection(1)
      }
      // OpenShell drops the prompt fill; a hairline marks it, in focus blue while typing.
      Rectangle {
        visible: Colors.openshellPaletteActive
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: searchInputControl.input.activeFocus ? Colors.focusAccent : Colors.outlineVariant
      }

      // Provider, result count and shortcuts as one muted status line.
      Rectangle {
        objectName: "message"
        Layout.fillWidth: true
        Layout.preferredHeight: messageText.implicitHeight + 2 * Config.dp(6)
        color: "transparent"
        Text {
          id: messageText
          anchors.fill: parent
          anchors.leftMargin: Config.spacingMedium
          anchors.rightMargin: Config.spacingMedium
          verticalAlignment: Text.AlignVCenter
          text: root.searchText === ""
            ? "↑↓ select · ctrl+k actions    > actions · ; clipboard · : emoji · @ wallpapers"
            : (root.actionMode ? "actions" : root.clipboardMode ? "clipboard" : root.emojiMode ? "emoji" : "search")
              + " · " + filteredModel.count + "   ↑↓ select · enter "
              + (root.panelActions.length > 0 ? root.panelActions[0].label.toLowerCase() : "open") + " · ctrl+k actions"
          color: Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: Config.readableSize(11)
          elide: Text.ElideRight
          maximumLineCount: 1
        }
      }

      Connections {
        target: searchInputControl.input
        function onTextChanged() {
          resultMenu.close()
          root.searchText = searchInputControl.text
          root.selectedIndex = 0
          root.filterApps()
        }
      }

      // Cap the viewport at eight rows; a short result list needs no empty well.
      ListView {
        id: appList
        objectName: "list"
        visible: filteredModel.count > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: LauncherLayout.listHeight(filteredModel.count, root.rowHeight, spacing)
        Layout.minimumHeight: 0
        activeFocusOnTab: false
        Keys.onUpPressed: root.moveSelection(-1)
        Keys.onDownPressed: root.moveSelection(1)
        Keys.onReturnPressed: root.activateSelection()
        Keys.onEnterPressed: root.activateSelection()
        model: filteredModel
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: root.selectedIndex
        spacing: Config.dp(2)

        delegate: Rectangle {
          id: resultRow
          required property int index
          required property var model
          objectName: "row_" + index
          readonly property bool selected: root.selectedIndex === index
          width: appList.width
          height: root.rowHeight
          color: (selected || (rowHover.hovered && Colors.openshellPaletteActive)) ? Colors.surfaceContainerHighest : "transparent"
          HoverHandler { id: rowHover }
          Accessible.role: Accessible.ListItem
          Accessible.name: model.name
          Accessible.description: model.comment || (model.kind === "action" ? "Shell action" : "Application")

          Rectangle {
            width: 2
            height: parent.height
            color: Colors.openshellPaletteActive ? Colors.focusAccent : Colors.primary
            visible: resultRow.selected
          }

          Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Config.spacingMedium
            anchors.right: parent.right
            anchors.rightMargin: Config.spacingMedium + (deleteButton.visible ? deleteButton.width : 0)
              + (tagText.visible ? tagText.width + Config.dp(14) : 0)
            spacing: Config.dp(14)
            Text {
              id: nameText
              objectName: "name"
              text: (resultRow.model.glyph ? resultRow.model.glyph + "  " : "") + resultRow.model.name
              color: Colors.fgSurface
              font.family: Config.monoFontFamily
              font.features: Config.monoFontFeatures
              font.weight: Font.Normal
              font.pixelSize: root.textPx
              elide: Text.ElideRight
              width: Math.min(implicitWidth, parent.width)
            }
            Text {
              visible: resultRow.selected && resultRow.model.comment !== ""
              text: resultRow.model.comment
              width: Math.max(0, parent.width - nameText.width - parent.spacing)
              color: Colors.fgSurfaceVariant
              font.family: Config.monoFontFamily
              font.features: Config.monoFontFeatures
              font.pixelSize: Config.readableSize(Math.round(root.textPx * 0.7))
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideRight
            }
          }

          Text {
            id: tagText
            anchors.right: parent.right
            anchors.rightMargin: Config.spacingMedium + (deleteButton.visible ? deleteButton.width + Config.dp(10) : 0)
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== "" && !root.clipboardMode
            text: resultRow.model.tag.toUpperCase()
            color: Colors.fgSurfaceVariant
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: Config.readableSize(Math.round(root.textPx * 0.6))
            font.letterSpacing: Config.typeMonoTracking
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onClicked: function(m) {
              root.selectedIndex = resultRow.index
              if (m.button === Qt.RightButton) resultMenu.popup(resultRow, m.x, m.y)
              else root.activateSelection()
            }
          }

          IconButton {
            id: deleteButton
            visible: root.clipboardMode && resultRow.model.kind === "clipboard"
            anchors.right: parent.right
            anchors.rightMargin: Config.dp(10)
            anchors.verticalCenter: parent.verticalCenter
            size: 30
            iconSize: 18
            iconLabel: "delete"
            variant: Colors.openshellPaletteActive ? "standard" : "tonal"
            accessibleName: "Delete clipboard entry"
            accessibleDescription: "Delete this entry from clipboard history"
            tooltipText: "Delete clipboard entry"
            onClicked: root.deleteClipboardEntry(resultRow.model.clipboardLine)
          }
        }
      }

      Text {
        Layout.fillWidth: true
        Layout.margins: Config.dp(25)
        visible: !root.clipboardMode && filteredModel.count === 0
        text: "No matching results"
        color: Colors.fgSurfaceVariant
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: Config.readableSize(Config.typeBodyMediumSize, 15)
        wrapMode: Text.Wrap
      }

      Rectangle {
        id: clipboardPreview
        visible: root.clipboardMode
        Layout.fillWidth: true
        Layout.preferredHeight: Colors.openshellPaletteActive ? Math.max(70, previewColumn.implicitHeight + 2 * Config.spacingSmall) : 70
        Layout.margins: Config.dp(10)
        radius: Config.radius
        color: Colors.openshellPaletteActive ? "transparent" : Colors.surfaceContainerLow

        Rectangle {
          visible: Colors.openshellPaletteActive
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          height: 1
          color: Colors.outlineVariant
        }

        ColumnLayout {
          id: previewColumn
          anchors.fill: parent
          anchors.margins: Config.spacingSmall
          spacing: 2

          Text {
            text: "SELECTED PREVIEW"
            color: Colors.fgSurfaceVariant
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: Config.typeLabelSmallSize
            font.letterSpacing: Config.typeMonoTracking
          }

          Text {
            Layout.fillWidth: true
            text: root.clipboardPreviewForSelection()
            color: Colors.fgSurface
            font.family: Config.monoFontFamily
            font.features: Config.monoFontFeatures
            font.pixelSize: Config.readableSize(Config.typeBodyLargeSize, 15)
            lineHeight: 1.5
            elide: Text.ElideRight
            maximumLineCount: 2
            wrapMode: Text.Wrap
          }
        }
      }
    }
  }

  function moveSelection(delta) {
    if (filteredModel.count === 0) return
    selectedIndex = Math.max(0, Math.min(filteredModel.count - 1, selectedIndex + delta))
    ensureVisible(selectedIndex)
  }

  function ensureVisible(idx) {
    appList.positionViewAtIndex(idx, ListView.Contain)
  }
}
