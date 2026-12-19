pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* SystemStatsPanel - the system monitor
*
* The header is a verdict in words and the row under it one dial per resource;
* the sections below hold the detail:
* - CPU clocks and history, with per-core breakdown and top apps
* - Memory history, swap and top apps
* - GPU history, VRAM, power and VRAM by process (NVIDIA)
* - Battery health and cycles
* - Network throughput
* - Disk I/O
*/
Components.SlidingPanel {
  id: root

  panelId: "systemstats"

  // Header configuration
  headerIcon: root._concernIcons[root._concern] ?? "gauge"
  headerIconColor: Core.Theme.statusColor(Services.SystemStats.healthStatus, Core.Theme.success)
  headerTitle: root._verdict
  headerSubtitle: root._verdictDetail

  RowLayout {
    Layout.fillWidth: true
    uniformCellSizes: true
    spacing: 0

    Dial {
      label: "CPU"
      value: Services.SystemStats.cpuUsage / 100
      detail: Services.SystemStats.hasCpuTemp ? Core.Utils.formatTemp(Services.SystemStats.cpuTemp) : "load " + Services.SystemStats.loadAverage[0].toFixed(2)
      status: root._worse(Services.SystemStats.cpuUsageStatus, Services.SystemStats.cpuTempStatus)
    }

    Dial {
      label: "Memory"
      value: Services.SystemStats.memPercent / 100
      detail: Core.Utils.formatBytes(Services.SystemStats.memUsed, 1)
      status: Services.SystemStats.memStatus
    }

    Dial {
      visible: Services.SystemStats.hasGpuDetails
      label: "GPU"
      value: Services.SystemStats.gpuUsage / 100
      detail: Services.SystemStats.hasGpuTemp ? Core.Utils.formatTemp(Services.SystemStats.gpuTemp) : Core.Utils.formatBytes(Services.SystemStats.gpuMemUsed, 1)
      status: Services.SystemStats.gpuTempStatus
    }

    Dial {
      label: "Disk"
      value: Services.SystemStats.diskPercent / 100
      detail: Core.Utils.formatBytes(Services.SystemStats.diskTotal - Services.SystemStats.diskUsed, 0) + " free"
      status: Services.SystemStats.diskStatus
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // CPU SECTION
  // ═══════════════════════════════════════════════════════════════════

  Components.SectionHeader {
    icon: "cpu"
    title: "CPU"

    // Runnable tasks, averaged over 1, 5 and 15 minutes. Past one per thread
    // the machine has more work than it can run at once.
    Components.Text {
      text: "load " + Services.SystemStats.loadAverage.map(v => v.toFixed(2)).join(" · ")
      size: Core.Style.fontXS
      color: Services.SystemStats.loadAverage[0] > Services.SystemStats.cpuCoreCount ? Core.Theme.warning : Core.Theme.textDim
    }
  }

  Components.Sparkline {
    id: cpuGraph

    Layout.fillWidth: true
    values: Services.SystemStats.cpuHistory
    count: Services.SystemStats.historyLength
    color: Core.Theme.statusColor(Services.SystemStats.cpuUsageStatus)
    // A quiet window stays low instead of magnifying the idle wobble.
    minimumSpan: 10
    label: `peak ${Math.round(cpuGraph.peak)}%`
  }

  Components.Text {
    text: root._cpuDetail()
    size: Core.Style.fontXS
    color: Core.Theme.textMuted
  }

  // Per-core breakdown.
  //
  // Bound to cpuCoreCount, not the cpuCores array: the array is replaced on
  // every poll, which rebuilt every delegate twice a second - and on a machine
  // with 32+ threads that is the whole section.
  Components.Collapsible {
    title: "Per-Core Details"
    Layout.fillWidth: true
    visible: Services.SystemStats.cpuCoreCount > 0

    Repeater {
      model: Services.SystemStats.cpuCoreCount

      Components.ProgressRow {
        id: coreRow

        required property int index

        readonly property real usage: Services.SystemStats.cpuCores[index] ?? 0

        readonly property real freq: Services.SystemStats.cpuFreqs[index] ?? 0

        label: "Core " + index
        labelInfo: (freq > 0 ? Core.Utils.formatFrequency(freq) + " · " : "") + Math.round(usage) + "%"
        value: usage / 100
        progressColor: Core.Theme.statusColor(Services.SystemStats.statusLevel(usage, Config.Config.cpuUsageWarning, Config.Config.cpuUsageCritical), Core.Theme.accentAlt)
        progressHeight: Core.Style.progressHeightS
        showPercentage: false
      }
    }
  }

  Components.Collapsible {
    title: "Top Apps"
    Layout.fillWidth: true

    Repeater {
      model: Services.SystemStats.topCpuApps.length

      AppRow {
        required property int index

        app: Services.SystemStats.topCpuApps[index] ?? root._noApp
        detail: root._appDetail(app.value < 0.1 ? "<0.1%" : app.value.toFixed(1) + "%", app.count)
        fraction: app.value / 100
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // MEMORY SECTION
  // ═══════════════════════════════════════════════════════════════════

  Components.SectionHeader {
    icon: "memory"
    title: "Memory"

    Components.Text {
      visible: Services.SystemStats.hasSwap
      text: "swap " + Core.Utils.formatBytes(Services.SystemStats.swapUsed, 1) + " / " + Core.Utils.formatBytes(Services.SystemStats.swapTotal, 1)
      size: Core.Style.fontXS
      color: Services.SystemStats.swapPercent > 50 ? Core.Theme.warning : Core.Theme.textDim
    }
  }

  // RAM never approaches zero, so this axis holds the window's own range.
  Components.Sparkline {
    id: memGraph

    Layout.fillWidth: true
    values: Services.SystemStats.memHistory
    count: Services.SystemStats.historyLength
    color: Core.Theme.statusColor(Services.SystemStats.memStatus)
    zoomToRange: true
    minimumSpan: Services.SystemStats.memTotal * 0.05
    // The floor is not zero here, so an area beneath the line would mean nothing.
    fillOpacity: 0
    label: `${Core.Utils.formatBytes(memGraph.axisMin, 1)} – ${Core.Utils.formatBytes(memGraph.axisMax, 1)}`
  }

  Components.ProgressRow {
    visible: Services.SystemStats.swapUsed > 0
    label: "Swap"
    labelInfo: Core.Utils.formatBytes(Services.SystemStats.swapUsed, 1) + " / " + Core.Utils.formatBytes(Services.SystemStats.swapTotal, 1)
    value: Services.SystemStats.swapPercent / 100
    progressColor: Services.SystemStats.swapPercent > 50 ? Core.Theme.warning : Core.Theme.accentAlt
    progressHeight: Core.Style.progressHeightM
    showPercentage: false
  }

  Components.Collapsible {
    title: "Top Apps"
    Layout.fillWidth: true

    Repeater {
      model: Services.SystemStats.topMemoryApps.length

      AppRow {
        required property int index

        app: Services.SystemStats.topMemoryApps[index] ?? root._noApp
        detail: root._appDetail(Core.Utils.formatBytes(app.value, 1), app.count)
        fraction: app.value / Services.SystemStats.memTotal
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // GPU SECTION
  // ═══════════════════════════════════════════════════════════════════

  Components.SectionHeader {
    visible: Services.SystemStats.hasGpuDetails
    icon: "gpu"
    title: "GPU"

    Components.Text {
      text: Services.SystemStats.gpuName.replace(/^NVIDIA (GeForce )?/, "")
      size: Core.Style.fontXS
      color: Core.Theme.textDim
    }
  }

  Components.Sparkline {
    id: gpuGraph

    Layout.fillWidth: true
    visible: Services.SystemStats.hasGpuDetails
    values: Services.SystemStats.gpuHistory
    count: Services.SystemStats.historyLength
    minimumSpan: 10
    label: `peak ${Math.round(gpuGraph.peak)}%`
  }

  Components.ProgressRow {
    visible: Services.SystemStats.hasGpuDetails
    label: "VRAM"
    labelInfo: Core.Utils.formatBytes(Services.SystemStats.gpuMemUsed, 1) + " / " + Core.Utils.formatBytes(Services.SystemStats.gpuMemTotal, 1)
    value: Services.SystemStats.gpuMemUsed / Services.SystemStats.gpuMemTotal
    progressColor: Core.Theme.accentAlt
    progressHeight: Core.Style.progressHeightM
    showPercentage: false
  }

  Components.ProgressRow {
    visible: Services.SystemStats.hasGpuDetails && Services.SystemStats.gpuPowerLimit > 0
    label: "Power"
    labelInfo: Math.round(Services.SystemStats.gpuPower) + " / " + Math.round(Services.SystemStats.gpuPowerLimit) + " W"
    value: Services.SystemStats.gpuPower / Services.SystemStats.gpuPowerLimit
    progressColor: Core.Theme.accentAlt
    progressHeight: Core.Style.progressHeightM
    showPercentage: false
  }

  Components.Text {
    visible: Services.SystemStats.hasGpuDetails && Services.SystemStats.gpuThrottle !== ""
    text: Services.SystemStats.gpuThrottle
    size: Core.Style.fontS
    color: Core.Theme.warning
  }

  Components.Collapsible {
    title: "VRAM by Process"
    Layout.fillWidth: true
    visible: Services.SystemStats.hasGpuDetails

    Repeater {
      model: Services.SystemStats.gpuProcesses.length

      Components.ProgressRow {
        required property int index

        readonly property var client: Services.SystemStats.gpuProcesses[index]

        label: client?.name ?? ""
        labelInfo: Core.Utils.formatBytes(client?.memory ?? 0, 0)
        value: (client?.memory ?? 0) / Services.SystemStats.gpuMemTotal
        progressColor: Core.Theme.accentAlt
        progressHeight: Core.Style.progressHeightS
        showPercentage: false
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // BATTERY SECTION
  // ═══════════════════════════════════════════════════════════════════

  Components.SectionHeader {
    visible: Services.SystemStats.hasBattery
    icon: "battery-full"
    title: "Battery"

    Components.Text {
      text: Services.SystemStats.batteryStatus
      size: Core.Style.fontXS
      color: Core.Theme.textDim
    }
  }

  Components.ProgressRow {
    visible: Services.SystemStats.hasBattery
    label: "Charge"
    labelInfo: Math.round(Services.SystemStats.batteryCharge) + "%"
    value: Services.SystemStats.batteryCharge / 100
    progressColor: Services.SystemStats.batteryCharge <= 15 && Services.SystemStats.batteryDischarging ? Core.Theme.error : Core.Theme.accent
    progressHeight: Core.Style.progressHeightL
    showPercentage: false
  }

  // What a full charge holds now, against what it held new.
  Components.ProgressRow {
    visible: Services.SystemStats.hasBattery
    label: "Health"
    labelInfo: `${Services.SystemStats.batteryFull.toFixed(1)} / ${Services.SystemStats.batteryDesign.toFixed(1)} Wh`
    value: Services.SystemStats.batteryHealth / 100
    progressColor: Services.SystemStats.batteryHealth < 70 ? Core.Theme.warning : Core.Theme.accentAlt
    progressHeight: Core.Style.progressHeightM
    showPercentage: false
  }

  Components.Text {
    visible: Services.SystemStats.hasBattery
    text: root._batteryDetail()
    size: Core.Style.fontXS
    color: Core.Theme.textMuted
  }

  // ═══════════════════════════════════════════════════════════════════
  // NETWORK SECTION
  // ═══════════════════════════════════════════════════════════════════

  Components.SectionHeader {
    icon: "network"
    title: "Network"

    Components.Text {
      text: Services.SystemStats.netInterface
      size: Core.Style.fontXS
      color: Core.Theme.textDim
    }

    Components.Text {
      text: Core.Icons.get("arrow-down") + " " + Core.Utils.formatSpeed(Services.SystemStats.netDownSpeed)
      size: Core.Style.fontXS
      color: Core.Theme.success
    }

    Components.Text {
      text: Core.Icons.get("arrow-up") + " " + Core.Utils.formatSpeed(Services.SystemStats.netUpSpeed)
      size: Core.Style.fontXS
      color: Core.Theme.accent
    }
  }

  // Both directions share one scale, so up and down stay comparable.
  Item {
    Layout.fillWidth: true
    implicitHeight: Core.Style.sparklineHeight

    Components.Sparkline {
      anchors.fill: parent
      values: Services.SystemStats.netDownHistory
      count: Services.SystemStats.historyLength
      scaleMax: Services.SystemStats.netHistoryPeak
      color: Core.Theme.success
    }

    Components.Sparkline {
      anchors.fill: parent
      values: Services.SystemStats.netUpHistory
      count: Services.SystemStats.historyLength
      scaleMax: Services.SystemStats.netHistoryPeak
      color: Core.Theme.accent
      label: "peak " + Core.Utils.formatSpeed(Services.SystemStats.netHistoryPeak)
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // DISK SECTION
  // ═══════════════════════════════════════════════════════════════════

  Components.SectionHeader {
    icon: "disk"
    title: "Storage"

    Components.Text {
      text: Core.Icons.get("arrow-down") + " " + Core.Utils.formatSpeed(Services.SystemStats.diskReadSpeed)
      size: Core.Style.fontXS
      color: Core.Theme.success
    }

    Components.Text {
      text: Core.Icons.get("arrow-up") + " " + Core.Utils.formatSpeed(Services.SystemStats.diskWriteSpeed)
      size: Core.Style.fontXS
      color: Core.Theme.accent
    }
  }

  Item {
    Layout.fillWidth: true
    implicitHeight: Core.Style.sparklineHeight

    Components.Sparkline {
      anchors.fill: parent
      values: Services.SystemStats.diskReadHistory
      count: Services.SystemStats.historyLength
      scaleMax: Services.SystemStats.diskHistoryPeak
      color: Core.Theme.success
    }

    Components.Sparkline {
      anchors.fill: parent
      values: Services.SystemStats.diskWriteHistory
      count: Services.SystemStats.historyLength
      scaleMax: Services.SystemStats.diskHistoryPeak
      color: Core.Theme.accent
      label: "peak " + Core.Utils.formatSpeed(Services.SystemStats.diskHistoryPeak)
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // FOOTER
  // ═══════════════════════════════════════════════════════════════════

  Components.Divider {
    Layout.topMargin: Core.Style.spaceS
  }

  RowLayout {
    Layout.fillWidth: true

    Components.Text {
      text: "Updates every " + (Services.SystemStats.pollingInterval / 1000) + "s · graphs show " + Math.round(Services.SystemStats.historyLength * Services.SystemStats.pollingInterval / 60000) + " min"
      size: Core.Style.fontXS
      color: Core.Theme.textMuted
    }
  }

  Components.Spacer {
    size: Core.Style.spaceL
  }

  // ═══════════════════════════════════════════════════════════════════
  // HELPER FUNCTIONS
  // ═══════════════════════════════════════════════════════════════════

  readonly property var _noApp: ({
      name: "",
      value: 0,
      count: 1,
      pids: []
    })

  function _cpuDetail() {
    const parts = [];

    if (Services.SystemStats.cpuFreqAvg > 0)
      parts.push(Core.Utils.formatFrequency(Services.SystemStats.cpuFreqAvg) + " average");
    if (Services.SystemStats.cpuGovernor !== "")
      parts.push(Services.SystemStats.cpuGovernor);
    if (Services.SystemStats.cpuEpp !== "")
      parts.push(Services.SystemStats.cpuEpp);

    return parts.join(" · ");
  }

  function _batteryDetail() {
    const parts = [`${Math.round(Services.SystemStats.batteryHealth)}% health`, `${Services.SystemStats.batteryCycles} cycles`];

    if (Services.SystemStats.batteryPower > 0)
      parts.push(`${Services.SystemStats.batteryPower.toFixed(1)} W`);

    if (Services.SystemStats.batteryTimeLeft > 0)
      parts.push(`${Core.Utils.formatDuration(Services.SystemStats.batteryTimeLeft, true)} left`);

    return parts.join(" · ");
  }

  function _appDetail(value, count) {
    return count > 1 ? `${value} · ${count} processes` : value;
  }

  // Ending an app takes a second click, as the power actions do.
  property string pendingKill: ""
  property real _armedAt: 0

  onClosed: root.pendingKill = ""

  function endApp(app) {
    if (root.pendingKill !== app.name) {
      root.pendingKill = app.name;
      root._armedAt = Date.now();
      killTimeout.restart();
      return;
    }

    // The second click of a double-click lands here too.
    if (Date.now() - root._armedAt < Application.styleHints.mouseDoubleClickInterval)
      return;

    root.pendingKill = "";
    Services.SystemStats.endApp(app.pids);
  }

  Timer {
    id: killTimeout
    interval: 5000
    repeat: false
    onTriggered: root.pendingKill = ""
  }

  component AppRow: RowLayout {
    id: appRow

    required property var app
    required property string detail
    required property real fraction

    readonly property bool armed: root.pendingKill !== "" && root.pendingKill === appRow.app.name

    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    Components.ProgressRow {
      Layout.fillWidth: true
      label: appRow.armed ? `End ${appRow.app.name}?` : appRow.app.name
      labelInfo: appRow.armed ? "Click again to confirm" : appRow.detail
      value: appRow.fraction
      progressColor: appRow.armed ? Core.Theme.error : Core.Theme.accentAlt
      progressHeight: Core.Style.progressHeightS
      showPercentage: false
    }

    Components.Button {
      icon: "close"
      iconSize: Core.Style.fontS
      padding: Core.Style.spaceXXS
      iconColor: appRow.armed ? Core.Theme.error : Core.Theme.textDim
      // Kept in the layout, so hovering a row does not shift the bars.
      opacity: appRow.app.pids.length > 0 && (hover.hovered || appRow.armed) ? 1 : 0
      enabled: opacity > 0
      onClicked: root.endApp(appRow.app)
    }

    HoverHandler {
      id: hover
    }
  }

  // The first reading past its warning level, a cause before a symptom; a
  // critical one comes first.
  readonly property string _concern: {
    const levels = {
      cpu: Services.SystemStats.cpuUsageStatus,
      memory: Services.SystemStats.memStatus,
      cpuTemp: Services.SystemStats.cpuTempStatus,
      gpuTemp: Services.SystemStats.gpuTempStatus,
      disk: Services.SystemStats.diskStatus
    };
    const keys = Object.keys(levels);
    return keys.find(k => levels[k] === "critical") ?? keys.find(k => levels[k] === "warning") ?? "";
  }

  readonly property var _concernIcons: ({
      cpu: "cpu",
      memory: "memory",
      cpuTemp: "thermometer-high",
      gpuTemp: "thermometer-high",
      disk: "disk"
    })

  readonly property string _verdict: {
    const s = Services.SystemStats;
    const app = root._concern === "cpu" ? root._culprit(s.topCpuApps, s.cpuUsage) : root._culprit(s.topMemoryApps, s.memUsed);
    switch (root._concern) {
    case "cpu":
      return app ? `${app} is straining the CPU` : "The CPU is under strain";
    case "memory":
      return app ? `${app} is filling the memory` : "Memory is nearly full";
    case "cpuTemp":
      return "The CPU is running hot";
    case "gpuTemp":
      return "The GPU is running hot";
    case "disk":
      return "The disk is nearly full";
    }
    return "All calm";
  }

  readonly property string _verdictDetail: {
    const s = Services.SystemStats;
    switch (root._concern) {
    case "cpu":
      return `${Math.round(s.cpuUsage)}%${root._heldFor(s.cpuHistory, Config.Config.cpuUsageWarning)}` + (s.hasCpuTemp ? ` · ${Core.Utils.formatTemp(s.cpuTemp)}` : "");
    case "memory":
      return `${Core.Utils.formatBytes(s.memUsed, 1)} of ${Core.Utils.formatBytes(s.memTotal, 1)}${root._heldFor(s.memHistory, s.memTotal * Config.Config.memWarning / 100)}`;
    case "cpuTemp":
      return `${Core.Utils.formatTemp(s.cpuTemp)} at ${Math.round(s.cpuUsage)}% load`;
    case "gpuTemp":
      return `${Core.Utils.formatTemp(s.gpuTemp)} at ${Math.round(s.gpuUsage)}% load`;
    case "disk":
      return `${Core.Utils.formatBytes(s.diskTotal - s.diskUsed, 1)} free of ${Core.Utils.formatBytes(s.diskTotal, 1)}`;
    }
    return "Up " + Core.Utils.formatUptime(s.uptime) + (s.hasBattery ? " · " + root._batteryText() : "");
  }

  function _culprit(apps, inUse) {
    return apps.length > 0 && apps[0].value >= inUse / 2 ? apps[0].name : "";
  }

  // " for 40 s": how long the latest samples have stayed at or above a level.
  function _heldFor(history, level) {
    let n = 0;
    while (n < history.length && history[history.length - 1 - n] >= level)
      n++;
    const seconds = n * Services.SystemStats.pollingInterval / 1000;
    if (seconds < 10)
      return "";
    if (seconds < 60)
      return ` for ${seconds} s`;
    return ` for ${n >= Services.SystemStats.historyLength ? "over " : ""}${Math.floor(seconds / 60)} min`;
  }

  // The wording of the quick settings header.
  function _batteryText() {
    const s = Services.SystemStats;
    const charge = `Battery ${Math.round(s.batteryCharge)}%`;
    if (!s.batteryDischarging)
      return `${charge}, ${s.batteryStatus === "Charging" ? "charging" : "plugged in"}`;
    return s.batteryTimeLeft > 0 ? `${charge}, ${Core.Utils.formatDuration(s.batteryTimeLeft)} left` : charge;
  }

  function _worse(a, b) {
    return [a, b].includes("critical") ? "critical" : [a, b].includes("warning") ? "warning" : "normal";
  }

  component Dial: ColumnLayout {
    id: dial

    required property string label
    required property real value
    required property string detail
    property string status: "normal"

    readonly property color _color: Core.Theme.statusColor(dial.status)
    readonly property color _textColor: dial.status === "normal" ? Core.Theme.text : dial._color
    readonly property real _size: Core.Style.px(56)
    readonly property real _stroke: Core.Style.px(5)
    property real _shown: Math.max(0, Math.min(1, dial.value))

    Behavior on _shown {
      Components.AnimNormal {}
    }

    Layout.fillWidth: true
    spacing: Core.Style.spaceXXS

    Shape {
      Layout.alignment: Qt.AlignHCenter
      Layout.preferredWidth: dial._size
      Layout.preferredHeight: dial._size
      Layout.bottomMargin: Core.Style.spaceXXS
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeColor: Core.Theme.surface
        strokeWidth: dial._stroke
        fillColor: Core.Theme.transparent

        PathAngleArc {
          centerX: dial._size / 2
          centerY: dial._size / 2
          radiusX: (dial._size - dial._stroke) / 2
          radiusY: (dial._size - dial._stroke) / 2
          startAngle: 0
          sweepAngle: 360
        }
      }

      ShapePath {
        strokeColor: dial._color
        strokeWidth: dial._stroke
        fillColor: Core.Theme.transparent
        capStyle: ShapePath.RoundCap

        PathAngleArc {
          centerX: dial._size / 2
          centerY: dial._size / 2
          radiusX: (dial._size - dial._stroke) / 2
          radiusY: (dial._size - dial._stroke) / 2
          startAngle: -90
          sweepAngle: 360 * dial._shown
        }
      }

      Components.Text {
        anchors.centerIn: parent
        text: Math.round(dial.value * 100) + "%"
        size: Core.Style.fontL
        weight: Core.Style.weightBold
        color: dial._textColor
      }
    }

    Components.Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignHCenter
      text: dial.label
      color: dial._textColor
    }

    Components.Text {
      Layout.fillWidth: true
      horizontalAlignment: Text.AlignHCenter
      text: dial.detail
      size: Core.Style.fontS
      color: dial.status === "normal" ? Core.Theme.textDim : dial._color
    }
  }
}
