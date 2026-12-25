pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* CalendarPanel - the day and its weather, a month to pick another from, and the reminders
*
* The day picked in the month is the one whose hours the weather shows.
*/
Components.Page {
  id: root

  panelId: "calendar"
  panelWidth: Core.Style.panelWidthDouble

  readonly property var _weather: Services.Weather

  function _sentence(text) {
    return text.charAt(0).toUpperCase() + text.slice(1);
  }

  onKeyPressed: event => month.handleKey(event)

  // === The day, and the weather now ===
  RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceM

    ColumnLayout {
      spacing: 0

      Components.Text {
        text: Qt.formatDate(new Date(month.today), "dddd")
        size: Core.Style.fontXXXL
        weight: Core.Style.weightBold
      }

      Components.Text {
        text: `${Qt.formatDate(new Date(month.today), "MMMM d")} · week ${month.week(month.today)}`
        color: Core.Theme.textDim
      }
    }

    Components.Spacer {}

    Components.Icon {
      visible: root._weather.ready
      icon: root._weather.icon(root._weather.code, root._weather.night)
      size: Core.Style.px(40)
      color: Core.Theme.warning
    }

    ColumnLayout {
      visible: root._weather.city !== ""
      spacing: 0

      Components.Text {
        text: root._weather.ready ? `${Math.round(root._weather.temperature)}° and ${root._weather.describe(root._weather.code).toLowerCase()}` : root._sentence(root._weather.statusText)
        size: Core.Style.fontL
      }

      Components.Text {
        visible: root._weather.ready && text !== ""
        text: root._sentence(root._weather.outlook)
        color: Core.Theme.textDim
      }
    }

    Components.Button {
      Layout.alignment: Qt.AlignTop
      icon: "close"
      iconColor: Core.Theme.textDim
      tooltipText: "Close"
      tooltipDirection: "left"
      onClicked: root.close()
    }
  }

  RowLayout {
    Layout.fillWidth: true
    uniformCellSizes: true
    spacing: Core.Style.spaceXL

    MonthView {
      id: month

      Layout.fillWidth: true
      Layout.alignment: Qt.AlignTop
    }

    ColumnLayout {
      Layout.fillWidth: true
      Layout.alignment: Qt.AlignTop
      spacing: Core.Style.spaceL

      WeatherView {
        Layout.fillWidth: true
        // Until a city is set there is none to show.
        visible: root._weather.ready
        picked: month.picked
        today: month.today
        onDayPicked: day => month.pick(day)
      }

      ReminderList {
        Layout.fillWidth: true
      }
    }
  }
}
