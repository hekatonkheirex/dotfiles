import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../primitives"
import "../../config"

// One settings panel: every section on a single scrolling page, with a
// section list on the left that jumps to a section and follows the scroll.
// Ctrl+PageUp/PageDown jump between sections and Esc closes.
Item {
  id: host
  objectName: "settingsContent"
  property bool active: false
  // Section order: General, Appearance, Display & Input, Lock & Power, Notifications.
  readonly property var sectionNames: ["General", "Appearance", "Display & Input", "Lock & Power", "Notifications"]
  readonly property int sectionCount: sectionNames.length
  // The section at the top of the view; follows the scroll position.
  property int currentSection: 0
  readonly property bool compactLayout: true
  signal escaped()

  function sectionY(i) {
    var item = sections.itemAt(i)
    return item ? stack.y + item.y : 0
  }

  function lastSectionHeight() {
    var item = sections.itemAt(host.sectionCount - 1)
    return item ? item.height : 0
  }

  function maxScroll() { return Math.max(0, scroller.contentHeight - scroller.height) }

  // Which section the current scroll position belongs to.
  function updateCurrent() {
    if (scroller.contentY >= host.maxScroll() - 1 && host.maxScroll() > 0) {
      host.currentSection = host.sectionCount - 1
      return
    }
    var found = 0
    for (var i = 0; i < host.sectionCount; i++) {
      if (host.sectionY(i) <= scroller.contentY + Config.dp(24)) found = i
    }
    host.currentSection = found
  }

  // Jump to a section; `instant` skips the animation (opening, tests).
  function showSection(n, instant) {
    var i = Math.max(0, Math.min(host.sectionCount - 1, Math.floor(n)))
    // Stop a little above the section so its title keeps some air (the first one rests at the very top).
    var target = Math.min(host.maxScroll(), Math.max(0, host.sectionY(i) - Config.dp(14)))
    scrollAnim.stop()
    if (instant === true || Config.reducedMotion) {
      scroller.contentY = target
    } else {
      scrollAnim.to = target
      scrollAnim.restart()
    }
    host.currentSection = i
    Settings.lastSettingsTab = i
  }

  focus: true
  Timer { id: focusTimer; interval: 50; onTriggered: host.forceActiveFocus() }
  // The panel opens at the section it was last left on, once the sections have their heights.
  Timer { id: restoreTimer; interval: 60; onTriggered: host.showSection(Settings.lastSettingsTab, true) }
  onActiveChanged: {
    if (host.active) { focusTimer.restart(); restoreTimer.restart() }
    else { focusTimer.stop(); restoreTimer.stop() }
  }

  Keys.onPressed: function(event) {
    if ((event.modifiers & Qt.ControlModifier)
        && (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)) {
      host.showSection(host.currentSection + (event.key === Qt.Key_PageUp ? -1 : 1))
      event.accepted = true
    } else if (event.key === Qt.Key_Escape) {
      host.escaped(); event.accepted = true
    }
  }

  // Section list.
  Column {
    id: nav
    objectName: "settingsNav"
    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
    width: Config.dp(104)
    topPadding: Config.dp(16)

    Repeater {
      model: host.sectionNames
      Rectangle {
        id: entry
        required property int index
        required property string modelData
        objectName: "navEntry" + index
        width: nav.width
        height: Config.dp(22)
        readonly property bool current: host.currentSection === index
        color: navMouse.containsMouse ? Colors.surfaceContainerHighest : "transparent"

        Rectangle {   // marks the section in view
          anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
          width: 2
          visible: entry.current
          color: Colors.primary
        }
        Text {
          anchors { left: parent.left; leftMargin: Config.dp(12); right: parent.right; rightMargin: Config.dp(6); verticalCenter: parent.verticalCenter }
          text: entry.modelData
          elide: Text.ElideRight
          color: entry.current ? Colors.fgSurface : Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.pixelSize: Config.dp(8)
          font.weight: entry.current ? Font.Bold : Font.Normal
        }
        Accessible.role: Accessible.Button
        Accessible.name: entry.modelData
        Accessible.onPressAction: host.showSection(entry.index)
        MouseArea {
          id: navMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: host.showSection(entry.index)
        }
      }
    }
  }

  Rectangle {   // rule between the list and the sections
    id: rule
    anchors { left: nav.right; top: parent.top; bottom: parent.bottom }
    width: 1
    color: Colors.outlineVariant
  }

  Flickable {
    id: scroller
    objectName: "settingsScroller"
    anchors { left: rule.right; right: parent.right; top: parent.top; bottom: parent.bottom }
    anchors.leftMargin: Config.dp(14)
    anchors.rightMargin: Config.dp(10)
    clip: true
    contentWidth: width
    // Room below the last section so every section can scroll up to the top.
    contentHeight: stack.y + stack.height + Math.max(Config.dp(16), height - lastSectionHeight() - Config.dp(30))
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: SettingsScrollBar { scrollTarget: scroller }
    onContentYChanged: host.updateCurrent()
    onContentHeightChanged: host.updateCurrent()

    NumberAnimation {
      id: scrollAnim
      target: scroller
      property: "contentY"
      duration: 200
      easing.type: Easing.OutCubic
    }

    Column {
      id: stack
      y: Config.dp(14)
      width: scroller.width - Config.dp(8)
      spacing: Config.dp(14)

      Repeater {
        id: sections
        model: host.sectionCount
        Column {
          id: section
          required property int index
          objectName: "section" + index
          width: stack.width
          spacing: Config.dp(14)

          Rectangle {   // a rule above every section but the first
            width: parent.width
            height: 1
            visible: section.index > 0
            color: Colors.outlineVariant
          }
          Loader {
            width: parent.width
            height: item ? item.contentHeight : 0
            active: host.active
            sourceComponent: {
              switch (section.index) {
                case 1: return appearancePage
                case 2: return displayInputPage
                case 3: return lockPage
                case 4: return notificationsPage
                default: return generalPage
              }
            }
          }
        }
      }
    }
  }

  Component { id: generalPage; GeneralTab { root: host } }
  Component { id: appearancePage; AppearanceTab { root: host } }
  Component { id: displayInputPage; DisplayInputTab { root: host } }
  Component { id: lockPage; LockPowerTab { root: host } }
  Component { id: notificationsPage; NotificationsTab { root: host } }
}
