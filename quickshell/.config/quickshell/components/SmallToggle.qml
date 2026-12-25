import QtQuick

import "../core" as Core
import "../services" as Services
import "." as Components

/**
* SmallToggle - a switch as a small tile: its icon, and its name in a word under it
*
* The tooltip has room for the state in words. A right click opens the full panel of one
* that has details.
*
* Usage:
*   SmallToggle {
*       icon: "eye"
*       label: "Awake"
*       tooltipText: "Stay Awake is off"
*       active: Services.Idle.inhibited
*       onToggled: Services.Idle.toggle()
*   }
*/
Components.Card {
  id: root

  property string icon: ""
  property string label: ""
  property string tooltipText: ""

  property bool active: false
  property bool busy: false
  property bool hasDetails: false

  signal toggled
  signal detailsRequested

  implicitHeight: Core.Style.controlHeightL
  radius: Core.Style.radiusM

  interactive: !root.busy
  acceptedButtons: root.hasDetails ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton

  backgroundColor: root.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint) : Core.Theme.cardBg
  hoverColor: root.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong) : Core.Theme.surface
  activeColor: root.active ? Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTintStrong + Core.Style.opacityHover) : Core.Theme.surfaceActive

  onClicked: button => {
    if (button === Qt.RightButton)
      root.detailsRequested();
    else
      root.toggled();
  }

  onHoveredChanged: {
    if (root.hovered)
      Services.Tooltip.show(root, root.tooltipText, "auto");
    else
      Services.Tooltip.hide(root);
  }
  onTooltipTextChanged: Services.Tooltip.refresh(root, root.tooltipText)
  Component.onDestruction: Services.Tooltip.forget(root)

  Column {
    anchors.centerIn: parent
    spacing: Core.Style.spaceXS

    Item {
      anchors.horizontalCenter: parent.horizontalCenter
      width: Core.Style.fontXL
      height: width

      Components.Icon {
        anchors.centerIn: parent
        visible: !root.busy
        icon: root.icon
        size: Core.Style.fontXL
        color: root.active ? Core.Theme.accent : Core.Theme.textDim
      }

      Components.Spinner {
        anchors.centerIn: parent
        visible: root.busy
        size: Core.Style.fontL
        color: Core.Theme.accent
      }
    }

    Components.Text {
      anchors.horizontalCenter: parent.horizontalCenter
      text: root.label
      size: Core.Style.fontXS
      color: root.active ? Core.Theme.text : Core.Theme.textDim
    }
  }
}
