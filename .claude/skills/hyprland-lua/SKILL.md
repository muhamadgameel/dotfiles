---
name: hyprland-lua
description: Working on the Hyprland Lua config in hypr/ - finding the real hl.* API in the stub file, probing argument names and live state with hyprctl eval, adding keybinds with descriptions and regenerating the README table, window and layer rules, hypridle and hyprlock, and testing binds with real key presses from a virtual keyboard. Use it for any change under hypr/.config/hypr/, whenever a dispatcher's arguments are not known for certain, and before pressing or simulating keys or pointer input on the live session.
---

# The Hyprland Lua config

`~/.config/hypr` is a symlink into `hypr/.config/hypr/`, so saving a file reloads
Hyprland. `hyprland.lua` requires each `settings/*.lua`, and an error in one module
aborts only that module.

## Find the API, do not recall it

`/usr/share/hypr/stubs/hl.meta.lua` lists every function, config option, event name and
bind option of the installed version. Read it before writing: `hyprland.conf` syntax
from memory is wrong here. (`hypridle.conf` and `hyprlock.conf` do use the older
syntax.)

The stub types every dispatcher as `fun(...)`, so argument names are not in it. Take
them from the wiki, from the error strings in the binary
(`strings "$(command -v Hyprland)" | grep 'hl.dsp.window'`), or by probing. Already
probed on 0.56.2:

- `window.float` and `window.pin` take `action = "enable" | "disable" | "toggle"`.
  `"set"` and `"unset"` are not errors there; they silently toggle.
- `window.fullscreen_state({ internal, client })` sets exactly what is passed.
- `window.resize({ x, y })` and `window.move({ x, y })` are absolute; add
  `relative = true` for a step.
- A dispatcher takes a selector, `{ …, window = "class:foo" }` or `"address:0x…"`.
  `hl.get_window("class:foo")` reads one window; `hl.get_windows({ class = "foo" })`
  compares the class exactly.
- A rule's `move` is a string of expressions (`"monitor_w-642 monitor_h-362"`). In a
  rule that also sets `size`, `window_w` and `window_h` are the window's original size.
- A rule's pattern must match the whole name, class, title or namespace (RE2's full
  match): `^quickshell-` matches only `quickshell-` itself, so write
  `^quickshell-.*`. A pattern that matches nothing raises no error.
- `release = true` is a bind option. A modifier's state can change between a press and
  its release, so a hold-to-act pair belongs on a key without modifiers.
- A release bind on a modifier (`"Alt_L"`) is unreliable: it does not run after
  another bind took a key while the modifier was held, unless it has
  `transparent = true`, and never while another key is still down. A release bind in
  a submap is matched against the submap at the key's press. For "the modifier was let
  go", use the key event below.
- `hl.bind` returns the bind: `set_enabled(false)` parks it, `remove()` deletes it.
- `hl.dispatch(hl.dsp.event("text"))` reaches the shell as the raw event `custom` with
  `text` as its data, spaces included.
- While a layer surface with exclusive keyboard focus is mapped, Hyprland refuses to
  focus a window.
- `hl.on("input.keyboard.key", fn)` hands `fn` a key code, a time in ms and a state
  (1 down, 0 up) for every keyboard device. It runs before binds and before the app
  gets the key, and the code is the evdev code plus 8 (left Alt 64, right Alt 108).
- `hl.dsp.exec_cmd` hands its string to a shell whole: a script of several lines works.
- A workspace's layout is a rule: `hl.workspace_rule({ workspace = "10", layout = "scrolling" })`.
  Added through `eval` it re-tiles a workspace that already has windows, and
  `workspace.tiled_layout` reads it. A layout message another layout owns is an error
  (`togglesplit` on scrolling: "no such layoutmsg for scrolling").
- `hl.dispatch(x)` runs a dispatcher object or a function, also from `hyprctl eval`. A
  dispatcher object is a plain value: the one handed to `hl.bind` can be kept in a
  table and dispatched again and again. `hl.dsp.global` dispatched this way sends a
  press each time, with no release, and the shell acts on every one.

## Probe the live compositor

`hyprctl eval '<lua>'` runs in the config's own Lua state and prints only `ok`. To read
a value, write it to a file:

```bash
hyprctl eval "local f = io.open('$SCRATCH/out.txt', 'w'); f:write(tostring(hl.get_active_window().class)); f:close()"
```

- The config's modules are visible there (`package.loaded["settings.theme"]`).
- A reload, by `hyprctl reload` or by saving any config file, starts from a fresh Lua
  state. Everything added through `eval` is gone after it: binds, rules, event
  handlers, globals. That makes `eval` the place to try a rule or a bind first.
- Without Lua: `hyprctl getoption <section:name>`, `hyprctl binds -j`,
  `hyprctl clients -j`, `hyprctl devices -j`, `hyprctl getprop class:foo no_dim`.
- A real window that never shows: start it with a rule of its own,
  `hyprctl eval "hl.dispatch(hl.dsp.exec_cmd([[<command>]], { workspace = 'special:qsprobe silent' }))"`.
  It takes no focus, the config's own rules still apply to it, and nothing is left to
  undo. Read it in `hyprctl clients -j` and close it by its address:
  `hl.dispatch(hl.dsp.window.close({ window = "address:0x…" }))`. Do not
  `pkill -f <pattern>`: the pattern matches the shell that runs it.
