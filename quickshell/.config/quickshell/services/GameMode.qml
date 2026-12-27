pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.UPower

import "../config" as Config
import "../core" as Core
import "../services" as Services

/**
* GameMode - keeps the shell out of the way while a game runs
*
* Active while any of these hold:
*
* - gamemode reports a game. Its [custom] hooks in gamemode.ini call
*   `qs ipc call gamemode enter` / `exit` (the `gamemode` stow package): the game
*   asks for it, through `gamemoderun %command%` in its Steam launch options.
* - A game's window is open, in front or not. Matched by window class, which covers
*   every Proton game; a native one needs gamemoderun.
* - It was switched on by hand (quick settings, or `qs ipc call gamemode toggle`).
*
* While active:
*
* - Notification popups are held back, unless that is switched off; notifications still
*   reach the history.
*   Popups sit on the Overlay layer, which Hyprland draws over a fullscreen game,
*   so they are the one thing this shell would put in front of one.
* - The power profile goes to the one picked for games, and comes back on exit - unless
*   it was changed by hand in between, in which case the hand-picked one stays.
* - The app the game's window belongs to gets ten times the share of a busy processor.
* - With gameCooling on, a hot GPU gets a lower frame cap until it has cooled.
*
* It also writes MangoHud's settings, which hold the frame cap and the overlay.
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

  readonly property var gameWindow: Hyprland.toplevels.values.find(window => root._gameClass.test(window.wayland?.appId ?? "")) ?? null

  // What the two automatic signals say right now.
  readonly property bool _running: gamemodeActive || gameWindow !== null

  // _running, kept this long after it clears: both signals flap while a game starts.
  readonly property int exitGraceMs: 2000
  property bool detected: false

  readonly property bool active: manual || detected

  // Why it is on, for display.
  readonly property string reason: detected ? "Game running" : manual ? "On" : "Off"

  on_RunningChanged: {
    if (_running) {
      gameGoneTimer.stop();
      detected = true;
    } else {
      gameGoneTimer.restart();
    }
  }

  Timer {
    id: gameGoneTimer
    interval: root.exitGraceMs
    onTriggered: root.detected = false
  }

  // Proton titles are steam_app_<id>, or <program>.exe on Wayland; gamescope nests
  // anything. Keep in step with the `games` list in hypr/settings/rules.lua.
  readonly property var _gameClass: /^(steam_app_.+|gamescope|ck3|.+[.]exe)$/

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
  // The one it set.
  property alias _profileSet: _kept.profileSet

  readonly property int _profile: ({
      quiet: PowerProfile.PowerSaver,
      balanced: PowerProfile.Balanced
    })[Config.Config.gamePower] ?? (PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance : PowerProfile.Balanced)

  on_ProfileChanged: {
    if (active)
      root._setProfile();
  }

  function _setProfile() {
    PowerProfiles.profile = _profile;
    _profileSet = _profile;
  }

  onActiveChanged: {
    Core.Logger.i("GameMode", active ? `on (${detected ? "game" : "manual"})` : "off");

    if (active) {
      // Kept when a reload finds game mode on: the profile now is the one it set.
      if (_profileBefore < 0)
        _profileBefore = PowerProfiles.profile;
      root._setProfile();
    } else {
      // Only undo what we did. A profile picked by hand mid-game stays.
      if (_profileBefore >= 0 && PowerProfiles.profile === _profileSet)
        PowerProfiles.profile = _profileBefore;
      _profileBefore = -1;
    }
  }

  // === Share of the Processor ===

  // The kernel shares the processor out between apps, each in a group of its own, so a nice
  // value counts only inside the game's. Steam's games have a group each, which goes with
  // them; Heroic's are in its own, which gets its old share back.
  property string _favoured: ""
  onGameWindowChanged: _windowSettles.restart()

  // hyprctl does not list a window in its first moment, and launchers come and go.
  Timer {
    id: _windowSettles
    interval: 1000
    onTriggered: _favour.running = root.gameWindow !== null || root._favoured !== ""
  }

  Core.Command {
    id: _favour
    tag: "GameMode"

    command: ["sh", "-c", `
      weigh() { systemctl --user set-property --runtime "$1" CPUWeight="$2"; }
      if [ -z "$1" ]; then
        ! systemctl --user -q is-active "$2" || weigh "$2" ""
        exit
      fi
      pid=$(hyprctl -j clients | jq --arg window "0x$1" '.[] | select(.address == $window).pid')
      group=$(sed -n 's|.*/app.slice/\\([^/]*\\).*|\\1|p' "/proc/$pid/cgroup")
      [ -z "$group" ] || { weigh "$group" 1000 && echo "$group"; }`, "favour", root.gameWindow?.address ?? "", root._favoured]

    onDone: (code, out) => root._favoured = out.trim()
  }

  // A reload keeps both; a restart starts with game mode off.
  PersistentProperties {
    id: _kept
    reloadableId: "gameMode"

    property bool manual: false
    property int profileBefore: -1
    property int profileSet: -1
  }

  // === Heat ===

  // Three degrees before the driver starts to cut the clocks.
  readonly property int coolAt: Config.Config.gpuTempCritical - 3
  property bool cooling: false

  readonly property real _heat: active && Config.Config.gameCooling ? Services.SystemStats.gpuTemp : 0

  // Six degrees apart, so that the cap does not come and go.
  on_HeatChanged: cooling = _heat >= coolAt || (cooling && _heat > coolAt - 6)

  // === MangoHud ===

  // The caps to choose from, up to what the screen shows.
  readonly property var caps: [...new Set([60, 120, Services.Display.fullRate])].filter(cap => cap > 0).concat(0)

  // The one in force, 0 for none.
  readonly property int cap: {
    const picked = Config.Config.gameFrameCap;
    return !cooling ? picked : picked > 0 && picked <= 60 ? 40 : 60;
  }

  // A running game follows this file. Left Shift+F1 goes through fps_limit, from the first.
  readonly property string _hud: `# Written by quickshell (services/GameMode.qml): the System panel's Game page changes it.
${Config.Config.gameOverlay ? "" : "no_display\n"}gpu_temp
gpu_power
cpu_temp
vram
ram
fps_limit=${[...new Set([cap, 0, 60, 120])].join(",")}
`

  on_HudChanged: Qt.callLater(root._writeHud)
  Component.onCompleted: root._writeHud()

  function _writeHud() {
    if (_hudFile.text() !== _hud)
      _hudFile.setText(_hud);
  }

  readonly property string _hudDirectory: `${Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")}/MangoHud`

  FileView {
    id: _hudFile

    path: `${root._hudDirectory}/MangoHud.conf`
    blockLoading: true
    printErrors: false
    // On a new machine there is no such directory. Once: what still fails then stays so.
    onSaveFailed: err => {
      if (root._hudTried)
        Core.Logger.w("GameMode", `could not write ${path}: ${err}`);
      else
        _makeHudDirectory.running = true;
      root._hudTried = true;
    }
  }

  property bool _hudTried: false

  Core.Command {
    id: _makeHudDirectory
    tag: "GameMode"
    command: ["mkdir", "-p", root._hudDirectory]
    onDone: root._writeHud()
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
