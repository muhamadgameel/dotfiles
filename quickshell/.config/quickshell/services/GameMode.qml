pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower

import "../core" as Core

/**
* GameMode - keeps the shell out of the way while a game runs
*
* Active while any of these hold:
*
* - gamemode reports a game. Its [custom] hooks in gamemode.ini call
*   `qs ipc call gamemode enter` / `exit` (the `gamemode` stow package). This is
*   the reliable signal: the game asks for it, through `gamemoderun %command%`
*   in its Steam launch options.
* - A game window is focused and fullscreen - the fallback for anything not
*   started through gamemoderun. Matched by window class, so fullscreen video
*   does not count.
* - It was switched on by hand (quick settings, or `qs ipc call gamemode toggle`).
*
* While active:
*
* - Notification popups are held back; notifications still reach the history.
*   Popups sit on the Overlay layer, which Hyprland draws over a fullscreen game,
*   so they are the one thing this shell would put in front of one.
* - The power profile goes to Performance, and comes back on exit - unless it was
*   changed by hand in between, in which case the hand-picked one stays.
*
* Deliberately left alone:
*
* - The bar. Tested: with a window fullscreen and the bar mapped, Hyprland's
*   solitary check was blocked by the window itself ("OPAQUE") and never by the
*   bar - a fullscreen window already covers the Top layer. Hiding the bar would
*   only reflow windowed apps, for nothing.
* - Idle inhibition. gamemode's inhibit_screensaver and Hyprland's idle_inhibit
*   window rule already cover it, through interfaces hypridle honours.
* - Polling. The idle shell costs ~0.3% CPU; pausing SystemStats would save a
*   sliver of that and leave the bar showing frozen numbers after alt-tab.
*/
Singleton {
  id: root

  // === State ===

  // Set through IPC by gamemode's start/end hooks.
  property bool gamemodeActive: false

  // Switched on by hand. Only adds to the other two: while gamemode reports a
  // game, turning this off does not end game mode.
  property alias manual: _kept.manual

  // The window in front, if it is fullscreen and so covers the bar.
  readonly property var fullscreenWindow: {
    const toplevel = Hyprland.activeToplevel;
    const window = toplevel?.wayland;
    // activeToplevel is left pointing at the last window when focus moves to an
    // empty workspace, so the window must also be on the focused one.
    return window?.fullscreen && toplevel.workspace === Hyprland.focusedWorkspace ? window : null;
  }

  readonly property bool fullscreenGame: root.fullscreenWindow !== null && root._gameClass.test(root.fullscreenWindow.appId ?? "")

  // What the two automatic signals say right now.
  readonly property string _detected: {
    if (gamemodeActive)
      return "Game running";
    if (fullscreenGame)
      return "Fullscreen game";
    return "";
  }

  // _detected, kept this long after it clears: both signals flap while a game starts.
  readonly property int exitGraceMs: 2000
  property string _game: ""

  readonly property bool active: manual || _game !== ""

  // Why it is on, for display.
  readonly property string reason: _game || (manual ? "On" : "Off")

  on_DetectedChanged: {
    if (_detected) {
      gameGoneTimer.stop();
      _game = _detected;
    } else {
      gameGoneTimer.restart();
    }
  }

  Timer {
    id: gameGoneTimer
    interval: root.exitGraceMs
    onTriggered: root._game = ""
  }

  // Proton titles are steam_app_<id>; gamescope nests anything. Keep in step
  // with the `games` list in hypr/settings/rules.lua.
  readonly property var _gameClass: /^(steam_app_[0-9]+|gamescope)$/

  // === Public API ===

  function enter() {
    gamemodeActive = true;
  }

  function exit() {
    gamemodeActive = false;
  }

  function toggle() {
    manual = !manual;
    return active;
  }

  // === Power Profile ===

  // The profile to return to on exit, or -1 when there is nothing to restore.
  property alias _profileBefore: _kept.profileBefore

  onActiveChanged: {
    Core.Logger.i("GameMode", active ? `on (${_game || "manual"})` : "off");

    if (active) {
      if (!PowerProfiles.hasPerformanceProfile)
        return;
      // Kept when a reload finds game mode on: the profile now is the one it set.
      if (_profileBefore < 0)
        _profileBefore = PowerProfiles.profile;
      PowerProfiles.profile = PowerProfile.Performance;
    } else {
      // Only undo what we did. A profile picked by hand mid-game stays.
      if (_profileBefore >= 0 && PowerProfiles.profile === PowerProfile.Performance)
        PowerProfiles.profile = _profileBefore;
      _profileBefore = -1;
    }
  }

  // A reload keeps both; a restart starts with game mode off.
  PersistentProperties {
    id: _kept
    reloadableId: "gameMode"

    property bool manual: false
    property int profileBefore: -1
  }

  // === Startup ===

  // A shell restarted mid-game would otherwise stay off until the game quit.
  // Asks only when gamemoded is already running: a status query goes over
  // D-Bus, which would start the daemon just to hear "inactive".
  Core.Command {
    running: true
    command: ["sh", "-c", "systemctl --user -q is-active gamemoded && gamemoded -s"]

    onDone: (code, out) => {
      if (out.includes("gamemode is active"))
        root.gamemodeActive = true;
    }
  }
}