- A key for a window that has no focus, such as a hidden one:
  `hl.dispatch(hl.dsp.send_shortcut({ mods = "SHIFT", key = "Return", window = "address:0x…" }))`,
  with `mods = ""` for none. The app gets a real key event, so a program in a hidden
  terminal can log the bytes a key produces.
- To see whether a rule added through `eval` is still in force, give it
  `tag = "+qsprobe"`: the tag shows in `tags` in `hyprctl clients -j`.
- A terminal's rows and columns are wrong for the first half second, before the rule's
  size has reached it: `sh -c 'sleep 0.6; stty size > <file>'`.
- Hyprland floats a fixed-size window by itself. Read `floating`, `size` and `at` of a
  hidden probe window before proposing a float rule.

## After an edit

```bash
hyprctl configerrors     # must print nothing
stylua --check --allow-hidden --search-parent-directories hypr/.config/hypr/settings/keybinds.lua
```

Tabs, per `.editorconfig`. Without `--allow-hidden` stylua skips `.config` and checks
no file.

Save config files one at a time. Three files copied in the same instant once left the
session with no workspace rules and no config error: `hyprctl workspacerules -j` printed
`[]`, and every single-window workspace got gaps. After changing several files, run
`hyprctl reload` and read that list.

## Keybinds and the session

- Every bind has a `description`. The command palette (SUPER+P) and the table in
  `hypr/README.md` are built from them; regenerate the table with the command printed
  under it. In `settings/keybinds.lua` the local `bind()` makes a bind and lists it in
  the palette; `hl.bind` makes one that is not listed.
- Check a change to `settings/keybinds.lua` outside Hyprland first:
  `XDG_RUNTIME_DIR=<scratch> lua .claude/skills/hyprland-lua/scripts/bindcheck.lua <file>`
  prints every `hl.bind` call, so a `diff` of the output for two versions shows which
  binds a change touched, and it fails when a palette line would run another entry's
  action. Live, compare `hyprctl binds -j` from before and after the save.
- `fuzzel -d --index` prints the picked line's place in its input, counted from 0, also
  while the list is filtered. `--search=<text> --auto-select` picks without a key when
  one line matches, which tests a menu's command without the owner's hands.
- SUPER+letter starts an app. SUPER+SHIFT+letter opens a shell panel or flips a shell
  toggle through `hl.dsp.global("quickshell:<name>")`, where `<name>` is a key of
  `shortcuts` in `quickshell/.config/quickshell/modules/ipc/Shortcuts.qml`. Find free
  keys in `hyprctl binds -j`, not by eye.
- A bind that can end the session carries three modifiers.
- Session variables go in `uwsm/.config/uwsm/env`, not `hl.env()`. Daemons are systemd
  user units, not autostart entries.
- Locking goes through `loginctl lock-session`. hypridle's `lock_cmd` is the one place
  that starts hyprlock, after closing the shell's open panel and resetting the layout,
  and hypridle reads its config only at start (`systemctl --user restart hypridle`).
  A `lock_cmd` that fails to parse or run leaves the screen unlocked, so try a new one
  without locking: run it under `/bin/sh -c` with stand-ins for its programs first on
  PATH, then give the same text to a second `hypridle -v -c <scratch conf>` as the
  `on-timeout` of a `listener` with `timeout = 1` and `ignore_inhibit = true`, under
  `dbus-run-session` and the same PATH, and stop it once the stand-ins were called.
- A game is known by its window class: `games` in `settings/rules.lua` and
  `_gameClass` in `quickshell/.config/quickshell/services/GameMode.qml` hold the same
  pattern.

## Real key presses without the owner's hands

`.claude/skills/hyprland-lua/scripts/vkbd.py` creates a virtual keyboard through
`/dev/uinput` (writable here through an ACL) and presses real keys:

```bash
python3 .claude/skills/hyprland-lua/scripts/vkbd.py SUPER+F2
python3 .claude/skills/hyprland-lua/scripts/vkbd.py 240 400    # hold an inert key for 400 ms
```

- Never press the power key (116). logind treats every keyboard as a power switch, the
  virtual one included, and a five-second hold powers the laptop off.
- A key that no bind takes goes to whichever window has focus. Press only what is
  bound, or key 240, which types nothing. Read `hyprctl activewindow` before a key an
  app could act on.
- A second Hyprland in a window gets no keys this way, and `hl.dsp.send_shortcut` to its
  window does not run its binds. Have its config wrap `hl.bind` before
  `require("settings.keybinds")` so each action is kept by its keys, and run one with
  `hyprctl -i <instance> eval 'hl.dispatch(BINDS["SUPER + J"])'`.
- For a sequence, or two keyboards at once, import `Kbd` from the script. A new device
  needs about two seconds before Hyprland sees it.
- Pointer and touchpad input is harder. Position with `hl.dsp.cursor.move`, never with
  relative moves, which acceleration distorts; then move 3 px away and back, because
  Hyprland re-checks pointer focus only when the whole-pixel position changes. Inject
  nothing unless the target itself reports hover, and ask the owner first to keep
  their hands off for those seconds: a block appearing under their pointer makes them
  move it.
- Hyprland acts on a touchpad gesture without taking it from the app underneath, also
  with a modifier held. `direction = "pinchout"` fires when the fingers move together.
