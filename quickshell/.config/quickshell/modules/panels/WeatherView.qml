pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

import "../../components" as Components
import "../../core" as Core
import "../../services" as Services

/**
* WeatherView - one day's hours, over the week they are in
*/
ColumnLayout {
  id: root

  // The day it shows and the day it is, each as the time of its local midnight.
  property real picked: 0
  property real today: 0

  signal dayPicked(real day)

  spacing: Core.Style.spaceS

  readonly property string _pickedKey: Qt.formatDate(new Date(root.picked), "yyyy-MM-dd")
  readonly property int _pickedIndex: Services.Weather.days.findIndex(day => day.date === root._pickedKey)
  readonly property var _pickedWeather: root._pickedIndex < 0 ? null : Services.Weather.days[root._pickedIndex]
  // Whether the picked day is the one the city's clock is in: its hours then start now.
  readonly property bool _pickedIsNow: root._pickedKey === Services.Weather.placeNow.date
  readonly property var _hours: Services.Weather.hours(root._pickedKey, root._pickedIsNow ? Services.Weather.placeNow.hour : 0)
  readonly property bool _stale: Services.Time.now - Services.Weather.fetchedAt > 2 * 3600 * 1000

  readonly property string _weatherTitle: {
    const weather = root._pickedWeather;
    if (weather === null)
      return "";
    if (root._pickedIsNow)
      return "Next 24 hours";
    return `${Services.Weather.describe(weather.code)} · ${Math.round(weather.min)}° to ${Math.round(weather.max)}°`;
  }

  readonly property string _weatherNote: {
    const weather = root._pickedWeather;
    if (weather === null)
      return "";
    if (root._stale)
      return `Checked ${Qt.formatTime(new Date(Services.Weather.fetchedAt), "h:mm AP")}`;
    if (!root._pickedIsNow)
      return `Rain chance ${Math.round(weather.rain)}%`;
    const now = Services.Weather.placeNow.time;
    if (now < weather.sunrise)
      return `Sunrise ${Services.Weather.clock(weather.sunrise)}`;
    if (now < weather.sunset)
      return `Sunset ${Services.Weather.clock(weather.sunset)}`;
    const next = Services.Weather.days[root._pickedIndex + 1];
    return next ? `Sunrise ${Services.Weather.clock(next.sunrise)}` : "";
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Components.Text {
      Layout.fillWidth: true
      text: root._weatherTitle
      weight: Core.Style.weightBold
    }

    Components.Text {
      text: root._weatherNote
      size: Core.Style.fontS
      color: root._stale ? Core.Theme.warning : Core.Theme.textDim
    }
  }

  // The temperature every three hours as a line, over the chance of rain as bars.
  Item {
    id: chart

    readonly property var steps: root._hours
    readonly property real column: chart.width / 8
    readonly property real low: Math.min(...chart.steps.map(entry => entry.temp))
    readonly property real high: Math.max(...chart.steps.map(entry => entry.temp))
    // At least four degrees from bottom to top, so a steady day draws flat.
    readonly property real span: Math.max(chart.high - chart.low, 4)
    readonly property int lineTop: Core.Style.px(20)
    readonly property int lineBottom: Core.Style.px(44)
    readonly property int rainFloor: Core.Style.px(72)

    function lineY(temp) {
      return chart.lineBottom - (temp - (chart.high + chart.low - chart.span) / 2) / chart.span * (chart.lineBottom - chart.lineTop);
    }

    Layout.fillWidth: true
    implicitHeight: Core.Style.px(92)

    Components.Text {
      anchors.centerIn: parent
      visible: chart.steps.length === 0
      text: "No forecast for this day"
      size: Core.Style.fontS
      color: Core.Theme.textMuted
    }

    Shape {
      anchors.fill: parent
      visible: chart.steps.length > 1
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeColor: Core.Theme.accent
        strokeWidth: Core.Style.px(1.5)
        fillColor: Core.Theme.transparent
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin

        PathPolyline {
          path: chart.steps.map((entry, i) => Qt.point((i + 0.5) * chart.column, chart.lineY(entry.temp)))
        }
      }
    }

    Repeater {
      model: chart.steps.length

      delegate: Item {
        id: hourStep

        required property int index

        readonly property var at: chart.steps[hourStep.index]

        x: hourStep.index * chart.column
        width: chart.column
        height: chart.height

        Rectangle {
          id: dot

          anchors.horizontalCenter: parent.horizontalCenter
          y: chart.lineY(hourStep.at.temp) - height / 2
          width: Core.Style.px(5)
          height: width
          radius: width / 2
          color: Core.Theme.accent
        }

        Components.Text {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: dot.top
          anchors.bottomMargin: Core.Style.px(2)
          text: `${Math.round(hourStep.at.temp)}°`
          size: Core.Style.fontS
        }

        Rectangle {
          id: rain

          anchors.horizontalCenter: parent.horizontalCenter
          y: chart.rainFloor - height
          visible: hourStep.at.rain > 0
          width: Core.Style.px(18)
          height: Math.max(Core.Style.px(1), hourStep.at.rain / 100 * Core.Style.px(12))
          radius: Core.Style.px(2)
          color: Core.Theme.alpha(Core.Theme.accent, 0.35)
        }

        Components.Text {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: rain.top
          visible: hourStep.at.rain >= 20
          text: `${Math.round(hourStep.at.rain)}%`
          size: Core.Style.fontXS
          color: Core.Theme.accent
        }

        Components.Text {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          text: hourStep.index === 0 && root._pickedIsNow ? "Now" : Services.Weather.clock(`${hourStep.at.hour}:00`, "h AP")
          size: Core.Style.fontXS
          color: Core.Theme.textMuted
        }
      }
    }
  }

  // === The week ahead: a tile picks its day ===
  RowLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXXS
    uniformCellSizes: true

    Repeater {
      model: Services.Weather.days.length

      delegate: Rectangle {
        id: tile

        required property int index

        readonly property var at: Services.Weather.days[tile.index]
        // The date is a day, not a moment: built from its parts so no time zone moves it.
        readonly property var parts: tile.at.date.split("-")
        readonly property real day: new Date(tile.parts[0], tile.parts[1] - 1, tile.parts[2]).getTime()

        Layout.fillWidth: true
        implicitHeight: tileColumn.implicitHeight + Core.Style.spaceXS * 2

        radius: Core.Style.radiusS
        color: tile.day === root.picked ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : tileHover.hovered ? Core.Theme.surfaceHover : Core.Theme.transparent

        ColumnLayout {
          id: tileColumn

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Core.Style.spaceXXS

          Components.Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: tile.day === root.today ? "Today" : Qt.formatDate(new Date(tile.day), "ddd")
            size: Core.Style.fontS
            color: Core.Theme.textDim
          }

          Components.Icon {
            Layout.alignment: Qt.AlignHCenter
            icon: Services.Weather.icon(tile.at.code, false)
            size: Core.Style.fontXL
          }

          Row {
            Layout.alignment: Qt.AlignHCenter
            spacing: Core.Style.spaceXS

            Components.Text {
              text: `${Math.round(tile.at.max)}°`
              size: Core.Style.fontS
              weight: Core.Style.weightBold
            }

            Components.Text {
              text: `${Math.round(tile.at.min)}°`
              size: Core.Style.fontS
              color: Core.Theme.textDim
            }
          }
        }

        HoverHandler {
          id: tileHover

          cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
          onTapped: root.dayPicked(tile.day)
        }
      }
    }
  }
}
