---
name: quickshell-dev
description: How to change the Quickshell desktop shell in this repo (quickshell/) without breaking the live desktop - where a service, bar widget, panel, setting, shortcut or IPC function goes, which shared component to reuse, the speed, memory and security rules, trying a change in a throwaway offscreen instance and rendering it to a PNG, formatting with qs-fmt, and confirming that the live shell really reloaded. Use it for any edit to a QML file under quickshell/, when a change "does not show up", before describing how something will look, and before restarting the shell.
---

# Changing the Quickshell shell

`~/.config/quickshell` is a symlink into `quickshell/.config/quickshell/`, so saving a
QML file changes the running bar at once. Paths below are under that directory unless
they start with `.claude/`.

The loop for every change:

1. Try it in a rig, a throwaway copy of the shell, and render it.
2. `qs-fmt --strict <file> && cp <file>` to the live path. New files first, then
   `qmldir`, then the files that name them, each step chained with `&&`.
3. Confirm the reload with `qs-reloaded`.
4. Say what to click and what to look for. The owner reviews by clicking, so a step is
   one small change. For anything that looks different, send them the old and the new side
   by side: `.claude/skills/quickshell-dev/scripts/gallery <scratch>/pics [name ...]`
   pictures the panels, the bar and the pop-ups, last commit against working tree (or
   `--new <rig>/cfg` before it is live), with made-up data and nothing real behind them.

Read when needed:

- [references/rig.md](references/rig.md): stand-ins for programs, buses, hardware and
  media players, real panel windows on a hidden output, pointer input, the login screen.
- [references/traps.md](references/traps.md): what QML, Quickshell and this shell do that
  the code does not show, and what to do when a reload fails. Read it before writing a
  service, an animation, a list or anything that has to survive a reload.

## Where a new thing goes

| Adding | Touch |
|---|---|
| A system concern (state, a program to run) | One singleton `services/<Name>.qml` and a line in `services/qmldir`. Services import `core/` and `config/`, never `components/` or `modules/`. Run one-shot programs through `core/Command.qml` (`onDone: (code, out, err) =>`; code -1 means it could not start). |
| A bar widget | `modules/bar/widgets/<Name>.qml`, on `BarButton` if it is a button, its place on an island in `modules/bar/Bar.qml` (one that comes and goes is hidden with `shown`, not `visible`, and stands left of those that stay), a `barShow<Name>` flag in `config/Config.qml` and a row in `widgets` in `modules/panels/BarWidgetGrid.qml`. |
| A panel | `modules/panels/<Name>Panel.qml` on `components/Page`, and its id with that file name in `files` in `services/Panels.qml`. If a bar widget opens it, the widget goes in `place()` in `modules/bar/Bar.qml`, so that the panel grows out of it. One that is always a page of another, as Wi-Fi is of Control, goes in `pageOf` in `services/Panels.qml` too. |
| A setting | `config/Config.qml`: `readonly property … : Settings.get("key", default)`. Save it with `Config.Settings.set("key", value)`, which refuses a name `Config.qml` does not declare and a value of another type than the default: a misspelt name only shows as a warning in the log. If the owner should change it, give it a line in `entries` in `modules/panels/SettingsPanel.qml`: a switch or a few choices need nothing more. `~/.local/state/quickshell/settings.json` holds only the values that differ from their default. |
| A key | A name in `shortcuts` in `modules/ipc/Shortcuts.qml`; the bind is in Hyprland (the hyprland-lua skill). |
| A `qs ipc` function | `modules/ipc/Ipc.qml`. Return a string that says what happened. |
| An icon | A name in `core/Icons.qml`, read with `Core.Icons.get(name)`. Glyphs are private-use characters that tools drop silently: check the code point after writing one. |

Only `core/`, `config/`, `services/` and `modules/ipc/` have a `qmldir`: the lint cannot
follow a singleton without one. A new file anywhere else is found by itself, if the bar or
`shell.qml` imports its folder: Quickshell lists only the folders it meets at its start.

Then the docs: the IPC examples and the shortcut count in `quickshell/README.md`, and the
keybind table in `hypr/README.md`.

## Reuse before writing

Look in `components/` first; each file opens with what it is for.

- **Frames:** `Page` (what a panel is made of: header, pinned part, scrolling body,
  footer; `modules/panels/PanelFrame.qml` is the window around it), `Card`,
  `Elevation` (a shadow with no texture; never put `layer.enabled` on a big surface).
