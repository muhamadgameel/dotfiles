# Traps in QML, Quickshell and this shell

Each of these passed the lint and looked right in the code.

## Contents

- [Reloads](#reloads)
- [Services and state](#services-and-state)
- [Processes](#processes)
- [Lists, layout and drawing](#lists-layout-and-drawing)
- [The JavaScript engine](#the-javascript-engine)
- [Panels, focus and the lock](#panels-focus-and-the-lock)
- [Hyprland](#hyprland)
- [Media and sound](#media-and-sound)
- [After a Qt or Quickshell upgrade](#after-a-qt-or-quickshell-upgrade)

## Reloads

- **To force one,** append a comment to `shell.qml`, wait for `Configuration Loaded`, then
  restore the file. Writing the same content again does nothing: Quickshell compares
  contents.
- **A reload that failed because a file was missing is not tried again** when the file
  appears. Change the content of a file it already tracks, such as a blank line at the end
  of the one that names the new file.
- **A failed reload shows a message at the top left** that stays while the pointer is on
  it, and `qs ipc` answers "Not ready" until it is gone. Do not restart to clear it.
- **Several live files written within one reload** can leave the last one unread. If a
  file's write time is later than the reload's start, nudge its directory.
- **A new inline component (`component X: …`)** breaks the hot reload with "X is not a
  type":
  - in a panel, the next reload loads it;
  - in a singleton, or in a file the shell loads at its start (the bar, the pop-ups, a
    component they use), only a restart does. Keep a service's helpers as functions, and
    give such a component a file of its own.
- **A config that is broken at a restart** exits at once, and the unit tries again every
  two seconds. Fix the file; do not start the unit by hand.

## Services and state

- **What survives a reload** is what sits in a `PersistentProperties` block, and only
  strings, numbers and booleans do: carry a list as JSON. A restart keeps nothing but
  `settings.json`.
- **New code gets the old code's saved shape.** When a row's fields change, go live first
  with an `onReloaded` that converts the old ones, and after that reload with the final file.
- **`Component.onDestruction` does not run when a reload replaces a singleton,** so work
  left for it is lost. Carry it in `PersistentProperties` and finish it in `onReloaded`, as
  `config/Settings.qml` does.
- **A setting is written 400 ms after it changes;** a reload within that time reads the old
  value.
- **A change handler also fires for the first value,** at start and at every reload. Do not
  act from `onFooChanged` as if the user did something; `services/OSD.qml` ignores its
  first two seconds for this reason.
- **A change handler that undoes its own cause is a binding loop,** with only a warning in
  the log and the property stuck. Do it a tick later: `Qt.callLater(fn)`.
- **Do not name a property `on` plus a capital letter.** Beside a property `battery`,
  `readonly property bool onBattery: …` stays false whatever its source says, because it
  reads as a signal handler. Nothing reports it.

## Processes

- **A reload or a restart kills the shell's child processes.** Anything that must outlive a
  saved QML file, such as an upgrade in a terminal or a recording, runs in its own unit:
  `Quickshell.execDetached(Core.Utils.app([…]))` or `systemd-run --user`. An app started any
  other way also inherits the shell's `MALLOC_CONF`.
- **A `Process` remembers `running = true` set while it runs** and starts once more when it
  exits. For something a user closes, toggle with `running = !running`.
- **A program that cannot be started emits no `exited`.** `core/Command.qml` turns that into
  `onDone` with code -1; a bare `Process` waits for ever.
- **systemd-run expands `$` in the command's arguments.** Pass
  `--expand-environment=no` when an argument is someone's text.

## Lists, layout and drawing

- **A Repeater over a JS array rebuilds every row** when the array changes.
  `model: ScriptModel { values: … }` keeps the rows whose values remain and reports a
  reorder as a move, which `AnimatedColumn` animates. For objects replaced on an update,
  add `objectProp: "id"`: the row stays and its `modelData` becomes the new object, as in
  `modules/popups/NotificationPopups.qml`.
- **A layout of centred items does not grow.** A `ColumnLayout` whose children only set
  `Layout.alignment: Qt.AlignHCenter` ignores `Layout.fillWidth`. Give the labels
  `Layout.fillWidth: true` with `horizontalAlignment: Text.AlignHCenter`, and a row of such
  columns `uniformCellSizes: true`.
- **A window as large as its bordered frame loses the right or bottom border** at a
  fractional scale. Size it with `Core.Style.windowLength()`, place the frame with
  `Core.Style.snap()`, as `modules/panels/LauncherPanel.qml` does, and look at all four
  edges in a grab.
- **A sentence that must fit one line** can carry shorter wordings after it, joined with
  `"\u009C"`: a `Text` that elides draws the first one that fits. The calendar's header
  does this.
- **`Quickshell.iconPath(name, true)` returns a path for an icon the theme lacks,** and the
  image draws as a magenta checkerboard. Test with names that exist.
- **`ColorQuantizer` reads files only.** `palettes` in `services/Notification.qml` turns an
  `image://icon/…` address into a file's.
- **A window's `mask: Region { item: … }` is worked out as the item is drawn, scale and moving
  parents included, but again only when its own place or size changes.** After a slide or a
  zoom on opening it stays where it began: the capture bar, the settings and the launcher
  each had edges that let clicks through. Give it an item that stands still where the
  surface will be, as `goal` in `PanelFrame.qml` and `place` in the others, and test clicks
  at the very edges with a real pointer (`scripts/shellrig`): QtTest's go past the mask.
- **`ScreencopyView`** shows a live window when `captureSource` is a Wayland `Toplevel`
  (`Hyprland.toplevels` gives them as `.wayland`). Take the shape from the window's own
  size; the view's implicit size is wrong.

## The JavaScript engine

- **Missing in QML's engine:** `Array.flatMap`, `flat` and `at`, `String.replaceAll` and
  `Object.fromEntries`. The lint does not say so.
- **`\p{L}` in a regular expression matches no letter,** with the `u` flag too, and raises
  no error. Name the ASCII signs to split at instead.
- **`Array.sort` is not stable:** equal elements come out shuffled. Where their order
  matters, compare their places last.
- **A signal's parameter hides an id of the same name:** in the `onClicked` of a
  `Components.Button` with `id: button`, `button` is the mouse button's number. Press every
  new control once in a rig.
- **`Qt.callLater(fn, arg)` merges calls:** of several for the same function in one tick
  only the last runs, with its argument. For one call per item pass a function made on the
  spot: `const id = row.id; Qt.callLater(() => hide(id))`.

## Panels, focus and the lock

- **`Services.Panels.closeNow()` destroys the panel that calls it.** Work out what its
  functions return first; after the call only singletons and local values are left.
- **Moving from one item to the next, the new item's `entered` comes before the old one's
  `exited`.** Anything shared that an exit closes, like the tooltip, must check that the
  exit belongs to the item it is showing for.
- **A `Behavior` on opacity makes a hover test lie:** a button that fades in reads opacity 0
  in the same call that moved the pointer. Hover in one call, click in the next.
- **A session lock stops the shell's windows being drawn,** so an animation freezes and
  finishes after unlocking. What must be gone before a lock is removed with `closeNow()`,
  not slid out.
- **The power menu, the launcher, the settings, the capture bar and the overview have a
  window of their own** (`ownWindow` in `services/Panels.qml`). The menu's is full-screen, holds the keyboard and takes its keys
  through `Shortcut`.
- **Every other panel is a page of a `PanelFrame`.** `Services.Panels.open(id)` starts a
  frame; `push(id)`, called from inside a panel, opens one over it with a way back.
  `openPanel` is the page on top and `rootPanel` the one the window belongs to: a service
  that works only while its panel shows asks for `openPanel`.

## Hyprland

- **Hyprland focuses no window while a layer holds the keyboard,** and gives it back to the
  window from before when the layer goes, changing workspace with it. Close first, and send
  the focus some 40 ms later, as `OverviewPanel` does.
- **`HyprlandToplevel.lastIpcObject` is a snapshot from the start.** The live class is
  `toplevel.wayland.appId`.
- **Every special workspace has the id -1.** Tell them apart by `name`.
- **`Hyprland.dispatch()` takes a Lua expression,** `hl.dsp.focus({ … })`, and
  `HyprlandWorkspace.activate()` does nothing under the Lua config. `modules/ipc/Targets.qml`
  has the calls.
- **Never ask for the workspace that is already focused:** with `workspace_back_and_forth`
  on, that goes back to the previous one.
- **In a fresh instance the lists are empty** until `Hyprland.refreshWorkspaces()`, then
  `refreshMonitors()` and `refreshToplevels()`, in that order.

## Media and sound

- **`MprisPlayer.uniqueId` names the current track,** not the player. A player is known by
  its `dbusName`. Chromium is one player for the whole browser.
- **A PipeWire stream's node is named after its client;** its own name is in `media.name`,
  which a `PwNode` shows only once a `PwObjectTracker` has bound it. Read a name off a real
  node, not a made-up one.
- **Level meters show up as recorders.** Filter on `stream.monitor`, as
  `services/Privacy.qml` does.

## After a Qt or Quickshell upgrade

The lint can change what it says about files nobody touched. The gaps in Quickshell's type
descriptions are filtered by qmllint's wording, in `filter_lint_noise` in `qs-fmt`. See
everything unfiltered with
`/usr/lib/qt6/bin/qmllint -I /usr/lib/qt6/qml -I <dir> --uncreatable-type disable --unresolved-type disable <files>`,
fix in the code what is real, and add the rest to the list by its narrowest wording.
