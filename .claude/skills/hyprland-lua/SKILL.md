---
name: hyprland-lua
description: Working on the Hyprland Lua config in hypr/ - finding the real hl.* API in the stub file, probing argument names and live state with hyprctl eval, adding keybinds with descriptions and regenerating the README table, window, layer and workspace rules, game rules and the fullscreen fast paths, hypridle and hyprlock, a hidden output or window to test on, and real key presses from a virtual keyboard. Use it for any change under hypr/.config/hypr/ or uwsm/, whenever a dispatcher's arguments are not known for certain, and before pressing or simulating keys or pointer input on the live session.
---

# The Hyprland Lua config

`~/.config/hypr` is a symlink into `hypr/.config/hypr/`, so saving a file reloads
Hyprland. `hyprland.lua` requires each `settings/*.lua`, and an error in one module
aborts only that module.

## Find the API, do not recall it

`/usr/share/hypr/stubs/hl.meta.lua` lists every function, config option, event name and
bind option of the installed version. Read it before writing: `hyprland.conf` syntax from
memory is wrong here, and `hyprctl keyword` no longer exists. (`hypridle.conf` and
`hyprlock.conf` do use the older syntax.) `hyprctl descriptions -j` gives each option's
meaning, default and current value.

The stub types every dispatcher as `fun(...)`, so argument names are not in it. Take them
from the wiki or by probing. Checked on 0.57.2:

- `window.float` and `window.pin` take `action = "enable" | "disable" | "toggle"`. `"set"`
  and `"unset"` are not errors; they silently toggle.
- `window.resize({ x, y })` and `window.move({ x, y })` are absolute; add
  `relative = true` for a step.
- `window.fullscreen_state({ internal, client })` sets exactly what is passed.
- A dispatcher takes a selector, `window = "class:foo"` or `"address:0x…"`.
  `hl.get_window("class:foo")` reads one window; `hl.get_windows({ class = "foo" })`
  compares the class exactly.
- `hl.dispatch(x)` runs a dispatcher object or a function. A dispatcher object is a plain
  value that can be kept in a table and dispatched again and again.
- `hl.dsp.exec_cmd` hands its string to a shell whole, so a script of several lines works.
- `hl.dispatch(hl.dsp.event("text"))` reaches the shell as the raw event `custom`.

**Rules**

- A pattern must match the whole class, title or namespace: `^quickshell-` matches only
  `quickshell-` itself, so write `^quickshell-.*`. `negative:` in front turns it round. A
  pattern that matches nothing raises no error.
- An unknown field is an error, but any value is accepted: prove a new value on a hidden
  window.
- `move` is a string of expressions (`"monitor_w-642 monitor_h-362"`). In a rule that also
  sets `size`, `window_w` and `window_h` are the window's original size.
- A workspace's layout is a rule:
  `hl.workspace_rule({ workspace = "10", layout = "scrolling" })`. A layout message that
  another layout owns is an error.
- Hyprland floats a fixed-size window by itself. Read `floating`, `size` and `at` of a
  hidden window before proposing a float rule.

**Binds and events**

- `hl.bind` returns the bind: `set_enabled(false)` parks it, `remove()` deletes it.
- A release bind on a modifier (`"Alt_L"`) is unreliable. For "the modifier was let go" use
  `hl.on("input.keyboard.key", fn)`, which gets a key code, a time in ms and a state (1
  down, 0 up) before binds run. The code is the evdev code plus 8: left Alt is 64.
- A bind's modifier can change between press and release, so a hold-to-act pair belongs on
  a key without modifiers.
- A gesture's `action` is a built-in name or a function; wrap a dispatcher in one. Hyprland
  acts on a touchpad gesture without taking it from the app underneath.
  `direction = "pinchout"` fires when the fingers move together.
- While a layer surface with exclusive keyboard focus is mapped, Hyprland refuses to focus
  a window.

## Probe the live compositor

`hyprctl eval '<lua>'` runs in the config's own Lua state and prints `ok` or the error. To
read a value, write it to a file:

```bash
hyprctl eval "local f = io.open('$SCRATCH/out.txt', 'w'); f:write(tostring(hl.get_active_window().class)); f:close()"
```

