import QtQuick
import "../../config"
import "../../config/TopBarModel.js" as TopBarModel

// The calendar popover: month grid, the picked day's events and the weather.
// Esc asks the window to close.
Item {
  id: root
  property bool active: false
  signal escaped()
  implicitHeight: scroller.contentHeight
  // PopupBase's FocusScope hands focus to this item; the timer re-takes it
  // once the window has keyboard focus on open.
  focus: true
  Timer { id: focusTimer; interval: 50; onTriggered: root.forceActiveFocus() }
  onActiveChanged: if (root.active) focusTimer.restart(); else focusTimer.stop()

  Keys.onEscapePressed: root.escaped()

  Flickable {
    id: scroller
    anchors.fill: parent
    clip: true
    contentHeight: page.implicitHeight
    boundsBehavior: Flickable.StopAtBounds

    CalendarPage {
      id: page
      objectName: "calendarPage"
      width: scroller.width
      active: root.active
      popupOpen: root.active
      events: CalendarService.events
      calendarStatus: CalendarService.status
      calendarMessage: CalendarService.message
      weatherEnabled: Settings.weatherEnabled
      weatherStatus: WeatherService.status
      weatherMessage: WeatherService.statusMessage
      weatherGlyph: TopBarModel.weatherGlyph(WeatherService.desc)
      weatherTemp: WeatherService.temp
      weatherDesc: WeatherService.desc
      weatherCity: WeatherService.city
      weatherDetail: "feels " + WeatherService.feelsLike + " · " + WeatherService.humidity + " · " + WeatherService.wind
    }
  }

  Binding { target: WeatherService; property: "popupActive"; value: root.active }
  Binding { target: CalendarService; property: "rangeStart"; value: page.rangeStart }
  Binding { target: CalendarService; property: "rangeEnd"; value: page.rangeEnd }
  Binding { target: CalendarService; property: "active"; value: root.active }
}
