// Staged at the config-copy root by scripts/powermenu-render.sh.
// Grabs PowerMenuContent unlocked (a), with reboot selected (b), locked at
// three prompt states (lock_<len>[_fail]) and the full lock surface to
// RENDER_DIR, logs the palette colors (COLOR) and GEOM boxes relative to each
// grab, and runs the hover, keyboard, dismiss, quote and masked-input checks.
import QtQuick
import QtTest
import Quickshell
import "config"
import "bar/powermenu"
import "bar"

ShellRoot {
  FloatingWindow {
    id: win
    implicitWidth: 1200
    implicitHeight: 800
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
    function geom(img, frame, name) {
      var it = find(frame, name)
      if (!it) { check("found " + name + " in " + img, false); return }
      var p = it.mapToItem(frame, 0, 0)
      console.log("GEOM " + img + " " + name + " " + Math.round(p.x) + " " + Math.round(p.y) + " " + Math.round(it.width) + " " + Math.round(it.height))
    }
    function hex(c) {
      function h(v) { var s = Math.round(v * 255).toString(16); return s.length < 2 ? "0" + s : s }
      return "#" + h(c.r) + h(c.g) + h(c.b)
    }

    // Each frame paints the surface the overlay host would.
    Rectangle {
      id: frameA
      width: a.implicitWidth; height: a.implicitHeight
      color: Colors.surface
      PowerMenuContent { id: a; anchors.fill: parent }
    }
    Rectangle {
      id: frameB
      y: frameA.height
      width: b.implicitWidth; height: b.implicitHeight
      color: Colors.surface
      PowerMenuContent { id: b; anchors.fill: parent; selected: "reboot" }
    }
    Rectangle {
      id: frameL
      y: frameA.height + frameB.height
      width: l.implicitWidth; height: l.implicitHeight
      color: Colors.surface
      PowerMenuContent { id: l; anchors.fill: parent; locked: true }
    }
    // Full lock surface, wired the way LockScreen.qml wires it.
    Item {
      id: frameS
      property string pw: ""
      property int submits: 0
      y: frameA.height + frameB.height + frameL.height
      width: 1200; height: 700
      LockSurfaceContent {
        id: s
        anchors.fill: parent
        password: frameS.pw
        onEdited: frameS.pw = typed
        onSubmitted: frameS.submits++
      }
    }

    // Loads LockScreen.qml unlocked: compiles both surface bodies without
    // ever requesting a session lock (nothing here calls lockScreen()).
    LockScreen { id: lockProbe }

    Timer { id: quitTimer; interval: 100; onTriggered: Qt.quit() }
    Item {
      TestCase {
        name: "powermenu"
        when: true
        function grab(item, name) {
          var done = false
          item.grabToImage(function(r) { done = r.saveToFile(Quickshell.env("RENDER_DIR") + "/" + name + ".png") })
          tryVerify(function() { return done }, 5000)
        }
        function test_powermenu() {
          var ids = ["poweroff", "reboot", "exit", "hibernate", "suspend", "lock"]
          for (var c of ["surface", "panelSurface", "background", "primary", "error", "outlineVariant", "fgSurface", "fgSurfaceVariant"])
            console.log("COLOR " + c + " " + win.hex(Colors[c]))
          console.log("COLOR selection " + win.hex(Colors.openshellPaletteActive ? Colors.focusAccent : Colors.primary))
          wait(1500)
          // Focus on map, before any click or other focus change: the hidden
          // password field must own keyboard focus as soon as the surface exists.
          var lockInput = win.find(s, "lockInput")
          win.check("lock input focused on map (no click; window active " + lockInput.Window.active + ")", lockInput.focus
            && (!lockInput.Window.active || lockInput.activeFocus))
          frameA.forceActiveFocus()
          s.visible = false
          s.visible = true
          win.check("lock input refocused when shown again", lockInput.focus
            && (!lockInput.Window.active || lockInput.activeFocus))

          // The lock surface shows the time and date above the prompt and the status row below it.
          var lockClock = win.find(s, "lockClock")
          win.check("lock surface shows the time (HH:mm) and a date", lockClock !== null
            && /^\d\d:\d\d$/.test(lockClock.children[0].text) && lockClock.children[1].text.length > 6)
          win.check("the clock sits above the prompt and the status row below it",
            lockClock.mapToItem(s, 0, 0).y + lockClock.height <= win.find(s, "lockContent").mapToItem(s, 0, 0).y
            && win.find(s, "lockStatusRow").mapToItem(s, 0, 0).y >= win.find(s, "lockContent").mapToItem(s, 0, win.find(s, "lockContent").height).y)

          // Command list: the configured order, one row per command.
          win.check("commands in order", a.buttons.map(function(x) { return x.id }).join() === ids.join())
          for (var id of ids)
            win.check("row " + id + " is its command", win.find(a, "button_" + id).buttonId === id)
          win.check("unlocked shows the list", win.find(a, "buttonList").visible && !win.find(a, "lockPrompt").visible)
          win.check("selected row carries the marker", win.find(b, "button_reboot").selected && !win.find(b, "button_poweroff").selected)

          grab(frameA, "a")
          grab(frameB, "b")
          for (id of ids) {
            win.geom("a", frameA, "button_" + id)
            win.geom("b", frameB, "button_" + id)
          }
          win.geom("a", frameA, "menuPanel")

          // Locked: the list gives way to the masked prompt.
          win.check("locked hides the list", !win.find(l, "buttonList").visible)
          win.check("locked shows the prompt", win.find(l, "lockPrompt").visible)
          var mask = win.find(l, "maskedInput")
          var status = win.find(l, "lockStatus")
          win.check("locked empty prompt has no mask", mask.text === "")
          grab(frameL, "lock_0")
          win.geom("lock_0", frameL, "menuPanel")
          l.inputLength = 3
          wait(20)
          win.check("mask shows 3 characters", mask.text === "***")
          grab(frameL, "lock_3")
          win.geom("lock_3", frameL, "maskedInput")
          win.geom("lock_3", frameL, "lockStatus")
          l.inputLength = 6
          wait(20)
          win.check("mask shows 6 characters", mask.text === "******")
          l.inputLength = 3
          wait(20)

          l.authFailed = true
          wait(20)
          win.check("failed auth shows the error status", Qt.colorEqual(status.color, Colors.error) && status.text.indexOf("failed") >= 0)
          grab(frameL, "lock_fail")
          win.geom("lock_fail", frameL, "lockStatus")
          l.authFailed = false
          wait(20)
          win.check("normal status is not the error color", !Qt.colorEqual(status.color, Colors.error))

          // Hover: selection follows the pointer and clears on leave.
          var hovers = []
          a.hovered.connect(function(id) { hovers.push(id) })
          var exitBtn = win.find(a, "button_exit")
          mouseMove(exitBtn, exitBtn.width / 2, exitBtn.height / 2)
          win.check("hover selects exit", a.selected === "exit" && hovers[hovers.length - 1] === "exit")
          win.check("hover marks exit only", exitBtn.selected && !win.find(a, "button_poweroff").selected)
          var hoverIds = ["poweroff", "reboot", "exit", "suspend", "hibernate", "lock",
            "hibernate", "suspend", "exit", "reboot", "poweroff"]
          for (var targetId of hoverIds) {
            var targetButton = win.find(a, "button_" + targetId)
            mouseMove(targetButton, targetButton.width / 2, targetButton.height / 2)
            win.check("direct hover selects " + targetId, a.selected === targetId
              && hovers[hovers.length - 1] === targetId)
            for (var otherId of ids)
              win.check("hover " + targetId + " marks only " + otherId,
                win.find(a, "button_" + otherId).selected === (otherId === targetId))
          }
          mouseMove(frameA, 2, 2)
          win.check("leaving clears the selection", a.selected === "" && hovers[hovers.length - 1] === "")

          // Clicks: a row acts; outside dismisses; middle click dismisses.
          var acted = []
          var dismissed = 0
          a.activated.connect(function(id) { acted.push(id) })
          a.dismissRequested.connect(function() { dismissed++ })
          mouseClick(win.find(a, "button_suspend"))
          win.check("click acts", acted[acted.length - 1] === "suspend" && dismissed === 0)
          mouseClick(frameA, 2, 2)
          win.check("click outside dismisses", dismissed === 1)
          mouseClick(win.find(a, "button_lock"), 5, 5, Qt.MiddleButton)
          win.check("middle click dismisses", dismissed === 2 && acted.length === 1)
          var lockDismiss = 0
          l.dismissRequested.connect(function() { lockDismiss++ })
          mouseClick(frameL, 2, 2)
          mouseClick(frameL, 2, 2, Qt.MiddleButton)
          win.check("locked ignores dismiss clicks", lockDismiss === 0)

          // Keyboard: arrows step the selection one row (model step, wrapping),
          // Enter acts, Esc dismisses.
          a.selected = ""
          a.forceActiveFocus()
          keyClick(Qt.Key_Right)
          win.check("first arrow selects poweroff", a.selected === "poweroff")
          keyClick(Qt.Key_Right)
          win.check("right steps to reboot", a.selected === "reboot")
          keyClick(Qt.Key_Down)
          win.check("down steps to exit", a.selected === "exit")
          keyClick(Qt.Key_Up)
          keyClick(Qt.Key_Up)
          win.check("up steps back to poweroff", a.selected === "poweroff")
          keyClick(Qt.Key_Up)
          win.check("up wraps to lock", a.selected === "lock")
          keyClick(Qt.Key_Left)
          win.check("left steps to suspend", a.selected === "suspend")
          keyClick(Qt.Key_Return)
          win.check("enter acts on the selection", acted[acted.length - 1] === "suspend")
          keyClick(Qt.Key_Escape)
          win.check("escape dismisses", dismissed === 3)
          l.forceActiveFocus()
          keyClick(Qt.Key_Escape)
          win.check("locked leaves keys to the lock surface", lockDismiss === 0)

          win.check("LockScreen.qml loads and stays unlocked", lockProbe.locked === false && !lockProbe.secure)

          // (g) Full lock surface: typed keys drive the masked prompt.
          var sMask = win.find(s, "maskedInput")
          mouseClick(frameS, 3, 3)
          win.check("lock input holds focus", win.find(s, "lockInput").activeFocus)
          var seq = [["a", 1], ["b", 2], ["c", 3]]
          for (var i = 0; i < seq.length; i++) {
            keyClick(seq[i][0])
            win.check("typed " + seq[i][1] + " characters", sMask.text === "*".repeat(seq[i][1]) && frameS.pw.length === seq[i][1])
          }
          win.check("password reaches the host", frameS.pw === "abc")
          wait(50)
          grab(frameS, "s_3")
          win.geom("s_3", frameS, "maskedInput")
          keyClick(Qt.Key_Backspace)
          win.check("backspace leaves 2", sMask.text === "**" && frameS.pw === "ab")
          keyClick(Qt.Key_Return)
          win.check("enter submits", frameS.submits === 1)
          frameS.pw = ""
          win.check("host clear (PAM failure) clears the field", s.typed === "" && sMask.text === "")
          s.authFailed = true
          win.check("lock surface shows failed auth", Qt.colorEqual(win.find(s, "lockStatus").color, Colors.error))
          win.check("list hidden on the lock surface", !win.find(s, "buttonList").visible)

          console.log("DONE powermenu " + win.failures + " fail")
          quitTimer.start()
        }
      }
    }
  }
}