- **Controls:** `Button`, `Tile`, `Toggle`, `Segmented`, `Slider`, `BarSlider`,
  `TextField`, `QuickToggle`, `SmallToggle`, `SeekBar`, `ForgetButton`, `WheelSteps`,
  `FocusRing`. What can't be undone asks first, with `Core.Confirm`: a bouncing key or a
  double-click must not answer it.
- **Rows and lists:** `SectionLabel`, `HoverRow`, `FoldRow`, `FormRow`, `AnimatedColumn`,
  `ScrollArea`.
- **States:** `EmptyState`, `Spinner`, `StatusBanner`, `StatusDot`, `Badge`,
  `ProgressRow`, `Sparkline`.
- **Basics:** `Text` (always plain text), `Icon`, `RoundedImage`, `AnimFast`,
  `AnimNormal`.

Sizes, colours and durations come from `Core.Style` and `Core.Theme`, never as literals;
a length with no token goes through `Core.Style.px()`, which applies the UI scale. Round ends go through `Core.Style.pill()`, so that they follow the corner setting. The
second place that needs the same markup is when it becomes a component.

Every control works from the keyboard too: Tab reaches it, `FocusRing` shows it, and
Enter or Space does what a click does. `Button`, `Toggle` and a `Card` with
`interactive: true` do all of that, and a `Slider` moves by its `step` with the arrows, so
build on those and not on a bare `Rectangle` with a `TapHandler`. What a control shows on
hover, it shows while it has the focus.

## Speed and memory

The bar and its services live as long as the session; a panel exists only while it is
open. So what counts is what the bar holds, and what keeps running after a panel closes.

- **Listen before polling.** Prefer a D-Bus property, `Hyprland`'s events, or one
  long-running program read with `SplitParser`. A timer that spawns a program every tick
  is the last resort. What only one panel shows goes in a plain object that the panel
  makes, as `SystemDetails` is for the system monitor: it starts and ends with the panel
  and leaves nothing stale behind.
- **A `/proc` or `/sys` file read on a timer** goes through `Services.SystemStats.read()`,
  one wake-up a file. A plain `FileView` hands each read to a thread, which takes five, and
  so does `blockAllReads` without `preload: false`. A file that asks the hardware, such as
  the battery's `uevent`, can take 60 ms: read that one with a `FileView`.
- **An animation that is running redraws its window at 240 Hz.** Bind an endless one to
  being visible, and prefer a state change over a loop in the bar.
- **Build late.** Tabs, pages and pop-ups go in a `Loader` or `LazyLoader` with `active`
  bound to being shown. A list that can grow long is a `ListView` or `GridView`, which
  builds only the visible rows; a `Repeater` builds all of them.
- **Images** set `sourceSize` to what is drawn and `asynchronous: true`. Without it a
  4K wallpaper thumbnail holds the whole decoded picture.
- **Windows** are as small as what they show. A window's buffers cost its full size,
  transparent parts included: a full-screen one is about 16 MB per buffer here.
- **Keep bindings cheap.** One that reads a whole list runs again whenever any row
  changes.

Measure before and after, on the live shell or on two rigs, and give the numbers. Say
"not measured" for anything else.

```bash
.claude/skills/zsh-nvim-testing/scripts/measure.py shell                                      # the live one, 10 s
.claude/skills/zsh-nvim-testing/scripts/measure.py shell --pid "$(cat <scratch>/rig/pid)"   # a rig
```

It prints memory, CPU and wake-ups a second. Read the quietest and the median second: an
idle shell makes 10 to 20, and one workspace switch adds 300 to 500 while the bar
animates. An empty shell takes 33 MB. Compare memory between two shells of the same age that
opened the same panels: a long-lived one holds freed memory. And start them one at a time,
with a picture in both bars, such as an app icon beside the title: the first picture a
shell draws takes 13 MB in the graphics driver, and so do windows that others push around.

## Security

Window titles, notifications, network and device names, track titles, artwork addresses,
clipboard entries and web answers are all written by someone else.

- **Show it as plain text.** `components/Text.qml` does; a raw `Text` needs
  `textFormat: Text.PlainText`, or markup in a title is rendered, `<img>` included.
- **Never build a command out of it.** Pass an argument list. Where a shell is needed,
  the script is a constant and the text goes in as `"$1"`:
  `["sh", "-c", 'cliphist decode "$1" | wl-copy', "clip", id]`.
- **Put `--` before it** when it is an argument: text that starts with a dash is read as
  an option.
