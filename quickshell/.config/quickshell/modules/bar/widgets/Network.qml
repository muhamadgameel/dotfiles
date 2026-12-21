import QtQuick

import "../../../core" as Core
import "../../../services" as Services

/**
* Network - Bar widget showing network connection status
*
* Displays the Wi-Fi or Ethernet connection state.
*
* - Left click:   open the network panel
* - Middle click: Wi-Fi on or off
* - Right click:  refresh the connection details
*/
BarButton {
  id: root

  signal panelRequested

  icon: Services.Network.connectionIcon
  iconColor: {
    if (!Services.Network.isConnected)
      return Core.Theme.textMuted;
    return Services.Network.cutOff ? Core.Theme.warning : Core.Theme.text;
  }

  // Words only when the connection needs a look; the icon shows the signal.
  text: {
    const network = Services.Network;
    if (network.connecting || network.searching)
      return "";
    if (!network.isConnected)
      return "Offline";
    if (network.connectivityStatus === "portal")
      return "Sign in";
    return network.cutOff ? "No internet" : "";
  }
  textColor: iconColor

  dot: Services.Network.connecting || Services.Network.searching ? Core.Theme.accent : Core.Theme.transparent
  dotLoops: Animation.Infinite

  tooltipText: {
    const network = Services.Network;
    const lines = [network.verdict];
    if (network.isConnected) {
      const details = [];
      if (network.wifiConnected && !network.ethernetConnected && network.wifiSignal > 0)
        details.push(`Signal ${network.wifiSignal}%`);
      if (network.activeIP)
        details.push(network.activeIP.split("/")[0]);
      if (details.length > 0)
        lines.push(details.join(" · "));
    }
    lines.push("", "Middle click: Wi-Fi on or off", "Right click: refresh");
    return lines.join("\n");
  }

  // Click to toggle network panel
  acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
  onClicked: function (button) {
    if (button === Qt.LeftButton) {
      root.panelRequested();
    } else if (button === Qt.MiddleButton) {
      Services.Network.setWifiEnabled(!Services.Network.wifiEnabled);
    } else if (button === Qt.RightButton) {
      Services.Network.refreshAll();
    }
  }
}
