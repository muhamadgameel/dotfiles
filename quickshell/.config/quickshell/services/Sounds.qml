pragma Singleton
import Qt.labs.folderlistmodel

import QtQuick
import Quickshell

import "../config" as Config
import "../services" as Services

/**
* Sounds - the freedesktop theme's sounds, for what happens to the machine
*
* Do Not Disturb holds them back, and so does a recording, which would have them in it. A
* due reminder and a low battery ring all the same: they run command() themselves.
*/
Singleton {
  id: root

  // Nothing at first: a start finds one by one what was there already.
  property bool _settled: false

  // Bluetooth devices that are connected, and all that is plugged in.
  readonly property int _devices: Services.Bluetooth.connectedCount + usb.count
  property int _knownDevices: 0

  // With this role their volume is remembered apart from the music's.
  function command(name) {
    return ["pw-play", "--media-role", "Notification", `/usr/share/sounds/freedesktop/stereo/${name}.oga`];
  }

  function play(name) {
    if (root._settled && root._allowed)
      Quickshell.execDetached(root.command(name));
  }

  readonly property bool _allowed: Config.Config.eventSounds && !Services.Notification.doNotDisturb && !Services.Recorder.recording

  // === The login ===

  readonly property bool _audible: Services.Audio.hasSink

  // Hyprland's own folder lasts as long as the session, so a restarted shell stays quiet.
  on_AudibleChanged: {
    if (root._audible && !root._settled && root._allowed)
      Quickshell.execDetached(["sh", "-c", 'mkdir "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/welcomed" 2>/dev/null && exec "$@"', "login", ...root.command("service-login")]);
  }

  // === The charger ===

  readonly property bool _onBattery: Services.Battery.onBattery
  on_OnBatteryChanged: root.play(root._onBattery ? "power-unplug" : "power-plug")

  // === Devices ===

  on_DevicesChanged: calm.restart()

  // One plug can bring several, such as a hub and what hangs on it.
  Timer {
    id: calm
    interval: 400
    onTriggered: {
      if (root._devices !== root._knownDevices)
        root.play(root._devices > root._knownDevices ? "device-added" : "device-removed");
      root._knownDevices = root._devices;
    }
  }

  // udev keeps a file for each USB device, by its number: 189 is USB.
  FolderListModel {
    id: usb
    folder: "file:///run/udev/data"
    nameFilters: ["c189:*"]
    showDirs: false
  }

  Timer {
    interval: 5000
    running: true
    onTriggered: root._settled = true
  }

  function start() {
  }
}
