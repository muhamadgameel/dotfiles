import QtQuick
import QtQuick.Layouts

import "../core" as Core
import "." as Components

/**
* QuickToggle - a quick-settings tile
*
* Tap the tile to toggle the setting; tap the chevron (or right-click) to open
* the full panel for it. Set `busy` while the change is on its way.
*
* Usage:
*   QuickToggle {
*       icon: "wifi"
*       label: "Wi-Fi"
*       subtitle: "Home network"
*       active: Services.Network.wifiEnabled
*       hasDetails: true
*       onToggled: Services.Network.setWifiEnabled(!active)
*       onDetailsRequested: Services.Panels.open("network", screen)
*   }
*/
Components.Tile {
  id: root

  // Show the chevron that opens the full panel for this setting.
  property bool hasDetails: false

  signal toggled
  signal detailsRequested

  endMargin: root.hasDetails ? Core.Style.spaceXS : Core.Style.spaceS

  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: button => {
    if (button === Qt.RightButton && root.hasDetails)
      root.detailsRequested();
    else if (button === Qt.LeftButton)
      root.toggled();
  }

  Components.Button {
    visible: root.hasDetails
    Layout.preferredHeight: Core.Style.controlHeightS
    icon: "chevron-right"
    iconSize: Core.Style.fontM
    iconColor: Core.Theme.textDim
    padding: Core.Style.spaceXS
    tooltipText: "More settings"
    onClicked: root.detailsRequested()
  }
}
