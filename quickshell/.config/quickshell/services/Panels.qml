pragma Singleton

import QtQuick
import Quickshell

import "../core" as Core

/**
* Panels - registry of which panel is open, and where
*
* Exactly one panel is open at a time, on one screen. Centralising that here
* means:
*
* - A panel is instantiated only while it is open, and through its close
*   animation.
* - A panel can open another one over itself (push), with a way back.
* - Opening one closes any other, without panels having to know about each other.
* - IPC and global shortcuts have a single entry point.
*/
Singleton {
  id: root

  // Every panel by its id, with its file in modules/panels.
  readonly property var files: ({
      audio: "SoundPanel",
      network: "NetworkPanel",
      bluetooth: "BluetoothPanel",
      systemstats: "SystemStatsPanel",
      notifications: "NotificationCenter",
      calendar: "CalendarPanel",
      power: "PowerPanel",
      screenshot: "ScreenshotPanel",
      quicksettings: "QuickSettingsPanel",
      wallpaper: "WallpaperPanel",
      settings: "SettingsPanel",
      launcher: "LauncherPanel"
    })
  readonly property var ids: Object.keys(root.files)

  // Another name for one: music and sound are the same page.
  readonly property var aliases: ({
      media: "audio"
    })
  // What open(), push() and toggle() take.
  readonly property var names: [...root.ids, ...Object.keys(root.aliases)]

  // These two have a window of their own. The others are pages of a PanelFrame.
  readonly property var ownWindow: ["power", "launcher"]

  // These are pages of another one, which is a step back from them however they opened.
  readonly property var pageOf: ({
      audio: "quicksettings",
      network: "quicksettings",
      bluetooth: "quicksettings"
    })

  // The open panels: the one the frame opened with, and what was opened over it.
  property var path: []
  readonly property string rootPanel: root.path[0] ?? ""

  // The panel on top, or "" when none is open.
  readonly property string openPanel: root.path[root.path.length - 1] ?? ""

  // The screen the open panel belongs to.
  property var targetScreen: null

  // The name it was opened by, for the place in the bar it grows out of.
  property string origin: ""

  // What the open panel starts with. Only the launcher takes one: its first characters.
  property string argument: ""

  // Where the open panel's left and right edges are on its screen. PanelFrame sets them.
  property int openPanelLeft: 0
  property int openPanelRight: 0

  // Panel id whose window should still exist. Lags rootPanel until the panel
  // reports that its close animation has finished (release()), so it is not
  // torn down mid-slide.
  property string retainedPanel: ""

  // Whether the pointer is over the shell's own surfaces, maintained by
  // PanelFrame and BarWindow. One flag each, so moving between them cannot
  // race a single shared one. dismiss() is the only reader.
  property bool pointerOverPanel: false
  property bool pointerOverBar: false

  // === Queries used by the bar and by the panels ===

  /**
  * Whether this panel should be *visible* on this screen.
  */
  function isOpen(id, screen) {
    return openPanel === id && (targetScreen === null || targetScreen === screen);
  }

  /**
  * Whether the window that opens with this panel should be *instantiated* on this
  * screen. True while it is open and for the duration of its close animation.
  */
  function isLoaded(id, screen) {
    if (targetScreen !== null && targetScreen !== screen)
      return false;
    return rootPanel === id || retainedPanel === id;
  }

  // The panel behind a name, or "" for one there is not.
  function resolve(name) {
    return root.aliases[name] ?? (root.ids.includes(name) ? name : "");
  }

  // === Commands ===

  function open(name, screen, argument) {
    const id = root.resolve(name);
    if (id === "") {
      Core.Logger.w("Panels", `Unknown panel: ${name}`);
      return false;
    }

    root.origin = name;
    if (screen !== undefined && screen !== null)
      targetScreen = screen;

    root.argument = argument ?? "";
    path = root.pageOf[id] ? [root.pageOf[id], id] : [id];
    return true;
  }

  /**
  * Open a panel over the open one, in the same frame. One with a window of its own
  * takes over instead.
  */
  function push(name) {
    const id = root.resolve(name);
    if (root.path.length === 0 || root.ownWindow.includes(id) || id === "")
      return root.open(name);
    path = [...root.path, id];
    return true;
  }

  // One panel back, or closed from the first.
  function back() {
    if (root.path.length > 1)
      path = root.path.slice(0, -1);
    else
      close();
  }

  function close() {
    path = [];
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
    if (retainedPanel === id && rootPanel !== id) {
      retainTimer.stop();
      retainedPanel = "";
    }
  }

  function toggle(name, screen, argument) {
    // Re-triggering the open panel from the same screen closes it; from a
    // different screen, or with another argument, it moves there instead.
    if (openPanel === root.resolve(name) && root.argument === (argument ?? "") && (screen === undefined || screen === null || targetScreen === screen)) {
      close();
      return true;
    }
    return open(name, screen, argument);
  }

  onRootPanelChanged: {
    if (rootPanel !== "") {
      retainTimer.stop();
      retainedPanel = rootPanel;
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
