pragma Singleton

import QtQuick
import Quickshell

import "../config" as Config
import "../core" as Core

/**
* Wallpaper - which image is on the screen, and what else is available
*
* awww-daemon draws the image and shows the last one again at login; this
* chooses it. While nothing is pinned, the timer here picks another every hour. With one
* for each theme, a change of theme brings the one last chosen under it.
*/
Singleton {
  id: root

  readonly property string directory: Config.Config.wallpaperDirectory
  // The directory as it is said: "~/Pictures/Wallpapers".
  readonly property string place: root.directory.replace(Quickshell.env("HOME"), "~")

  // Paths in `directory`, sorted by name.
  property var wallpapers: []

  // What awww says is on screen.
  property string current: ""

  // The chosen one, or "" while the hourly timer picks.
  readonly property string pinned: Config.Config.wallpaper
  readonly property bool shuffling: root.pinned === ""
  readonly property bool byTheme: Config.Config.wallpaperByTheme && !root.shuffling
  // When the hourly timer changes the picture, in ms since the epoch; 0 while one is pinned.
  property real nextAt: 0

  property bool busy: false

  // A space or a # in a name makes a bare "file://" + path load nothing, and
  // RoundedImage only shows itself once the image is Ready, so it fails silently.
  function url(path) {
    return `file://${String(path).split("/").map(encodeURIComponent).join("/")}`;
  }

  function name(path) {
    const file = String(path).split("/").pop();
    return file.replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ");
  }

  function refresh() {
    if (!root.busy)
      _active.running = true;
    _list.running = true;
  }

  function set(path) {
    if (!path)
      return false;
    root._requested = path;
    root._requestedFor = Core.Theme.name;
    root._send(path);
    return true;
  }

  // Back to the hourly changes, starting from the one on screen.
  function shuffle() {
    // A picture still on its way is not to be kept.
    root._requested = "";
    Config.Settings.set("wallpaperByTheme", false);
    Config.Settings.set("wallpaper", "");
    Core.Logger.i("Wallpaper", "rotating every hour");
  }

  // Stay on the one on screen.
  function keep() {
    Config.Settings.set("wallpaperByTheme", false);
    root._pin(Core.Theme.name);
  }

  // One for each theme. A theme with none yet starts with the one on screen.
  function followTheme() {
    Config.Settings.set("wallpaperByTheme", true);
    if (root.ofTheme(Core.Theme.name) === "" || root.ofTheme(Core.Theme.name) === root.current)
      root._pin(Core.Theme.name);
    else
      root.set(root.ofTheme(Core.Theme.name));
  }

  // The one chosen under a theme, or "".
  function ofTheme(name) {
    return Config.Config.themeWallpapers?.[name] ?? "";
  }

  function _pin(theme) {
    if (root.current === "")
      return;
    Config.Settings.set("wallpaper", root.current);
    if (Config.Config.wallpaperByTheme)
      Config.Settings.set("themeWallpapers", Object.assign({}, Config.Config.themeWallpapers, {
        [theme]: root.current
      }));
  }

  Connections {
    target: Core.Theme

    function onNameChanged() {
      const picture = root.ofTheme(Core.Theme.name);
      // Before awww has said what it shows, apply() sees to it.
      if (root.byTheme && root.current !== "" && picture !== "" && picture !== root.current)
        root.set(picture);
    }
  }

  // Another one now. While one is pinned the new one is pinned in its place;
  // otherwise the hour starts again.
  function next() {
    const others = root.wallpapers.filter(p => p !== root.current);
    if (others.length === 0)
      return;
    const pick = others[Math.floor(Math.random() * others.length)];
    if (!root.shuffling) {
      root.set(pick);
      return;
    }
    root._send(pick);
    _hour.restart();
    root.nextAt = Date.now() + _hour.interval;
  }

  function openFolder() {
    Quickshell.execDetached(Core.Utils.app(["xdg-open", root.directory]));
  }

  // awww shows the last image again by itself, so only a pin it never saw is sent.
  function apply() {
    root._checkPin = true;
    root.refresh();
  }

  // Set only once awww shows it, so a file that has since been moved or
  // deleted is not saved and retried at every startup.
  property string _requested: ""
  // The theme then: it can change before awww is done.
  property string _requestedFor: ""
  property bool _checkPin: false
  property bool _retried: false

  function _send(path) {
    root.busy = true;
    root._retried = false;
    _set.command = ["awww", "img", "--transition-type", Config.Config.wallpaperTransition, "--transition-duration", "1", "--", path];
    _set.running = true;
  }

  Core.Command {
    id: _list
    tag: "Wallpaper"

    command: ["find", root.directory, "-maxdepth", "1", "-type", "f"]

    onDone: (code, out) => {
      const found = out.split("\n").filter(p => /\.(jpe?g|png|webp|bmp)$/i.test(p));
      found.sort((a, b) => a.localeCompare(b));

      // Assigning an equal array still rebuilds every delegate in the grid,
      // which re-decodes all 42 thumbnails on each panel open.
      const same = found.length === root.wallpapers.length && found.every((p, i) => p === root.wallpapers[i]);
      if (!same)
        root.wallpapers = found;
    }
  }

  Core.Command {
    id: _set

    onDone: (code, out, err) => {
      // At login the shell can ask before the daemon has its socket.
      if (code !== 0 && !root._retried) {
        root._retried = true;
        _retry.restart();
        return;
      }
      if (code !== 0)
        Core.Logger.w("Wallpaper", err.trim());
      _active.running = true;
    }
  }

  Timer {
    id: _retry

    interval: 1500
    onTriggered: _set.running = true
  }

  Core.Command {
    id: _active

    command: ["awww", "query", "--json"]

    onDone: (code, out) => {
      root.busy = false;
      const outputs = [].concat(...Object.values(Core.Utils.parseJson(out, {})));
      root.current = outputs.map(o => o.displaying?.image).find(Boolean) ?? "";

      // Not while a later one is on its way.
      if (root._requested !== "" && !_set.running) {
        if (root.current === root._requested)
          root._pin(root._requestedFor);
        else
          Core.Logger.w("Wallpaper", `awww did not take ${root._requested}`);
        root._requested = "";
      }

      if (root._checkPin) {
        root._checkPin = false;
        if (root.pinned !== "" && root.current !== root.pinned)
          root._send(root.pinned);
      }
    }
  }

  Timer {
    id: _hour

    interval: 3600 * 1000
    repeat: true
    running: root.shuffling
    onRunningChanged: root.nextAt = running ? Date.now() + interval : 0
    onTriggered: root.next()
  }
}
