pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../core" as Core

/**
* Settings - user settings that survive a restart
*
* Values live in one JSON object under XDG state. Reads go through get() with a
* caller-supplied default, so a missing or partial file is always fine and no
* migration is needed when a key is added. Writes are debounced and atomic.
*
* The file is watched, so editing settings.json by hand takes effect
* immediately - every Config property is a binding on `values`, and replacing
* that object re-evaluates all of them.
*
* Config.qml declares every setting with its default. Read one there, and change it here:
*
*   Config.Config.barShowClock
*   Config.Settings.set("barShowClock", false)
*/
Singleton {
  id: root

  readonly property string directory: `${Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")}/quickshell`
  readonly property string path: `${directory}/settings.json`

  // Set once the directory exists, for whatever else writes next to settings.json.
  property bool directoryReady: false

  /**
  * The settings object.
  */
  property var values: ({})

  // Each key's fallback, as get() last saw it.
  readonly property var _defaults: ({})

  // How long after our own write to ignore the resulting file-change event, so
  // a pending in-memory change is not overwritten by the copy we just saved.
  readonly property int selfWriteGraceMs: 1000

  property double _lastSelfWrite: 0

  // === Public API ===

  /**
  * Read a setting.
  * @param key - Setting name
  * @param fallback - Value to use when unset. This is the source of truth for
  *   defaults; nothing is written to disk until it is actually changed.
  */
  function get(key, fallback) {
    _defaults[key] = fallback;
    // A hand edit can hold anything.
    const v = values[key];
    return typeof v === typeof fallback ? v : fallback;
  }

  /**
  * Write a setting and schedule a save. One that Config does not declare, or a value of
  * another type than its default, is refused rather than written where nothing reads it.
  */
  function set(key, value) {
    if (typeof value !== typeof _defaults[key]) {
      Core.Logger.w("Settings", `refused ${key}: ${value}`);
      return;
    }
    if (values[key] === value)
      return value;

    const next = Object.assign({}, values);
    next[key] = value;
    values = next;
    _pending.json = JSON.stringify(next);

    saveTimer.restart();
    return value;
  }

  // === Internals ===

  /**
  * Take the watcher's current contents as the live settings.
  *
  * Skipped while one of our own writes is in flight: FileView.setText() trips
  * the change watcher, and adopting that echo would clobber anything the user
  * changed while the save was still debounced.
  */
  function _adopt() {
    if (saveTimer.running || (Date.now() - root._lastSelfWrite) < root.selfWriteGraceMs)
      return;

    const next = _parse(file.text());
    if (JSON.stringify(next) === JSON.stringify(root.values))
      return;

    root.values = next;
    Core.Logger.d("Settings", `reloaded ${Object.keys(next).length} key(s) from disk`);
  }

  function _parse(raw) {
    try {
      const trimmed = (raw ?? "").trim();
      if (trimmed === "")
        return ({});

      const parsed = JSON.parse(trimmed);
      return (parsed && typeof parsed === "object") ? parsed : ({});
    } catch (e) {
      // Corrupt or unreadable: start from defaults rather than refusing to
      // load. The file is rewritten on the next set().
      Core.Logger.w("Settings", `could not parse ${root.path}, using defaults (${e})`);
      return ({});
    }
  }

  function _save() {
    _pending.json = "";
    root._lastSelfWrite = Date.now();
    // A value back at its default is not a change, and would outlive a new default.
    const changed = {};
    for (const key in root.values) {
      if (root.values[key] !== root._defaults[key])
        changed[key] = root.values[key];
    }
    file.setText(JSON.stringify(changed, null, 2) + "\n");
  }

  // Coalesces bursts - a slider bound to a setting would otherwise rewrite the
  // file on every frame of a drag.
  Timer {
    id: saveTimer
    interval: 400
    repeat: false
    onTriggered: root._save()
  }

  FileView {
    id: file

    path: root.path
    blockLoading: true   // so the first get() already has real values
    printErrors: false   // absent on first run, which is normal
    watchChanges: true

    // Picked up when the file is edited by hand or by another instance.
    onFileChanged: reload()

    onLoaded: root._adopt()
    onLoadFailed: err => Core.Logger.d("Settings", `no settings file yet (${err})`)
    onSaveFailed: err => Core.Logger.w("Settings", `could not write ${root.path}: ${err}`)
  }

  // blockLoading means the file is read during construction, which can be before
  // the handler above is connected; take the contents once more on completion.
  Component.onCompleted: root.values = _parse(file.text())

  // A reload drops a save still waiting on the timer, and destruction handlers do
  // not run: the values ride over and the new instance writes them.
  PersistentProperties {
    id: _pending
    reloadableId: "settingsPending"

    property string json: ""

    onReloaded: {
      if (_pending.json === "")
        return;
      root.values = root._parse(_pending.json);
      root._save();
    }
  }

  // FileView will not create the directory, and it does not exist on first run.
  Core.Command {
    running: true
    command: ["mkdir", "-p", root.directory]
    onDone: root.directoryReady = true
  }
}
