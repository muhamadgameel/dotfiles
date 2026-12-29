# Quickshell

The desktop shell: the bar, the panels, the OSD, notifications and the
tooltip, written in QML for Quickshell 0.3.2. It runs as a systemd user unit.
Hyprland reaches it through global shortcuts, and scripts through `qs ipc`.

## Layout

| Path | Holds |
|---|---|
| `shell.qml` | The entry point: the bar (one window per screen, which owns the panels), the OSD, the notification popups, the window switcher, the password prompt, the shared tooltip, and the IPC and shortcut surfaces. |
| `config/` | `Config.qml` declares every setting with its default inline; `Settings.qml` is the JSON file behind it. |
| `core/` | Singletons that don't touch the system: the active theme and its palettes, design tokens (`Style`), icons, logging and helpers. Also `Command`, which the services run one-shot programs through. |
| `services/` | One singleton per system concern: audio, sounds, network, Bluetooth, brightness, the battery and its charge limit, display, media, notifications, night light, wallpaper, weather, updates, the keyboard layout, theme sync, the lock screen, game mode, idle, privacy, power, recording, reminders, screenshots and system stats. Two are not singletons: the System panel makes a `SystemDetails` while it is open, and `Audio` has an `AudioDevice` for the output and one for the microphone. |
| `services/scripts/` | The awk programs behind the System panel's app and dev server lists, the Python one behind the launcher's emoji, and the shell script that finds its files. |
| `components/` | Reusable controls: buttons, toggles, sliders, cards and the page every panel is made of. |
| `modules/bar/` | `BarWindow`, the three islands of the bar and their widgets. |
| `modules/panels/` | The panels, the frame they open in, and five with a window of their own: the launcher, the settings, the capture bar, the workspace overview, and the power menu, a row in the middle of the screen with one key per action. |
| `modules/popups/` | The OSD for fullscreen windows, the notification popups, the tooltip window, and the row of window previews for ALT+Tab, which Hyprland drives through a `switcher` event. |
| `modules/ipc/` | The `qs ipc` targets and the Hyprland global shortcuts. |
| `qs-fmt` | Formatting, parse checks and lint; see [qs-fmt](#qs-fmt). |
| `../systemd/user/quickshell.service` | The unit; see [Running it](#running-it). |

The network service has two backends, Quickshell.Networking ("native") and
nmcli. Native is the default: it talks to NetworkManager over D-Bus, so a
Wi-Fi password never stands on a command line, as it does with nmcli.
`qs ipc call network backend nmcli` switches to
`services/network/NmcliBackend.qml`, the fallback until native has run for a
while. What held native back is dealt with in Quickshell 0.3.2:

- It follows a NetworkManager restart.
- The crash in upstream issue #1021 took a path that 0.3.2 no longer takes
  while a network is in range. The issue is still open.

Neither backend can join a hidden or an enterprise (802.1X) network for the
first time. Once saved, it connects like any other:
`nmcli --ask device wifi connect <name> hidden yes`, or `nmtui`.

The connection details (IP, gateway, DNS) follow link changes; the panel
asks for them again when its details open, and so does a right click on the
bar's network icon. They come from nmcli with either backend.

When the fallback goes, so do its loader in `services/Network.qml`, the
`networkBackend` setting and its chooser in the Settings panel, and
`qs ipc call network backend`.

## Running it

- `systemctl --user restart quickshell` restarts the shell. Don't use
  `pkill qs`: Quickshell doesn't stop its child processes on SIGTERM, but the
  unit's cgroup does. Before the unit existed, pkill restarts left orphaned
  `nmcli monitor` processes and a `systemd-inhibit` that blocked sleep.
- The unit runs in `session.slice` with the compositor, the slice systemd
  keeps for the session's own parts. Apps live in `app.slice`, so a limit or
  an OOM policy set there never lands on the shell.
- The unit's `MALLOC_CONF` keeps the shell's memory allocator (jemalloc) from
  using huge pages and from making 128 memory pools on a 32-thread CPU. With
  eight panels opened in turn, a test shell held 48 MB instead of 130. Apps the
  shell starts go through `app()` in `core/Utils.qml`, which clears it.
- The unit restarts the shell if it exits with an error, and keeps trying every
  two seconds with no limit. A config that fails to load at start comes up by
  itself once the file is fixed; until then the cause is in the journal, and
  `systemctl --user stop quickshell` ends the retries. Quickshell's
  networking module has a use-after-free (upstream issue #1021) that can crash
  it. Most crashes restart in place instead: Quickshell re-runs
  itself and shows a "Quickshell has crashed" dialog, and systemd never notices.
- Logs: `journalctl --user -u quickshell -f`, or `qs log -f` for the running
  instance's own log. Set `"debugMode": true` in `settings.json` for debug
  lines; it applies without a restart.

## Editing and hot reload

Quickshell reloads the config when a QML file changes. Three things to know:

- **A failed reload keeps the old config running** and shows a "Config reload
  failed" popup at the top left, with the cause and a Close button. It stays
  while the pointer is on it, and `qs ipc` answers "Not ready to accept queries
  yet" until it is gone. A successful reload shows nothing, so after an edit
  check `journalctl --user -u quickshell -n 50` for a fresh
  `Configuration Loaded`, or `Failed to load configuration` with the cause
  underneath.
- **A replaced file can be missed.** Editors and git write a new file and
  rename it over the old one, and Quickshell sometimes loses track of it. If no
  reload shows up, create and delete a file in the same directory:
  `touch dir/.qs-probe && rm dir/.qs-probe`. Touching the edited file itself
  does nothing, because Quickshell compares contents, not timestamps.
- **After many edits at once, restart** with
  `systemctl --user restart quickshell` rather than trusting each reload.

nvim uses qmlls6 for QML, and Code - OSS uses the Qt extension pointed at Qt 6
(see the `editors` package).

## qs-fmt

`./qs-fmt` formats, parse-checks and lints the QML. It takes qmlformat, qmldom
and qmllint from Qt 6's bin directory (`/usr/lib/qt6/bin`), which isn't on
PATH.

```bash
./qs-fmt              # check formatting, parse errors and lint warnings
./qs-fmt -w           # rewrite files in place
./qs-fmt --diff       # check, and print the formatting changes
./qs-fmt --strict     # also fail on lint warnings; ./setup.sh lint runs this
./qs-fmt components   # limit the run to a directory or a file
```

qmllint reports gaps in Quickshell's own type descriptions as warnings
(`PanelWindow` margins, the members of `PopupAnchor` and of the object models,
and a few more); qs-fmt filters those out by their wording. The wording
changes between Qt releases, so after a Qt upgrade the list in
`filter_lint_noise` may need new entries. qmllint 6.12.1 cannot import a module
that has no types of its own, which `Quickshell.Hyprland` is, so qs-fmt lints
against a copy of it with a stub type. A clean run is not proof that a file
was checked: in 17 of the 113 files qmllint gives up on the bindings and would
not report a wrong member name. It exits 0 when clean, 1 when something needs
fixing and 2 when the Qt 6 tools are missing.

## Settings and state

`~/.local/state/quickshell/` holds:

- `settings.json`: every setting changed from its default, such as the theme,
  the wallpaper, night light and which bar widgets show. The shell watches the
  file, so a hand edit applies at once; delete a key to fall back to the
  default in `config/Config.qml`.
- `hyprland-colors.lua` and `hyprlock-colors.conf`: the active theme's colours,
  written by `services/ThemeSync.qml` for Hyprland and hyprlock (see
  [hypr/README.md](../hypr/README.md#theme-colours)).
- `hyprlock-wallpaper.conf`: the wallpaper's path, for the lock screen.
- `hypridle-times.conf`: when the screen dims and locks, for hypridle.
- `alacritty-colors.toml`: the same colours for the terminal. `alacritty.toml`
  imports it, and open terminals recolour on a theme switch.
- `tmux-colors.conf`: the same colours as tmux options. `tmux.conf` reads it, and
  a running tmux is told to read it again at each switch.
- `fzf-colors`: the same colours as fzf options. zsh points
  `FZF_DEFAULT_OPTS_FILE` at it, and fzf reads it each time it starts.
- `theme-name`: the active theme's name. Neovim watches it and switches to
  the matching colour scheme, in every open instance.
- `launches`: how often the launcher started each app and opened each project.

GTK apps and browsers only follow dark or light. The shell sets GTK's colour
scheme, theme and icon theme to match the active theme, at start and on a
switch. GTK 3 apps take their dark look from the `gnome-themes-extra` package.

## Controlling it

`qs ipc show` lists every target and function. A few examples:

```bash
qs ipc call panel toggle media          # media, network, bluetooth, systemstats, notifications,
                                        # calendar, power, screenshot, quicksettings,
                                        # settings, launcher, overview
qs ipc call panel closeNow              # no animation; hypridle calls it before locking
qs ipc call theme set tokyo-night       # catppuccin-mocha, catppuccin-macchiato,
                                        # catppuccin-latte, tokyo-night, tokyo-night-storm,
                                        # gruvbox, nord, everforest, rose-pine, kanagawa
qs ipc call screenshot capture region   # region, window, output or screen;
                                        # `copy` puts it on the clipboard instead
qs ipc call screenshot capture text     # the words in a region, onto the clipboard
qs ipc call recorder toggle region      # or screen; the same call stops it
qs ipc call nightlight toggle
qs ipc call updates status              # packages waiting in pacman and the AUR;
                                        # `check` asks again
qs ipc call weather city <name>         # turn the weather on, for that city
qs ipc call wallpaper shuffle
qs ipc call notifications toggleDnd     # critical ones still pop up
```

Hyprland's SUPER+SHIFT keys go through global shortcuts instead
(`modules/ipc/Shortcuts.qml`; see [hypr/README.md](../hypr/README.md#keybinds)).
`hyprctl globalshortcuts` lists the 16 the shell registers.

Every panel works from the keyboard: Tab goes from one control to the next, Enter
or Space clicks it, the left and right arrows move a bar such as the volume by
5%, and Escape closes the panel.

A panel grows out of the widget it belongs to: the calendar under the clock, and
one without a widget under the quick settings button. What Control, the quick
settings panel, opens takes its place in the same window, and the arrow in its
header or Backspace goes back. Wi-Fi, Bluetooth and Media open there, and on
their own from the bar or with a key, with no arrow then. The first two have
their switch in the header.

Control has a tile for Wi-Fi, Bluetooth, the night light and Do Not Disturb,
where a chevron opens the full panel, and small ones for the microphone, Stay
Awake, Game Mode and Battery Protect, whose tooltips say how each stands. Under
them are the volume, the screen's brightness and, while the night light is on,
its warmth; the power mode; the player; and the day and the battery beside the
settings, screenshot, lock and power buttons.

The notification panel lists what arrived, one stack of cards per app: urgent
ones on top until removed, then New, since the panel was last closed, and
Earlier. New cards wear the colour of their app's icon. Notifications with the
same title share a card, and the edge under a stack names the ones it leaves
out. A notification with actions stays open after its pop-up leaves, so a click
on its card runs its default action, its buttons still work and it shows the
sender's photo; removing the card, with its x, a right click or Delete, closes
it. One without actions is closed when its pop-up leaves. A reload keeps the
list but not the open notifications, and a restart empties it. Do Not Disturb
can end by itself, after an hour or at 07:00; `doNotDisturbUntil` in
`settings.json` holds the end. While an app shares the screen or a window, or a
game runs, only urgent pop-ups show, as under Do Not Disturb, and a share puts
away the ones already there.

The pop-ups are the same cards (`components/NotificationCard.qml`). The ring
around an icon runs down with the time its card has left, and both stand still
under the pointer. A right click puts a card away and leaves it in the panel;
its x takes it out of both, and so does answering it. The ones with no room yet
are named on the edge under the stack.

Chromium sends every site's notifications as its own. A web app from the
`desktop` package goes by its launcher's name and icon instead, and any other
site by its address.

The Bluetooth panel shows the devices you have paired as tiles, also while the
radio is off: a tap on one turns Bluetooth on and connects it. The radio scans
only while the panel's pairing list is open, 30 seconds at a time, and a device
paired from that list is connected as soon as the pairing lands. Forgetting a
device takes a second click.

The network panel says first whether the internet answers. The connection is
a tile that opens its addresses, saved networks in range are tiles that join
on a tap, and everyone else's networks sit in a list. A scan stalls the
connection in use for a moment, so the backends scan once when the panel
opens, and after that only while that list is open or nothing is connected.
Without the scan on opening, a connected NetworkManager remembers little but
the network in use, and the saved ones in range would not show. A network
with a login page gets a button that opens NetworkManager's check address in
the browser.

The media panel is one page for what plays and how loud it is, under the volume
icon. At the top is the player (`modules/panels/PlayerCard.qml`, on Control
too), on its own cover out of focus, with the track, the seek bar and the
transport. What a player cannot do is not shown, so a video page has no next or
previous. Every other player is listed below by what it plays, with its own play
button, and a click on its row moves it into the card. A click on the cover
brings the player's window forward where the app allows it.

Under it every volume is one bar: the output, the microphone and each app. The
bar's icon mutes it, its name sits on it, and it turns amber past 100%. A thin
line along an app's bar follows how loud it is, while the panel is open. Devices
show under their bar when there is more than one, a Bluetooth one with its
battery, and a tap switches. An app that records from a microphone gets a red
bar, and the header names it. A device is called by its description without the
profile, so "Built-in Audio Analog Stereo" reads "Built-in Audio". In the
header, the speaker plays a short tone and the gear opens pavucontrol. While the
panel is open, up and down change the volume, M mutes, Space plays or pauses,
and the left and right arrows seek five seconds.

The password prompt (`modules/popups/PasswordPrompt.qml`) is the session's
polkit agent: it asks when an app needs more rights. polkit takes one agent per
session and Quickshell asks to be it once, when the shell starts: if another
one has the job then, the log says "failed to register", and stopping that one
and restarting the shell hands it over. The prompt names the layout you type in, since a password
in the wrong one is a wrong password, drops what is typed in its first 0.4
seconds, and stays out of screen shares. Cancelling counts as a failed login,
so a click beside it does nothing. While the shell is down nothing asks, and an
app that needs more rights is refused.

The bar is three islands, and between them a click goes to what is underneath.
The left one has the launcher, the workspaces, with a dot for each window up to
three, and the title of the window in front. In the right one, what comes and
goes (the tray, updates, Stay Awake, an app that records) is on the left, so the
icons that are always there keep their place.

The middle one (`modules/bar/CentreIsland.qml`) shows the date and the time, and
gives its place to what matters more. A level that just changed, such as the
volume, the brightness or the keyboard layout, has it for `osdDuration`. A
screen recording has it until it ends, with how long it has run and a stop
button, and the time at its end. Over a fullscreen window, which covers the bar,
a level shows in a pop-up at the bottom.

While a player is open, a round button beside it plays and pauses. With the
pointer on it, the island opens up from its middle until it ends around that
button, and shows the track in the clock's place, with previous and next where
the player has them. It does so for four seconds when the next song starts too,
unless a reminder or a recording has the island. It opens no panel: the player's
place is the media panel.

A reminder (SUPER+R) is a dot there too, with the minutes, hours or days left
in a ring that runs down. Its tooltip names all that are waiting. When one is
due it has the island until the check mark, or its x
in the notification panel, puts it away; in full screen it is a pop-up at the
right as well. An alarm rings with it, for six seconds or until it is put away,
also under Do Not Disturb. `services/Reminders.qml` reads them from systemd,
once a minute while any is waiting.

It is quiet while all is well: the volume, the network and the system monitor
are icons until they have news: a figure past 100% volume, "No internet",
"Offline" or "Sign in", and the reading that crossed its warning level, such as
"CPU 92%". Each tooltip opens with the sentence its panel's header shows
(`verdict` in `services/Network.qml` and `services/SystemStats.qml`), then says
what the other clicks do. While a panel is open the bar shows no tooltips: they
would cover it.

At 15% on battery a message says so, with three beeps, and once until the charger
is back (`services/Battery.qml`). `services/Sounds.qml` plays the sounds of
sound-theme-freedesktop for what else happens: a picture taken, the charger in or
out, a Bluetooth or USB device that comes or goes, the login, and the end of a
long command in a terminal, whose message zsh sends. In that theme the charger
and a device sound the same. Do Not Disturb and a screen recording silence them,
and Settings has a switch for them; a due reminder and the low battery always
sound.

The System panel says how the machine is doing in a sentence, over one figure
per resource and the last two minutes of them on a chart; the pointer on the
chart reads it. A click on a figure shows that resource's detail in the chart's
place, and a reading past its warning level does so by itself. The apps that use
the most stand below, sorted by the column you click, and the bar behind each is
its part of what is in use.

Its dev servers are the programs that listen on a port and were started from a
folder of your own (`services/scripts/dev-servers.awk`): Node, Bun, Deno,
Python, Ruby, PHP, Java and .NET programs, and what you built in that folder.
Each has a button that opens it in the browser and one that stops it. "listens
to the network" means that it takes connections from other machines too, unless
the firewall stops them. Ending an app and stopping a server ask it to quit, at
the second click.

The panel's other page is Game, which it opens on while a game runs, in front or
not: one that was started with `gamemoderun`, or whose window has the class of a
game. The app that window belongs to gets ten times the usual share of a busy
processor until it closes. `services/GameMode.qml` does what is picked there:
the power mode a game gets,
whether pop-ups wait, the frame cap, the overlay in the game, and slowing down
at three degrees under the driver's own limit, which holds 60 frames a second
(40 under a cap of 60) until the GPU is six degrees cooler. The last three go
through MangoHud's settings file, so they reach only games started with
`mangohud`; the page copies the launch options for that. The graphics driver of
this laptop takes no power limit, so there is none to set.

The launcher finds apps, projects, open windows, the commands of Hyprland's
palette with their keys, and themes, by name first and by description after.
Beginnings of words (`vsc`, `nightl`), a few letters in order (`btwrdn`) and one
wrong letter (`andriod`) find them too, below what matches better. From three
letters on it adds up to five files at the end. `249*1.15` or
`sqrt(2)/3` gives the result, which Enter copies. `>` lists the commands alone,
`~` files and folders, `:` emoji and `;` the clipboard history, pictures with a
preview; the history shows up in no other search, because a copied password is
in it like any copy. `remind 10 call Ahmed` sets a reminder. SUPER+D opens it
empty, and SUPER+V, semicolon and R open it with the first characters typed. It
grows out of the clock and stands over it until it closes.
Windows in a scratchpad are left out.

The card at the right is about the row that is picked, with what else can be done
with it: Enter does the first, and Control with the letter beside it another one.
A project opens in Zed, in a terminal (T), in lazygit (G) or in the file manager
(O); its card shows the branch, what is changed, the last commit and the dev
servers started in it. A picture or a PDF shows itself; the PDF is read in a
sandbox that sees nothing else. In the clipboard history Control and D deletes an
entry, the newest from the clipboard too, and Control and X, pressed twice, all of
them and what is on the clipboard.
The pointer picks the row it rests on.

A project is a folder in `~/Projects`, or in the one set under Launcher in the
settings, or a repository up to three folders further down. Files are looked for as you type,
with `services/scripts/find-files.sh` and no index: hidden files, what a
repository ignores, `node_modules` and `~/Android` are left out. `~` alone lists
what changed in the last 30 days outside the projects, and `~docs invoice` finds
an invoice in a folder that has "docs" in its path.

With nothing typed it lists the apps by how often it started them, which it
counts in `~/.local/state/quickshell/launches`, with the projects. An app starts
through `uwsm-app`, so each gets a scope of its own.

The workspace overview, on SUPER+W or a four-finger swipe up, shows every
workspace with its windows in their places, each with its title, and an empty one
at the end. A click on a window goes to it, and dragging one to another workspace
moves it there. From the keyboard, a number or the arrows and Enter go to a
workspace, Tab picks one of its windows, and Shift with a number moves that one.
The pictures are taken once, on opening, so it costs nothing while it stands
still. Windows in a scratchpad are left out.

The capture bar opens at the bottom of the screen, on SHIFT+Print or from
Control, and one press takes a picture, a text or a recording: R a region, W a
window, S the screen, A every display when there are several, T the words in a
region. V changes between photo and video, C between saving and copying, D the
wait before a picture, and M whether a recording has the microphone; the
tooltips name these keys. While a recording runs, Video says for how long and
has the button that stops it. Without the bar,
Print takes the screen, and SUPER+Print records it until it is pressed again.
While you pick an area the screen dims around it: that is slurp, in the theme's
colours (`picker` in `services/Screenshot.qml`).

A picture just taken has the middle island for six seconds, longer with the
pointer on it, however it was taken: a click on it opens it, dragging
it puts the file in another window, and beside it are copy, draw, open its folder
and move it to the trash. One that went to the clipboard says "Copied". The next
picture waits until the island has closed, so it is never in one.

The settings have a window of their own, with their sections at the side: Look,
Wallpaper, Bar and pop-ups, Launcher, Windows, Display, Mouse and touchpad,
Weather and calendar, and Network. Typing finds a setting in any of them, by its
name or a word for it, and shows the control itself. In the box the up and down
arrows change section, and Enter goes to its first control; Escape empties the
box, then closes the window. SUPER+comma opens it. Every setting is a line in
`entries` in `modules/panels/SettingsPanel.qml`.

Corners and Motion in Look go for the windows and the lock screen's field as well
(motion for the windows only), through `services/ThemeSync.qml`. "Less" halves
the shell's durations and stops what pulses. GTK apps and browsers are asked not
to animate while motion is off.

"See-through panels" and "See-through bar" are how much of what is behind them
shows. On "More", Hyprland blurs what is behind a panel, so that its text stays
readable; on the other two nothing is blurred but the bar.

The 24-hour clock is for every time the shell writes and for the lock screen;
code writes one with `Services.Time.clock()`. The login screen keeps 12 hours,
since its user can't read the settings. "Messages stay" makes every pop-up
shorter or longer, those with a time of their own too. One that an app keeps up
until it is closed still stays.

Windows, Mouse and touchpad, and "Screen locks after" in Display are for Hyprland and
hypridle, and go to them through `services/ThemeSync.qml` (see
[hypr/README.md](../hypr/README.md#theme-colours)). The mouse and the touchpad
share one pointer speed and one scrolling speed.

Wallpaper shows the pictures of the folder and names the one on screen. A click
shows and keeps one, "Every hour" changes it by itself, and "Next" is another
one now. The arrows move over the pictures, Enter shows one and N is Next. In
Bar and pop-ups the widgets are tiles in bar order: a click hides or shows one, and the
line over them says when a widget that is on still stays hidden.

The calendar opens under the clock: the day and the weather now at the top, a
month to pick a day from on the left, and that day's weather over the reminders
on the right. A click picks a day, and the pointer previews one. The line under
the grid says how far off that day is, and a dot marks the days that have a
reminder. The grid always shows six weeks, so the panel keeps its height. The
month's name opens the twelve months of its year, and "Today" comes back. While
the panel is open the arrows move the picked day, Page Up and Page Down the
month, and Home returns to today. Among the twelve months the arrows move by
month and Enter opens one. The reminders are listed soonest first: the bin on
one, or Delete, drops it at the second press, and the plus asks the launcher for
another.

The weather shows in the tooltip of the bar's clock and in the calendar: a
sentence at the top, the picked day's temperature every three hours over its
chance of rain (the next 24 hours for today), and a tile for each of seven days.
It is off until a city is set, and asks nothing until then. Setting one sends
its name to open-meteo.com once, to find its coordinates; from then on the shell
asks for the forecast by those coordinates every half hour. No key and no
account. The city and its coordinates are kept in `settings.json`; delete the
three `weather…` keys there to turn it off again.
