pragma Singleton

import QtQuick
import Quickshell

import "../config" as Config

/**
* OSD - on-screen display controller
*
* Services push a payload here. The island in the middle of the bar shows it, or the
* window in modules/popups/OSD.qml where a fullscreen window covers the bar.
*/
Singleton {
  id: root

  // === Current OSD State ===
  // Named `payload`, not `data`: `data` is the default-property name on every
  // QML Item, so `OSD.data` reads as a child list rather than OSD content.
  property var payload: ({})

  // Whether it is still news.
  property bool showing: false

  Timer {
    id: hideTimer
    interval: Config.Config.osdDuration
    onTriggered: root.showing = false
  }

  // === Startup Suppression ===
  //
  // Services report their current values while they populate - PipeWire the
  // sink volume, the backlight watcher its first read. Those are not user
  // actions and must not flash an OSD at login, so nothing shows until the
  // shell has been up for settleMs.
  readonly property int settleMs: 2000
  property bool _settled: false

  Timer {
    interval: root.settleMs
    running: true
    onTriggered: root._settled = true
  }

  // === Public API ===

  /**
  * Show an OSD.
  *
  * @param osdPayload - { icon, iconColor, value, maxValue, progressColor,
  *   valueText }, as components/ProgressRow.qml reads them
  */
  function show(osdPayload) {
    if (!Config.Config.osdEnabled || !root._settled)
      return;

    payload = osdPayload ?? ({});
    showing = true;
    hideTimer.restart();
  }
}
