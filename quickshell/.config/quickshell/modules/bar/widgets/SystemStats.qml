import QtQuick

import "../../../components" as Components
import "../../../core" as Core
import "../../../services" as Services

/**
* SystemStats - the machine's health in the bar
*
* An icon while all is calm; the reading that crossed its level once one has.
* The tooltip is the panel's verdict. A click opens the panel.
*/
BarButton {
  id: root

  signal panelRequested

  // === Icon ===
  icon: Services.SystemStats.healthIcon

  iconColor: Core.Theme.statusColor(Services.SystemStats.healthStatus, Core.Theme.text)

  text: {
    const s = Services.SystemStats;
    switch (s.concern) {
    case "cpu":
      return `CPU ${Math.round(s.cpuUsage)}%`;
    case "memory":
      return `Memory ${Math.round(s.memPercent)}%`;
    case "cpuTemp":
      return `CPU ${Core.Utils.formatTemp(s.cpuTemp)}`;
    case "gpuTemp":
      return `GPU ${Core.Utils.formatTemp(s.gpuTemp)}`;
    case "disk":
      return `Disk ${Math.round(s.diskPercent)}%`;
    }
    return "";
  }
  textColor: iconColor

  tooltipText: {
    const s = Services.SystemStats;
    const parts = [`CPU ${Math.round(s.cpuUsage)}%${s.hasCpuTemp ? ` at ${Core.Utils.formatTemp(s.cpuTemp)}` : ""}`, `Memory ${Math.round(s.memPercent)}%`];
    if (s.hasGpuTemp)
      parts.push(`GPU at ${Core.Utils.formatTemp(s.gpuTemp)}`);
    return `${s.verdict}\n${parts.join(" · ")}`;
  }

  // === Click to open panel ===
  onClicked: function (button) {
    if (button === Qt.LeftButton) {
      root.panelRequested();
    }
  }

  // === Visual Indicators ===

  // Warning/critical flash overlay
  Components.WarningOverlay {
    active: Services.SystemStats.healthStatus !== "healthy"
    severity: Services.SystemStats.healthStatus
  }
}
