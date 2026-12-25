pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets

import "../../components" as Components
import "../../config" as Config
import "../../core" as Core
import "../../services" as Services

/**
* SystemStatsPanel - System: how the machine is doing, what uses the most, and the dev
* servers that run; and the Game page, which is GameView
*
* The header is a verdict in words, and under it come one figure per resource and the last
* two minutes of CPU, memory and GPU on one chart. A click on a figure puts that resource's
* detail in the chart's place, and a reading past its warning level does the same by itself:
* - CPU: load per thread, clocks and load average
* - Memory: its own history, and swap
* - GPU: VRAM and power (NVIDIA)
* - Disk: space, and read and write history
*/
Components.Page {
  id: root

  panelId: "systemstats"
  panelWidth: Core.Style.panelWidthLarge
  contentSpacing: Core.Style.spaceM

  // "system" or "game". It opens on what matters now.
  property string tab: Services.GameMode.active ? "game" : "system"
  readonly property bool _gaming: root.tab === "game"

  Services.SystemDetails {
    id: details

    active: !root._gaming
  }

  // Header configuration
  headerIcon: root._gaming ? "gamepad" : root._concernIcons[root._concern] ?? "gauge"
  headerIconColor: root._gaming ? (Services.GameMode.active ? Core.Theme.accent : Core.Theme.textDim) : Core.Theme.statusColor(Services.SystemStats.healthStatus, Core.Theme.success)
  headerTitle: root._gaming ? root._gameVerdict : root._verdict
  headerSubtitle: root._gaming ? root._power : root._verdictDetail

  headerTools: Components.Segmented {
    implicitWidth: Core.Style.px(190)
    implicitHeight: Core.Style.controlHeightS
    choices: [
      {
        value: "system",
        label: "System"
      },
      {
        value: "game",
        label: "Game"
      }
    ]
    current: root.tab
    onChosen: value => root.tab = value
  }

  Loader {
    Layout.fillWidth: true
    active: root._gaming
    visible: active
    sourceComponent: GameView {}
  }

  RowLayout {
    Layout.fillWidth: true
    visible: !root._gaming
    uniformCellSizes: true
    spacing: Core.Style.spaceS

    Figure {
      label: "CPU"
      value: Services.SystemStats.cpuUsage
      detail: Services.SystemStats.hasCpuTemp ? Core.Utils.formatTemp(Services.SystemStats.cpuTemp) : "load " + details.loadAverage[0].toFixed(2)
      tone: root._series[0].color
      status: root._worse(Services.SystemStats.cpuUsageStatus, Services.SystemStats.cpuTempStatus)
      selected: root._detail === "cpu"
      onClicked: root._pick("cpu")
    }

    Figure {
      label: "Memory"
      value: Services.SystemStats.memPercent
      detail: Core.Utils.formatBytes(Services.SystemStats.memUsed, 1)
      tone: root._series[1].color
      status: Services.SystemStats.memStatus
      selected: root._detail === "memory"
      onClicked: root._pick("memory")
    }

    Figure {
      visible: Services.SystemStats.hasGpuDetails
      label: "GPU"
      value: Services.SystemStats.gpuUsage
      detail: Services.SystemStats.hasGpuTemp ? Core.Utils.formatTemp(Services.SystemStats.gpuTemp) : Core.Utils.formatBytes(Services.SystemStats.gpuMemUsed, 1)
      tone: root._series[2].color
      status: Services.SystemStats.gpuTempStatus
      selected: root._detail === "gpu"
      onClicked: root._pick("gpu")
    }

    Figure {
      label: "Disk"
      value: Services.SystemStats.diskPercent
      detail: Core.Utils.formatBytes(Services.SystemStats.diskTotal - Services.SystemStats.diskUsed, 0) + " free"
      status: Services.SystemStats.diskStatus
      selected: root._detail === "disk"
      onClicked: root._pick("disk")
    }
  }

  Components.Card {
    Layout.fillWidth: true
    visible: !root._gaming
    implicitHeight: views.implicitHeight + Core.Style.spaceM * 2
    radius: Core.Style.radiusM
    hoverColor: backgroundColor

    ColumnLayout {
      id: views

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Core.Style.spaceM

      ColumnLayout {
        visible: root._detail === "timeline"
        Layout.fillWidth: true
        spacing: Core.Style.spaceXS

        Item {
          id: timeline

          // A reading's place on the chart, as Sparkline draws it.
          readonly property real step: timeline.width / (Services.SystemStats.historyLength - 1)
          readonly property real stroke: Core.Style.px(1.5)

          Layout.fillWidth: true
          implicitHeight: Core.Style.px(94)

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
              fillOpacity: index === 0 ? 0.18 : 0
            }
          }

          Components.Text {
            visible: !timelineHover.hovered
            text: root._window
            size: Core.Style.fontXS
            color: Core.Theme.textMuted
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

          Rectangle {
            id: tag

            readonly property real at: root._timelineIndex * timeline.step

            visible: timelineHover.hovered
            x: tag.at + Core.Style.spaceS + width > timeline.width ? tag.at - Core.Style.spaceS - width : tag.at + Core.Style.spaceS
            width: readings.implicitWidth + Core.Style.spaceS * 2
            height: Core.Style.px(26)
            radius: Core.Style.radiusS
            color: Core.Theme.bg
            border.color: Core.Theme.surfaceHover
            border.width: Core.Style.borderThin

            Components.Text {
              id: readings

              anchors.centerIn: parent
              text: [root._ago(root._timelineAge), ...root._series.filter(series => !series.hidden).map(series => `${series.label} ${Math.round(series.values[root._timelineIndex] ?? 0)}%`)].join(" · ")
              size: Core.Style.fontS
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

        Components.SectionLabel {
          text: root._cpuDetail()
          // Runnable tasks, averaged over 1, 5 and 15 minutes. Past one per thread
          // the machine has more work than it can run at once.
          value: "load " + details.loadAverage.map(v => v.toFixed(2)).join(" · ")
          valueColor: details.loadAverage[0] > details.threadCount ? Core.Theme.warning : Core.Theme.textDim
        }

        // One square per thread, brighter with load.
        //
        // Bound to cpuCoreCount, not the cpuCores array: the array is replaced on
        // every poll, which would rebuild every square each time.
        GridLayout {
          Layout.fillWidth: true
          Layout.preferredHeight: Core.Style.px(46)
          columns: Math.max(1, Math.min(16, details.threadCount))
          rowSpacing: Core.Style.px(3)
          columnSpacing: Core.Style.px(3)
          uniformCellWidths: true
          uniformCellHeights: true

          Repeater {
            model: details.threadCount

            Rectangle {
              id: thread

              required property int index

              readonly property real usage: details.threads[thread.index] ?? 0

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
          text: [details.governor, details.preference].filter(part => part !== "").join(" · ")
          size: Core.Style.fontXS
          color: Core.Theme.textMuted
        }
      }

      ColumnLayout {
        visible: root._detail === "memory"
        Layout.fillWidth: true
        spacing: Core.Style.spaceXS

        Components.SectionLabel {
          text: Core.Utils.formatBytes(Services.SystemStats.memUsed, 1) + " of " + Core.Utils.formatBytes(Services.SystemStats.memTotal, 1)
          value: `${root._window}: ${Core.Utils.formatBytes(memGraph.low, 1)} – ${Core.Utils.formatBytes(memGraph.peak, 1)}`
        }

        // RAM never approaches zero, so this axis holds the window's own range.
        Components.Sparkline {
          id: memGraph

          Layout.fillWidth: true
          implicitHeight: Core.Style.px(64)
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

        Components.SectionLabel {
          text: Services.SystemStats.gpuName.replace(/^NVIDIA (GeForce )?/, "")
          value: Services.SystemStats.gpuThrottle
          valueColor: Core.Theme.warning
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

        Components.SectionLabel {
          text: Core.Utils.formatBytes(Services.SystemStats.diskUsed, 0) + " of " + Core.Utils.formatBytes(Services.SystemStats.diskTotal, 0) + " on /"
          value: "read " + Core.Utils.formatSpeed(Services.SystemStats.diskReadSpeed)
          valueColor: Core.Theme.success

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
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    visible: !root._gaming
    spacing: Core.Style.spaceXXS

    RowLayout {
      Layout.fillWidth: true
      Layout.leftMargin: Core.Style.spaceXS
      Layout.rightMargin: Core.Style.spaceS + root._endWidth + Core.Style.spaceS
      spacing: Core.Style.spaceS

      Components.Text {
        Layout.fillWidth: true
        text: "Using the most"
        size: Core.Style.fontS
        color: Core.Theme.textDim
      }

      Repeater {
        model: root._columns

        Components.Card {
          id: sortHeader

          required property string modelData

          readonly property bool current: root._sortKey === sortHeader.modelData

          Layout.preferredWidth: root._columnWidths[sortHeader.modelData]
          Layout.preferredHeight: Core.Style.px(22)
          interactive: true
          backgroundColor: Core.Theme.transparent
          hoverColor: Core.Theme.transparent
          activeColor: Core.Theme.transparent
          onClicked: root.sortKey = sortHeader.modelData

          Components.Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignVCenter
            text: (sortHeader.current ? Core.Icons.get("arrow-down") + " " : "") + root._columnLabels[sortHeader.modelData]
            size: Core.Style.fontS
            color: sortHeader.current || sortHeader.hovered ? Core.Theme.text : Core.Theme.textDim
          }
        }
      }
    }

    FocusScope {
      id: appList

      Layout.fillWidth: true
      implicitHeight: appRows.implicitHeight

      ColumnLayout {
        id: appRows

        width: parent.width
        spacing: Core.Style.spaceXXS

        // Always five, so the panel keeps its height until the first report.
        Repeater {
          model: 5

          AppRow {
            required property int index

            app: root._appsByName[root._shown[index]] ?? root._noApp
          }
        }
      }

      Components.Spinner {
        anchors.centerIn: parent
        visible: details.apps.length === 0
        size: Core.Style.fontXL
      }
    }

    HoverHandler {
      id: appListHover
    }
  }

  ColumnLayout {
    Layout.fillWidth: true
    visible: !root._gaming && details.servers.length > 0
    spacing: Core.Style.spaceXXS

    Components.SectionLabel {
      Layout.bottomMargin: Core.Style.spaceXXS
      text: "Dev servers"
      inset: Core.Style.spaceXS
    }

    Repeater {
      model: ScriptModel {
        values: details.servers
        objectProp: "pid"
      }

      delegate: EndRow {
        id: server

        required property var modelData

        name: server.modelData.name
        what: server.modelData.pid

        Components.StatusDot {
          Layout.leftMargin: Core.Style.spaceS
          Layout.rightMargin: Core.Style.spaceXS
          size: Core.Style.px(8)
          color: Core.Theme.success
        }

        Components.Text {
          Layout.maximumWidth: Core.Style.px(200)
          text: server.armed ? `Stop ${server.name}?` : server.name
          color: server.tone
        }

        Components.Text {
          text: server.modelData.ports.map(port => `:${port}`).join(" ")
          color: server.armed ? server.tone : Core.Theme.accent
        }

        Components.Text {
          Layout.fillWidth: true
          text: server.armed ? "Click again to confirm" : server.modelData.folder.replace(/.*\//, "")
          color: server.armed ? server.tone : Core.Theme.textDim
        }

        Components.Text {
          visible: server.modelData.open && !server.armed
          text: "listens to the network"
          size: Core.Style.fontS
          color: Core.Theme.warning
        }

        EndButton {
          icon: "external-link"
          tooltipText: "Open in the browser"
          onClicked: {
            Quickshell.execDetached(Core.Utils.app(["xdg-open", `http://localhost:${server.modelData.ports[0]}`]));
            root.close();
          }
        }

        EndButton {
          icon: "stop"
          armed: server.armed
          tooltipText: "Stop it"
          onClicked: {
            if (confirm.ask(server.modelData.pid))
              details.end([server.modelData.pid]);
          }
        }
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    Layout.leftMargin: Core.Style.spaceXS
    Layout.rightMargin: Core.Style.spaceXS
    visible: !root._gaming
    spacing: Core.Style.spaceM

    Note {
      label: "Network"
      text: `${Core.Icons.get("arrow-down")} ${Core.Utils.formatSpeed(Services.SystemStats.netDownSpeed)}  ${Core.Icons.get("arrow-up")} ${Core.Utils.formatSpeed(Services.SystemStats.netUpSpeed)}`
    }

    Components.Spacer {}

    Note {
      label: "Disk"
      text: `read ${Core.Utils.formatSpeed(Services.SystemStats.diskReadSpeed)} · write ${Core.Utils.formatSpeed(Services.SystemStats.diskWriteSpeed)}`
    }

    Components.Spacer {}

    Note {
      visible: details.battery !== null
      label: "Battery"
      text: visible ? root._batteryDetail() : ""
    }
  }

  component Note: ColumnLayout {
    id: note

    property string label: ""
    property string text: ""

    spacing: 0

    Components.Text {
      text: note.label
      size: Core.Style.fontXS
      color: Core.Theme.textMuted
    }

    Components.Text {
      text: note.text
      size: Core.Style.fontS
      color: Core.Theme.textDim
    }
  }

  // ═══════════════════════════════════════════════════════════════════
  // HELPER FUNCTIONS
  // ═══════════════════════════════════════════════════════════════════

  readonly property var _noApp: ({
      name: "",
      icon: "",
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
      cpu: Core.Style.px(64),
      memory: Core.Style.px(76),
      gpu: Core.Style.px(72)
    })
  readonly property int _endWidth: Core.Style.px(24)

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
    const apps = {};
    for (const app of details.apps)
      apps[app.name] = Object.assign({
        gpu: details.gpuMemory[app.name] ?? 0
      }, app);
    return apps;
  }

  // The names of the rows. The order holds while the pointer or the keyboard is on
  // the list, so a row cannot move from under a click.
  property var _shown: []
  readonly property bool _held: appListHover.hovered || appList.activeFocus

  on_HeldChanged: {
    if (!root._held)
      root._rank();
  }

  function _rank() {
    const key = root._sortKey;
    root._shown = Object.values(root._appsByName).filter(app => app[key] > 0).sort((a, b) => b[key] - a[key]).slice(0, 5).map(app => app.name);
  }

  on_AppsByNameChanged: {
    if (!root._held || root._shown.length === 0)
      root._rank();
  }
  on_SortKeyChanged: root._rank()
  Component.onCompleted: {
    // From here on only a click changes it.
    root.tab = root.tab;
    root._rank();
  }

  // What an app takes of all that is in use, for the length of its row's bar.
  function _part(app) {
    const stats = Services.SystemStats;
    const all = ({
        cpu: stats.cpuUsage,
        memory: stats.memUsed,
        gpu: stats.gpuMemUsed
      })[root._sortKey];
    return all > 0 ? Core.Utils.clamp((app[root._sortKey] ?? 0) / all, 0, 1) : 0;
  }

  function _share(percent) {
    return percent <= 0 ? "0%" : percent < 0.1 ? "<0.1%" : percent.toFixed(1) + "%";
  }

  function _size(bytes) {
    return bytes > 0 ? Core.Utils.formatBytes(bytes, bytes >= 1073741824 ? 1 : 0) : "–";
  }

  // The thread under the pointer on the CPU map, or -1.
  property int _thread: -1

  function _cpuDetail() {
    if (root._thread < 0)
      return `${details.threadCount} threads` + (details.clockAverage > 0 ? ` · ${Core.Utils.formatFrequency(details.clockAverage)} average` : "");
    const freq = Core.Utils.formatFrequency(details.clocks[root._thread] ?? 0);
    return `Thread ${root._thread} · ${Math.round(details.threads[root._thread] ?? 0)}%` + (freq ? ` · ${freq}` : "");
  }

  function _batteryDetail() {
    const battery = details.battery;
    const parts = [`${Math.round(battery.percentage * 100)}%`, `health ${Math.round(battery.healthPercentage)}%`, `${details.batteryCycles} cycles`];
    if (details.batteryPower > 0)
      parts.push(`${details.batteryPower.toFixed(1)} W`);
    return parts.join(" · ");
  }

  onClosed: {
    confirm.cancel();
    root.sortKey = "";
    root.detail = "";
  }

  function endApp(app) {
    if (confirm.ask(app.name))
      details.end(app.pids);
  }

  Core.Confirm {
    id: confirm
  }

  // A row of a list with a button that ends what it names, at the second click.
  component EndRow: Components.HoverRow {
    id: row

    property string name: ""
    property string what: row.name
    property string verb: "End"
    property bool blamed: false
    readonly property bool armed: confirm.pending === row.what && row.what !== ""
    readonly property bool marked: row.armed || row.blamed
    readonly property color tone: row.armed ? Core.Theme.error : row.blamed ? Core.Theme.statusColor(Services.SystemStats.healthStatus) : Core.Theme.text

    interactive: false
    spacing: Core.Style.spaceS
    endMargin: Core.Style.spaceS
    implicitHeight: Core.Style.controlHeightS
    backgroundColor: row.marked ? Core.Theme.alpha(row.tone, Core.Style.opacityTint) : Core.Theme.cardBg
    hoverColor: row.marked ? row.backgroundColor : Core.Theme.surface
  }

  component EndButton: Components.Button {
    property bool armed: false

    Layout.preferredWidth: root._endWidth
    Layout.preferredHeight: root._endWidth
    iconSize: Core.Style.fontM
    padding: Core.Style.spaceXXS
    iconColor: armed ? Core.Theme.error : Core.Theme.textDim
  }

  component AppRow: EndRow {
    id: appRow

    required property var app

    name: appRow.app.name
    blamed: root._culprit !== "" && root._culprit === appRow.app.name
    opacity: appRow.app.name === "" ? 0 : 1

    // Its part of what is in use, cut out of the row's own shape.
    content: Item {
      z: -1
      width: appRow.width * root._part(appRow.app)
      height: appRow.height
      visible: !appRow.marked
      clip: true

      Rectangle {
        width: appRow.width
        height: parent.height
        radius: appRow.radius
        color: Core.Theme.alpha(Core.Theme.accent, Core.Style.opacityTint)
      }
    }

    Item {
      Layout.preferredWidth: Core.Style.px(20)
      Layout.preferredHeight: width
      Layout.leftMargin: Core.Style.spaceXS

      IconImage {
        id: picture

        anchors.fill: parent
        asynchronous: true
        source: appRow.app.icon ? Core.Icons.app(appRow.app.icon) : ""
      }

      Components.Icon {
        anchors.centerIn: parent
        visible: !appRow.app.icon
        icon: "chip"
        color: Core.Theme.textMuted
      }
    }

    Components.Text {
      Layout.fillWidth: true
      text: appRow.armed ? `End ${appRow.app.name}?` : appRow.app.name
      color: appRow.tone
    }

    Components.Text {
      visible: appRow.armed
      text: "Click again to confirm"
      size: Core.Style.fontS
      color: appRow.tone
    }

    Repeater {
      model: root._columns

      Components.Text {
        required property string modelData

        Layout.preferredWidth: root._columnWidths[modelData]
        visible: !appRow.armed
        horizontalAlignment: Text.AlignRight
        text: modelData === "cpu" ? root._share(appRow.app.cpu) : root._size(appRow.app[modelData])
        color: appRow.blamed ? appRow.tone : root._sortKey === modelData ? Core.Theme.text : Core.Theme.textDim
      }
    }

    EndButton {
      id: endButton

      icon: "close"
      armed: appRow.armed
      // Kept in the layout, so hovering a row does not shift the columns, and Tab finds it.
      opacity: endButton.enabled && (appRow.hovered || appRow.armed || endButton.activeFocus) ? 1 : 0
      enabled: appRow.app.pids.length > 0
      onClicked: root.endApp(appRow.app)
    }
  }

  readonly property string _concern: Services.SystemStats.concern

  readonly property var _concernIcons: ({
      cpu: "cpu",
      memory: "memory",
      cpuTemp: "thermometer-high",
      gpuTemp: "thermometer-high",
      disk: "disk"
    })

  readonly property string _verdict: details.verdict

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
    return ["Up " + Core.Utils.formatUptime(details.uptime), root._power].filter(part => part !== "").join(" · ");
  }

  readonly property string _power: Core.Utils.batteryText(UPower.displayDevice, UPower.onBattery)

  // A window's title only when it is the game's: a fullscreen video has one too.
  readonly property string _gameVerdict: {
    const mode = Services.GameMode;
    if (mode.fullscreenGame)
      return mode.fullscreenWindow?.title || "Playing";
    return mode.detected ? "A game is running" : mode.active ? "Game mode is on" : "Ready to play";
  }

  readonly property string _culprit: details.culprit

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

  function _worse(a, b) {
    return [a, b].includes("critical") ? "critical" : [a, b].includes("warning") ? "warning" : "normal";
  }

  component Figure: Components.Card {
    id: figure

    required property string label
    required property real value
    required property string detail
    // Its line on the chart.
    property color tone: Core.Theme.textMuted
    property string status: "normal"
    property bool selected: false

    readonly property color _color: figure.status === "normal" ? figure.tone : Core.Theme.statusColor(figure.status)

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + Core.Style.spaceM * 2
    radius: Core.Style.radiusM
    interactive: true
    backgroundColor: figure.status !== "normal" ? Core.Theme.alpha(figure._color, Core.Style.opacityTint) : figure.selected ? Core.Theme.surface : Core.Theme.cardBg
    hoverColor: figure.status !== "normal" ? Core.Theme.alpha(figure._color, Core.Style.opacityTintStrong) : Core.Theme.surface
    borderColor: figure.selected ? figure._color : Core.Theme.transparent
    borderWidth: figure.selected ? Core.Style.borderThin : 0

    ColumnLayout {
      id: column

      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: Core.Style.spaceL
      anchors.rightMargin: Core.Style.spaceS
      spacing: 0

      RowLayout {
        spacing: Core.Style.spaceS

        Components.StatusDot {
          size: Core.Style.px(8)
          color: figure._color
        }

        Components.Text {
          text: figure.label
          size: Core.Style.fontS
          color: Core.Theme.textDim
        }
      }

      Components.Text {
        text: `${Math.round(figure.value)}%`
        size: Core.Style.px(24)
        weight: Core.Style.weightBold
        color: figure.status === "normal" ? Core.Theme.text : figure._color
      }

      Components.Text {
        text: figure.detail
        size: Core.Style.fontS
        color: figure.status === "normal" ? Core.Theme.textDim : figure._color
      }
    }
  }
}
