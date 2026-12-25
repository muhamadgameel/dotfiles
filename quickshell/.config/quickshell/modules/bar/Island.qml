import QtQuick
import QtQuick.Layouts

import "../../components" as Components
import "../../core" as Core

/**
* Island - one of the bar's floating parts
*
* As wide as its widgets, which keep their own clicks, scroll and tooltips.
*
* Usage:
*   Island {
*     Widgets.Volume {}
*     Widgets.NotificationBell {}
*   }
*/
Rectangle {
  id: root

  default property alias content: row.data

  property int padding: Core.Style.spaceXS

  // The widest it may get. Past that, the widgets that can shrink do.
  property real room: Infinity

  width: Math.min(row.implicitWidth + root.padding * 2, root.room)
  height: Core.Style.islandHeight
  radius: Core.Style.pill(height)
  color: Core.Theme.barBg
  border.color: Core.Theme.surfaceHover
  border.width: Core.Style.borderThin

  Behavior on color {
    Components.AnimFast {}
  }

  Behavior on border.color {
    Components.AnimFast {}
  }

  RowLayout {
    id: row

    anchors.fill: parent
    anchors.leftMargin: root.padding
    anchors.rightMargin: root.padding
    spacing: 0
  }
}
