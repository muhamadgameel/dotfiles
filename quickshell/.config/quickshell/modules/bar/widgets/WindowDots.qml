pragma ComponentBehavior: Bound

import QtQuick

import "../../../core" as Core

/**
* WindowDots - one dot per window of a workspace, at most three so they stay legible
*/
Row {
  id: root

  property var workspace: null
  property color color: Core.Theme.textMuted

  anchors.horizontalCenter: parent.horizontalCenter
  anchors.bottom: parent.bottom
  anchors.bottomMargin: Core.Style.spaceXXS
  spacing: Core.Style.spaceXXS

  Repeater {
    model: Math.min(3, root.workspace?.toplevels?.values?.length ?? 0)

    delegate: Rectangle {
      width: Core.Style.px(3)
      height: width
      radius: width / 2
      color: root.color
    }
  }
}
