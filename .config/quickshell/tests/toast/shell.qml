// Staged at the config-copy root by scripts/toast-render.sh.
// R6b: the NotificationToast stack with fake
// notification objects: urgency colors, duplicate counting, the limit of five,
// expiry, close, default action and close-all. Logs GEOM boxes and the palette
// for the pixel stage.
import QtQuick
import QtTest
import Quickshell
import "config"
import "bar"

ShellRoot {
  Component {
    id: fakeNotif
    QtObject {
      property int urgency: 1
      property string appName: "App"
      property string summary: ""
      property string body: ""
      property real expireTimeout: -1
      property var actions: []
      property int dismissCount: 0
      property int invoked: 0
      property int expireCount: 0
      signal closed()
      function dismiss() { dismissCount++; closed() }
      function expire() { expireCount++; closed() }
    }
  }
  Component {
    id: fakeAction
    QtObject {
      property string identifier: "default"
      property string text: "Open"
      property int count: 0
      function invoke() { count++ }
    }
  }

  FloatingWindow {
    id: win
    implicitWidth: 400
    implicitHeight: 200
    color: Colors.surface
    mask: Region {}
    property int failures: 0
    function check(name, ok) {
      if (!ok) failures++
      console.log((ok ? "PASS " : "FAIL ") + name)
    }
    function find(item, name) {
      if (!item) return null
      if (item.objectName === name) return item
      var children = item.children || []
      for (var i = 0; i < children.length; i++) {
        var f = find(children[i], name)
        if (f) return f
      }
      return null
    }
    function geom(img, frame, name, it) {
      if (!it) { check("found " + name + " in " + img, false); return }
      var p = it.mapToItem(frame, 0, 0)
      console.log("GEOM " + img + " " + name + " " + Math.round(p.x) + " " + Math.round(p.y) + " " + Math.round(it.width) + " " + Math.round(it.height))
    }

    NotificationToast { id: toast }

    Timer { id: quitTimer; interval: 100; onTriggered: Qt.quit() }
    Item {
      TestCase {
        name: "toast"
        when: true
        function grab(item, name) {
          var done = false
          item.grabToImage(function(r) { done = r.saveToFile(Quickshell.env("RENDER_DIR") + "/" + name + ".png") })
          tryVerify(function() { return done }, 5000)
        }
        function make(urgency, summary, body, expire) {
          return fakeNotif.createObject(win, { urgency: urgency, summary: summary, body: body, expireTimeout: expire === undefined ? -1 : expire })
        }
        function cards() {
          var out = []
          for (var i = 0; i < toast.count; i++) out.push(i)
          return out
        }
        function test_r6() {
          Config.reducedMotion = true
          wait(800)
          console.log("COLOR error " + Colors.error)
          console.log("COLOR panelSurface " + Colors.panelSurface)
          console.log("COLOR fg " + Colors.fgSurface)
          console.log("COLOR muted " + Colors.fgSurfaceVariant)
          console.log("COLOR barMuted " + Colors.barMuted)

          toastChecks()
          console.log("DONE toast " + win.failures + " fail")
          quitTimer.start()
        }

        function toastChecks() {
          toast.suppress()
          win.check("starts empty and hidden", toast.count === 0 && !toast.visible)

          // Only critical notifications use the error accent.
          var low = make(0, "Low one", "body low")
          var nor = make(1, "Normal one", "body normal")
          var cri = make(2, "Critical one", "body critical")
          toast.show(low); toast.show(nor); toast.show(cri)
          wait(200)
          win.check("three cards", toast.count === 3)
          grab(toast.stackColumn, "toast")
          for (var uid = 1; uid <= 3; uid++) {
            var card = win.find(toast.stackColumn, "toast_" + uid)
            win.geom("toast", toast.stackColumn, "glyph_" + uid, win.find(card, "summaryGlyph"))
            win.geom("toast", toast.stackColumn, "body_" + uid, win.find(card, "bodyText"))
            win.geom("toast", toast.stackColumn, "card_" + uid, card)
          }
          win.check("summary and body text shown", win.find(toast.stackColumn, "summaryText").text === "Low one"
            && win.find(toast.stackColumn, "bodyText").text === "body low")

          // Left click closes that card and dismisses the notification.
          mouseClick(win.find(toast.stackColumn, "toast_1"), 20, 20, Qt.LeftButton)
          wait(100)
          win.check("left click closes the card", toast.count === 2 && low.dismissCount === 1)

          // Middle click runs the default action and closes.
          var act = fakeAction.createObject(win, {})
          var withAct = make(1, "Has default", "")
          withAct.actions = [act]
          toast.show(withAct)
          wait(100)
          var idx = toast.count
          var cardAct = win.find(toast.stackColumn, "toast_4")
          mouseClick(cardAct, 20, 20, Qt.MiddleButton)
          wait(100)
          win.check("middle click invokes the default action", act.count === 1 && toast.count === idx - 1)
          // Middle click without a default action dismisses.
          mouseClick(win.find(toast.stackColumn, "toast_2"), 20, 20, Qt.MiddleButton)
          wait(100)
          win.check("middle click without default action closes", nor.dismissCount === 1)

          // Right click closes every card.
          toast.show(make(1, "R1", "")); toast.show(make(1, "R2", ""))
          wait(100)
          var before = toast.count
          mouseClick(win.find(toast.stackColumn, "toast_" + (toast.count > 0 ? 3 : 3)), 20, 20, Qt.RightButton)
          wait(100)
          win.check("right click closes all (" + before + " cards)", toast.count === 0)
          win.check("critical dismissed with the rest", cri.dismissCount === 1)

          // Duplicates stack with a count.
          var d1 = make(1, "Same", "text"), d2 = make(1, "Same", "text"), d3 = make(1, "Same", "text")
          toast.show(d1); toast.show(d2); toast.show(d3)
          wait(100)
          win.check("duplicates make one card with (3)", toast.count === 1
            && win.find(toast.stackColumn, "summaryText").text === "Same (3)")
          // Different body is a different card.
          toast.show(make(1, "Same", "other"))
          wait(100)
          win.check("different body is a new card", toast.count === 2)
          toast.suppress()

          // Limit of five: the oldest card goes, history keeps it (not dismissed).
          var held = []
          for (var i = 0; i < 7; i++) { var n = make(1, "N" + i, ""); held.push(n); toast.show(n) }
          wait(150)
          win.check("limit of five cards", toast.count === 5)
          win.check("oldest cards dropped", win.find(toast.stackColumn, "summaryText").text === "N2")
          win.check("dropped cards are expired, not dismissed", held[0].dismissCount === 0 && held[1].dismissCount === 0
            && held[0].expireCount === 1 && held[1].expireCount === 1)
          toast.suppress()

          // Expiry: app timeout wins; critical, unset-critical and 0 stay.
          var shortLived = make(1, "Short", "", 300)
          var stickyZero = make(1, "Zero", "", 0)
          var stickyCrit = make(2, "Crit", "")
          toast.show(shortLived); toast.show(stickyZero); toast.show(stickyCrit)
          wait(800)
          win.check("app timeout expires the card and the notification", toast.count === 2 && shortLived.expireCount === 1)
          win.check("timeout 0 and critical stay", win.find(toast.stackColumn, "toast_" + 0) === null && toast.count === 2)
          // Closing from outside removes the card.
          stickyCrit.closed()
          wait(100)
          win.check("closed signal removes the card", toast.count === 1)
          toast.suppress()
          win.check("suppress releases without dismissing", toast.count === 0 && stickyZero.dismissCount === 0 && stickyZero.expireCount === 1)
        }
      }
    }
  }
}
