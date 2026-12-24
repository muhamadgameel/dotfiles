pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../config" as Config
import "../core" as Core
import "../services" as Services

/**
* SystemStats - the machine's health: CPU, memory, disk, network and GPU figures
* for the bar, with the last two minutes of them for the System Monitor
*
* It runs for as long as the shell does. What only the System Monitor shows is in
* SystemDetails.
*/
Singleton {
  id: root

  readonly property int pollingInterval: 2000

  // Warning/critical thresholds live in config/Config.qml, with the reasoning
  // for the temperature values.

  // How far a reading must fall back below a threshold before its status may
  // drop, in the reading's own units (degrees, or percentage points). Without it
  // a reading near a threshold flips the status every poll, and each flip into
  // "warning" restarts the bar widget's pulse, which keeps the window redrawing.
  readonly property real hysteresis: 5

  // === CPU ===
  property real cpuTemp: 0
  property real cpuUsage: 0

  // === GPU ===
  property real gpuTemp: 0

  // NVIDIA only; empty or 0 until the first reading.
  property string gpuName: ""
  property real gpuUsage: 0       // percent
  property real gpuMemUsed: 0     // bytes
  property real gpuMemTotal: 0    // bytes
  property real gpuPower: 0       // watts
  property real gpuPowerLimit: 0  // watts, the limit the driver enforces now
  // Why the driver is holding the GPU back, or "" when it is not.
  property string gpuThrottle: ""

  // === Memory ===
  property real memUsed: 0      // bytes
  property real memTotal: 0     // bytes
  property real memPercent: 0
  property real swapUsed: 0     // bytes
  property real swapTotal: 0    // bytes
  property real swapPercent: 0

  // === Network ===
  property real netDownSpeed: 0  // bytes/sec
  property real netUpSpeed: 0    // bytes/sec

  // === Disk ===
  property real diskUsed: 0     // bytes
  property real diskTotal: 0    // bytes
  property real diskPercent: 0
  property real diskReadSpeed: 0   // bytes/sec, all physical disks
  property real diskWriteSpeed: 0

  // === History ===
  // The last historyLength readings, oldest first, for the panel's sparklines.
  // Recorded on the poll below, which runs whether or not anything is looking,
  // so an opened panel already has a trace behind it.
  readonly property int historyLength: 60  // 2 minutes at pollingInterval
  property var cpuHistory: []      // percent
  property var memHistory: []      // bytes used, so a zoomed axis can name them
  property var gpuHistory: []      // NVIDIA usage; in steps while the panel is closed
  property var diskReadHistory: []  // bytes/sec
  property var diskWriteHistory: []

  // Both share one scale, so reads and writes stay comparable.
  readonly property real diskHistoryPeak: Math.max(1, ...diskReadHistory, ...diskWriteHistory)

  // Detection flags
  readonly property bool hasCpuTemp: cpuTemp > 0
  readonly property bool hasGpuTemp: gpuTemp > 0
  readonly property bool hasGpuDetails: gpuMemTotal > 0
  readonly property bool hasSwap: swapTotal > 0

  // Status levels: "normal", "warning", "critical"
  //
  // Updated from each new reading rather than bound to statusLevel(), because
  // hysteresis needs the previous status - and a binding cannot read its own
  // last value. Read-only by convention; only the handlers below write them.
  property string cpuTempStatus: "normal"
  property string gpuTempStatus: "normal"
  property string cpuUsageStatus: "normal"
  property string memStatus: "normal"
  property string diskStatus: "normal"

  onCpuTempChanged: cpuTempStatus = statusLevel(cpuTemp, Config.Config.cpuTempWarning, Config.Config.cpuTempCritical, cpuTempStatus)
  onGpuTempChanged: gpuTempStatus = statusLevel(gpuTemp, Config.Config.gpuTempWarning, Config.Config.gpuTempCritical, gpuTempStatus)
  onCpuUsageChanged: cpuUsageStatus = statusLevel(cpuUsage, Config.Config.cpuUsageWarning, Config.Config.cpuUsageCritical, cpuUsageStatus)
  onMemPercentChanged: memStatus = statusLevel(memPercent, Config.Config.memWarning, Config.Config.memCritical, memStatus)
  onDiskPercentChanged: diskStatus = statusLevel(diskPercent, Config.Config.diskWarning, Config.Config.diskCritical, diskStatus)

  // Overall health status
  readonly property string healthStatus: {
    const statuses = [cpuTempStatus, gpuTempStatus, cpuUsageStatus, memStatus, diskStatus];
    if (statuses.includes("critical"))
      return "critical";
    if (statuses.includes("warning"))
      return "warning";
    return "healthy";
  }

  // The first reading past its warning level, a cause before a symptom; a
  // critical one comes first. "" while all is calm.
  readonly property string concern: {
    const levels = {
      cpu: cpuUsageStatus,
      memory: memStatus,
      cpuTemp: cpuTempStatus,
      gpuTemp: gpuTempStatus,
      disk: diskStatus
    };
    const keys = Object.keys(levels);
    return keys.find(k => levels[k] === "critical") ?? keys.find(k => levels[k] === "warning") ?? "";
  }

  // The machine's state in a sentence, for the panel's header and the bar.
  readonly property string verdict: {
    switch (concern) {
    case "cpu":
      return "The CPU is under strain";
    case "memory":
      return "Memory is nearly full";
    case "cpuTemp":
      return "The CPU is running hot";
    case "gpuTemp":
      return "The GPU is running hot";
    case "disk":
      return "The disk is nearly full";
    }
    return "All calm";
  }

  readonly property string healthIcon: {
    if (healthStatus === "critical")
      return "fire";
    if (healthStatus === "warning")
      return "thermometer-high";
    return "gauge";
  }

  /**
  * Status level for a reading, with hysteresis.
  *
  * A reading climbs into a level by reaching its threshold, but only leaves it
  * once it has fallen `hysteresis` below that threshold - so a value wobbling
  * across the line holds steady instead of flickering between two levels.
  *
  * @param previous - this reading's status last time; omit for plain thresholds
  * @returns "normal", "warning", or "critical"
  */
  function statusLevel(value, warningThreshold, criticalThreshold, previous) {
    const wasCritical = previous === "critical";
    const wasWarning = wasCritical || previous === "warning";

    if (value >= criticalThreshold || (wasCritical && value >= criticalThreshold - root.hysteresis))
      return "critical";
    if (value >= warningThreshold || (wasWarning && value >= warningThreshold - root.hysteresis))
      return "warning";
    return "normal";
  }

  // === Sampling ===
  FileView {
    id: _file
    // Without it a new path starts a reader thread, and text() then waits for that.
    preload: false
    blockAllReads: true
    printErrors: false
  }

  // Read on the UI thread: these files are made by the kernel in under 0.1 ms each. One
  // that asks the hardware, such as the battery's, can take 60 ms and must not be read here.
  function read(path) {
    _file.path = "";
    _file.path = path;
    return _file.text();
  }

  Timer {
    interval: root.pollingInterval
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: {
      root._sampleCpu();
      root._sampleMemory();
      root._sampleNetwork();
      root._sampleDisk();
      root._recordHistory();
    }
  }

  function _recordHistory() {
    root.cpuHistory = root._appended(root.cpuHistory, root.cpuUsage);
    root.memHistory = root._appended(root.memHistory, root.memUsed);
    root.gpuHistory = root._appended(root.gpuHistory, root.gpuUsage);
    root.diskReadHistory = root._appended(root.diskReadHistory, root.diskReadSpeed);
    root.diskWriteHistory = root._appended(root.diskWriteHistory, root.diskWriteSpeed);
  }

  function _appended(history, value) {
    return history.concat(value).slice(-root.historyLength);
  }

  // The kernel's driver for the CPU's own sensor, Intel's or AMD's. Its first reading is
  // the whole package: an average over the cores reads several degrees low.
  property string _cpuTempPath: ""

  Core.Command {
    running: true
    command: ["sh", "-c", "grep -lxE 'coretemp|k10temp|zenpower' /sys/class/hwmon/hwmon*/name"]

    onDone: (code, out) => {
      if (out === "")
        Core.Logger.w("SystemStats", "No supported CPU temperature sensor found");
      else
        root._cpuTempPath = out.split("\n")[0].replace(/name$/, "temp1_input");
    }
  }

  // A "cpu" line of /proc/stat, as the jiffies spent busy and in all.
  function cpuTimes(line) {
    const times = line.trim().split(/\s+/).slice(1, 9).map(Number);
    const total = times.reduce((sum, n) => sum + n, 0);
    return {
      busy: total - times[3] - times[4],
      total: total
    };
  }

  // The busy share between two of those, in percent.
  function cpuShare(before, now) {
    return before && now.total > before.total ? (now.busy - before.busy) / (now.total - before.total) * 100 : 0;
  }

  property var _cpuTimes: null

  function _sampleCpu() {
    const stat = root.read("/proc/stat");
    const now = root.cpuTimes(stat.slice(0, stat.indexOf("\n")));
    root.cpuUsage = root.cpuShare(root._cpuTimes, now);
    root._cpuTimes = now;

    if (root._cpuTempPath !== "")
      root.cpuTemp = Math.round(Number(root.read(root._cpuTempPath)) / 1000);
  }

  function _sampleMemory() {
    const info = root.read("/proc/meminfo");
    const bytes = name => Number(info.match(new RegExp(`^${name}: +(\\d+)`, "m"))?.[1] ?? 0) * 1024;

    root.memTotal = bytes("MemTotal");
    root.memUsed = root.memTotal - bytes("MemAvailable");
    root.memPercent = Math.round(root.memUsed / root.memTotal * 100);
    root.swapTotal = bytes("SwapTotal");
    root.swapUsed = root.swapTotal - bytes("SwapFree");
    root.swapPercent = root.swapTotal > 0 ? Math.round(root.swapUsed / root.swapTotal * 100) : 0;
  }

  // The last counters of each kind, for _rates().
  property var _counters: ({})

  // What two counters per device, { name: [in, out] }, grew by per second, added up. A
  // device seen for the first time has nothing to compare with, and a counter that went
  // backwards was reset; neither may cancel growth elsewhere.
  function _rates(kind, devices) {
    const now = Date.now();
    const last = root._counters[kind] ?? {
      devices: {},
      at: 0
    };
    root._counters[kind] = {
      devices: devices,
      at: now
    };
    const grown = [0, 0];
    for (const name in devices) {
      for (const i of [0, 1])
        grown[i] += Math.max(0, devices[name][i] - (last.devices[name]?.[i] ?? devices[name][i]));
    }
    return grown.map(n => Math.round(n * 1000 / (now - last.at)));
  }

  // Only real network cards: a VPN, a bridge or a container carries traffic that is
  // already counted on the card under it.
  readonly property var _networkCard: /^(en|eth|wl|ww|usb|bnep)/

  function _sampleNetwork() {
    const cards = {};
    for (const line of root.read("/proc/net/dev").split("\n")) {
      const [name, ...counters] = line.trim().split(/[:\s]+/);
      if (root._networkCard.test(name))
        cards[name] = [Number(counters[0]), Number(counters[8])];
    }
    [root.netDownSpeed, root.netUpSpeed] = root._rates("network", cards);
  }

  // Whole disks: a partition's traffic is already counted on its disk, and zram is memory.
  readonly property var _wholeDisk: /^(nvme\d+n\d+|mmcblk\d+|(s|v|h|xv)d[a-z]+)$/

  function _sampleDisk() {
    const disks = {};
    for (const line of root.read("/proc/diskstats").split("\n")) {
      const fields = line.trim().split(/\s+/);
      // Sectors are 512 bytes here, whatever the drive's own size is.
      if (root._wholeDisk.test(fields[2]))
        disks[fields[2]] = [Number(fields[5]) * 512, Number(fields[9]) * 512];
    }
    [root.diskReadSpeed, root.diskWriteSpeed] = root._rates("disk", disks);
  }

  // Disk usage barely moves; once a minute is plenty.
  Timer {
    interval: 60000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: _diskUsage.running = true
  }

  Core.Command {
    id: _diskUsage
    tag: "SystemStats"
    command: ["df", "-B1", "--output=size,used", "/"]

    onDone: (code, out) => {
      const [size, used] = (out.split("\n")[1] ?? "").trim().split(/\s+/).map(Number);
      if (!(size > 0))
        return;
      root.diskTotal = size;
      root.diskUsed = used;
      root.diskPercent = Math.round(used / size * 100);
    }
  }

  // === NVIDIA ===
  readonly property bool _monitorOpen: Services.Panels.openPanel === "systemstats"

  // While the System Monitor is open one nvidia-smi stays and prints on every poll.
  // Otherwise it runs once at a time, since a waiting one holds 26 MB: every 30 s, or
  // every 10 s within ten degrees of the warning.
  Timer {
    id: _gpuPoll
    interval: root._monitorOpen ? root.pollingInterval : root.gpuTemp > Config.Config.gpuTempWarning - 10 ? 10000 : 30000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: _gpuQuery.running = true
  }

  Process {
    id: _gpuQuery
    command: ["nvidia-smi", "--query-gpu=temperature.gpu,utilization.gpu,memory.used,memory.total,power.draw,enforced.power.limit,clocks_event_reasons.active,name", "--format=csv,noheader,nounits"].concat(root._monitorOpen ? ["-l", String(root.pollingInterval / 1000)] : [])

    stdout: SplitParser {
      onRead: line => root._readGpu(line)
    }

    // No NVIDIA card, or no driver for it: do not ask again.
    onRunningChanged: {
      if (!running && !root.hasGpuDetails && !root._monitorOpen)
        _gpuPoll.stop();
    }
  }

  // A new command needs a new process.
  on_MonitorOpenChanged: {
    _gpuQuery.running = false;
    _gpuQuery.running = _gpuPoll.running;
  }

  // A field the driver reports as "[N/A]" keeps its last value.
  function _readGpu(line) {
    const fields = line.trim().split(", ");
    const temp = parseInt(fields[0], 10);
    if (fields.length < 8 || !(temp > 0))
      return;

    const number = (text, last) => isNaN(parseFloat(text)) ? last : parseFloat(text);
    const bytes = (text, last) => number(text, last / 1048576) * 1048576;

    root.gpuTemp = temp;
    root.gpuUsage = number(fields[1], root.gpuUsage);
    root.gpuMemUsed = bytes(fields[2], root.gpuMemUsed);
    root.gpuMemTotal = bytes(fields[3], root.gpuMemTotal);
    root.gpuPower = number(fields[4], root.gpuPower);
    root.gpuPowerLimit = number(fields[5], root.gpuPowerLimit);
    root.gpuName = fields.slice(7).join(", ");

    // clocks_event_reasons hardware bits: 0x40 thermal, 0x08/0x80 slowdown and
    // power brake. The software thermal and power-cap bits (0x20, 0x04) are set
    // whenever a laptop GPU leaves idle, so they say nothing.
    const reasons = parseInt(fields[6], 16);
    root.gpuThrottle = reasons & 0x40 ? "Thermal throttling" : reasons & 0x88 ? "Hardware slowdown" : "";
  }
}
