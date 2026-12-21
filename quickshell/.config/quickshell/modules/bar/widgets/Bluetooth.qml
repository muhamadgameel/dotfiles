import QtQuick

import "../../../core" as Core
import "../../../services" as Services

/**
* Bluetooth - Bar widget showing Bluetooth status
*
* Just the icon, in the accent colour while a device is connected; the device
* name is in the tooltip.
*
* - Left click: Open panel
* - Middle click: Toggle Bluetooth
* - Right click: Toggle discovery
*/
BarButton {
  id: root

  signal panelRequested

  icon: Services.Bluetooth.statusIcon
  iconColor: root.statusColor
  dot: Services.Bluetooth.discovering ? Core.Theme.accentAlt : Core.Theme.transparent

  tooltipText: _tooltip

  readonly property color statusColor: {
    if (!Services.Bluetooth.available || Services.Bluetooth.blocked || !Services.Bluetooth.enabled)
      return Core.Theme.textMuted;
    if (Services.Bluetooth.hasConnectedDevices)
      return Core.Theme.accentAlt;
    return Core.Theme.text;
  }

  readonly property string _tooltip: {
    const bluetooth = Services.Bluetooth;
    if (!bluetooth.available)
      return "No Bluetooth adapter";
    if (bluetooth.blocked)
      return "Bluetooth is blocked";
    if (!bluetooth.enabled)
      return "Bluetooth is off\n\nMiddle click: turn it on";

    let state = "Bluetooth is on";
    if (bluetooth.connectedCount === 1)
      state = `${bluetooth.firstConnectedName} connected`;
    else if (bluetooth.connectedCount > 1)
      state = `${bluetooth.connectedCount} devices connected`;
    const battery = bluetooth.connectedDevices.map(d => bluetooth.getDeviceBatteryText(d)).find(text => text);
    if (battery)
      state += ` · Battery ${battery}`;
    if (bluetooth.discovering)
      state += "\nLooking for devices";
    return `${state}\n\nMiddle click: turn it off\nRight click: look for devices`;
  }

  acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
  onClicked: function (button) {
    if (button === Qt.LeftButton) {
      root.panelRequested();
    } else if (button === Qt.MiddleButton) {
      Services.Bluetooth.toggle();
    } else if (button === Qt.RightButton && Services.Bluetooth.enabled) {
      if (Services.Bluetooth.discovering)
        Services.Bluetooth.stopDiscovery();
      else
        Services.Bluetooth.startDiscovery();
    }
  }
}
