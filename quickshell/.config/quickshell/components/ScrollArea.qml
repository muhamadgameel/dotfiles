import QtQuick

import "../core" as Core

/**
* ScrollArea - vertical Flickable with the shell's thin scrollbar
*
* Usage:
*   ScrollArea {
*       contentHeight: column.height
*
*       Column {
*           id: column
*           width: parent.width
*           // content...
*       }
*   }
*/
Flickable {
  id: root

  // === Scrollbar Properties ===
  property bool showScrollbar: true
  property int scrollbarWidth: Core.Style.px(2)
  property color scrollbarColor: Core.Theme.alpha(Core.Theme.accent, 0.8)

  // === Flickable Setup ===
  clip: true
  boundsBehavior: Flickable.StopAtBounds
  flickableDirection: Flickable.VerticalFlick

  // === Following the keyboard ===
  // Tab moves to what is out of view as well: bring it in.
  readonly property Item _focused: root.Window.activeFocusItem

  on_FocusedChanged: {
    let item = root._focused;
    while (item && item !== root.contentItem)
      item = item.parent;
    if (!item)
      return;
    const top = root._focused.mapToItem(root.contentItem, 0, 0).y - Core.Style.spaceS;
    const bottom = top + root._focused.height + Core.Style.spaceS * 2;
    const y = Math.min(Math.max(root.contentY, bottom - root.height), top);
    root.contentY = Math.max(0, Math.min(y, root.contentHeight - root.height));
  }

  // === Scrollbar ===
  Rectangle {
    id: scrollbar
    visible: root.showScrollbar && root.contentHeight > root.height
    parent: root
    z: Core.Style.zOverlay

    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    anchors.margins: Core.Style.spaceXXS

    width: root.scrollbarWidth
    radius: Core.Style.radiusFull
    color: Core.Theme.transparent

    anchors.rightMargin: root.scrollbarWidth + Core.Style.spaceXXS

    Rectangle {
      id: handle
      width: parent.width
      radius: Core.Style.radiusFull
      color: root.scrollbarColor

      // Calculate handle position and size
      readonly property real viewRatio: root.height / root.contentHeight
      readonly property real handleHeight: Math.max(Core.Style.px(20), parent.height * viewRatio)

      height: handleHeight
      y: root.contentHeight > root.height ? (parent.height - handleHeight) * (root.contentY / (root.contentHeight - root.height)) : 0

      Behavior on color {
        AnimFast {}
      }
    }
  }
}
