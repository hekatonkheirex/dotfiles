// Staged at the config-copy root by scripts/popovers-render.sh.
// Cells: the calendar page and the quick settings, fed fixed
// inputs; GEOM lines give the pixel checks their boxes and COLOR lines give
// the palette values they compare against. Off the grabbed stage: a calendar fed
// fixed events, the real popover content and a slider row.
import QtQuick
import QtTest
import Quickshell
import "config"
import "bar/calendar"
import "bar/primitives"
import "bar/quicksettings"

ShellRoot {
  FloatingWindow {
    id: win
    implicitWidth: 1800
    implicitHeight: 831
    color: Colors.surface
    mask: Region {}
    property int failures: 0

    function check(name, ok) {
      if (!ok) failures++
      console.log((ok ? "PASS " : "FAIL ") + name)
    }
    function find(item, name) {
      if (item.objectName === name) return item
      var children = item.children || []
      for (var i = 0; i < children.length; i++) {
        var found = find(children[i], name)
        if (found) return found
      }
      return null
    }
    function geom(name) {
      var it = find(stage, name)
      if (!it) { check("found " + name, false); return }
      var p = it.mapToItem(stage, 0, 0)
      console.log("GEOM " + name + " " + Math.round(p.x) + " " + Math.round(p.y) + " " + Math.round(it.width) + " " + Math.round(it.height))
    }
    function hex(c) {
      function two(v) { var s = Math.round(v * 255).toString(16); return s.length < 2 ? "0" + s : s }
      return "#" + two(c.r) + two(c.g) + two(c.b)
    }
    function colors() {
      var roles = ["surfaceContainer", "surfaceContainerHighest", "fgSurfaceVariant", "primary"]
      for (var i = 0; i < roles.length; i++) console.log("COLOR " + roles[i] + " " + hex(Colors[roles[i]]))
    }

    Item {
      id: stage
      width: 1800
      height: Config.dp(554)
      Rectangle { anchors.fill: parent; color: Colors.surface }
      Rectangle { width: 450; height: parent.height; color: Colors.surfaceContainer }

      CalendarPage {
        x: 0; width: 450; height: parent.height
        today: new Date(2026, 9, 7, 9, 5)
        weatherStatus: "ok"; weatherGlyph: "\ue302"; weatherTemp: "21°"; weatherDesc: "Partly cloudy"
        weatherCity: "Asuncion"; weatherDetail: "feels 22° · 40% · 12 km/h"
      }
      QuickSettingsContent {
        id: quick
        x: 450; width: 450
        batteryPct: 76; charging: true
        volume: 0.6; muted: false
        micVolume: 0.4; micMuted: true
        brightness: 70
        wifiOn: true; ssid: "HomeNet"
        vpnOn: false; btOn: true; airplane: false; darkStyle: true; dnd: false
      }
    }

    // Off the grabbed stage: an agenda fed fixed events.
    CalendarPage {
      id: evAgenda
      objectName: "evAgenda"
      x: 0; y: stage.height; width: 450; height: 831 - stage.height
      today: new Date(2026, 9, 7, 9, 5)
      events: [
        { date: "2026-10-07", start: "", end: "", title: "Holiday", allDay: true, color: "#34aadc" },
        { date: "2026-10-07", start: "09:30", end: "10:00", title: "Standup", allDay: false },
        { date: "2026-10-08", start: "18:00", end: "19:00", title: "Gym", allDay: false, color: "#cc73e1" },
        { date: "2026-10-08", start: "19:00", end: "20:00", title: "Call", allDay: false, color: "#34aadc" },
        { date: "2026-10-08", start: "20:00", end: "21:00", title: "Late", allDay: false, color: "#34aadc" }
      ]
    }

    // Off the grabbed stage: a slider row whose bar takes presses.
    SliderRow {
      id: slider
      objectName: "evSlider"
      x: 0; y: 700; width: 300
      name: "probe"
      value: 0
      interactive: true
      glyph: "\uf028"
      valueText: "0"
      onMoved: function(v) { slider.lastMoved = v }
      property real lastMoved: -1
    }

    // Off the grabbed stage: the real popover content.
    CalendarPopupContent {
      id: content
      x: 0; y: 0; width: 450; height: 831
      visible: false
      active: false
    }
    Timer { id: quitTimer; interval: 100; onTriggered: Qt.quit() }
    Item {
      TestCase {
        name: "popovers"
        when: true
        function test_popovers() {
          win.colors()
          wait(1500)
          var done = false
          stage.grabToImage(function(r) { done = r.saveToFile(Quickshell.env("GOLDEN_OUT")) })
          tryVerify(function() { return done }, 5000)
          var names = ["weatherBlock", "tile_wifi", "tile_vpn", "tile_bluetooth", "track_volume", "track_brightness", "tiles", "todayCell", "dayCell0", "taskList"]
          for (var i = 0; i < names.length; i++) win.geom(names[i])

          // Quick settings: tiles and buttons emit their signals; sliders follow a drag.
          var qcalls = []
          var qsigs = ["settingsRequested", "lockRequested", "powerRequested", "muteToggled", "mixerRequested",
                       "micMuteToggled", "wifiToggled", "networksRequested", "vpnToggled", "bluetoothToggled", "bluetoothRequested",
                       "airplaneToggled", "darkToggled", "dndToggled"]
          qsigs.forEach(function(n) { quick[n].connect(function() { qcalls.push(n) }) })
          mouseClick(win.find(quick, "settingsButton"))
          mouseClick(win.find(quick, "lockButton"))
          mouseClick(win.find(quick, "powerButton"))
          mouseClick(win.find(quick, "volumeMute"))
          mouseClick(win.find(quick, "mixerButton"))
          mouseClick(win.find(quick, "micMute"))
          var wifiTile = win.find(quick, "tile_wifi")
          mouseClick(wifiTile, 8, wifiTile.height / 2)
          mouseClick(wifiTile, wifiTile.width - 6, wifiTile.height / 2)
          mouseClick(win.find(quick, "tile_vpn"))
          var btTile = win.find(quick, "tile_bluetooth")
          mouseClick(btTile, 8, btTile.height / 2)
          mouseClick(btTile, btTile.width - 6, btTile.height / 2)
          mouseClick(win.find(quick, "tile_airplane"))
          mouseClick(win.find(quick, "tile_dark"))
          mouseClick(win.find(quick, "tile_dnd"))
          win.check("quick settings: every control emits its signal, in order",
            qcalls.join(",") === "settingsRequested,lockRequested,powerRequested,muteToggled,mixerRequested,micMuteToggled,wifiToggled,networksRequested,vpnToggled,bluetoothToggled,bluetoothRequested,airplaneToggled,darkToggled,dndToggled")
          win.check("quick settings: the Wi-Fi tile names the network", wifiTile.subtitle === "HomeNet")
          var levels = []
          quick.volumeMoved.connect(function(v) { levels.push(Math.round(v * 100)) })
          var vtrack = win.find(quick, "track_volume")
          mousePress(vtrack, vtrack.width * 0.2, vtrack.height / 2)
          mouseMove(vtrack, vtrack.width * 0.7, vtrack.height / 2)
          mouseMove(vtrack, vtrack.width + 40, vtrack.height / 2)
          mouseRelease(vtrack, vtrack.width + 40, vtrack.height / 2)
          win.check("quick settings: the volume slider follows a drag and clamps", levels.join(",") === "20,70,100")
          var bmoved = -1
          quick.brightnessMoved.connect(function(v) { bmoved = v })
          var btrack = win.find(quick, "track_brightness")
          mouseClick(btrack, btrack.width / 2, btrack.height / 2)
          win.check("quick settings: the brightness slider sets a percentage", Math.abs(bmoved - 50) < 1)
          quick.brightness = -1
          win.check("quick settings: brightness row hides without a backlight", win.find(quick, "slider_brightness").visible === false)
          quick.brightness = 70

          // Slider: a press sets the level from the bar's x position.
          var track = win.find(slider, "track_probe")
          mouseClick(track, track.width / 2, track.height / 2)
          win.check("slider press sets the level at the pointer", Math.abs(slider.lastMoved - 50) < 1)
          // Drag: the level follows the pointer, also past the bar's ends.
          mousePress(track, track.width * 0.2, track.height / 2)
          mouseMove(track, track.width * 0.8, track.height / 2)
          win.check("slider drag follows the pointer", Math.abs(slider.lastMoved - 80) < 1)
          mouseMove(track, track.width + 60, track.height / 2)
          win.check("slider drag clamps at 100", slider.lastMoved === 100)
          mouseMove(track, -60, track.height / 2)
          mouseRelease(track, -60, track.height / 2)
          win.check("slider drag clamps at 0", slider.lastMoved === 0)

          // Calendar events: today's rows and count, a click picks another day,
          // closing the popover returns to today.
          win.check("events: count is today's events", evAgenda.tasks === 2)
          win.check("events: today rows listed", win.find(evAgenda, "eventRow1") !== null && win.find(evAgenda, "eventRow2") === null)
          win.check("events: dots on days with events", win.find(evAgenda, "eventDot10").visible && win.find(evAgenda, "eventDot11").visible
            && !win.find(evAgenda, "eventDot12").visible)
          var expectedTimeColor = Colors.openshellPaletteActive ? Colors.fgSurfaceVariant : "#34aadc"
          win.check("events: calendar colors respect the active palette",
            Qt.colorEqual(win.find(evAgenda, "eventTime0").color, expectedTimeColor))
          win.check("events: time with no calendar color uses readable muted ink",
            Qt.colorEqual(win.find(evAgenda, "eventTime1").color, Colors.fgSurfaceVariant))
          var todayDots = win.find(evAgenda, "eventDot10").children.filter(function(c) { return c.width > 0 && c.color !== undefined })
          win.check("events: markers stay readable on today's neutral fill",
            todayDots.length === 2 && Qt.colorEqual(todayDots[0].color, expectedTimeColor)
            && Qt.colorEqual(todayDots[1].color, Colors.fgSurfaceVariant))
          win.check("events: one dot per calendar", win.find(evAgenda, "eventDot10").dots.length === 2
            && win.find(evAgenda, "eventDot11").dots.length === 2 && win.find(evAgenda, "eventDot12").dots.length === 0)
          mouseClick(win.find(evAgenda, "dayCell11"))
          win.check("events: click picks Oct 8", evAgenda.selectedKey === "2026-10-08" && evAgenda.tasks === 3)
          var pickedDots = win.find(evAgenda, "eventDot11")
          var todayDotsRow = win.find(evAgenda, "eventDot10")
          win.check("events: picked and today markers share the same size and baseline",
            pickedDots.y === todayDotsRow.y && pickedDots.width === todayDotsRow.width
            && pickedDots.height === todayDotsRow.height)
          mouseClick(win.find(evAgenda, "dayCell12"))
          win.check("events: empty day shows the empty state", evAgenda.tasks === 0 && win.find(evAgenda, "emptyText").text === "You have no events")
          evAgenda.calendarStatus = "unconfigured"
          win.check("events: unconfigured text", win.find(evAgenda, "emptyText").text === "No calendar linked")
          evAgenda.calendarStatus = "error"
          win.check("events: error text takes the error color", Qt.colorEqual(win.find(evAgenda, "emptyText").color, Colors.error))
          evAgenda.calendarStatus = "ok"
          evAgenda.popupOpen = true
          evAgenda.popupOpen = false
          win.check("weather: unavailable shows the reason", (evAgenda.weatherStatus = "unavailable", evAgenda.weatherMessage = "Set a manual location",
            win.find(evAgenda, "weatherDesc").text === "Weather unavailable" && win.find(evAgenda, "weatherDetail").text === "Set a manual location"))
          evAgenda.weatherEnabled = false
          win.check("weather: switched off hides the block", win.find(evAgenda, "weatherBlock").visible === false)
          evAgenda.weatherEnabled = true
          win.check("events: closing the popover returns to today", evAgenda.selectedKey === "2026-10-07" && evAgenda.tasks === 2)

          // The shell's activation path: no forceActiveFocus here; the content
          // takes focus itself when `active` turns true.
          content.visible = true
          content.active = true
          wait(150)
          var agenda = win.find(content, "calendarPage")
          var month = win.find(agenda, "monthPicker")
          var year = win.find(agenda, "yearPicker")
          var initialYear = agenda.shownMonth.getFullYear()
          var targetMonth = (agenda.shownMonth.getMonth() + 1) % 12
          mouseClick(month)
          tryVerify(function() { return month.popup.opened })
          var options = month.popup.contentItem
          options.positionViewAtIndex(targetMonth, ListView.Contain)
          tryVerify(function() { return options.itemAtIndex(targetMonth) !== null })
          mouseClick(options.itemAtIndex(targetMonth))
          win.check("month picker changes the month without changing the year",
            agenda.shownMonth.getMonth() === targetMonth && agenda.shownMonth.getFullYear() === initialYear)
          mouseClick(year)
          tryVerify(function() { return year.popup.opened })
          keyClick(Qt.Key_Up)
          keyClick(Qt.Key_Return)
          win.check("year picker changes the year without changing the month",
            agenda.shownMonth.getMonth() === targetMonth && agenda.shownMonth.getFullYear() === initialYear - 1)
          var escaped = false
          content.escaped.connect(function() { escaped = true })
          mouseClick(month)
          tryVerify(function() { return month.popup.opened })
          keyClick(Qt.Key_Escape)
          win.check("escape closes only the open picker first", !month.popup.visible && !escaped)
          keyClick(Qt.Key_Escape)
          win.check("escape emits escaped", escaped)
          content.active = false
          wait(20)
          win.check("closing the popover resets the shown month", agenda.monthOffset === 0)

          content.visible = false
          console.log("DONE popovers " + win.failures + " fail")
          quitTimer.start()
        }
      }
    }
  }
}
