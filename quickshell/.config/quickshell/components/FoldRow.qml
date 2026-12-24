import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* FoldRow - a row that opens and closes what is listed under it
*
* Its children sit at its right end.
*
* Usage:
*   FoldRow {
*       open: root.listOpen
*       text: root.listOpen ? "Nearby" : "Pair a new device"
*       onClicked: root.listOpen = !root.listOpen
*   }
*/
Components.HoverRow {
  id: root

  property bool open: false
  property alias text: label.text

  Components.Icon {
    Layout.preferredWidth: Core.Style.iconSize
    Layout.preferredHeight: Core.Style.iconSize
    icon: "chevron-right"
    size: Core.Style.fontM
    color: Core.Theme.textDim
    rotation: root.open ? 90 : 0

    Behavior on rotation {
      Components.AnimFast {}
    }
  }

  Components.Text {
    id: label

    Layout.fillWidth: true
    color: Core.Theme.textDim
  }
}
