pragma Singleton

import QtQuick
import Quickshell

import "../core" as Core

/**
* Panels - registry of which sliding panel is open, and where
*
* Exactly one panel is open at a time, on one screen. Centralising that here
* means:
*
* - A panel is instantiated only while it is open, and through its close
*   animation.
* - Opening one closes any other, without panels having to know about each other.
* - IPC and global shortcuts have a single entry point.
*/
Singleton {
  id: root

  // Every panel by its id, with its file in modules/panels.
  readonly property var files: ({
      audio: "AudioPanel",
      network: "NetworkPanel",
      bluetooth: "BluetoothPanel",
      systemstats: "SystemStatsPanel",
      notifications: "NotificationCenter",
      media: "MediaPanel",
      calendar: "CalendarPanel",
      power: "PowerPanel",
      screenshot: "ScreenshotPanel",
      quicksettings: "QuickSettingsPanel",
      wallpaper: "WallpaperPanel",
      settings: "SettingsPanel",
      launcher: "LauncherPanel"
    })
  readonly property var ids: Object.keys(root.files)

  // Currently open panel id, or "" when none is open.
  property string openPanel: ""

  // The screen the open panel belongs to.
  property var targetScreen: null

  // What the open panel starts with. Only the launcher takes one: its first characters.
  property string argument: ""

  // The open panel's width. SlidingPanel sets it.
  property int openPanelWidth: Core.Style.panelWidth

  // Panel id whose window should still exist. Lags openPanel until the panel
  // reports that its close animation has finished (release()), so it is not
  // torn down mid-slide.
  property string retainedPanel: ""

  // Whether the pointer is over the shell's own surfaces, maintained by
  // SlidingPanel and BarWindow. One flag each, so moving between them cannot
  // race a single shared one. dismiss() is the only reader.
  property bool pointerOverPanel: false
  property bool pointerOverBar: false

  // === Queries used by the bar and by SlidingPanel ===

  /**
  * Whether this panel should be *visible* on this screen.
  */
  function isOpen(id, screen) {
    return openPanel === id && (targetScreen === null || targetScreen === screen);
  }

  /**
  * Whether this panel should be *instantiated* on this screen. True while it is
  * open and for the duration of its close animation.
  */
  function isLoaded(id, screen) {
    if (targetScreen !== null && targetScreen !== screen)
      return false;
    return openPanel === id || retainedPanel === id;
  }

  // === Commands ===

  function open(id, screen, argument) {
    if (!ids.includes(id)) {
      Core.Logger.w("Panels", `Unknown panel: ${id}`);
      return false;
    }

    if (screen !== undefined && screen !== null)
      targetScreen = screen;

    root.argument = argument ?? "";
    openPanel = id;
    return true;
  }

  function close() {
    openPanel = "";
    pointerOverPanel = false;
  }

  /**
  * Close with no slide: the window is gone at once. A session lock stops the
  * shell's surfaces being drawn, so a slide in flight freezes part-way and
  * finishes after unlocking.
  */
  function closeNow() {
    close();
    retainTimer.stop();
    retainedPanel = "";
  }

  /**
  * Close on a click that landed somewhere else.
  *
  * Hyprland reports every click through a non-consuming mouse binding, so the
  * click still reaches whatever it was aimed at - unlike a focus grab, which
  * swallows it. Clicks on the shell's own surfaces are its own business: the
  * panel handles its rows, and a bar widget toggles its panel, which a dismiss
  * would undo by closing the panel the click was about to reopen.
  */
  function dismiss() {
    if (!pointerOverPanel && !pointerOverBar)
      close();
  }

  /**
  * Called by a panel once its window has actually hidden, so it can be torn
  * down. Ignored if that panel has been reopened, or another one has taken over.
  */
  function release(id) {
    if (retainedPanel === id && openPanel !== id) {
      retainTimer.stop();
      retainedPanel = "";
    }
  }

  function toggle(id, screen, argument) {
    // Re-triggering the open panel from the same screen closes it; from a
    // different screen, or with another argument, it moves there instead.
    if (openPanel === id && root.argument === (argument ?? "") && (screen === undefined || screen === null || targetScreen === screen)) {
      close();
      return true;
    }
    return open(id, screen, argument);
  }

  onOpenPanelChanged: {
    if (openPanel !== "") {
      retainTimer.stop();
      retainedPanel = openPanel;
    } else {
      retainTimer.restart();
    }
  }

  // Fallback only: normally the panel calls release() the moment its window
  // hides. This covers a panel that can never report back - its screen was
  // unplugged mid-close, say - so retainedPanel cannot stick, and Screenshot
  // (which waits on it) cannot hang. Generous, since it is never the fast path.
  Timer {
    id: retainTimer
    interval: Core.Style.animSlow * 4
    repeat: false
    onTriggered: root.retainedPanel = ""
  }
}
