import QtQuick

import "../../../components" as Components
import "../../../config" as Config
import "../../../core" as Core
import "../../../services" as Services

/**
* Notification Bar Widget - Shows notification bell and opens notification center
*/
BarButton {
  id: root

  property int unreadCount: Services.Notification.unreadCount

  signal panelRequested

  icon: Services.Notification.doNotDisturb ? "bell-off" : "bell"
  iconColor: Services.Notification.doNotDisturb ? Core.Theme.warning : Core.Theme.text
  tooltipText: {
    const service = Services.Notification;
    let state = root.unreadCount === 0 ? "No new notifications" : `${root.unreadCount} new ${root.unreadCount === 1 ? "notification" : "notifications"}`;
    if (service.doNotDisturb) {
      if (service.quietChoice === "off")
        state = `Quiet while ${service.quietWhile}`;
      else
        state = service.quietUntil > 0 ? `Quiet until ${service.quietUntilText}` : "Do Not Disturb is on";
    }
    return `${state}\n\nRight click: quiet on or off`;
  }

  acceptedButtons: Qt.LeftButton | Qt.RightButton
  onClicked: function (button) {
    if (button === Qt.RightButton) {
      Config.Config.toggleDoNotDisturb();
    } else if (button === Qt.LeftButton) {
      root.panelRequested();
    }
  }

  Components.Badge {
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.rightMargin: 1
    anchors.topMargin: 1
    variant: "count"
    count: root.unreadCount
    backgroundColor: Services.Notification.doNotDisturb ? Core.Theme.warning : Core.Theme.accent
  }
}