- Everything added through `eval` is gone after a reload, by `hyprctl reload` or by saving
  a config file. That makes it the place to try a rule or a bind first.
- Without Lua: `hyprctl getoption`, `binds -j`, `clients -j`, `monitors -j`,
  `workspacerules -j`, and `getprop class:foo no_dim` for what a rule set.

**A window nobody sees.** It takes no focus and leaves nothing to undo:

```bash
hyprctl eval "hl.dispatch(hl.dsp.exec_cmd([[alacritty --class qsprobe]], { workspace = 'special:qsprobe silent' }))"
hyprctl clients -j | jq '.[] | select(.class == "qsprobe") | {address, floating, size, tags}'
hyprctl eval "hl.dispatch(hl.dsp.window.close({ window = 'address:0x…' }))"
```

- The config's own rules apply to it, so `--class steam_app_99999` tests the game rules.
  A `tag = "+qsprobe"` on a rule shows in `tags` whether it matched; never put one on a
  rule that also matches the owner's windows, where the tag stays.
- A key for it: `hl.dispatch(hl.dsp.send_shortcut({ mods = "SHIFT", key = "Return", window = "address:0x…" }))`,
  with `mods = ""` for none.
- It is never drawn. An app that waits for its first frame, as GTK ones do, needs a hidden
  screen instead, and so does a capture.
- Close it by its address, never with `pkill -f <pattern>`, which also matches the shell
  that runs it.

**A screen nobody sees.** Placed far away, the pointer cannot wander onto it:

```bash
hyprctl eval 'hl.monitor({ output = "hprobe", mode = "2560x1600@60", position = "20000x0", scale = 4 / 3 })'
hyprctl output create headless hprobe
# … send windows to its workspace, capture with `grim -o hprobe out.png` …
hyprctl output remove hprobe && hyprctl reload; rm -f ~/.cache/awww/*/hprobe
```

The live shell draws a bar on it, and it takes the first free workspace number while it
exists. Without the `rm`, awww-daemon draws its last wallpaper there the next time and never
frees it, 33 MB each time. `Hyprland --verify-config -c <file>` checks a whole config
without starting it, with `XDG_RUNTIME_DIR` set to a scratch directory.

**A pointer and a keyboard nobody owns.** slurp, drag and drop, hovering a real window and
pressing a bind need them, and the owner has only one of each. `scripts/nested` starts a
second Hyprland on a hidden screen, with its own pointer, keyboard, clipboard and session
bus, and ends all of it:

```python
nested = SourceFileLoader("nested", ".claude/skills/hyprland-lua/scripts/nested").load_module()
with nested.Nested() as n:
    n.start("slurp -d > geometry"); time.sleep(.6); n.drag((400, 300), (1100, 760)); n.shot("out.png")
```

- `n.env` is its environment: a shell under test starts with it, and `n.sh("hyprctl …")`
  and `grim` act on it alone.
- It has none of the owner's binds. To try them, `n.sh` a `hyprctl eval` that puts
  `hypr/.config/hypr/?.lua` on `package.path` and runs `dofile` on the keybinds file; then
  `n.press("SUPER+SHIFT+c")`.
- There is no portal in it, and Qt apps pass dropped files through one: read a dropped
  address in a GTK window.
- `gio trash` refuses files under `/tmp` and `/run`. Use a folder in `/var/tmp`, with
  `XDG_DATA_HOME` beside it so that nothing lands in the owner's trash.

## After an edit

```bash
hyprctl configerrors     # must print nothing
hyprctl deprecated-config
stylua --check --allow-hidden --search-parent-directories hypr/.config/hypr/settings/keybinds.lua
```

Tabs, per `.editorconfig`. Without `--allow-hidden` stylua skips `.config` and checks no
file.

Save config files one at a time. Several written in the same instant can leave the session
with no workspace rules and no error: after changing more than one, run `hyprctl reload`
and see that `hyprctl workspacerules -j` is not empty.

## Keybinds and the session

- Every bind has a `description`. The launcher's commands (SUPER+D) and the table in
  `hypr/README.md` are built from them; regenerate the table with the command printed under
  it. In `settings/keybinds.lua` the local `bind()` also lists the bind in the palette;
  `hl.bind` does not.
