pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* MonthView - a month to pick a day from, over a line that says how far off that day is
*/
ColumnLayout {
  id: root

  // A day is held as the time of its local midnight.
  property real today: root._midnight(new Date())
  property real picked: root.today

  property int viewYear: new Date().getFullYear()
  property int viewMonth: new Date().getMonth()
  property bool yearView: false

  // The grid cell under the pointer, or -1. A cell and not a day: the days
  // move under a pointer that stays where it is when the month changes.
  property int hoverCell: -1
  readonly property real shown: root.hoverCell < 0 ? root.picked : root._cellDay(root.hoverCell)

  // Whether the grid shows the month today is in.
  readonly property bool viewIsNow: root._midnight(new Date(root.viewYear, root.viewMonth, 1)) === root._midnight(new Date(new Date(root.today).getFullYear(), new Date(root.today).getMonth(), 1))
  readonly property bool away: root.picked !== root.today || root.yearView || !root.viewIsNow

  onYearViewChanged: root.hoverCell = -1

  // Reuse the shared clock's day change instead of adding a polling timer.
  Connections {
    target: Services.Time

    function onDateLongChanged() {
      const was = root.today;
      root.today = root._midnight(new Date());
      if (root.picked === was)
        root.picked = root.today;
    }
  }

  // First column of the grid, as a JS weekday (0 = Sunday).
  readonly property int weekStart: Config.Config.calendarWeekStart

  readonly property var _weekdayNames: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

  // The week rotated to begin at weekStart.
  readonly property var dayNames: root._weekdayNames.slice(root.weekStart).concat(root._weekdayNames.slice(0, root.weekStart))

  // How far the 1st sits from the first column.
  readonly property int leadingBlanks: (new Date(root.viewYear, root.viewMonth, 1).getDay() - root.weekStart + 7) % 7

  function _midnight(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
  }

  function _cellDay(cell) {
    return new Date(root.viewYear, root.viewMonth, 1 - root.leadingBlanks + cell).getTime();
  }

  function _add(day, count) {
    const d = new Date(day);
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + count).getTime();
  }

  // Whole days from today; through UTC, so a clock change does not make a day 23 hours.
  function _apart(day) {
    const a = new Date(day);
    const b = new Date(root.today);
    return Math.round((Date.UTC(a.getFullYear(), a.getMonth(), a.getDate()) - Date.UTC(b.getFullYear(), b.getMonth(), b.getDate())) / 86400000);
  }

  // The ISO 8601 week: the one that holds the day's Thursday.
  function week(day) {
    const d = new Date(day);
    const thursday = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
    thursday.setUTCDate(thursday.getUTCDate() + 4 - (thursday.getUTCDay() || 7));
    return Math.ceil(((thursday - Date.UTC(thursday.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7);
  }

  readonly property var _reminderDays: Services.Reminders.pending.map(reminder => root._midnight(new Date(reminder.at)))

  function show(year, month) {
    const first = new Date(year, month, 1);
    root.viewYear = first.getFullYear();
    root.viewMonth = first.getMonth();
  }

  function pick(day) {
    const d = new Date(day);
    root.picked = day;
    root.show(d.getFullYear(), d.getMonth());
    root.yearView = false;
    root.hoverCell = -1;
  }

  // A month or, in the year view, a year.
  function step(count) {
    if (root.yearView)
      root.show(root.viewYear + count, root.viewMonth);
    else
      root.show(root.viewYear, root.viewMonth + count);
  }

  // The same day a month on, or that month's last where it has no such day.
  function _pickMonth(count) {
    const d = new Date(root.picked);
    const last = new Date(d.getFullYear(), d.getMonth() + count + 1, 0).getDate();
    root.pick(new Date(d.getFullYear(), d.getMonth() + count, Math.min(d.getDate(), last)).getTime());
  }

  // The arrows start from the picked day, or on the first of a month browsed to without one.
  function _arrow(days, months) {
    const d = new Date(root.picked);
    if (root.yearView)
      root.show(root.viewYear, root.viewMonth + months);
    else if (d.getFullYear() !== root.viewYear || d.getMonth() !== root.viewMonth)
      root.pick(new Date(root.viewYear, root.viewMonth, 1).getTime());
    else
      root.pick(root._add(root.picked, days));
  }

  // The arrows, Page Up and Down, Enter and Home, for the panel around it.
  function handleKey(event) {
    switch (event.key) {
    case Qt.Key_Left:
      root._arrow(-1, -1);
      break;
    case Qt.Key_Right:
      root._arrow(1, 1);
      break;
    case Qt.Key_Up:
      root._arrow(-7, -3);
      break;
    case Qt.Key_Down:
      root._arrow(7, 3);
      break;
    case Qt.Key_PageUp:
      root.yearView ? root.step(-1) : root._pickMonth(-1);
      break;
    case Qt.Key_PageDown:
      root.yearView ? root.step(1) : root._pickMonth(1);
      break;
    case Qt.Key_Return:
    case Qt.Key_Enter:
      if (!root.yearView)
        return;
      root.yearView = false;
      break;
    case Qt.Key_Home:
      root.pick(root.today);
      break;
    default:
      return;
    }
    event.accepted = true;
  }

  readonly property string _shownName: {
    if (root.shown === root.today)
      return `Today · week ${root.week(root.shown)}`;
    const d = new Date(root.shown);
    return Qt.formatDate(d, d.getFullYear() === new Date(root.today).getFullYear() ? "dddd, MMMM d" : "dddd, MMMM d, yyyy");
  }

  readonly property string _shownApart: {
    const apart = root._apart(root.shown);
    if (apart === 0) {
      const year = new Date(root.today).getFullYear();
      const left = root._apart(new Date(year, 11, 31).getTime());
      return left === 0 ? `the last day of ${year}` : `${left} ${left === 1 ? "day" : "days"} left in ${year}`;
    }
    if (Math.abs(apart) === 1)
      return apart > 0 ? "tomorrow" : "yesterday";
    const days = Math.abs(apart);
    const weeks = Math.floor(days / 7);
    let span = `${days} days`;
    if (days >= 14)
      span += days % 7 === 0 ? ` · ${weeks} weeks` : ` · ${weeks} wk ${days % 7} d`;
    return apart > 0 ? `in ${span}` : `${span} ago`;
  }

  // === Month navigation ===
  Components.WheelSteps {
    swipes: false
    onScrolled: steps => root.step(-steps)
  }

  Components.WheelSteps {
    orientation: Qt.Horizontal
    onScrolled: steps => root.step(-steps)
  }

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceXS

      Components.Button {
        text: root.yearView ? `${root.viewYear}` : Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")
        textSize: Core.Style.fontL
        tooltipText: root.yearView ? "Back to the days" : "Pick a month"
        onClicked: root.yearView = !root.yearView
      }

      Item {
        Layout.fillWidth: true
      }

      Components.Button {
        visible: root.away
        variant: "secondary"
        text: "Today"
        textSize: Core.Style.fontS
        onClicked: root.pick(root.today)
      }

      Components.Button {
        icon: "chevron-left"
        iconSize: Core.Style.fontM
        tooltipText: root.yearView ? "Previous year" : "Previous month"
        onClicked: root.step(-1)
      }

      Components.Button {
        icon: "chevron-right"
        iconSize: Core.Style.fontM
        tooltipText: root.yearView ? "Next year" : "Next month"
        onClicked: root.step(1)
      }
    }

    // The days and the months share one box, so the panel keeps its height.
    Item {
      Layout.fillWidth: true
      implicitHeight: dayGrid.implicitHeight

      ColumnLayout {
        id: dayGrid

        anchors.fill: parent
        visible: !root.yearView
        spacing: Core.Style.spaceXS

        GridLayout {
          Layout.fillWidth: true
          columns: 7
          uniformCellWidths: true
          columnSpacing: 0

          Repeater {
            model: root.dayNames

            delegate: Components.Text {
              required property string modelData

              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              text: modelData
              size: Core.Style.fontXS
              color: Core.Theme.textMuted
              weight: Core.Style.weightBold
            }
          }
        }

        // Six weeks whatever the month, the neighbours' days dimmed.
        GridLayout {
          Layout.fillWidth: true
          columns: 7
          uniformCellWidths: true
          columnSpacing: 0
          rowSpacing: Core.Style.spaceXXS

          Repeater {
            model: 42

            delegate: Rectangle {
              id: cell

              required property int index

              readonly property real day: root._cellDay(cell.index)
              readonly property bool isToday: cell.day === root.today
              readonly property bool isPicked: cell.day === root.picked

              Layout.fillWidth: true
              Layout.preferredHeight: Core.Style.px(38)

              radius: Core.Style.radiusS
              color: cell.isPicked ? Core.Theme.accent : cellHover.hovered ? Core.Theme.surfaceHover : Core.Theme.transparent
              border.width: cell.isToday && !cell.isPicked ? Core.Style.borderThin : 0
              border.color: Core.Theme.accent

              Components.Text {
                anchors.centerIn: parent
                text: new Date(cell.day).getDate()
                size: Core.Style.fontS
                weight: cell.isPicked || cell.isToday ? Core.Style.weightBold : Core.Style.weightNormal
                color: {
                  if (cell.isPicked)
                    return Core.Theme.bg;
                  if (cell.isToday)
                    return Core.Theme.accent;
                  return new Date(cell.day).getMonth() === root.viewMonth ? Core.Theme.text : Core.Theme.textMuted;
                }
              }

              // The next cell's entry comes before this one's exit.
              HoverHandler {
                id: cellHover

                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: {
                  if (hovered)
                    root.hoverCell = cell.index;
                  else if (root.hoverCell === cell.index)
                    root.hoverCell = -1;
                }
              }

              TapHandler {
                onTapped: root.pick(cell.day)
              }

              // A reminder waits on that day.
              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Core.Style.px(3)
                visible: root._reminderDays.includes(cell.day)
                width: Core.Style.px(4)
                height: width
                radius: width / 2
                color: cell.isPicked ? Core.Theme.bg : Core.Theme.accentAlt
              }
            }
          }
        }
      }

      GridLayout {
        anchors.fill: parent
        visible: root.yearView
        columns: 3
        uniformCellWidths: true
        uniformCellHeights: true
        columnSpacing: Core.Style.spaceXS
        rowSpacing: Core.Style.spaceXS

        Repeater {
          model: 12

          delegate: Rectangle {
            id: month

            required property int index

            readonly property bool isViewed: month.index === root.viewMonth
            readonly property bool isNow: root._midnight(new Date(root.viewYear, month.index, 1)) === root._midnight(new Date(new Date(root.today).getFullYear(), new Date(root.today).getMonth(), 1))

            Layout.fillWidth: true
            Layout.fillHeight: true

            radius: Core.Style.radiusS
            color: month.isViewed ? Core.Theme.accent : monthHover.hovered ? Core.Theme.surfaceHover : Core.Theme.cardBg
            border.width: month.isNow && !month.isViewed ? Core.Style.borderThin : 0
            border.color: Core.Theme.accent

            Components.Text {
              anchors.centerIn: parent
              text: Qt.formatDate(new Date(2000, month.index, 1), "MMMM")
              size: Core.Style.fontS
              weight: month.isViewed || month.isNow ? Core.Style.weightBold : Core.Style.weightNormal
              color: month.isViewed ? Core.Theme.bg : month.isNow ? Core.Theme.accent : Core.Theme.text
            }

            HoverHandler {
              id: monthHover

              cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
              onTapped: {
                root.show(root.viewYear, month.index);
                root.yearView = false;
              }
            }
          }
        }
      }
    }

    // === The picked day, or the one under the pointer ===
    RowLayout {
      Layout.fillWidth: true
      Layout.topMargin: Core.Style.spaceXS
      spacing: Core.Style.spaceS

      Components.Text {
        Layout.fillWidth: true
        text: root._shownName
        size: Core.Style.fontS
      }

      Components.Text {
        text: root._shownApart
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }
    }
  }
}
