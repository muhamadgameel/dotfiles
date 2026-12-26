pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.UPower

import "../core" as Core
import "../services" as Services

/**
* Battery - the laptop's charge, and a message with a sound when it runs out
*/
Singleton {
  id: root

  readonly property int lowAt: 30
  readonly property int criticalAt: 15

  readonly property var device: UPower.displayDevice
  readonly property bool ready: root.device?.type === UPowerDeviceType.Battery && root.device.ready && (root.device.isPresent ?? true) && root.device.percentage !== undefined
  readonly property real percent: root.ready ? root.device.percentage * 100 : 0
  readonly property bool charging: root.ready && root.device.state === UPowerDeviceState.Charging
  readonly property bool low: root.ready && !root.charging && root.percent <= root.lowAt
  readonly property bool critical: root.ready && !root.charging && root.percent <= root.criticalAt

  readonly property bool onBattery: UPower.onBattery

  // Once until the charger is back: the figure can go up and down by itself.
  property bool _warned: false
  readonly property bool _runningOut: root.critical && root.onBattery

  on_RunningOutChanged: {
    if (!root._runningOut || root._warned)
      return;
    root._warned = true;
    const time = Core.Utils.formatDuration(root.device.timeToEmpty);
    Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Battery", "--", "Battery is low", `${Math.round(root.percent)}% left${time ? `, about ${time}` : ""}. Plug in the charger.`]);
    Quickshell.execDetached(Services.Sounds.command("phone-outgoing-busy"));
  }

  onOnBatteryChanged: {
    if (!root.onBattery)
      root._warned = false;
  }
}
