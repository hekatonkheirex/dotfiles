import QtQuick
import "../../config"
import "../../config/NetworkList.js" as NetworkList

// Window-less body of the networks window: the 4-row network list (or the
// empty state), the inline passphrase or forget confirmation row, the
// bandwidth row and the toolbar. The host (NetworksWindow) feeds the model
// and texts and acts on the signals; the render stage drives it directly.
Item {
  id: root
  property var networksModel: []
  property bool scanning: false
  property string pingText: "ping"
  property bool vpnOn: false
  property bool vpnBusy: false
  property string downText: ""
  property string upText: ""
  property string passphraseFor: ""
  property string forgetFor: ""

  signal connectRequested(string name, string password)
  signal disconnectRequested()
  signal forgetConfirmed(string name)
  signal scanRequested()
  signal speedtestRequested()
  signal pingRequested()
  signal vpnRequested()
  signal dismissRequested()

  readonly property int count: root.networksModel ? root.networksModel.length : 0
  readonly property int pad: Config.dp(8)
  readonly property int inner: width - 2 * root.pad

  // Saved or open networks connect directly; a new secured one asks first.
  function requestConnect(net) {
    root.forgetFor = ""
    if (net.secure && !net.saved) root.passphraseFor = net.name
    else { root.passphraseFor = ""; root.connectRequested(net.name, "") }
  }

  implicitWidth: Config.dp(300)
  implicitHeight: body.implicitHeight
  focus: true
  Keys.onEscapePressed: {
    if (root.forgetFor !== "") root.forgetFor = ""
    else if (root.passphraseFor !== "") root.passphraseFor = ""
    else root.dismissRequested()
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.MiddleButton
    onClicked: root.dismissRequested()
  }

  Column {
    id: body
    width: parent.width
    topPadding: root.pad
    bottomPadding: root.pad
    spacing: root.pad

    Rectangle {
      id: listFrame
      objectName: "listFrame"
      x: root.pad
      width: root.inner
      height: 4 * Config.dp(24)
      color: Colors.panelSurface
      border.width: 1
      border.color: Colors.outlineVariant
      clip: true

      ListView {
        anchors.fill: parent
        model: root.networksModel
        boundsBehavior: Flickable.StopAtBounds
        delegate: NetworkRow {
          required property var modelData
          required property int index
          objectName: "row_" + index
          width: ListView.view.width
          name: modelData.name
          signal: modelData.signal
          active: modelData.active
          saved: modelData.saved
          onConnectClicked: root.requestConnect(modelData)
          onDisconnectClicked: root.disconnectRequested()
          // Hiding a focused passphrase row drops focus: take it back so Esc works.
          onForgetClicked: { root.passphraseFor = ""; root.forgetFor = modelData.name; root.forceActiveFocus() }
        }
      }

      Column {
        objectName: "emptyState"
        anchors.centerIn: parent
        visible: root.count === 0
        spacing: Config.dp(6)
        Text {
          objectName: "emptySymbol"
          anchors.horizontalCenter: parent.horizontalCenter
          text: "\uf1eb"
          color: Colors.fgSurfaceVariant
          font.family: IconFonts.glyphFamily
          font.pixelSize: 20
        }
        Text {
          objectName: "emptyText"
          anchors.horizontalCenter: parent.horizontalCenter
          text: "No networks found"
          color: Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.features: Config.monoFontFeatures
          font.pixelSize: 12
        }
      }
    }

    PassphraseRow {
      objectName: "passphraseRow"
      x: root.pad
      width: root.inner
      visible: root.passphraseFor !== ""
      name: root.passphraseFor
      onSubmitted: function(password) {
        var name = root.passphraseFor
        root.passphraseFor = ""
        root.forceActiveFocus()
        root.connectRequested(name, password)
      }
      onCancelled: { root.passphraseFor = ""; root.forceActiveFocus() }
    }

    Rectangle {
      id: forgetRow
      objectName: "forgetRow"
      x: root.pad
      width: root.inner
      height: Config.dp(24)
      color: Colors.surfaceContainer
      visible: root.forgetFor !== ""
      Text {
        objectName: "forgetName"
        anchors.left: parent.left
        anchors.leftMargin: Config.dp(8)
        anchors.right: forgetChoices.left
        anchors.rightMargin: Config.dp(6)
        anchors.verticalCenter: parent.verticalCenter
        text: "forget " + NetworkList.shortName(root.forgetFor) + "?"
        color: Colors.fgSurface
        font.family: Config.monoFontFamily
        font.features: Config.monoFontFeatures
        font.pixelSize: 12
        elide: Text.ElideRight
      }
      Row {
        id: forgetChoices
        anchors.right: parent.right
        anchors.rightMargin: Config.dp(8)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Config.dp(6)
        Repeater {
          model: ["yes", "no"]
          Rectangle {
            id: choice
            required property string modelData
            objectName: choice.modelData === "yes" ? "forgetYes" : "forgetNo"
            width: label.implicitWidth + 2 * Config.dp(4)
            height: Config.dp(14)
            color: "transparent"
            border.width: 1
            border.color: choice.modelData === "yes" ? Colors.error : Colors.outlineVariant
            Text {
              objectName: "label"
              id: label
              anchors.centerIn: parent
              text: choice.modelData
              color: choice.modelData === "yes" ? Colors.error : Colors.fgSurfaceVariant
              font.family: Config.monoFontFamily
              font.features: Config.monoFontFeatures
              font.pixelSize: 12
            }
            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                var name = root.forgetFor
                root.forgetFor = ""
                if (choice.modelData === "yes") root.forgetConfirmed(name)
              }
            }
          }
        }
      }
    }

    BandwidthRow {
      x: root.pad
      width: root.inner
      downText: root.downText
      upText: root.upText
    }

    Row {
      id: toolbar
      x: root.pad
      width: root.inner
      height: Config.dp(44)
      spacing: Config.dp(4)
      readonly property int buttonWidth: Math.floor((root.inner - 3 * spacing) / 4)
      ToolbarButton {
        objectName: "tool_vpn"
        width: toolbar.buttonWidth; height: parent.height
        glyph: "\uf132"
        accent: root.vpnOn ? Colors.primary : Colors.fgSurfaceVariant
        loading: root.vpnBusy
        label: root.vpnBusy ? "vpn..." : ("vpn " + (root.vpnOn ? "on" : "off"))
        onClicked: root.vpnRequested()
      }
      ToolbarButton {
        objectName: "tool_scan"
        width: toolbar.buttonWidth; height: parent.height
        glyph: "\uf021"
        accent: Colors.primary
        loading: root.scanning
        label: root.count + " net" + (root.count !== 1 ? "s" : "")
        onClicked: root.scanRequested()
      }
      ToolbarButton {
        objectName: "tool_speed"
        width: toolbar.buttonWidth; height: parent.height
        glyph: "\uf0e4"
        accent: Colors.fgSurface
        label: "speedtest"
        onClicked: root.speedtestRequested()
      }
      ToolbarButton {
        objectName: "tool_ping"
        width: toolbar.buttonWidth; height: parent.height
        glyph: "\uf012"
        accent: Colors.fgSurface
        label: root.pingText
        onClicked: root.pingRequested()
      }
    }
  }
}
