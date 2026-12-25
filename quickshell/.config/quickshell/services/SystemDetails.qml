import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

import "../core" as Core
import "../services" as Services

/**
* SystemDetails - what only the System panel shows: the apps, what they hold on the GPU,
* the dev servers, each CPU thread, and the battery
*
* Not a singleton: the panel makes one, so it samples only while the panel is there.
*/
Scope {
  id: root

  // Off while nothing shows it.
  property bool active: true

  // === CPU ===
  property var threads: []       // percent busy, by thread
  // A stable count, so views can bind to it without rebuilding on every poll.
  property int threadCount: 0
  property var clocks: []        // MHz, by thread
  readonly property real clockAverage: root.clocks.reduce((sum, mhz) => sum + mhz, 0) / Math.max(1, root.clocks.length)
  property string governor: ""
  property string preference: ""  // energy_performance_preference, if the driver has one
  property var loadAverage: [0, 0, 0]  // over 1, 5 and 15 minutes
  property real uptime: 0  // seconds

  // === Battery ===
  readonly property var battery: UPower.devices.values.find(device => device.isLaptopBattery) ?? null
  // From the kernel: UPower has no cycle count, and refreshes its power figure rarely.
  property int batteryCycles: 0
  property real batteryPower: 0  // watts, in or out

  // === Apps ===
  // [{ name, icon, cpu, memory, count, pids }] for every app, in no order. cpu is percent
  // of all CPUs, memory bytes of private memory. A helper process counts toward the
  // app that started it when both run the same executable, and pids holds the app's
  // own processes - the ones end() signals. Kernel threads are one row with no pids.
  property var apps: []
  // [{ pid, name, folder, ports, open }]: what listens on a port and was started from a
  // folder of your own. open: other machines can reach it.
  property var servers: []
  // Bytes of GPU memory by app name.
  property var gpuMemory: ({})

  // The app a CPU or memory concern points at: the largest, when it takes at
  // least half of what is in use.
  readonly property string culprit: {
    const stats = Services.SystemStats;
    const concern = stats.concern;
    if (concern !== "cpu" && concern !== "memory")
      return "";
    const top = root.apps.reduce((a, b) => b[concern] > a[concern] ? b : a, ({
        name: "",
        cpu: 0,
        memory: 0
      }));
    return top[concern] >= (concern === "cpu" ? stats.cpuUsage : stats.memUsed) / 2 ? top.name : "";
  }

  readonly property string verdict: root.culprit === "" ? Services.SystemStats.verdict : Services.SystemStats.concern === "cpu" ? `${root.culprit} is straining the CPU` : `${root.culprit} is filling the memory`

  /**
  * Ask an app or a server to quit, by signalling the processes it started.
  *
  * SIGTERM rather than SIGKILL: a browser closes its windows and saves its
  * session, and the helpers it started exit with it.
  */
  function end(pids) {
    Core.Logger.i("SystemDetails", `ending ${pids.join(", ")}`);
    _kill.command = ["kill", "-TERM"].concat(pids);
    _kill.running = true;
  }

  Core.Command {
    id: _kill
    tag: "SystemDetails"
    onDone: _quitting.restart()
  }

  // === Sampling ===
  Timer {
    interval: Services.SystemStats.pollingInterval
    repeat: true
    running: root.active
    triggeredOnStart: true
    onTriggered: {
      const read = Services.SystemStats.read;
      const cpufreq = "/sys/devices/system/cpu/cpu0/cpufreq";

      root._sampleThreads();
      // One read gives every thread's clock. The 32 scaling_cur_freq files ask the
      // hardware 32 times for the same numbers.
      root.clocks = (read("/proc/cpuinfo").match(/^cpu MHz.*/gm) ?? []).map(line => Number(line.split(":")[1]));
      root.governor = read(`${cpufreq}/scaling_governor`).trim();
      root.preference = read(`${cpufreq}/energy_performance_preference`).trim();
      root.loadAverage = read("/proc/loadavg").split(" ").slice(0, 3).map(Number);
      root.uptime = parseFloat(read("/proc/uptime"));

      _battery.reload();
      _gpuQuery.running = Services.SystemStats.hasGpuDetails;
    }
  }

  // A share of the CPU takes two samples: the second one comes soon.
  Timer {
    interval: 500
    running: root.active
    onTriggered: root._sampleThreads()
  }

  property var _threadTimes: []

  function _sampleThreads() {
    const now = Services.SystemStats.read("/proc/stat").match(/^cpu\d.*/gm).map(Services.SystemStats.cpuTimes);
    root.threads = now.map((times, i) => Services.SystemStats.cpuShare(root._threadTimes[i], times));
    root.threadCount = now.length;
    root._threadTimes = now;
  }

  FileView {
    id: _battery
    path: root.battery ? `/sys/class/power_supply/${root.battery.nativePath}/uevent` : ""
    printErrors: false

    onLoaded: {
      const number = name => Number(text().match(new RegExp(`^POWER_SUPPLY_${name}=(\\d+)`, "m"))?.[1] ?? 0);
      root.batteryCycles = number("CYCLE_COUNT");
      root.batteryPower = number("POWER_NOW") / 1000000;
    }
  }

  // === Processes ===
  // Parsing every process takes ~10 ms, so it happens in awk rather than on
  // the UI thread.
  Process {
    command: ["awk", "-v", "interval=" + Services.SystemStats.pollingInterval / 1000, "-f", Quickshell.shellPath("services/scripts/top-apps.awk")]
    running: root.active

    stdout: SplitParser {
      onRead: line => root._readApp(line)
    }
  }

  // The report top-apps.awk is printing, by app name, until its "end" line.
  property var _apps: ({})

  // "app <tab> cpu <tab> memory <tab> count <tab> pids <tab> name", then "end".
  // Two process names can belong to one app, so rows add up under its name.
  function _readApp(line) {
    const fields = line.split("\t");
    if (fields[0] === "end") {
      root.apps = Object.values(root._apps);
      root._apps = {};
      return;
    }

    // A process name may itself contain a tab.
    const comm = fields.slice(5).join("\t");
    const name = root._appName(comm);
    const app = root._apps[name] ?? {
      name: name,
      icon: root._entry(comm)?.icon ?? "",
      cpu: 0,
      memory: 0,
      count: 0,
      pids: []
    };
    root._apps[name] = app;
    app.cpu += Math.max(0, Number(fields[1]));
    app.memory += Number(fields[2]);
    app.count += Number(fields[3]);
    if (fields[4] !== "")
      app.pids = app.pids.concat(fields[4].split(","));
  }

  // An empty process name matches an arbitrary desktop entry.
  function _entry(comm) {
    return comm !== "" ? DesktopEntries.heuristicLookup(comm) : null;
  }

  function _appName(comm) {
    return root._entry(comm)?.name || comm;
  }

  // === Dev servers ===
  // One look costs 25 ms of CPU, so it is a rare one.
  Timer {
    id: _servers
    interval: 10000
    repeat: true
    running: root.active
    triggeredOnStart: true
    onTriggered: _serverQuery.running = true
  }

  // What was told to quit has a moment to do so before the next look.
  Timer {
    id: _quitting
    interval: 500
    onTriggered: _servers.restart()
  }

  Core.Command {
    id: _serverQuery
    tag: "SystemDetails"
    command: ["awk", "-f", Quickshell.shellPath("services/scripts/dev-servers.awk")]

    onDone: (code, out) => {
      if (code === 0)
        root.servers = out.split("\n").filter(line => line !== "").map(line => {
          const [pid, ports, open, folder, name] = line.split("\t");
          return {
            pid: pid,
            ports: ports.split(" "),
            open: open === "1",
            folder: folder,
            name: name
          };
        }).sort((a, b) => a.ports[0] - b.ports[0]);
    }
  }

  // === GPU clients ===
  // `pmon` also lists graphics-only clients such as Hyprland and Xwayland, which
  // --query-compute-apps leaves out. Asked anew each time: left running, it wakes the
  // CPU 300 times a second.
  Core.Command {
    id: _gpuQuery
    command: ["nvidia-smi", "pmon", "-c", "1", "-s", "m"]
    onDone: (code, out) => root._readGpuClients(out)
  }

  // pid -> process name, for the clients in the last report.
  property var _gpuClients: ({})

  // Rows are "gpu pid type fb ccpm command", fb in MiB. pmon's own command
  // column is truncated, so the name comes from /proc instead.
  function _readGpuClients(report) {
    const clients = {};
    const memory = {};
    for (const line of report.split("\n")) {
      const [gpu, pid, type, mib] = line.trim().split(/\s+/);
      if (gpu === "#" || isNaN(pid) || isNaN(mib))
        continue;
      clients[pid] = root._gpuClients[pid] ?? root._clientProcess(pid);
      const name = root._appName(clients[pid]);
      memory[name] = (memory[name] ?? 0) + mib * 1024 * 1024;
    }
    root._gpuClients = clients;
    root.gpuMemory = memory;
  }

  // Chromium and Electron draw from a "--type=gpu-process" helper two levels
  // below the process that owns the window, and only that one has the app's
  // name.
  function _clientProcess(pid) {
    for (let hops = 0; hops < 4 && Services.SystemStats.read(`/proc/${pid}/cmdline`).includes("--type="); hops++)
      pid = Services.SystemStats.read(`/proc/${pid}/status`).match(/^PPid:\s+(\d+)/m)?.[1] ?? pid;
    return Services.SystemStats.read(`/proc/${pid}/comm`).trim();
  }
}