- **Check an address before loading it.** An `Image` fetches whatever its `source` says;
  let through only the schemes the feature needs.
- **No secret in an argument, a log line or the settings file.** Any program can read
  another one's command line. Use a native API or the program's standard input.

## Try it in a rig

`.claude/skills/quickshell-dev/scripts/qsrig` runs a second shell on a copy of the config,
offscreen: no bar, nothing on the screen, its own state directory.

```bash
qsrig new   <scratch>/rig                               # the copy, a probe shell.qml, an empty Scene.qml
qsrig start <scratch>/rig
qsrig call  <scratch>/rig js 'Services.Time.timeShort'  # any one expression
qsrig call  <scratch>/rig grab <scratch>/out.png        # Scene.qml at three times its size
qsrig stop  <scratch>/rig
```

- Edit files in `<rig>/cfg/`; it reloads by itself. Put what you want to look at in
  `cfg/Scene.qml`, then Read the PNG. `grab` answers before the file is written: wait a
  second. Describe a visible effect only after rendering it.
- To compare, build two rigs, today's code and the change, and make the same calls on
  both.
- A service starts on first use and its first answer is often empty: call, wait two
  seconds, call again.
- **A rig is only as harmless as the services it touches.** `Notification` claims the
  session's notification name, `Wallpaper` and `NightLight` change the real screen, and
  others run `hyprctl`, `brightnessctl` or `systemctl`. Replace those with stand-ins
  before anything reads them, and never click a real bar widget against its real
  service ([references/rig.md](references/rig.md)).
- After a rename, a move or a removal, compile every file, panels included. Nothing shows
  on the screen: `QSRIG_PLATFORM=wayland qsrig start <rig>`, then `qsrig load <rig>`.
- The bar, panels, pop-ups and OSD do not load offscreen, because they are
  `PanelWindow`s. A panel is a `Page`, which is an ordinary item: put it in `Scene.qml`.
  For the frame or another window, take over `windowless()` from `scripts/gallery`, which
  turns a `PanelWindow` into an item in the copy.

## Format and lint

```bash
quickshell/.config/quickshell/qs-fmt -w services/Audio.qml         # format in place
quickshell/.config/quickshell/qs-fmt --strict services/Audio.qml   # must exit 0
```

It takes paths inside the shell's directory, or inside a rig's `cfg/`, which carries the
same `.qmlformat.ini`. `./setup.sh lint` runs `--strict` on everything.

- A table that should keep one row per line is a keyed object,
  `({ name: [a, () => b()] })`, as in `modules/ipc/Shortcuts.qml`. The formatter joins an
  array of arrays into one line and splits object rows over several.
- **qmlformat breaks two kinds of modern JavaScript:** it drops the `=` of a default
  parameter (`(a, b = 1) =>`) and cannot read `??=`. Write both the long way.
- **The lint misses names passed as strings:** `icon: "bell"`, a setting's key, a panel's
  id. Grep for the literal before removing one.
- **A clean lint does not prove a file was checked.** On some files, `services/Privacy.qml`
  and `Media.qml` among them, qmllint gives up and reports no wrong name at all. Before
  trusting it for a rename or a removal, plant a wrong name in a rig's copy and see it
  reported.

## Confirm the live reload

```bash
.claude/skills/quickshell-dev/scripts/qs-reloaded quickshell/.config/quickshell/services
```

The argument is the edited file's directory. It prints what the shell logged in the last
30 seconds and exits 0 only when the last reload says `Configuration Loaded`. Run it two
seconds after the write, and compare the reload's time with the file's: right after a
write it can still show the previous one.

- **Nothing logged:** the watcher can miss a file replaced by rename (the Edit tool,
  `sed -i`, git). The script nudges it. `touch` on the file does nothing.
- **A closed panel, a new service and a `qmldir` are not watched.** A closed panel opens
  with the copy read at the last reload, so write panels before a watched file. When none
  of the changed files is watched, force a reload
  ([references/traps.md](references/traps.md#reloads)).
- **`Failed to load configuration`:** the old config keeps running and the cause is on
  the next line. Fix the file; [references/traps.md](references/traps.md#reloads) has the
  stubborn cases.
- **After many files at once,** `systemctl --user restart quickshell`, never `pkill qs`,
  which leaves its children behind. A restart clears the notification list and Stay
  Awake: look for "Stay Awake is on" in `systemd-inhibit --list` first, and turn it back
  on with `qs ipc call idle toggle`.
- To see whether the shell answers, use `qs ipc show`, never a call that changes
  something.
