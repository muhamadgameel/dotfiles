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
Rectangle {
  id: root

  property bool open: false
  property alias text: label.text
  default property alias trailing: cells.data

  signal clicked

  Layout.fillWidth: true
  implicitHeight: cells.implicitHeight + Core.Style.spaceXS * 2
  radius: Core.Style.radiusS
  color: hover.hovered ? Core.Theme.surface : Core.Theme.transparent

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.clicked()
  }

  RowLayout {
    id: cells

    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    anchors.leftMargin: Core.Style.spaceXS
    anchors.rightMargin: Core.Style.spaceXS
    spacing: Core.Style.spaceS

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

  HoverHandler {
    id: hover
  }
}
