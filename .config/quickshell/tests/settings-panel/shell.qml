// Staged at the config-copy root by scripts/settings-render.sh.
// The real SettingsPopupContent at panel size: every section stacked on one
// scrolling page. Logs OVERFLOW for any visible item that leaves the scroll
// area on the right, checks the section list, then saves the grab to GOLDEN_OUT.
import QtQuick
import QtQuick.Controls
import QtTest
import Quickshell
import "config"
import "bar/settings"

ShellRoot {
  FloatingWindow {
    id: win
    implicitWidth: 860
    implicitHeight: 680
    color: Colors.surface
    mask: Region {}
    property int failures: 0

    function check(name, ok) {
      if (!ok) failures++
      console.log((ok ? "PASS " : "FAIL ") + name)
    }
    function find(item, name) {
      if (item.objectName === name) return item
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) {
        var f = find(kids[i], name)
        if (f) return f
      }
      return null
    }
    // Visible descendants whose right edge passes the scroll area's.
    function overflow(item, area, out) {
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) {
        var k = kids[i]
        if (!k.visible || k.width <= 0 || k.height <= 0 || k.opacity === 0) continue
        var p = k.mapToItem(area, 0, 0)
        if (p.x + k.width > area.width + 1)
          out.push("OVERFLOW " + k + " right=" + Math.round(p.x + k.width) + " area=" + area.width)
        overflow(k, area, out)
      }
    }

    Item {
      id: stage
      width: 860
      height: 680
      Rectangle { anchors.fill: parent; color: Colors.surface }
      SettingsPopupContent {
        id: content
        anchors.fill: parent
      }
    }

    Timer { id: quitTimer; interval: 100; onTriggered: Qt.quit() }
    Item {
      TestCase {
        name: "settings-panel"
        when: true
        function test_panel() {
          Config.reducedMotion = true
          tryVerify(function() { return Settings.initialLoadComplete })
          content.active = true
          wait(2500)
          var scroller = win.find(content, "settingsScroller")
          win.check("every section is on the page", win.find(content, "section4") !== null)
          var ys = []
          for (var i = 0; i < content.sectionCount; i++) ys.push(content.sectionY(i))
          win.check("sections are stacked in order with height", ys.every(function(y, i) { return i === 0 || y > ys[i - 1] }))
          win.check("the page scrolls past one screen", scroller.contentHeight > scroller.height * 2)
          win.check("the list starts on General", content.currentSection === 0)
          win.check("opening at General rests at the top, keeping its padding", scroller.contentY === 0)

          var done = false
          stage.grabToImage(function(r) { done = r.saveToFile(Quickshell.env("GOLDEN_OUT")) })
          tryVerify(function() { return done }, 5000)
          var out = []
          try { win.overflow(scroller.contentItem, scroller, out) } catch (e) { console.log("FAIL walk threw " + e); win.failures++ }
          for (var j = 0; j < out.length; j++) console.log(out[j])
          win.check("no item leaves the scroll area", out.length === 0)

          var scrollbar = scroller.ScrollBar.vertical
          win.check("scrollbar is hidden at rest", scrollbar.opacity === 0)
          mouseMove(scroller, scroller.width - 2, scroller.height / 2)
          win.check("hovering does not reveal the scrollbar", scrollbar.opacity === 0)
          Config.reducedMotion = false
          mouseWheel(scroller, scroller.width / 2, scroller.height / 2, 0, -120)
          tryVerify(function() { return scroller.contentY > 0 && scrollbar.opacity > 0 })
          tryVerify(function() { return scrollbar.opacity === 0 })
          Config.reducedMotion = true

          // The list jumps to a section, and the section in view follows the scroll.
          mouseClick(win.find(content, "navEntry3"))
          wait(100)
          win.check("clicking Lock & Power scrolls to it", Math.abs(scroller.contentY - Math.min(content.maxScroll(), ys[3] - Config.dp(14))) < 2)
          // A section too short to reach the top at the end of the page shows as the last one.
          win.check("the list marks Lock & Power (or the last section at the end)", content.currentSection === 3
            || (content.currentSection === 4 && content.maxScroll() <= ys[3]))
          scroller.contentY = ys[2] + 4
          wait(50)
          win.check("scrolling updates the list", content.currentSection === 2)
          scroller.contentY = content.maxScroll()
          wait(50)
          win.check("the end of the page is the last section", content.currentSection === 4)
          keyClick(Qt.Key_PageUp, Qt.ControlModifier)
          wait(50)
          win.check("ctrl+pageup jumps to the section above", content.currentSection === 3)
          var escaped = false
          content.escaped.connect(function() { escaped = true })
          keyClick(Qt.Key_Escape)
          win.check("escape emits escaped", escaped)

          // Reopen after visiting another section without changing preferences.
          content.active = false
          content.active = true
          win.check("reopening immediately shows the very top", scroller.contentY === 0 && content.currentSection === 0)
          wait(100)
          win.check("reopening stays at the top after layout", scroller.contentY === 0 && content.currentSection === 0)
          console.log("DONE settings-panel " + win.failures + " fail")
          quitTimer.start()
        }
      }
    }
  }
}
