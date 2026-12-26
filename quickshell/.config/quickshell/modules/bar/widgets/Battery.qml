import QtQuick
import Quickshell.Services.UPower

import "../../../components" as Components
import "../../../core" as Core
import "../../../services" as Services

/**
* Battery - Bar widget showing battery status
*
* Features:
* - Battery percentage display with dynamic icon
* - Charging animation with pulsing indicator
* - Low/critical battery warning with color indication
* - Tooltip with detailed info (time remaining, health, power rate)
* - Click: open the System panel
*/
BarButton {
  id: root

  signal panelRequested

  readonly property var battery: Services.Battery.device

  // === Display ===
  icon: {
    if (!Services.Battery.ready)
      return "battery-unknown";
    if (Services.Battery.charging)
      return "battery-charging";
    if (Services.Battery.percent >= 90)
      return "battery-full";
    if (Services.Battery.percent >= 60)
      return "battery-high";
    if (Services.Battery.percent >= 30)
      return "battery-medium";
    if (Services.Battery.percent >= 10)
      return "battery-low";
    return "battery-critical";
  }

  iconColor: {
    if (!Services.Battery.ready)
      return Core.Theme.textMuted;
    if (Services.Battery.charging)
      return Core.Theme.success;
    if (Services.Battery.critical)
      return Core.Theme.error;
    if (Services.Battery.low)
      return Core.Theme.warning;
    return Core.Theme.text;
  }

  text: Services.Battery.ready ? Math.round(Services.Battery.percent) + "%" : "--"
  textColor: iconColor
  dot: Services.Battery.charging ? Core.Theme.success : Core.Theme.transparent

  // === Tooltip ===
  tooltipText: {
    if (!Services.Battery.ready)
      return "Battery status unavailable";

    let state = `${Services.Battery.charging ? "Charging" : "On battery"}, ${Math.round(Services.Battery.percent)}%`;
    if (battery.state === UPowerDeviceState.Discharging && battery.timeToEmpty > 0)
      state += ` · ${Core.Utils.formatDuration(battery.timeToEmpty)} left`;
    else if (Services.Battery.charging && battery.timeToFull > 0)
      state += ` · ${Core.Utils.formatDuration(battery.timeToFull)} until full`;

    const details = [];
    if (battery.changeRate)
      details.push(`${Math.abs(battery.changeRate).toFixed(1)} W`);
    if (battery.healthPercentage > 0)
      details.push(`health ${Math.round(battery.healthPercentage)}%`);
    return details.length > 0 ? `${state}\n${details.join(" · ")}` : state;
  }

  // === Click to open panel ===
  onClicked: root.panelRequested()

  // === Visual Indicators ===

  // Critical battery warning overlay
  Components.WarningOverlay {
    active: Services.Battery.critical
    severity: "critical"
  }
}
