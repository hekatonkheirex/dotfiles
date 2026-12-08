import QtQuick
import "../config"
import "../config/TagStrip.js" as TagStrip

// Click focuses, right click moves the focused window, and the wheel steps
// between workspaces. The owner supplies the model and performs the actions.
Item {
  id: root

  property var workspaces: []
  property int forceHoverIdx: -1   // render checks
  readonly property var blocks: TagStrip.tagStates(root.workspaces)
  property real wheelAccum: 0
  implicitWidth: blocks.length * 24

  signal activated(int idx)
  signal moveRequested(int idx)
  // -1 previous (wheel up), +1 next
  signal stepped(int direction)

  Row {
    anchors.fill: parent

    Repeater {
      model: root.blocks.length

      delegate: Item {
        id: slot
        required property int index
        // Stable delegates (integer model) so the Behaviors animate.
        readonly property var block: index < root.blocks.length ? root.blocks[index] : null
        readonly property bool hovered: mouse.containsMouse || (block !== null && root.forceHoverIdx === block.idx)
        width: root.blocks.length > 0 ? root.width / root.blocks.length : 0
        height: parent.height
        clip: true
        Accessible.role: Accessible.Button
        Accessible.name: slot.block ? "Workspace " + slot.block.idx : ""
        Accessible.description: slot.block ? slot.block.state : ""
        Accessible.onPressAction: if (slot.block) root.activated(slot.block.idx)

        Rectangle {
          anchors.fill: parent
          color: Colors.barSelection
          visible: slot.hovered
        }

        // The workspace as a square: filled with the accent when focused,
        // filled when occupied, an outline when empty.
        Rectangle {
          objectName: "block"
          anchors.centerIn: parent
          width: 10
          height: 10
          readonly property string state: slot.block ? slot.block.state : "empty"
          color: state === "focused" ? Colors.focusAccent : state === "occupied" ? Colors.barText : "transparent"
          border.width: state === "empty" ? 1 : 0
          border.color: Colors.barText
          opacity: slot.block ? TagStrip.opacityFor(state, slot.hovered) : 0
          Behavior on opacity {
            enabled: !Config.reducedMotion
            NumberAnimation { duration: 200 }
          }
        }

        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          cursorShape: Qt.PointingHandCursor
          onClicked: function(m) {
            if (!slot.block) return
            if (m.button === Qt.RightButton) root.moveRequested(slot.block.idx)
            else root.activated(slot.block.idx)
          }
          onWheel: function(w) {
            var r = TagStrip.wheelStep(root.wheelAccum, w.angleDelta.y)
            root.wheelAccum = r.accum
            if (r.step !== 0) root.stepped(r.step)
          }
        }
      }
    }
  }
}
