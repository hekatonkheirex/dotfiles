import QtQuick
import Quickshell
import "../../config"
import "../../config/CalendarLogic.js" as CalendarLogic
import "../primitives"

// The month header with month and year steppers, the month grid (a
// click picks a day, a bar marks days with events) and that day's event list.
Item {
  id: root
  property bool active: false
  property date today: new Date()
  // Closing the popover resets the month; switching pages does not.
  property bool popupOpen: false
  // Months away from today's month; the arrows move it, closing resets it.
  readonly property int dayWidth: Math.max(1, Math.min(Config.dp(36), Math.floor((width - 2 * Config.spacingSmall) / 7)))
  property int monthOffset: 0
  readonly property date shownMonth: new Date(root.today.getFullYear(), root.today.getMonth() + root.monthOffset, 1)
  readonly property var cells: CalendarLogic.buildMonthGrid(root.shownMonth)
  readonly property bool todayShown: root.shownMonth.getFullYear() === root.today.getFullYear()
    && root.shownMonth.getMonth() === root.today.getMonth()
  readonly property int todayColumn: root.today.getDay()
  readonly property var letters: ["s", "m", "t", "w", "t", "f", "s"]
  readonly property var weekendColumns: [0, 6]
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

  SystemClock { id: clock; precision: SystemClock.Hours; enabled: root.active }
  Binding { target: root; property: "today"; value: clock.date; when: root.active }
  onPopupOpenChanged: if (!root.popupOpen) { root.monthOffset = 0; root.pickedKey = "" }
  implicitHeight: Config.dp(16) + column.implicitHeight + Config.spacingLarge

  Column {
    id: column
    anchors.top: parent.top
    anchors.topMargin: Config.dp(16)
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Config.dp(10)

    Row {   // header: month steppers around the shown month and year
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Config.dp(10)

      StepArrows { months: 1; onStepped: function(m) { root.monthOffset += m } }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        width: Config.dp(120)
        horizontalAlignment: Text.AlignHCenter
        text: Qt.formatDate(root.shownMonth, "MMMM yyyy")
        color: Colors.fgSurface
        font.family: Config.monoFontFamily
        font.pixelSize: Config.dp(9)
        font.weight: Font.Bold
      }
      StepArrows { months: 12; onStepped: function(m) { root.monthOffset += m } }
    }

    Text {   // event count for the day the list shows
      objectName: "taskCount"
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.tasks === 1 ? "1 event" : root.tasks + " events"
      color: Colors.fgSurfaceVariant
      font.family: Config.monoFontFamily
      font.pixelSize: Config.dp(7)
    }

    Row {   // weekday letters
      anchors.horizontalCenter: parent.horizontalCenter
      Repeater {
        model: root.letters
        Text {
          required property int index
          required property string modelData
          width: root.dayWidth
          horizontalAlignment: Text.AlignHCenter
          text: modelData
          color: index === root.todayColumn ? Colors.primary : Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.pixelSize: Config.dp(7)
          font.weight: Font.Bold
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
          Rectangle {   // today: a filled square
            anchors.centerIn: parent
            width: Math.min(parent.width, Config.dp(24))
            height: Config.dp(22)
            visible: parent.isToday
            color: Colors.primary
          }
          Rectangle {   // picked day: a 1 px primary frame
            anchors.centerIn: parent
            width: Config.dp(24)
            height: Config.dp(22)
            visible: parent.isPicked
            color: "transparent"
            border.width: 1
            border.color: Colors.primary
          }
          Row {   // one mark per calendar with an event that day
            objectName: "eventDot" + parent.index
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.isToday ? Config.dp(4) : Config.dp(1)
            spacing: Config.dp(2)
            visible: dots.length > 0
            readonly property bool onToday: parent.isToday   // marks stay inside the fill, in its ink color
            readonly property var dots: (root.eventDays[parent.cell.key] || []).slice(0, 3)
            Repeater {
              model: parent.dots
              Rectangle {
                required property string modelData
                width: Config.dp(3)
                height: width
                color: parent.onToday ? Colors.fgPrimary : (modelData !== "" ? modelData : Colors.primary)
              }
            }
          }
          MouseArea {
            anchors.fill: parent
            enabled: parent.cell.key !== ""
            onClicked: root.pickedKey = parent.cell.key
          }
          Text {
            anchors.centerIn: parent
            text: parent.cell.day
            opacity: parent.cell.other ? 0.5 : 1
            color: parent.isToday ? Colors.fgPrimary
              : (parent.cell.other ? Colors.outline
              : (root.weekendColumns.indexOf(parent.index % 7) >= 0 ? Colors.fgSurfaceVariant : Colors.fgSurface))
            font.family: Config.monoFontFamily
            font.pixelSize: Config.dp(8)
            font.weight: parent.isToday ? Font.Bold : Font.Normal
          }
        }
      }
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
              color: parent.modelData.color ? parent.modelData.color : Colors.primary
              font.family: Config.monoFontFamily
              font.pixelSize: Config.dp(8)
              font.weight: Font.Bold
            }
            Text {
              width: list.width - Config.dp(54)
              text: parent.modelData.title
              elide: Text.ElideRight
              color: Colors.fgSurface
              font.family: Config.monoFontFamily
              font.pixelSize: Config.dp(8)
            }
          }
        }
        Column {   // empty, unlinked and error states
          visible: root.tasks === 0
          width: parent.width
          topPadding: Config.dp(4)
          spacing: Config.dp(4)
          Text {
            objectName: "emptyText"
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.calendarStatus === "unconfigured" ? "No calendar linked"
              : root.calendarStatus === "error" ? "Calendar unavailable"
              : "You have no events"
            color: root.calendarStatus === "error" ? Colors.error : Colors.fgSurfaceVariant
            font.family: Config.monoFontFamily
            font.pixelSize: Config.dp(8)
          }
          Text {
            visible: root.calendarStatus === "unconfigured" || root.calendarStatus === "error"
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.calendarMessage
            color: Colors.outline
            font.family: Config.monoFontFamily
            font.pixelSize: Config.dp(7)
          }
        }
      }
    }

    Row {   // weather: condition icon, temperature, then the description and readings
      objectName: "weatherBlock"
      visible: root.weatherEnabled
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Config.dp(10)
      Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.weatherStatus === "ok"
        text: root.weatherGlyph
        color: Colors.fgSurface
        font.family: IconFonts.glyphFamily
        font.pixelSize: Config.dp(22)
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.weatherStatus === "ok"
        text: root.weatherTemp
        color: Colors.fgSurface
        font.family: Config.monoFontFamily
        font.pixelSize: Config.dp(16)
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        Text {
          objectName: "weatherDesc"
          width: root.weatherStatus === "ok" ? root.width - Config.dp(130) : root.width - Config.dp(48)
          wrapMode: Text.Wrap
          text: root.weatherStatus === "ok" ? root.weatherDesc
            : root.weatherStatus === "loading" ? "Loading weather" : "Weather unavailable"
          color: Colors.fgSurface
          font.family: Config.monoFontFamily
          font.pixelSize: Config.dp(8)
        }
        Text {
          objectName: "weatherDetail"
          width: root.weatherStatus === "ok" ? root.width - Config.dp(130) : root.width - Config.dp(48)
          wrapMode: Text.Wrap
          text: root.weatherStatus === "ok" ? root.weatherCity + (root.weatherDetail !== "" ? "\n" + root.weatherDetail : "")
            : root.weatherStatus === "loading" ? "" : root.weatherMessage
          visible: text !== ""
          color: Colors.fgSurfaceVariant
          font.family: Config.monoFontFamily
          font.pixelSize: Config.dp(7)
        }
      }
    }
  }
}