- Check a change to that file outside Hyprland first:
  `XDG_RUNTIME_DIR=<scratch> lua .claude/skills/hyprland-lua/scripts/bindcheck.lua <file>`
  prints every `hl.bind` call, so a `diff` of two versions shows what a change touched, and
  it fails when a palette line would run another entry's action. Under the Lua config
  `hyprctl binds -j` shows no command.
- SUPER is for apps and windows, Print for captures, Escape for lock and power.
  SUPER+SHIFT+letter opens a shell panel through
  `hl.dsp.global("quickshell:<name>")`, where `<name>` is a key of `shortcuts` in
  `quickshell/.config/quickshell/modules/ipc/Shortcuts.qml`. What can end the session sits
  behind the power menu, on three modifiers. Find free keys in `hyprctl binds -j`, not by
  eye.
- Session variables go in `uwsm/.config/uwsm/env`, not `hl.env()`, and take effect at the
  next login. Daemons are systemd user units, not autostart entries.

**Locking** goes through `loginctl lock-session`. hypridle's `lock_cmd` is the one place
that starts hyprlock, and hypridle reads its config only at start
(`systemctl --user restart hypridle`). Its times come from the `hypridle-times.conf` the
shell writes: without that file the defaults hold, but one with an unclosed `{` leaves
hypridle running with no rules, so nothing locks. After a change to either, look for
"Registered timeout rule" in `journalctl --user -u hypridle`. A `lock_cmd` that fails
leaves the screen unlocked, so try a new one without locking:

1. Run it under `/bin/sh -c` with stand-ins for its programs first on PATH.
2. Give the same text to a second `hypridle -v -c <scratch conf>` as the `on-timeout` of a
   `listener` with `timeout = 1` and `ignore_inhibit = true`, under `dbus-run-session` and
   the same PATH. Stop it once the stand-ins were called.

`pkill -USR1 hyprlock` unlocks without a password but counts as a failed login; ten lock
the account for two minutes. Run a test's hyprlock under
`bwrap --dev-bind / / --tmpfs /run/faillock`.

## Games and speed

- A game is known by its window class: `games` in `settings/rules.lua` and `_gameClass` in
  `quickshell/.config/quickshell/services/GameMode.qml` hold the same pattern.
- `hyprctl monitors -j` says whether a fullscreen game gets the fast paths, and what blocks
  them: `directScanoutTo` / `directScanoutBlockedBy`, `activelyTearing` /
  `tearingBlockedBy`, `solitary` / `solitaryBlockedBy`. Read them from a background watcher
  while the game is in front: once the owner switches away, every path reads blocked.
- A window's `content` reaches a game only when it starts.
- What an effect or an animation costs: `scripts/frametime` times every frame a hidden
  Hyprland draws, for the processor and for the card, at 240 a second. It draws 1920×1155,
  just over half the pixels of the real screen. Nothing is drawn while nothing changes, so an
  effect costs only during a change; count the frames of an animation too, since a spring
  goes on drawing long after the window seems to have arrived.
- A blurred layer that has only the wallpaper behind it gets `xray = true` in its rule: the
  blur is then the one already kept for tiled windows. Without it, each frame of the bar
  cost four times as much.

## Real key presses without the owner's hands

`.claude/skills/hyprland-lua/scripts/vkbd.py` creates a virtual keyboard through
`/dev/uinput` and presses real keys:

```bash
python3 .claude/skills/hyprland-lua/scripts/vkbd.py SUPER+F2
python3 .claude/skills/hyprland-lua/scripts/vkbd.py 240 400    # hold an inert key for 400 ms
```

- **Never press the power key (116).** logind treats every keyboard as a power switch, and
  a five-second hold powers the laptop off.
- **A key that no bind takes goes to whichever window has focus.** Press only what is
  bound, or key 240, which types nothing, and read `hyprctl activewindow` first.
- For a sequence, or two keyboards at once, import `Kbd` from the script. A new device
  needs about two seconds before Hyprland sees it.
- **Pointer input needs the owner's word first:** ask them to keep their hands off for
  those seconds. Position with `hl.dsp.cursor.move`, never with relative moves, which
  acceleration distorts; then move 3 px away and back, because Hyprland re-checks pointer
  focus only when the whole-pixel position changes. Inject nothing unless the target
  itself reports hover.
