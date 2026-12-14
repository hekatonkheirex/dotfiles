import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../config"

// Inline StatusNotifier items. Only each application's own menu is a popup.
Row {
  id: root
  required property var trayItems
  property var anchorWindow: null

  Repeater {
    model: root.trayItems
    delegate: Rectangle {
      id: slot
      required property var modelData
      objectName: "tray_" + modelData.id
      width: 34
      height: Config.barHeight
      color: mouse.containsMouse ? Colors.barSelection : "transparent"

      Accessible.role: Accessible.Button
      Accessible.name: slot.modelData.title || slot.modelData.id || "System tray item"
      Accessible.onPressAction: slot.modelData.activate()

      Loader {
        anchors.centerIn: parent
        width: 18
        height: width
        sourceComponent: slot.modelData.icon.startsWith("image://qspixmap/") ? pixmapIcon : namedIcon
      }
      Component {
        id: pixmapIcon
        Image {
          source: slot.modelData.icon
          fillMode: Image.PreserveAspectFit
          sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
          smooth: true
          mipmap: true
        }
      }
      Component {
        id: namedIcon
        IconImage { source: slot.modelData.icon }
      }

      // Bind the app's DBusMenu only while its menu is open.
      Loader {
        id: menuLoader
        active: false
        sourceComponent: QsMenuAnchor {
          menu: slot.modelData.menu
          anchor.window: root.anchorWindow
          anchor.item: slot
          anchor.edges: Edges.Bottom
          anchor.gravity: Edges.Bottom
          Component.onCompleted: open()
          onClosed: menuLoader.active = false
        }
      }

      MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function(m) {
          if (m.button === Qt.RightButton) {
            if (slot.modelData.hasMenu && root.anchorWindow) menuLoader.active = true
          } else if (m.button === Qt.MiddleButton) slot.modelData.secondaryActivate()
          else slot.modelData.activate()
        }
      }
    }
  }
}
