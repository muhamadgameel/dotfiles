pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

import "../core" as Core

/**
* Bluetooth - Service for managing Bluetooth connections and devices
*
* Provides:
* - Bluetooth adapter state management
* - Device discovery and pairing
* - Device categorization and icons
*/
Singleton {
  id: root

  readonly property bool panelOpen: Panels.openPanel === "bluetooth"

  // Discovery keeps the radio busy and costs power, so it runs only while the
  // panel's pairing list asks for it.
  property bool scanWanted: false

  // === Adapter State ===
  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property bool available: adapter !== null
  readonly property bool enabled: adapter?.enabled ?? false
  // `enabled` turns true as soon as the shell sets it, before BlueZ has powered the
  // adapter; a scan asked for in between fails with "Resource Not Ready".
  readonly property bool _poweredOn: adapter?.state === BluetoothAdapterState.Enabled
  readonly property bool blocked: adapter?.state === BluetoothAdapterState.Blocked
  readonly property bool turningOn: adapter?.state === BluetoothAdapterState.Enabling || _connectWhenOn !== null
  readonly property bool discovering: adapter?.discovering ?? false

  // === Device Collections ===
  readonly property var devices: adapter?.devices ?? null

  readonly property var connectedDevices: {
    if (!devices)
      return [];
    return devices.values.filter(d => d?.connected);
  }

  readonly property var pairedDevices: {
    if (!devices)
      return [];
    return devices.values.filter(d => d && (d.paired || d.trusted) && !d.connected);
  }

  // Connected first: the ones the user owns, whether or not the radio is on.
  readonly property var knownDevices: connectedDevices.concat(pairedDevices)

  // In range and not paired, by the name they published. Those without one are
  // anonymous BLE beacons - phones and watches advertising on rotating random
  // addresses - and are kept apart so they do not bury the device being looked
  // for. Each label is worked out once, not per comparison: this re-runs on
  // every RSSI update while scanning.
  readonly property var nearbyNamed: {
    if (!devices)
      return [];
    const keyed = devices.values.filter(d => root._unpaired(d) && root.isNamed(d)).map(d => ({
          device: d,
          label: root.deviceLabel(d)
        }));
    keyed.sort((a, b) => a.label.localeCompare(b.label));
    return keyed.map(entry => entry.device);
  }

  readonly property var nearbyUnnamed: devices ? devices.values.filter(d => root._unpaired(d) && !root.isNamed(d)) : []

  function _unpaired(device) {
    return device && !device.paired && !device.trusted && !device.blocked;
  }

  // === Computed Properties ===
  readonly property int connectedCount: connectedDevices.length
  readonly property bool hasConnectedDevices: connectedCount > 0

  readonly property string firstConnectedName: connectedDevices.length > 0 ? root.deviceLabel(connectedDevices[0]) : ""

  readonly property string statusIcon: {
    if (!available || blocked || !enabled)
      return "bluetooth-off";
    if (discovering)
      return "bluetooth-searching";
    if (hasConnectedDevices)
      return "bluetooth-connected";
    return "bluetooth";
  }

  readonly property string statusText: {
    if (!available)
      return "No adapter";
    if (blocked)
      return "Blocked";
    if (!enabled)
      return "Off";
    if (connectedCount === 1)
      return firstConnectedName || "Connected";
    if (connectedCount > 1)
      return `${connectedCount} devices`;
    return "On";
  }

  // === Public API ===

  function setEnabled(state) {
    if (!adapter)
      return;
    if (!state)
      root._connectWhenOn = null;
    Core.Logger.i("Bluetooth", `${state ? "Enabling" : "Disabling"} Bluetooth`);
    // BlueZ will not power a radio that rfkill blocks; _unblock powers it on once lifted.
    if (state && blocked)
      _unblock.running = true;
    else
      adapter.enabled = state;
  }

  function toggle() {
    setEnabled(!enabled);
  }

  function startDiscovery() {
    if (!adapter || !enabled)
      return;
    Core.Logger.d("Bluetooth", "Starting discovery");
    adapter.discovering = true;
    _discoveryTimer.restart();
  }

  function stopDiscovery() {
    if (!adapter)
      return;
    Core.Logger.d("Bluetooth", "Stopping discovery");
    adapter.discovering = false;
    _discoveryTimer.stop();
  }

  /**
  * Connect to a device that is already paired.
  *
  * Marking it trusted lets it reconnect on its own later, which is only
  * appropriate once it is paired. Use activate() for user taps.
  */
  function connectDevice(device) {
    if (!device)
      return;
    Core.Logger.i("Bluetooth", `Connecting: ${device.name || device.address}`);
    device.trusted = true;
    device.connect();
  }

  /**
  * Act on a device the user tapped.
  *
  * An unpaired device has to be paired first. Connecting straight to one marked
  * it trusted as a side effect, silently granting auto-reconnect to whatever
  * happened to be in range.
  */
  function activate(device) {
    if (!device || isDeviceBusy(device))
      return;

    if (device.connected) {
      disconnectDevice(device);
    } else if (!(device.paired || device.trusted)) {
      pairDevice(device);
    } else if (root._poweredOn) {
      connectDevice(device);
    } else {
      // Off: turn the radio on, and connect once it is up.
      root._connectWhenOn = device;
      _connectTimeout.restart();
      setEnabled(true);
    }
  }

  function disconnectDevice(device) {
    if (!device)
      return;
    Core.Logger.i("Bluetooth", `Disconnecting: ${device.name || device.address}`);
    device.disconnect();
  }

  function pairDevice(device) {
    if (!device)
      return;
    Core.Logger.i("Bluetooth", `Pairing: ${device.name || device.address}`);
    root._pairThenConnect = device;
    device.pair();
  }

  function forgetDevice(device) {
    if (!device)
      return;
    Core.Logger.i("Bluetooth", `Forgetting: ${device.name || device.address}`);
    device.trusted = false;
    device.forget();
  }

  // === Device Helpers ===

  // A device that publishes no name reaches us as its own address with dashes
  // ("24-42-E3-20-81-F1"): BlueZ's Alias falls back to that, and the panel used
  // to list it verbatim.
  readonly property var _addressLike: /^([0-9a-f]{2}[-:]){5}[0-9a-f]{2}$/i

  /**
  * The name a device actually published, or "" if it published none.
  *
  * deviceName is BlueZ's Name; name is its Alias, which the user may have
  * renamed - so the alias wins when it is a real name rather than the address.
  */
  function _publishedName(device) {
    if (!device)
      return "";

    for (const candidate of [device.name, device.deviceName]) {
      const text = (candidate ?? "").trim();
      if (text !== "" && !root._addressLike.test(text))
        return text;
    }

    return "";
  }

  /**
  * Whether this device told us what it is called.
  */
  function isNamed(device) {
    return root._publishedName(device) !== "";
  }

  /**
  * A human-readable label: the published name, else what kind of device it is
  * plus the tail of its address ("Headphones - 40:5B"), which at least says what
  * it is and tells two of them apart.
  */
  function deviceLabel(device) {
    if (!device)
      return "Unknown device";

    const published = root._publishedName(device);
    if (published !== "")
      return published;

    return root._kind(device)[0];
  }

  // label: [icon, what BlueZ's Icon says, what the name says], tried in order.
  // BlueZ leaves Icon empty for a device that never identified itself.
  readonly property var _kinds: ({
      Headphones: ["headphones", /headset|headphone/, /headphone|airpod|buds|earbuds/],
      Speaker: ["speaker", /audio|speaker/, /speaker/],
      Mouse: ["mouse", /mouse|pointing/, /mouse/],
      Keyboard: ["keyboard", /keyboard/, /keyboard/],
      Controller: ["gamepad", /gaming/, /controller/],
      Phone: ["phone", /phone/, /phone|iphone|android|samsung|pixel/],
      Computer: ["laptop", /computer|laptop/, /macbook|laptop|pc/],
      Watch: ["clock", /watch/, /watch/],
      Display: ["monitor", /display|video|tv/, /tv/],
      Printer: ["bluetooth", /printer/, null],
      "Input device": ["bluetooth", /input/, null]
    })

  function _kind(device) {
    const icon = (device?.icon ?? "").toLowerCase();
    const name = (device?.name ?? "").toLowerCase();

    for (const label in root._kinds) {
      const [glyph, byIcon, byName] = root._kinds[label];
      if (byIcon.test(icon) || byName?.test(name))
        return [label, glyph];
    }

    return ["Unknown device", "bluetooth"];
  }

  function getDeviceIcon(device) {
    return root._kind(device)[1];
  }

  // "Headphones", "Mouse"; "" for a device that never said what it is.
  function deviceKind(device) {
    const label = root._kind(device)[0];
    return label === "Unknown device" ? "" : label;
  }

  function isDeviceBusy(device) {
    if (!device)
      return false;
    return device === root._connectWhenOn || device.pairing || device.state === BluetoothDeviceState.Connecting || device.state === BluetoothDeviceState.Disconnecting;
  }

  function getDeviceStatus(device) {
    if (!device)
      return "";
    if (device === root._connectWhenOn)
      return "Turning Bluetooth on...";
    if (device.state === BluetoothDeviceState.Connecting)
      return "Connecting...";
    if (device.state === BluetoothDeviceState.Disconnecting)
      return "Disconnecting...";
    if (device.pairing)
      return "Pairing...";
    if (device.blocked)
      return "Blocked";
    if (device.connected)
      return "Connected";
    if (device.paired || device.trusted)
      return "Paired";
    return "";
  }

  function getDeviceBatteryText(device) {
    if (!device?.batteryAvailable || device.battery <= 0)
      return "";
    return Math.round(device.battery * 100) + "%";
  }

  // === Connect from off, and after pairing ===

  // The known device to connect once the radio is up.
  property var _connectWhenOn: null

  Timer {
    id: _connectTimeout
    interval: 15000
    onTriggered: root._connectWhenOn = null
  }

  // The device the user asked to pair: it is connected as soon as that lands.
  property var _pairThenConnect: null

  Connections {
    target: root._pairThenConnect

    function onPairedChanged() {
      const device = root._pairThenConnect;
      if (!device?.paired)
        return;
      root._pairThenConnect = null;
      root.connectDevice(device);
    }

    function onPairingChanged() {
      if (root._pairThenConnect && !root._pairThenConnect.pairing && !root._pairThenConnect.paired)
        root._pairThenConnect = null;
    }
  }

  // === Timers ===

  // Auto-stop discovery after 30 seconds
  Timer {
    id: _discoveryTimer
    interval: 30000
    onTriggered: root.stopDiscovery()
  }

  Core.Command {
    id: _unblock
    tag: "Bluetooth"
    label: "rfkill"
    command: ["rfkill", "unblock", "bluetooth"]
    onDone: code => {
      if (code === 0 && root.adapter)
        root.adapter.enabled = true;
    }
  }

  onScanWantedChanged: {
    if (scanWanted)
      startDiscovery();
    else
      stopDiscovery();
  }

  onPanelOpenChanged: {
    if (!panelOpen)
      root.scanWanted = false;
  }

  on_PoweredOnChanged: {
    if (!_poweredOn)
      return;
    if (scanWanted)
      startDiscovery();
    if (_connectWhenOn) {
      const device = _connectWhenOn;
      _connectWhenOn = null;
      connectDevice(device);
    }
  }
}
