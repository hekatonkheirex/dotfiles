import QtQuick
import QtQuick.Controls.Basic as Basic
import Quickshell
import "../../config"
import "../../config/CalendarLogic.js" as CalendarLogic

// Month and year pickers, the month grid, and the selected day's events.
Item {
  id: root
  property bool active: false
  property date today: new Date()
  // Closing the popover resets the month; switching pages does not.
  property bool popupOpen: false
  // Months away from today's month; closing the popover resets it.
  readonly property int dayWidth: Math.max(1, Math.min(Config.dp(36), Math.floor((width - 2 * Config.spacingSmall) / 7)))
  property int monthOffset: 0
  readonly property date shownMonth: new Date(root.today.getFullYear(), root.today.getMonth() + root.monthOffset, 1)
  readonly property var cells: CalendarLogic.buildMonthGrid(root.shownMonth)
  readonly property bool todayShown: root.shownMonth.getFullYear() === root.today.getFullYear()
    && root.shownMonth.getMonth() === root.today.getMonth()
  readonly property var weekdays: Array.from({ length: 7 }, (_, i) => Qt.formatDate(new Date(2023, 0, i + 1), "ddd"))
  // Fed by WeatherService; weatherStatus "ok" shows the readings, anything else the message.
  property bool weatherEnabled: true
  property string weatherStatus: "loading"
  property string weatherMessage: ""
  property string weatherGlyph: ""
  property string weatherTemp: ""
  property string weatherDesc: ""
  property string weatherCity: ""
  property string weatherDetail: ""
  // Fed by CalendarService: events are {date, start, end, title, allDay}.
  property var events: []
  property string calendarStatus: "ok"
  property string calendarMessage: ""
  // The day the list shows; empty means today. Closing the sidebar clears it.
  property string pickedKey: ""
  readonly property string todayKey: CalendarLogic.dateKey(root.today)
  readonly property string selectedKey: root.pickedKey !== "" ? root.pickedKey : root.todayKey
  readonly property var dayEvents: CalendarLogic.eventsOn(root.events, root.selectedKey)
  readonly property var eventDays: CalendarLogic.daysWithEvents(root.events)
  readonly property int tasks: root.dayEvents.length
  // Range CalendarService fetches: the 42 cells on show.
  readonly property string rangeStart: CalendarLogic.gridRange(root.cells).start
  readonly property string rangeEnd: CalendarLogic.gridRange(root.cells).end

  readonly property int firstYear: 1900
  readonly property var years: Array.from({ length: 201 }, (_, i) => String(root.firstYear + i))
  readonly property var months: Array.from({ length: 12 }, (_, i) => Qt.formatDate(new Date(2000, i, 1), "MMMM"))

  component DatePicker: Basic.ComboBox {
    id: picker
    height: Config.dp(24)
    padding: Config.dp(4)
    font.family: Config.monoFontFamily
    font.pixelSize: Config.dp(9)
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 0.5
    font.features: ({ calt: 0 })
    textRole: "modelData"
    hoverEnabled: true
    indicator: null
    background: Rectangle {
      color: picker.hovered || picker.down ? Colors.surfaceContainerHighest : "transparent"
      border.width: picker.visualFocus ? 1 : 0
      border.color: Colors.focusAccent
    }
    palette.window: Colors.surfaceContainer
    palette.mid: Colors.outlineVariant

    contentItem: Text {
      text: picker.displayText
      font: picker.font
      color: Colors.tertiary
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
    }

    delegate: Basic.ItemDelegate {
      id: option
      required property int index
      required property string modelData
      width: ListView.view.width
      height: Config.dp(24)
      padding: Config.dp(8)
      text: modelData
      font: picker.font
      highlighted: picker.highlightedIndex === index
      palette.text: Colors.fgSurface
      palette.highlightedText: Colors.fgSurface
      background: Rectangle {
        color: option.highlighted || option.hovered ? Colors.surfaceContainerHighest : "transparent"
        border.width: option.highlighted ? 1 : 0
        border.color: Colors.focusAccent
      }
    }
  }

  SystemClock { id: clock; precision: SystemClock.Hours; enabled: root.active }
  Binding { target: root; property: "today"; value: clock.date; when: root.active }
  onPopupOpenChanged: if (!root.popupOpen) {
    monthPicker.popup.close()
    yearPicker.popup.close()
    root.monthOffset = 0
    root.pickedKey = ""
  }
  implicitHeight: Config.dp(16) + column.implicitHeight + Config.spacingLarge

  Column {
    id: column
    anchors.top: parent.top
    anchors.topMargin: Config.dp(16)
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Config.dp(10)

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Config.dp(10)

      DatePicker {
        id: monthPicker
        objectName: "monthPicker"
        Accessible.name: qsTr("Month")
        width: Config.dp(96)
        model: root.months
        currentIndex: root.shownMonth.getMonth()
        onActivated: index => root.monthOffset += index - root.shownMonth.getMonth()
      }
      DatePicker {
        id: yearPicker
        objectName: "yearPicker"
        Accessible.name: qsTr("Year")
        width: Config.dp(44)
        model: root.years
        currentIndex: root.shownMonth.getFullYear() - root.firstYear
        onActivated: index => root.monthOffset += 12 * (root.firstYear + index - root.shownMonth.getFullYear())
      }
    }

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      Repeater {
        model: root.weekdays
        CalendarLabel {
          required property string modelData
          width: root.dayWidth
          horizontalAlignment: Text.AlignHCenter
          text: modelData
        }
      }
    }

    Grid {   // six rows of seven days
      anchors.horizontalCenter: parent.horizontalCenter
      columns: 7
      Repeater {
        model: 42
        Item {
          required property int index
          readonly property var cell: root.cells[index]
          readonly property bool isToday: root.todayShown && !cell.other && cell.day === root.today.getDate()
          readonly property bool isPicked: cell.key !== "" && cell.key === root.selectedKey && !isToday
          objectName: isToday ? "todayCell" : ("dayCell" + index)
          width: root.dayWidth
          height: Config.dp(26)
          Rectangle {   // today: neutral fill, independent of selection
            anchors.centerIn: parent
            width: Math.min(parent.width, Config.dp(24))
            height: Config.dp(22)
            visible: parent.isToday
            color: Colors.surfaceContainerHighest
          }
          Rectangle {   // picked day: accent outline
            anchors.centerIn: parent
            width: Math.min(parent.width, Config.dp(24))
            height: Config.dp(22)
            visible: parent.isPicked
            color: "transparent"
            border.width: 1
            border.color: Colors.focusAccent
          }
          Row {   // one mark per calendar with an event that day
            objectName: "eventDot" + parent.index
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Config.dp(4)
            spacing: Config.dp(2)
            visible: dots.length > 0
            readonly property var dots: (root.eventDays[parent.cell.key] || []).slice(0, 3)
            Repeater {
              model: parent.dots
              Rectangle {
                required property string modelData
                width: Config.dp(3)
                height: width
                radius: width / 2
                color: !Colors.openshellPaletteActive && modelData !== "" ? modelData : Colors.fgSurfaceVariant
              }
            }
          }
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            enabled: parent.cell.key !== ""
            onClicked: root.pickedKey = parent.cell.key
          }
          Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -Config.dp(2)
            text: parent.cell.day
            color: parent.isToday ? Colors.primary : (parent.cell.other ? Colors.fgSurfaceVariant : Colors.fgSurface)
            font.family: Config.monoFontFamily
            font.pixelSize: Config.dp(8)
            font.features: ({ calt: 0 })
          }
        }
      }
    }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 7 * root.dayWidth
      height: 1
      color: Colors.outlineVariant
    }

    CalendarLabel {
      objectName: "taskCount"
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.tasks === 1 ? "1 event" : root.tasks + " events"
    }

    Flickable {   // the picked day's events, or the empty state
      objectName: "taskList"
      anchors.horizontalCenter: parent.horizontalCenter
      width: 7 * root.dayWidth
      height: Math.min(Config.dp(120), list.implicitHeight)
      clip: true
      contentHeight: list.implicitHeight
      boundsBehavior: Flickable.StopAtBounds
      Column {
        id: list
        width: parent.width
        spacing: Config.dp(6)
        topPadding: Config.dp(6)
        Repeater {
          model: root.dayEvents
          Row {
            required property int index
            required property var modelData
            objectName: "eventRow" + index
            spacing: Config.dp(8)
            Text {
              width: Config.dp(46)
              objectName: "eventTime" + parent.index
              text: parent.modelData.allDay ? "all day" : parent.modelData.start
              color: !Colors.openshellPaletteActive && parent.modelData.color ? parent.modelData.color : Colors.fgSurfaceVariant
              font.family: Config.monoFontFamily
              font.pixelSize: Config.dp(8)
              font.features: ({ calt: 0 })
            }
            CalendarBodyText {
              width: list.width - Config.dp(54)
              text: parent.modelData.title
              elide: Text.ElideRight
            }
          }
        }
        Column {   // empty, unlinked and error states
          visible: root.tasks === 0
          width: parent.width
          topPadding: Config.dp(4)
          spacing: Config.dp(4)
          CalendarBodyText {
            objectName: "emptyText"
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.calendarStatus === "unconfigured" ? "No calendar linked"
              : root.calendarStatus === "error" ? "Calendar unavailable"
              : "You have no events"
            color: root.calendarStatus === "error" ? Colors.error : Colors.fgSurface
          }
          CalendarBodyText {
            visible: root.calendarStatus === "unconfigured" || root.calendarStatus === "error"
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.calendarMessage
            color: Colors.fgSurfaceVariant
          }
        }
      }
    }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 7 * root.dayWidth
      height: 1
      color: Colors.outlineVariant
      visible: root.weatherEnabled
    }

    Row {
      id: weather
      objectName: "weatherBlock"
      visible: root.weatherEnabled
      anchors.horizontalCenter: parent.horizontalCenter
      width: 7 * root.dayWidth
      spacing: Config.dp(10)
      Text {
        id: weatherIcon
        anchors.verticalCenter: parent.verticalCenter
        visible: root.weatherStatus === "ok"
        text: root.weatherGlyph
        color: Colors.fgSurface
        font.family: IconFonts.glyphFamily
        font.pixelSize: Config.dp(24)
      }
      Text {
        id: temperature
        anchors.verticalCenter: parent.verticalCenter
        visible: root.weatherStatus === "ok"
        text: root.weatherTemp
        color: Colors.fgSurface
        font.family: Config.monoFontFamily
        font.pixelSize: Config.dp(13)
        font.features: ({ calt: 0 })
      }
      Column {
        width: Math.max(1, weather.width - (root.weatherStatus === "ok" ? weatherIcon.width + temperature.width + 2 * weather.spacing : 0))
        anchors.verticalCenter: parent.verticalCenter
        CalendarBodyText {
          objectName: "weatherDesc"
          width: parent.width
          wrapMode: Text.Wrap
          text: root.weatherStatus === "ok" ? root.weatherDesc
            : root.weatherStatus === "loading" ? "Loading weather" : "Weather unavailable"
        }
        CalendarBodyText {
          objectName: "weatherDetail"
          width: parent.width
          wrapMode: Text.Wrap
          text: root.weatherStatus === "ok" ? root.weatherCity + (root.weatherDetail !== "" ? "\n" + root.weatherDetail : "")
            : root.weatherStatus === "loading" ? "" : root.weatherMessage
          visible: text !== ""
          color: Colors.fgSurfaceVariant
        }
      }
    }
  }
}
