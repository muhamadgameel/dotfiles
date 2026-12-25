pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

import "../core" as Core
import "../services" as Services

/**
* Audio - the default output and input, and every device and stream there is
*/
Singleton {
  id: root

  // The bars run to maxVolume so the over-100% range is visible, while the number stays
  // a plain percentage of unity gain.
  readonly property real maxVolume: 1.5

  // === Output ===
  readonly property PwNode sink: Pipewire.defaultAudioSink
  readonly property bool hasSink: output.present
  readonly property real volume: output.volume
  readonly property bool muted: output.muted

  Services.AudioDevice {
    id: output
    node: root.sink
    maxVolume: root.maxVolume
    onChanged: root._showLevel(output, root.volumeIcon)
  }

  function setVolume(volume) {
    output.setVolume(volume);
  }

  function toggleMute() {
    output.toggleMute();
  }

  // === Microphone ===
  readonly property PwNode source: Pipewire.defaultAudioSource
  readonly property bool hasSource: input.present
  readonly property real micVolume: input.volume
  readonly property bool micMuted: input.muted

  Services.AudioDevice {
    id: input
    node: root.source
    onChanged: root._showLevel(input, root.micIcon)
  }

  function setMicVolume(volume) {
    input.setVolume(volume);
  }

  function toggleMicMute() {
    input.toggleMute();
  }

  // === Levels ===
  function _showLevel(device, icon) {
    // These panels already show the level, and the OSD would only cover them.
    if (["audio", "quicksettings"].includes(Services.Panels.openPanel))
      return;

    Services.OSD.show({
      icon: icon,
      iconColor: device.muted ? Core.Theme.error : Core.Theme.text,
      value: device.volume,
      maxValue: device.maxVolume,
      progressColor: root.levelColor(device.volume, device.muted),
      valueText: Math.round(device.volume * 100) + "%"
    });
  }

  // Amber past 100%, where clipping starts.
  function levelColor(volume, muted) {
    return muted ? Core.Theme.error : root.isBoosted(volume) ? Core.Theme.warning : Core.Theme.accent;
  }

  // Goes by the percentage shown: PipeWire's 100% can arrive as 1.00005.
  function isBoosted(value) {
    return Math.round(value * 100) > 100;
  }

  // === Icons ===

  readonly property string volumeIcon: {
    if (root.muted)
      return "volume-mute";
    if (root.volume === 0)
      return "volume-off";
    if (root.volume < 0.33)
      return "volume-low";
    return root.volume <= 0.66 ? "volume-medium" : "volume-high";
  }

  readonly property string micIcon: root.micMuted || root.micVolume < 0.01 ? "microphone-off" : "microphone"

  // Best guess at what kind of hardware a sink or source node is.
  function deviceIcon(node) {
    if (!node)
      return "speaker";

    const desc = (node.description || "").toLowerCase();
    const name = (node.name || "").toLowerCase();
    const deviceApi = node.properties?.["device.api"] || "";
    const has = k => desc.includes(k) || name.includes(k);

    if (deviceApi === "bluez5")
      return "bluetooth-connected";
    if (has("headphone") || has("headset"))
      return "headphones";
    if (has("hdmi"))
      return "monitor";
    if (has("usb"))
      return "usb";
    return node.isSink ? "speaker" : "microphone";
  }

  // The same in words, with a Bluetooth device's battery.
  function deviceKind(node) {
    const properties = node?.properties ?? ({});
    if (properties["device.api"] === "bluez5") {
      const device = Services.Bluetooth.connectedDevices.find(device => device.address === properties["api.bluez5.address"]);
      const battery = Services.Bluetooth.getDeviceBatteryText(device);
      return battery === "" ? "Bluetooth" : `Bluetooth, ${battery}`;
    }
    return ({
        monitor: "Screen",
        usb: "USB",
        headphones: "Headphones"
      })[root.deviceIcon(node)] ?? (properties["device.api"] === "alsa" ? "Built in" : "Virtual");
  }

  // Best guess at what kind of application a playback or recording stream is.
  function streamIcon(node) {
    if (!node)
      return "music";

    const app = (node.properties?.["application.name"] || "").toLowerCase();
    const mediaClass = (node.properties?.["media.class"] || "").toLowerCase();
    const appIs = keys => keys.some(k => app.includes(k));

    if (appIs(["firefox", "chrome", "chromium", "brave"]))
      return "browser";
    if (appIs(["spotify", "music"]))
      return "music";
    if (appIs(["discord", "telegram", "slack"]))
      return "message";
    if (appIs(["obs", "video"]))
      return "video";
    if (appIs(["game", "steam"]))
      return "apps";

    if (mediaClass.includes("video"))
      return "video";
    if (mediaClass.includes("voice") || mediaClass.includes("phone"))
      return "phone";

    return node.isSink ? "volume" : "microphone";
  }

  // Whether what plays is worn on the head.
  readonly property bool isHeadphones: {
    const node = root.sink;
    if (!node?.ready)
      return false;

    // A2DP is a headset profile in practice; bluez speakers report it too, but
    // treating them as headphones only changes the icon.
    if (node.properties["device.api"] === "bluez5" && String(node.properties["api.bluez5.profile"]).includes("a2dp"))
      return true;

    return /headphone|headset|buds|airpods|earpods/i.test(`${node.description} ${node.name} ${node.nickname}`);
  }

  // === Every device and stream ===
  readonly property var _nodes: Pipewire.nodes.values.filter(node => node.audio)
  readonly property var sinkDevices: root._nodes.filter(node => node.isSink && !node.isStream)
  readonly property var sourceDevices: root._nodes.filter(node => !node.isSink && !node.isStream)
  readonly property var sinkStreams: root._nodes.filter(node => node.isSink && node.isStream)
  // Not what only listens in on a level, as the sound panel's meters do.
  readonly property var sourceStreams: root._nodes.filter(node => !node.isSink && node.isStream && node.properties["stream.monitor"] !== "true")

  // Without it the volume and mute of a node never update. The defaults are named too: a
  // virtual microphone has no `audio`, and would not be ready.
  PwObjectTracker {
    objects: [root.sink, root.source, ...root._nodes]
  }

  function setDefaultSink(node) {
    Pipewire.preferredDefaultAudioSink = node;
  }

  function setDefaultSource(node) {
    Pipewire.preferredDefaultAudioSource = node;
  }

  // What to call a device on a bar: its description without the profile, so
  // "Built-in Audio Analog Stereo" is "Built-in Audio". The nickname of a sound
  // card is its codec ("ALC287 Analog"), which says less.
  function shortName(node) {
    if (!node)
      return "Unknown";
    return (node.description || node.nickname || node.name || "Unknown device").replace(/\s+(Analog|Digital)\s+(Stereo|Mono|Surround\s*[\d.]+)(\s*\(.*\))?$/i, "").replace(/\s+(Mono|Stereo|Output|Input)$/i, "");
  }

  // The app a playback or recording stream belongs to.
  function streamName(node) {
    if (!node)
      return "Unknown";
    const props = node.properties ?? ({});
    return props["application.name"] || props["media.name"] || node.nickname || node.description || "Unknown";
  }
}
