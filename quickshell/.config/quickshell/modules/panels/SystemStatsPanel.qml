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
* The header is a verdict in words, and under it come one dial per resource,
* the last two minutes of CPU, memory and GPU on one chart, and the largest
* apps with their CPU, memory and GPU memory. The sections below hold the
* detail:
* - CPU clocks, with per-core breakdown
* - Swap
* - GPU VRAM and power (NVIDIA)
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

  Components.Divider {}

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceS

      Components.Text {
        Layout.fillWidth: true
        text: timelineHover.hovered ? root._ago(root._timelineAge) : "Last " + Core.Utils.formatDuration(Services.SystemStats.historyLength * Services.SystemStats.pollingInterval / 1000)
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }

      Repeater {
        model: root._series.length

        RowLayout {
          id: legend

          required property int index

          readonly property var series: root._series[legend.index]

          visible: !legend.series.hidden
          spacing: Core.Style.spaceXS

          Components.StatusDot {
            size: Core.Style.px(6)
            color: legend.series.color
          }

          Components.Text {
            text: legend.series.label + (timelineHover.hovered ? ` ${Math.round(legend.series.values[root._timelineIndex] ?? 0)}%` : "")
            size: Core.Style.fontS
            color: timelineHover.hovered ? Core.Theme.text : Core.Theme.textDim
          }
        }
      }
    }

    Item {
      id: timeline

      // A reading's place on the chart, as Sparkline draws it.
      readonly property real step: timeline.width / (Services.SystemStats.historyLength - 1)
      readonly property real stroke: Core.Style.px(1.5)

      Layout.fillWidth: true
      implicitHeight: Core.Style.px(64)

      // 100% and 50%; Sparkline draws the floor.
      Repeater {
        model: 2

        Rectangle {
          required property int index

          y: index * timeline.height / 2
          width: timeline.width
          height: Core.Style.borderThin
          color: Core.Theme.surface
        }
      }

      Repeater {
        model: root._series.length

        Components.Sparkline {
          required property int index

          anchors.fill: parent
          visible: !root._series[index].hidden
          values: root._series[index].values
          count: Services.SystemStats.historyLength
          color: root._series[index].color
          strokeWidth: timeline.stroke
          scaleMax: 100
          fillOpacity: 0
        }
      }

      Rectangle {
        visible: timelineHover.hovered
        x: root._timelineIndex * timeline.step
        width: Core.Style.borderThin
        height: parent.height
        color: Core.Theme.textMuted
      }

      Repeater {
        model: timelineHover.hovered ? root._series.length : 0

        Rectangle {
          required property int index

          readonly property real value: Math.max(0, Math.min(100, root._series[index].values[root._timelineIndex] ?? 0))

          visible: !root._series[index].hidden
          x: root._timelineIndex * timeline.step - width / 2
          y: timeline.stroke / 2 + (1 - value / 100) * (timeline.height - timeline.stroke) - height / 2
          width: Core.Style.px(7)
          height: width
          radius: width / 2
          color: root._series[index].color
        }
      }

      HoverHandler {
        id: timelineHover
      }
    }
  }

  Components.Divider {}

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXXS

    RowLayout {
      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.spaceXS
      Layout.rightMargin: Core.Style.spaceXS + root._endWidth + Core.Style.spaceXS
      spacing: Core.Style.spaceXS

      Components.Text {
        Layout.fillWidth: true
        text: "App"
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }

      Repeater {
        model: root._columns

        Components.Text {
          id: sortHeader

          required property string modelData

          readonly property bool current: root._sortKey === sortHeader.modelData

          Layout.preferredWidth: root._columnWidths[sortHeader.modelData]
          Layout.preferredHeight: Core.Style.px(22)
          horizontalAlignment: Text.AlignRight
          verticalAlignment: Text.AlignVCenter
          text: (sortHeader.current ? Core.Icons.get("arrow-down") + " " : "") + root._columnLabels[sortHeader.modelData]
          size: Core.Style.fontS
          color: sortHeader.current || sortHover.hovered ? Core.Theme.text : Core.Theme.textDim

          TapHandler {
            onTapped: root.sortKey = sortHeader.modelData
          }

          HoverHandler {
            id: sortHover

            cursorShape: Qt.PointingHandCursor
          }
        }
      }
    }

    Repeater {
      model: root._shown.length

      AppRow {
        required property int index

        app: root._appsByName[root._shown[index]] ?? root._noApp
      }
    }

    HoverHandler {
      id: appListHover

      onHoveredChanged: {
        if (!hovered)
          root._rank();
      }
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

  Components.ProgressRow {
    visible: Services.SystemStats.swapUsed > 0
    label: "Swap"
    labelInfo: Core.Utils.formatBytes(Services.SystemStats.swapUsed, 1) + " / " + Core.Utils.formatBytes(Services.SystemStats.swapTotal, 1)
    value: Services.SystemStats.swapPercent / 100
    progressColor: Services.SystemStats.swapPercent > 50 ? Core.Theme.warning : Core.Theme.accentAlt
    progressHeight: Core.Style.progressHeightM
    showPercentage: false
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

  Components.Spacer {
    size: Core.Style.spaceL
  }

  // ═══════════════════════════════════════════════════════════════════
  // HELPER FUNCTIONS
  // ═══════════════════════════════════════════════════════════════════

  readonly property var _noApp: ({
      name: "",
      cpu: 0,
      memory: 0,
      gpu: 0,
      pids: []
    })

  readonly property var _columns: Services.SystemStats.hasGpuDetails ? ["cpu", "memory", "gpu"] : ["cpu", "memory"]
  readonly property var _columnLabels: ({
      cpu: "CPU",
      memory: "Memory",
      gpu: "GPU"
    })
  readonly property var _columnWidths: ({
      cpu: Core.Style.px(44),
      memory: Core.Style.px(58),
      gpu: Core.Style.px(56)
    })
  readonly property int _endWidth: Core.Style.px(18)

  // CPU, memory and GPU as percentages, so that one axis holds all three.
  readonly property var _series: {
    const s = Services.SystemStats;
    return [
      {
        label: "CPU",
        color: Core.Theme.accent,
        values: s.cpuHistory
      },
      {
        label: "Memory",
        color: Core.Theme.accentAlt,
        values: s.memHistory.map(bytes => bytes / s.memTotal * 100)
      },
      {
        label: "GPU",
        color: Core.Theme.success,
        values: s.gpuHistory,
        hidden: !s.hasGpuDetails
      }
    ];
  }

  // The reading under the pointer; past the newest one, the newest.
  readonly property int _timelineIndex: Math.max(0, Math.min(Services.SystemStats.cpuHistory.length - 1, Math.round(timelineHover.point.position.x / timeline.step)))
  readonly property int _timelineAge: (Services.SystemStats.cpuHistory.length - 1 - root._timelineIndex) * Services.SystemStats.pollingInterval / 1000

  function _ago(seconds) {
    const parts = [];
    if (seconds >= 60)
      parts.push(`${Math.floor(seconds / 60)} min`);
    if (seconds % 60 > 0)
      parts.push(`${seconds % 60} s`);
    return parts.length > 0 ? parts.join(" ") + " ago" : "Now";
  }

  // The column the user clicked; until then the list follows the verdict.
  property string sortKey: ""
  readonly property string _sortKey: root.sortKey || (root._concern === "memory" ? "memory" : root._concern === "gpuTemp" ? "gpu" : "cpu")

  // GPU memory is counted per client and joins an app by its name.
  readonly property var _appsByName: {
    const gpu = {};
    for (const client of Services.SystemStats.gpuProcesses)
      gpu[client.name] = client.memory;
    const apps = {};
    for (const app of Services.SystemStats.apps)
      apps[app.name] = Object.assign({
        gpu: gpu[app.name] ?? 0
      }, app);
    return apps;
  }

  // The names of the rows. The order holds while the pointer is on the list,
  // so a row cannot move from under a click.
  property var _shown: []

  function _rank() {
    const key = root._sortKey;
    root._shown = Object.values(root._appsByName).filter(app => app[key] > 0).sort((a, b) => b[key] - a[key]).slice(0, 5).map(app => app.name);
  }

  on_AppsByNameChanged: {
    if (!appListHover.hovered)
      root._rank();
  }
  on_SortKeyChanged: root._rank()
  Component.onCompleted: root._rank()

  function _share(percent) {
    return percent <= 0 ? "0%" : percent < 0.1 ? "<0.1%" : percent.toFixed(1) + "%";
  }

  function _size(bytes) {
    return bytes > 0 ? Core.Utils.formatBytes(bytes, bytes >= 1073741824 ? 1 : 0) : "–";
  }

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

  // Ending an app takes a second click, as the power actions do.
  property string pendingKill: ""
  property real _armedAt: 0

  onClosed: {
    root.pendingKill = "";
    root.sortKey = "";
  }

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

  component AppRow: Rectangle {
    id: appRow

    required property var app

    readonly property bool armed: root.pendingKill !== "" && root.pendingKill === appRow.app.name
    readonly property bool blamed: root._culprit !== "" && root._culprit === appRow.app.name
    readonly property bool marked: appRow.armed || appRow.blamed
    readonly property color _tone: appRow.armed ? Core.Theme.error : Core.Theme.statusColor(Services.SystemStats.healthStatus)

    Layout.fillWidth: true
    implicitHeight: cells.implicitHeight + Core.Style.spaceXS * 2
    radius: Core.Style.radiusS
    color: appRow.marked ? Core.Theme.alpha(appRow._tone, Core.Style.opacityTint) : rowHover.hovered ? Core.Theme.surface : Core.Theme.transparent

    RowLayout {
      id: cells

      anchors.fill: parent
      anchors.leftMargin: Core.Style.spaceXS
      anchors.rightMargin: Core.Style.spaceXS
      spacing: Core.Style.spaceXS

      Components.Text {
        Layout.fillWidth: true
        text: appRow.armed ? `End ${appRow.app.name}?` : appRow.app.name
        color: appRow.marked ? appRow._tone : Core.Theme.text
      }

      Components.Text {
        visible: appRow.armed
        text: "Click again to confirm"
        size: Core.Style.fontS
        color: appRow._tone
      }

      Repeater {
        model: root._columns

        Components.Text {
          required property string modelData

          Layout.preferredWidth: root._columnWidths[modelData]
          visible: !appRow.armed
          horizontalAlignment: Text.AlignRight
          text: modelData === "cpu" ? root._share(appRow.app.cpu) : root._size(appRow.app[modelData])
          color: appRow.blamed ? appRow._tone : root._sortKey === modelData ? Core.Theme.text : Core.Theme.textDim
        }
      }

      Components.Button {
        Layout.preferredWidth: root._endWidth
        Layout.preferredHeight: root._endWidth
        icon: "close"
        iconSize: Core.Style.fontS
        padding: Core.Style.spaceXXS
        iconColor: appRow.armed ? Core.Theme.error : Core.Theme.textDim
        // Kept in the layout, so hovering a row does not shift the columns.
        opacity: appRow.app.pids.length > 0 && (rowHover.hovered || appRow.armed) ? 1 : 0
        enabled: opacity > 0
        onClicked: root.endApp(appRow.app)
      }
    }

    HoverHandler {
      id: rowHover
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
    switch (root._concern) {
    case "cpu":
      return root._culprit ? `${root._culprit} is straining the CPU` : "The CPU is under strain";
    case "memory":
      return root._culprit ? `${root._culprit} is filling the memory` : "Memory is nearly full";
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

  // The app the verdict names: the largest, when it takes at least half of
  // what is in use.
  readonly property string _culprit: {
    const s = Services.SystemStats;
    const key = root._concern;
    if (key !== "cpu" && key !== "memory")
      return "";
    const top = s.apps.reduce((a, b) => b[key] > a[key] ? b : a, root._noApp);
    return top[key] >= (key === "cpu" ? s.cpuUsage : s.memUsed) / 2 ? top.name : "";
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
