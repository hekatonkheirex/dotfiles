//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Wayland._WlrLayerShell
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import Quickshell.Io
import "config"
import "config/LauncherLayout.js" as LauncherLayout
import "config/TopBarModel.js" as TopBarModel
import "bar"

ShellRoot {
  id: shell

  // Full-width wallpaper filmstrip (bar/WallpaperFilmstrip.qml); toggled by
  // `qs ipc call shell wallpapers`.
  property bool wallpaperFilmstripOpen: false
  property string wallpaperFilmstripQuery: ""

  // Battery low alert — Warning at 20%, Alert at 10%. Persists until manually
  // dismissed or the charger is plugged in (see checkLevel + notifServer capture below).
  QtObject {
    id: batteryAlert
    readonly property string appName: "Battery Monitor"
    property string state: "none" // "none" | "warning" | "alert"
    property var warningNotif: null
    property var alertNotif: null
    property var device: {
      for (var i = 0; i < UPower.devices.count; i++) {
        var d = UPower.devices.get(i)
        if (d.ready && d.isLaptopBattery) return d
      }
      return UPower.displayDevice && UPower.displayDevice.ready ? UPower.displayDevice : null
    }
    property real pct: device ? device.percentage * 100 : 100
    // UPower's own aggregate "running off AC" flag, not the battery's own
    // charge state. This laptop uses a charge threshold/conservation mode
    // that lets the battery sit in "Discharging" down to a floor and then
    // briefly flip to "Charging" to top back up — all while the adapter
    // stays physically connected. Inferring "plugged in" from battery.state
    // followed that sawtooth and dismissed the alert with no user action.
    property bool pluggedIn: !UPower.onBattery

    function dismissWarning() {
      if (warningNotif) { warningNotif.dismiss(); warningNotif = null }
    }
    function dismissAlert() {
      if (alertNotif) { alertNotif.dismiss(); alertNotif = null }
    }

    function checkLevel() {
      if (pluggedIn) {
        dismissWarning()
        dismissAlert()
        state = "none"
        return
      }
      if (pct <= 10) {
        if (state !== "alert") {
          dismissWarning()
          state = "alert"
          Quickshell.execDetached(["notify-send", "-a", appName, "-u", "critical", "-i", "battery-caution", "-t", "0", "Battery Alert", Math.round(pct) + "% remaining — plug in now"])
        }
      } else if (pct <= 20) {
        if (state === "none") {
          state = "warning"
          Quickshell.execDetached(["notify-send", "-a", appName, "-u", "critical", "-i", "battery-caution", "-t", "0", "Battery Warning", Math.round(pct) + "% remaining"])
        }
      }
      // No auto-reset on pct climbing back above 20 while unplugged: UPower's
      // percentage reading wobbles under load. Only plugging in (above) or a
      // manual dismiss clears the notification.
    }

    onPluggedInChanged: checkLevel()
    onPctChanged: checkLevel()
    Component.onCompleted: checkLevel()
  }

  property bool paletteActivationComplete: false
  property bool startupThemeRefreshComplete: false

  function requestLock() {
    bar.openPopup = ""
    // A pending power confirmation must not come back after unlock.
    powerMenu.cancelPending()
    lockScreen.lockScreen()
  }

  function themeModeName(preference) {
    var modes = ["auto", "light", "dark"]
    return modes[preference] || "auto"
  }

  function syncThemeMode() {
    Quickshell.execDetached([
      Quickshell.env("HOME") + "/.config/quickshell/scripts/sync-theme-mode-locked.sh",
      shell.themeModeName(Settings.themePreference),
      ""
    ])
  }


  function startInitialThemeSync() {
    if (!shell.paletteActivationComplete
        || shell.startupThemeRefreshComplete
        || !Settings.initialLoadComplete
        || syncThemeOnStartup.running) return
    syncThemeOnStartup.running = true
  }

  function quietHoursActive() {
    if (!Settings.notificationQuietHoursEnabled) return false

    var now = new Date()
    var minutes = now.getHours() * 60 + now.getMinutes()
    var start = Math.max(0, Math.min(1439, Settings.notificationQuietHoursStart))
    var end = Math.max(0, Math.min(1439, Settings.notificationQuietHoursEnd))
    if (start === end) return true
    return start > end
      ? minutes >= start || minutes < end
      : minutes >= start && minutes < end
  }

  function notificationSuppressed(notif) {
    var critical = notif && notif.urgency === NotificationUrgency.Critical
    if (critical && Settings.notificationCriticalBypass) return false
    return Settings.doNotDisturb || shell.quietHoursActive()
  }

  // Restore the persisted palette from its source-owned cache whenever the
  // shell starts. Expensive Matugen/theme generation belongs to an explicit
  // palette or wallpaper change, not every Quickshell restart.
  Process {
    id: activatePaletteOnStartup
    command: [
      Quickshell.env("HOME") + "/.config/quickshell/scripts/sync-active-palette.sh",
      "--source",
      "auto",
      "--activate-only"
    ]
    running: true
    onExited: (exitCode) => {
      Colors.reloadMatugenPalette()
      shell.paletteActivationComplete = true
      shell.startupThemeRefreshComplete = false
      shell.startInitialThemeSync()
    }
  }

  Process {
    id: syncThemeOnStartup
    command: [
      Quickshell.env("HOME") + "/.config/quickshell/scripts/sync-theme-mode-locked.sh",
      shell.themeModeName(Settings.themePreference),
      "--quiet"
    ]
    running: false
    onExited: (exitCode) => {
      shell.startupThemeRefreshComplete = exitCode === 0
    }
  }

  Connections {
    target: Settings
    function onInitialLoadCompleteChanged() { shell.startInitialThemeSync() }
    function onThemePreferenceChanged() {
      if (!Settings.initialLoadComplete) return
      shell.syncThemeMode()
    }
  }

  LockScreen {
    id: lockScreen
  }


  IpcHandler {
    id: ipc
    target: "shell"

    function launcher() {
      bar.openPopup = bar.openPopup === "launcher" ? "" : "launcher"
    }

    function lockSecure(): bool {
      return lockScreen.secure
    }

    function lock() {
      shell.requestLock()
    }


    // Toggle the battery's command popover.
    function quickmenu() {
      if (lockScreen.locked) return
      bar.openPopup = bar.openPopup === "quickmenu" ? "" : "quickmenu"
    }

    function settings() {
      bar.togglePopupByName("settings")
    }

    // Toggle the quick settings panel.
    function quicksettings() {
      if (lockScreen.locked) return
      bar.togglePopupByName("quicksettings")
    }

    // Toggle one named popup.
    function popup(name: string): bool {
      return bar.togglePopupByName(name)
    }

    // Dev/testing: scroll Settings to section `index` (0-4: General, Appearance,
    // Display & Input, Lock & Power, Notifications) and return the
    // section in view.
    function settingsTab(index: int): int {
      settingsPopup.showSection(index, true)
      return settingsPopup.currentSection
    }

    // Dev/testing: open the networks window with the "forget <name>?" row
    // shown, without touching the keyboard. Never forgets anything by itself;
    // "" clears the row and leaves the window as it is.
    function forgetPrompt(name: string): string {
      if (lockScreen.locked) return ""
      networksWindow.forgetFor = name
      if (name !== "") bar.openPopup = "networks"
      return networksWindow.forgetFor
    }


    // Dev/testing: top bar inputs as JSON.
    function barState(): string {
      var c = bar.content
      return JSON.stringify({ clockText: c.clockText, dateText: c.dateText,
        volume: c.volume, muted: c.muted, batteryPct: c.batteryPct, charging: c.charging,
        signal: c.signal, connected: c.connected, vpn: c.vpn, trayCount: c.trayItems.length,
        height: bar.implicitHeight })
    }

    function currentPopup(): string {
      return bar.openPopup
    }

    function dismissPopups() {
      bar.openPopup = ""
      shell.wallpaperFilmstripOpen = false
    }

    function randomWallpaper() {
      Quickshell.execDetached([
        "bash", Quickshell.env("HOME") + "/.config/quickshell/scripts/random-wallpaper.sh"
      ])
    }

    function wallpapers() {
      bar.openPopup = ""
      shell.wallpaperFilmstripQuery = ""
      shell.wallpaperFilmstripOpen = !shell.wallpaperFilmstripOpen
    }

    function reloadPalette() {
      Colors.reloadMatugenPalette()
    }

  }

  FileTrigger {
    triggers: ({
      "qslauncher-trigger": "launcher",
      "qsquickmenu-trigger": "quickmenu",
      "qssettings-trigger": "settings",
      "qscommandcenter-trigger": "settings",
      "qslock-trigger": "lock",
      "qsosd-vol": "osd-volume",
      "qsosd-bright": "osd-brightness",
      "qsosd-mic": "osd-mic",
      "qsosd-airplane": "osd-airplane",
      "qsosd-bluetooth": "osd-bluetooth"
    })
    onTriggered: function(name) {
      switch (name) {
        case "launcher": ipc.launcher(); break
        case "quickmenu": ipc.quickmenu(); break
        case "settings": ipc.settings(); break
        case "lock": ipc.lock(); break
        case "osd-volume": osd.show("volume"); break
        case "osd-brightness": osd.show("brightness"); break
        case "osd-mic": osd.show("mic"); break
        case "osd-airplane": osd.show("airplane"); break
        case "osd-bluetooth": osd.show("bluetooth"); break
      }
    }
  }

  NotificationServer {
    id: notifServer
    bodyMarkupSupported: true
    actionsSupported: true
    onNotification: function(notif) {
      notif.tracked = true
      if (notif.appName === batteryAlert.appName) {
        if (notif.summary === "Battery Alert") batteryAlert.alertNotif = notif
        else if (notif.summary === "Battery Warning") batteryAlert.warningNotif = notif
        notif.closed.connect(function() {
          if (batteryAlert.warningNotif === notif) batteryAlert.warningNotif = null
          if (batteryAlert.alertNotif === notif) batteryAlert.alertNotif = null
        })
      }
      // No history store: a suppressed notification is released at once and a
      // shown one is released when its toast goes (NotificationToast).
      if (shell.notificationSuppressed(notif)) notif.expire()
      else notificationToast.show(notif)
    }
  }

  NotificationToast {
    id: notificationToast
    notificationServer: notifServer
    screen: bar.screen
  }

  Connections {
    target: Settings

    function onDoNotDisturbChanged() {
      if (Settings.doNotDisturb || shell.quietHoursActive()) notificationToast.suppress()
    }

    function onNotificationQuietHoursEnabledChanged() {
      if (Settings.notificationQuietHoursEnabled && shell.quietHoursActive()) notificationToast.suppress()
    }

    function onNotificationQuietHoursStartChanged() {
      if (shell.quietHoursActive()) notificationToast.suppress()
    }

    function onNotificationQuietHoursEndChanged() {
      if (shell.quietHoursActive()) notificationToast.suppress()
    }
  }

  PopupShield {
    id: shield
    screen: bar.screen
    visible: bar.openPopup !== "" && !lockScreen.locked
    onShieldClicked: bar.openPopup = ""
  }

  CalendarPopup {
    id: calendarPopup
    open: bar.openPopup === "calendar" && !lockScreen.locked && !lockScreen.compositorLocked
    widgetCenter: bar.content.widgetCenter("clock")
    screen: bar.screen
    onDismissed: if (bar.openPopup === "calendar") bar.openPopup = ""
  }

  QuickSettingsPopup {
    id: quickSettingsPopup
    open: bar.openPopup === "quicksettings" && !lockScreen.locked && !lockScreen.compositorLocked
    screen: bar.screen
    widgetCenter: bar.content.widgetCenter("quick")
    mixerCommand: bar.pavucontrolCommand
    onDismissed: if (bar.openPopup === "quicksettings") bar.openPopup = ""
    onSettingsRequested: bar.openPopup = "settings"
    onLockRequested: {
      bar.openPopup = ""
      shell.requestLock()
    }
    onPowerRequested: bar.openPopup = "quickmenu"
    onNetworksRequested: bar.openPopup = "networks"
    onBluetoothRequested: bar.openPopup = "bluetooth"
  }

  BluetoothWindow {
    id: bluetoothWindow
    open: bar.openPopup === "bluetooth" && !lockScreen.locked && !lockScreen.compositorLocked
    screen: bar.screen
    widgetCenter: bar.content.widgetCenter("quick")
    onDismissed: if (bar.openPopup === "bluetooth") bar.openPopup = ""
  }

  NetworksWindow {
    id: networksWindow
    open: bar.openPopup === "networks" && !lockScreen.locked && !lockScreen.compositorLocked
    screen: bar.screen
    widgetCenter: bar.content.widgetCenter("quick")
    onDismissed: if (bar.openPopup === "networks") bar.openPopup = ""
  }

  TopBar {
    id: bar
    visible: bar.surfaceReady && Settings.initialLoadComplete
      && !lockScreen.locked && !lockScreen.compositorLocked
    onCalendarRequested: {
      if (lockScreen.locked || lockScreen.compositorLocked) return
      bar.togglePopupByName("calendar")
    }
    onLauncherRequested: {
      if (lockScreen.locked) return
      bar.togglePopupByName("launcher")
    }
    onQuickSettingsRequested: {
      if (lockScreen.locked) return
      bar.togglePopupByName("quicksettings")
    }
  }


  PowerMenu {
    id: powerMenu
    open: bar.openPopup === "quickmenu" && !lockScreen.locked && !lockScreen.compositorLocked
    screen: bar.screen
    widgetCenter: bar.content.widgetCenter("quick")
    onDismissed: if (bar.openPopup === "quickmenu") bar.openPopup = ""
    onLockRequested: shell.requestLock()
  }

  PanelWindow {
    id: powerConfirmationWindow
    screen: bar.screen
    visible: powerMenu.pendingIndex >= 0 && !lockScreen.locked && !lockScreen.compositorLocked
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: Config.layerNamespace("confirmation")
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: powerConfirmationWindow.visible
      ? WlrKeyboardFocus.Exclusive
      : WlrKeyboardFocus.None

    anchors.left: true
    anchors.right: true
    anchors.top: true
    anchors.bottom: true

    PowerConfirmation {
      anchors.fill: parent
      opened: powerConfirmationWindow.visible
      actionLabel: powerMenu.labels[powerMenu.pendingId] || ""
      actionDescription: powerMenu.descriptions[powerMenu.pendingId] || ""
      actionIcon: powerMenu.icons[powerMenu.pendingId] || ""
      onConfirmed: powerMenu.confirmPending()
      onCancelled: powerMenu.cancelPending()
    }
  }

  SettingsPopup {
    id: settingsPopup
    screen: bar.screen
    visible: bar.openPopup === "settings" && !lockScreen.locked && !lockScreen.compositorLocked
    onDismissed: bar.openPopup = ""
  }

  OsdOverlay {
    id: osd
  }

  WallpaperFilmstrip {
    id: wallpaperFilmstrip
    screen: bar.screen
    open: shell.wallpaperFilmstripOpen && !lockScreen.locked
    initialQuery: shell.wallpaperFilmstripQuery
    onDismissed: shell.wallpaperFilmstripOpen = false
  }

  LauncherPopup {
    id: launcherPopup
    screen: bar.screen
    visible: bar.openPopup === "launcher" && !lockScreen.locked
    onDismissed: bar.openPopup = ""
    onWallpapersRequested: function(query) {
      shell.wallpaperFilmstripQuery = query
      shell.wallpaperFilmstripOpen = true
    }

    anchors.left: true
    anchors.right: false
    anchors.top: true
    anchors.bottom: false
    // Always centered, whether it comes from the bar button or a keybind.
    margins.left: LauncherLayout.centered(bar.screen.width, implicitWidth)
    margins.top: LauncherLayout.centered(bar.screen.height, implicitHeight)
  }
}
