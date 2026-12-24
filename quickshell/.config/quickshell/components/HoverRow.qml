import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* HoverRow - a line in a list, lit while the pointer is on it
*
* Its children sit side by side. A row a click does nothing to sets
* `interactive: false`, which also takes it out of the Tab order.
*
* Usage:
*   HoverRow {
*       onClicked: pair(device)
*
*       Components.Icon { icon: "mouse" }
*       Components.Text { Layout.fillWidth: true; text: "Mouse" }
*   }
*/
Components.Card {
  id: root

  property int endMargin: Core.Style.spaceXS
  property alias spacing: cells.spacing
  default property alias items: cells.data

  Layout.fillWidth: true
  implicitHeight: cells.implicitHeight + Core.Style.spaceXS * 2

  interactive: true
  backgroundColor: Core.Theme.transparent

  RowLayout {
    id: cells

    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.leftMargin: Core.Style.spaceXS
    anchors.rightMargin: root.endMargin
    spacing: Core.Style.spaceS
  }
}
