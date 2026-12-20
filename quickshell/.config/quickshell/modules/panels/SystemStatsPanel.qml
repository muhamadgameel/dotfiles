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
* apps with their CPU, memory and GPU memory. A click on a dial puts that
* resource's detail in the chart's place, and a reading past its warning
* level does the same by itself:
* - CPU: load per thread, clocks and load average
* - Memory: its own history, and swap
* - GPU: VRAM and power (NVIDIA)
* - Disk: space, and read and write history
* The last lines are network and disk activity, and the battery.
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
    spacing: Core.Style.spaceXS

    Dial {
      label: "CPU"
      value: Services.SystemStats.cpuUsage / 100
      detail: Services.SystemStats.hasCpuTemp ? Core.Utils.formatTemp(Services.SystemStats.cpuTemp) : "load " + Services.SystemStats.loadAverage[0].toFixed(2)
      status: root._worse(Services.SystemStats.cpuUsageStatus, Services.SystemStats.cpuTempStatus)
      selected: root._detail === "cpu"
      onPicked: root._pick("cpu")
    }

    Dial {
      label: "Memory"
      value: Services.SystemStats.memPercent / 100
      detail: Core.Utils.formatBytes(Services.SystemStats.memUsed, 1)
      status: Services.SystemStats.memStatus
      selected: root._detail === "memory"
      onPicked: root._pick("memory")
    }

    Dial {
      visible: Services.SystemStats.hasGpuDetails
      label: "GPU"
      value: Services.SystemStats.gpuUsage / 100
      detail: Services.SystemStats.hasGpuTemp ? Core.Utils.formatTemp(Services.SystemStats.gpuTemp) : Core.Utils.formatBytes(Services.SystemStats.gpuMemUsed, 1)
      status: Services.SystemStats.gpuTempStatus
      selected: root._detail === "gpu"
      onPicked: root._pick("gpu")
    }

    Dial {
      label: "Disk"
      value: Services.SystemStats.diskPercent / 100
      detail: Core.Utils.formatBytes(Services.SystemStats.diskTotal - Services.SystemStats.diskUsed, 0) + " free"
      status: Services.SystemStats.diskStatus
      selected: root._detail === "disk"
      onPicked: root._pick("disk")
    }
  }

  Components.Divider {}

  ColumnLayout {
    visible: root._detail === "timeline"
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceS

      Components.Text {
        Layout.fillWidth: true
        text: timelineHover.hovered ? root._ago(root._timelineAge) : root._window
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

  ColumnLayout {
    visible: root._detail === "cpu"
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    DetailHeader {
      text: root._cpuDetail()

      // Runnable tasks, averaged over 1, 5 and 15 minutes. Past one per thread
      // the machine has more work than it can run at once.
      Components.Text {
        text: "load " + Services.SystemStats.loadAverage.map(v => v.toFixed(2)).join(" · ")
        size: Core.Style.fontS
        color: Services.SystemStats.loadAverage[0] > Services.SystemStats.cpuCoreCount ? Core.Theme.warning : Core.Theme.textDim
      }
    }

    // One square per thread, brighter with load.
    //
    // Bound to cpuCoreCount, not the cpuCores array: the array is replaced on
    // every poll, which would rebuild every square each time.
    GridLayout {
      Layout.fillWidth: true
      Layout.preferredHeight: Core.Style.px(46)
      columns: Math.max(1, Math.min(16, Services.SystemStats.cpuCoreCount))
      rowSpacing: Core.Style.px(3)
      columnSpacing: Core.Style.px(3)
      uniformCellWidths: true
      uniformCellHeights: true

      Repeater {
        model: Services.SystemStats.cpuCoreCount

        Rectangle {
          id: thread

          required property int index

          readonly property real usage: Services.SystemStats.cpuCores[thread.index] ?? 0

          Layout.fillWidth: true
          Layout.fillHeight: true
          radius: Core.Style.px(3)
          border.width: root._thread === thread.index ? Core.Style.borderThin : 0
          border.color: Core.Theme.text
          color: Core.Theme.alpha(Core.Theme.statusColor(Services.SystemStats.statusLevel(thread.usage, Config.Config.cpuUsageWarning, Config.Config.cpuUsageCritical)), 0.12 + 0.88 * thread.usage / 100)

          // The next square's entry comes before this one's exit.
          HoverHandler {
            onHoveredChanged: {
              if (hovered)
                root._thread = thread.index;
              else if (root._thread === thread.index)
                root._thread = -1;
            }
          }
        }
      }
    }

    Components.Text {
      text: [Services.SystemStats.cpuGovernor, Services.SystemStats.cpuEpp].filter(part => part !== "").join(" · ")
      size: Core.Style.fontXS
      color: Core.Theme.textMuted
    }
  }

  ColumnLayout {
    visible: root._detail === "memory"
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    DetailHeader {
      text: Core.Utils.formatBytes(Services.SystemStats.memUsed, 1) + " of " + Core.Utils.formatBytes(Services.SystemStats.memTotal, 1)

      Components.Text {
        text: `${root._window}: ${Core.Utils.formatBytes(memGraph.low, 1)} – ${Core.Utils.formatBytes(memGraph.peak, 1)}`
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }
    }

    // RAM never approaches zero, so this axis holds the window's own range.
    Components.Sparkline {
      id: memGraph

      Layout.fillWidth: true
      implicitHeight: Core.Style.px(46)
      values: Services.SystemStats.memHistory
      count: Services.SystemStats.historyLength
      color: Core.Theme.accentAlt
      zoomToRange: true
      minimumSpan: Services.SystemStats.memTotal * 0.05
      // The floor is not zero here, so an area beneath the line would mean nothing.
      fillOpacity: 0
    }

    Components.Text {
      visible: Services.SystemStats.hasSwap
      text: "swap " + Core.Utils.formatBytes(Services.SystemStats.swapUsed, 1) + " of " + Core.Utils.formatBytes(Services.SystemStats.swapTotal, 1)
      size: Core.Style.fontXS
      color: Services.SystemStats.swapPercent > 50 ? Core.Theme.warning : Core.Theme.textMuted
    }
  }

  ColumnLayout {
    visible: root._detail === "gpu"
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    DetailHeader {
      text: Services.SystemStats.gpuName.replace(/^NVIDIA (GeForce )?/, "")

      Components.Text {
        text: Services.SystemStats.gpuThrottle
        size: Core.Style.fontS
        color: Core.Theme.warning
      }
    }

    Components.ProgressRow {
      label: "VRAM"
      labelInfo: Core.Utils.formatBytes(Services.SystemStats.gpuMemUsed, 1) + " / " + Core.Utils.formatBytes(Services.SystemStats.gpuMemTotal, 1)
      value: Services.SystemStats.gpuMemUsed / Services.SystemStats.gpuMemTotal
      progressColor: Core.Theme.accentAlt
      progressHeight: Core.Style.progressHeightM
      showPercentage: false
    }

    Components.ProgressRow {
      visible: Services.SystemStats.gpuPowerLimit > 0
      label: "Power"
      labelInfo: Math.round(Services.SystemStats.gpuPower) + " / " + Math.round(Services.SystemStats.gpuPowerLimit) + " W"
      value: Services.SystemStats.gpuPower / Services.SystemStats.gpuPowerLimit
      progressColor: Core.Theme.accentAlt
      progressHeight: Core.Style.progressHeightM
      showPercentage: false
    }

    Components.ProgressRow {
      visible: Services.SystemStats.hasGpuTemp
      label: "Temperature"
      labelInfo: Core.Utils.formatTemp(Services.SystemStats.gpuTemp) + " · critical at " + Core.Utils.formatTemp(Config.Config.gpuTempCritical)
      value: Services.SystemStats.gpuTemp / Config.Config.gpuTempCritical
      progressColor: Core.Theme.statusColor(Services.SystemStats.gpuTempStatus, Core.Theme.accentAlt)
      progressHeight: Core.Style.progressHeightM
      showPercentage: false
    }
  }

  ColumnLayout {
    visible: root._detail === "disk"
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    DetailHeader {
      text: Core.Utils.formatBytes(Services.SystemStats.diskUsed, 0) + " of " + Core.Utils.formatBytes(Services.SystemStats.diskTotal, 0) + " on " + Services.SystemStats.diskMount

      Components.Text {
        text: "read " + Core.Utils.formatSpeed(Services.SystemStats.diskReadSpeed)
        size: Core.Style.fontS
        color: Core.Theme.success
      }

      Components.Text {
        text: "write " + Core.Utils.formatSpeed(Services.SystemStats.diskWriteSpeed)
        size: Core.Style.fontS
        color: Core.Theme.accent
      }
    }

    // Both directions share one scale, so reads and writes stay comparable.
    Item {
      Layout.fillWidth: true
      implicitHeight: Core.Style.px(64)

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

  Components.Divider {}

  ColumnLayout {
    Layout.fillWidth: true
    spacing: Core.Style.spaceXS

    RowLayout {
      Layout.fillWidth: true
      spacing: Core.Style.spaceS

      Components.Text {
        Layout.fillWidth: true
        text: `Network ${Core.Icons.get("arrow-down")} ${Core.Utils.formatSpeed(Services.SystemStats.netDownSpeed)}  ${Core.Icons.get("arrow-up")} ${Core.Utils.formatSpeed(Services.SystemStats.netUpSpeed)}`
        size: Core.Style.fontXS
        color: Core.Theme.textDim
      }

      Components.Text {
        text: `Disk read ${Core.Utils.formatSpeed(Services.SystemStats.diskReadSpeed)} · write ${Core.Utils.formatSpeed(Services.SystemStats.diskWriteSpeed)}`
        size: Core.Style.fontXS
        color: Core.Theme.textDim
      }
    }

    Components.Text {
      visible: Services.SystemStats.hasBattery
      text: root._batteryDetail()
      size: Core.Style.fontXS
      color: Core.Theme.textDim
    }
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

  readonly property string _window: "Last " + Core.Utils.formatDuration(Services.SystemStats.historyLength * Services.SystemStats.pollingInterval / 1000)

  function _ago(seconds) {
    const parts = [];
    if (seconds >= 60)
      parts.push(`${Math.floor(seconds / 60)} min`);
    if (seconds % 60 > 0)
      parts.push(`${seconds % 60} s`);
    return parts.length > 0 ? parts.join(" ") + " ago" : "Now";
  }

  // The dial the user clicked, or "timeline"; until then the verdict picks.
  property string detail: ""
  readonly property string _detail: {
    if (root.detail !== "")
      return root.detail;
    const dial = ({
        cpu: "cpu",
        cpuTemp: "cpu",
        memory: "memory",
        gpuTemp: "gpu",
        disk: "disk"
      })[root._concern];
    return dial && (dial !== "gpu" || Services.SystemStats.hasGpuDetails) ? dial : "timeline";
  }

  function _pick(dial) {
    root.sortKey = "";
    root.detail = root._detail === dial ? "timeline" : dial;
  }

  // The column the user clicked; until then the list follows the dial.
  property string sortKey: ""
  readonly property string _sortKey: root.sortKey || (root._columns.includes(root._detail) ? root._detail : "cpu")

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

  // The thread under the pointer on the CPU map, or -1.
  property int _thread: -1

  function _cpuDetail() {
    const s = Services.SystemStats;
    if (root._thread < 0)
      return `${s.cpuCoreCount} threads` + (s.cpuFreqAvg > 0 ? ` · ${Core.Utils.formatFrequency(s.cpuFreqAvg)} average` : "");
    const freq = Core.Utils.formatFrequency(s.cpuFreqs[root._thread] ?? 0);
    return `Thread ${root._thread} · ${Math.round(s.cpuCores[root._thread] ?? 0)}%` + (freq ? ` · ${freq}` : "");
  }

  function _batteryDetail() {
    const s = Services.SystemStats;
    const parts = [`Battery ${Math.round(s.batteryCharge)}%`, `health ${Math.round(s.batteryHealth)}%`, `${s.batteryCycles} cycles`];
    if (s.batteryPower > 0)
      parts.push(`${s.batteryPower.toFixed(1)} W`);
    return parts.join(" · ");
  }

  // Ending an app takes a second click, as the power actions do.
  property string pendingKill: ""
  property real _armedAt: 0

  onClosed: {
    root.pendingKill = "";
    root.sortKey = "";
    root.detail = "";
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

  // The line over a dial's detail: what it shows, with readings on the right.
  component DetailHeader: RowLayout {
    property alias text: detailTitle.text

    Layout.fillWidth: true
    spacing: Core.Style.spaceS

    Components.Text {
      id: detailTitle

      Layout.fillWidth: true
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }
  }

  component Dial: Rectangle {
    id: dial

    required property string label
    required property real value
    required property string detail
    property string status: "normal"
    property bool selected: false

    signal picked

    readonly property color _color: Core.Theme.statusColor(dial.status)
    readonly property color _textColor: dial.status === "normal" ? Core.Theme.text : dial._color
    readonly property real _size: Core.Style.px(56)
    readonly property real _stroke: Core.Style.px(5)
    property real _shown: Math.max(0, Math.min(1, dial.value))

    Behavior on _shown {
      Components.AnimNormal {}
    }

    Layout.fillWidth: true
    implicitHeight: dialColumn.implicitHeight + 2 * Core.Style.spaceS
    radius: Core.Style.radiusS
    color: Core.Theme.alpha(dial._color, dial.selected ? Core.Style.opacityTint : dialHover.hovered ? Core.Style.opacityTint / 2 : 0)

    HoverHandler {
      id: dialHover

      cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
      onTapped: dial.picked()
    }

    ColumnLayout {
      id: dialColumn

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Core.Style.spaceXXS

      Shape {
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: dial._size
        Layout.preferredHeight: dial._size
        Layout.bottomMargin: Core.Style.spaceXXS
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          strokeColor: Core.Theme.alpha(dial._color, 0.2)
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
}
