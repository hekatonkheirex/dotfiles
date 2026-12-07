// Copied to the root of a config copy by scripts/top-bar-render.sh.
import QtQuick
import QtTest
import Quickshell
import "config"
import "bar/topbar"

ShellRoot {
  FloatingWindow {
    id: win
    property string trayActions: ""
    readonly property var trayProbe: ({
      id: "test",
      title: "Test tray item",
      icon: "data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHdpZHRoPSIxNiIgaGVpZ2h0PSIxNiI+PHJlY3Qgd2lkdGg9IjE2IiBoZWlnaHQ9IjE2IiBmaWxsPSIjNTJkNGFlIi8+PC9zdmc+",
      hasMenu: false,
      activate: function() { win.trayActions += "left;" },
      secondaryActivate: function() { win.trayActions += "middle;" }
    })
    implicitWidth: 1100
    implicitHeight: 255
    color: Colors.surface

    Item {
      id: stage
      width: 1100
      height: 255
      Rectangle { anchors.fill: parent; color: "#101216" }

      TopBarContent {          // A: idle, full battery, 4 bars, volume 100
        id: idle
        x: 0; y: 0; width: 1100
        clockText: "09:05"; dateText: "07"
        volume: 100; muted: false
        batteryPct: 100; charging: true
        signal: 4; connected: true; vpn: true; ssid: "HomeNet"
        trayItems: [win.trayProbe]
        caffeine: true
        weatherGlyph: "\ue302"; weatherTemp: "21°"
      }
      TopBarContent {          // B: hover on the clock, 40 % battery, 2 bars, muted
        id: hovered
        x: 0; y: 85; width: 1100
        clockText: "23:59"; dateText: "31"
        volume: 0; muted: true
        batteryPct: 40; charging: false
        signal: 2; connected: true; vpn: false
        forceHover: "clock"
      }
      TopBarContent {          // C: narrow bar, disconnected, 10 % battery
        x: 290; y: 170; width: 520
        clockText: "00:00"; dateText: "01"
        volume: 0; muted: false
        batteryPct: 10; charging: false
        signal: 0; connected: false; vpn: false
      }
      TopBarContent {
        y: 225; width: 1100
        workspaces: [
          { idx: 1, isFocused: false, isOccupied: true },
          { idx: 2, isFocused: true, isOccupied: true },
          { idx: 3, isFocused: false, isOccupied: false }
        ]
      }
    }

    TestCase {
      name: "InlineTray"
      when: true

      function test_tray_and_render() {
        wait(400)
        const slot = findChild(idle, "tray_test")
        verify(slot)
        mouseClick(slot, slot.width / 2, slot.height / 2, Qt.LeftButton)
        mouseClick(slot, slot.width / 2, slot.height / 2, Qt.MiddleButton)
        mouseClick(slot, slot.width / 2, slot.height / 2, Qt.RightButton)
        compare(win.trayActions, "left;middle;")
        verify(!findChild(hovered, "tray_test"))
        mouseMove(stage, 5, 55)

        console.log("families=" + Config.monoFontFamily + "/" + IconFonts.glyphFamily)
        console.log("colors=" + [Colors.barSurface, Colors.barSelection, Colors.barText,
          Colors.barMuted, Colors.barRule, Colors.error].join(" "))
        const centers = [Math.round(idle.widgetCenter("caffeine")), Math.round(slot.mapToItem(idle, slot.width / 2, 0).x),
          Math.round(idle.widgetCenter("quick")), Math.round(idle.widgetCenter("clock"))]
        centers.push(Math.round(hovered.widgetCenter("clock")))
        console.log("centers=" + centers.join(" "))
        let saved = false
        stage.grabToImage(function(r) { saved = r.saveToFile(Quickshell.env("GOLDEN_OUT")) })
        tryVerify(function() { return saved })
        console.log("TRAY INPUT OK")
      }
    }
  }
}
