import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

import "../core" as Core

/**
* AudioDevice - the default output or the default input
*
* Swapping one for another (plugging in headphones, docking) takes the old node away a
* moment before the new one is ready. `present`, `volume` and `muted` hold through that,
* so that what is bound to them does not flicker.
*/
Scope {
  id: root

  required property PwNode node
  property real maxVolume: 1

  property bool present: false
  property real volume: 0
  property bool muted: false

  // The level was changed on the device, here or by any other program.
  signal changed

  readonly property bool ready: root.node?.ready ?? false

  function setVolume(volume) {
    if (root.ready && root.node.audio)
      root.node.audio.volume = Core.Utils.clamp(volume, 0, root.maxVolume);
  }

  function toggleMute() {
    if (root.ready && root.node.audio)
      root.node.audio.muted = !root.muted;
  }

  // Not by root.ready, which can still be the last node's while this one arrives.
  function _read() {
    if (!root.node?.ready)
      return;
    root.volume = root.node.audio?.volume ?? 0;
    root.muted = root.node.audio?.muted ?? false;
  }

  onNodeChanged: root._read()

  onReadyChanged: {
    root._read();
    if (root.ready)
      root.present = true;
    gone.running = !root.ready;
  }

  // Long enough for a profile switch, short enough that unplugging still reads as immediate.
  Timer {
    id: gone
    interval: 1500
    onTriggered: root.present = false
  }

  Connections {
    target: root.node?.audio ?? null
    enabled: root.ready

    function onVolumeChanged() {
      root._read();
      root.changed();
    }

    function onMutedChanged() {
      root._read();
      root.changed();
    }
  }
}
