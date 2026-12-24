import QtQuick

import "../../../components" as Components
import "../../../config" as Config
import "../../../core" as Core
import "../../../services" as Services

/**
* Clock - the date and the time, and the way in to the calendar
*
* Left click opens the calendar panel. `brief` leaves the date out, for the end of an
* island that something else has.
*/
Item {
  id: root

  property bool brief: false

  signal calendarRequested

  implicitWidth: content.implicitWidth + (root.brief ? Core.Style.spaceM : Core.Style.spaceXL) * 2
  implicitHeight: Core.Style.widgetSize

  Row {
    id: content

    anchors.centerIn: parent
    spacing: Core.Style.spaceS

    Components.Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: !root.brief
      text: Services.Time.dateBrief
      color: Core.Theme.textDim
    }

    Components.Text {
      anchors.verticalCenter: parent.verticalCenter
      text: Config.Config.barClockShowSeconds ? Services.Time.timeLong : Services.Time.timeShort
      size: Core.Style.fontL
      weight: Core.Style.weightBold
    }
  }

  Component.onDestruction: Services.Tooltip.forget(root)

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onEntered: {
      const weather = Services.Weather.ready ? `\n${Services.Weather.statusText}` : "";
      Services.Tooltip.show(root, `${Services.Time.dateLong}${weather}`, "bottom");
    }

    onExited: {
      Services.Tooltip.hide(root);
    }

    acceptedButtons: Qt.LeftButton

    onClicked: root.calendarRequested()
  }
}
