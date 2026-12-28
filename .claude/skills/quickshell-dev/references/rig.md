# Rig recipes

How to test a part of the shell that reaches outside itself. The basics are in
[../SKILL.md](../SKILL.md#try-it-in-a-rig).

A stand-in proves only what its author assumed about the real object. When a result rests
on what a real property returns, make the calls once on a real object too.

## Contents

- [Programs](#programs)
- [D-Bus: notifications, the tray, media players](#d-bus-notifications-the-tray-media-players)
- [Hardware: Bluetooth, the network, sound](#hardware-bluetooth-the-network-sound)
- [Clicks, keys and the wheel](#clicks-keys-and-the-wheel)
- [A real panel, out of sight](#a-real-panel-out-of-sight)
- [What a rig does differently](#what-a-rig-does-differently)
- [Recording and screen sharing](#recording-and-screen-sharing)
- [The login screen](#the-login-screen)

## Programs

- Put scripts named `hyprctl`, `slurp`, `grim`, `wl-copy` or `notify-send` that log their
  arguments in a directory first on the rig's PATH: `PATH=<dir>:$PATH qsrig start <rig>`.
  Log each call with one `printf`, since two programs can write at once.
- A stand-in `sh` that logs `$2` and exits shows the script a service builds without
  running it. Do that on a rig of today's code as well and `diff` the logs, to prove which
  modes a change left alone.
- `systemd-run` finds the program on the caller's PATH, so a unit started that way runs
  the stand-in too. Its environment is the user manager's: give the stand-in a fixed log
  path.
- `NightLight` sets the real screen tint as soon as something reads it, and quick settings
  and the settings panel both do. A stand-in `hyprctl` that only logs stops that.
- A stand-in for a whole service is a singleton with the same properties and functions
  that only records its calls.

## D-Bus: notifications, the tray, media players

`dbus-run-session -- bash <script>` gives the rig and the programs in the script a private
session bus the live shell never sees. To export one yourself:
`dbus-daemon --session --fork --address=unix:abstract=<name> --print-address=1`, then
`DBUS_SESSION_BUS_ADDRESS` before `qsrig start`. A socket path under the scratchpad is too
long, and an empty address puts the rig on the real bus.

- A real sender for a notification's actions: `notify-send -A default=Open -A edit=Edit …`
  waits and prints the action it was answered with, or nothing when it was closed. A rig
  has no pop-up window, so a scene function has to call what the pop-up calls when it
  leaves.
- A real media player, silent and windowless:
  `mpv --no-config --script=/etc/mpv/scripts/mpris.so --idle=yes --no-video --ao=null --force-window=no --force-media-title=P1 av://lavfi:sine=d=900 &`
- Icons resolve offscreen only with `QT_QPA_PLATFORMTHEME=gtk3`, and through a wider
  lookup than the live shell's: confirm a name on the real platform.
- A bus that starts nothing by itself is quieter, and safer: on the usual one a program can
  start a second portal, and the real `xdg-document-portal.service` then stops
  (`systemctl --user --failed` lists it). Pass `dbus-run-session --config-file=<file>`:

  ```xml
  <!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
  <busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
  ```

## Hardware: Bluetooth, the network, sound

In the rig's copy make the service's source a plain property
(`property var adapter: null`, `property var backend: null`, `property var sink: null`, with
the loaders off) and set it from the scene to a `QtObject` with the same properties and
functions. Devices that need signals get their own `Component { QtObject { … } }`.

To catch a state in between, such as "Connecting", let each function push what the hardware
would do next onto a list, and have a scene function run one step of it.

For NetworkManager a stand-in on a bus of its own tests the real module: Quickshell and nmcli
both follow `DBUS_SYSTEM_BUS_ADDRESS`, and `python3` has `dbus` and `gi` to answer as
`org.freedesktop.NetworkManager`. Restart it in the middle of a join too.

For sound, a PipeWire of its own is better than a stand-in: real nodes, none of the owner's
devices. On a private bus (above), with `PIPEWIRE_RUNTIME_DIR` a short directory of mode 700
for everything, and `XDG_CONFIG_HOME` and `XDG_STATE_HOME` in the scratchpad for the first
two:

```bash
# <XDG_CONFIG_HOME>/wireplumber/wireplumber.conf.d/none.conf:
#   wireplumber.profiles = { main = { hardware.audio = disabled, hardware.bluetooth = disabled, hardware.video-capture = disabled } }
pipewire & sleep .4; wireplumber & sleep .8
pw-cli create-node adapter '{ factory.name=support.null-audio-sink node.name=out node.description="Out" media.class=Audio/Sink object.linger=true audio.position=[FL FR] }'
pw-cat -p --raw --rate 48000 --channels 2 --format s16 /dev/zero &   # an app that plays; -r … /dev/null records
```

`media.class=Audio/Source` makes a microphone, `Audio/Source/Virtual` one whose `PwNode` has
no `audio`; `device.api=bluez5` passes for Bluetooth. `wpctl` and `pw-cli destroy <id>` act
on that server.

Then load the unchanged service once, read-only, and see that the real types agree. A
property can answer before the hardware does: `BluetoothAdapter.enabled` flips the moment
the shell sets it, while `state` follows BlueZ.

"Unable to assign [undefined]" right after the rig loads comes from the planted property,
not from the code.

## Clicks, keys and the wheel

- `import QtTest` and `TestCase { id: probe; when: false }` in `Scene.qml`, then
  `probe.mouseMove(item, x, y)`, `probe.mouseClick(...)` or `probe.keyClick(...)` from a
  scene function. The events go through Qt's real delivery. The item must lie inside the
  probe's 900x700 window, or the event is dropped without a word.
- Offscreen wheel events come from a mouse device. On the real session every one comes
  from a touchpad-type device, so a `WheelHandler` needs
  `acceptedDevices: PointerDevice.AllDevices`; reuse `components/WheelSteps.qml`.
- Before clicking anything in the power panel, turn `Quickshell.execDetached` in the
  copy's `services/Power.qml` into a recorder.

## A real panel, out of sight

For the bar and the panels with made-up data, real clicks and drags included, use
`scripts/shellrig`; its header has an example. It runs on default settings: when the owner
sees something the rig does not, pass what their
`~/.local/state/quickshell/settings.json` changes as `settings`, and keep the pointer
moving by a pixel, as a hand does. For a panel over its real services:

On a headless output (the hyprland-lua skill,
"A screen nobody sees"), start the rig with `QSRIG_PLATFORM=wayland`, put a
`PanelFrame` with the panel's id as `first` in `Scene.qml` and call
`Services.Panels.open("<id>", Quickshell.screens.find(s => s.name === "<output>"))`.
`grim -o <output>` captures it with the real icons and the real scroll area.

A panel shows the network's name, notifications and the calendar: delete the captures, and
never put one in the repo, which is public.

## What a rig does differently

- **`RoundedImage` draws nothing offscreen** (it is a `MultiEffect`): a cover or a
  thumbnail is an empty box.
- **It can sit idle until the next event.** A `Timer` started over `qs ipc` may never fire,
  animations crawl and a `grab` is written late: wake it with a few
  `qsrig call <rig> js 1`. For logic, set `motion` to "none" in the rig and do
  the timer's work from a scene function.
- **A service made by a `js` call after a reload starts fresh:** `PersistentProperties`
  restore only into objects built with the shell. To test what survives a reload, create
  the service in the probe shell's `Component.onCompleted`, as `shell.qml` does.
- **After a failed reload it answers "Not ready to accept queries yet".** Stop it and
  start it again.
- **`qs ipc call <target> show`** lists the target instead of calling a function of that
  name.
- An `IpcHandler` block copied from `modules/ipc/Ipc.qml` into `Scene.qml` answers
  `qs -p <rig>/cfg ipc call <target> …`, so a reply is read off the real block.
- Write QML from a shell with a quoted heredoc (`<<'E'`): an unquoted one runs the
  backticks of a template literal as a command.

## Recording and screen sharing

- Never record or capture the owner's screen to test this. Draw a block of your own on a
  headless output and use a region inside it. NVENC refuses a very small region: 64x64
  fails, 360x200 works.
- A real screen share with no picker and no frame copied: in the hyprland-lua skill's
  `nested`, with a `pipewire` of its own (above; on the owner's, their shell holds their
  pop-ups back), start `/usr/lib/xdg-desktop-portal-hyprland` with a stand-in
  `hyprland-share-picker` first on PATH that prints `[SELECTION]/screen:<monitor>`, then
  ask it for a stream:

  ```bash
  o=/org/freedesktop/portal/desktop
  call() { busctl --user call org.freedesktop.impl.portal.desktop.hyprland $o org.freedesktop.impl.portal.ScreenCast "$@"; }
  call CreateSession 'oosa{sv}' $o/request/t/r1 $o/session/t/s1 t 0
  call SelectSources 'oosa{sv}' $o/request/t/r2 $o/session/t/s1 t 2 types u 1 multiple b false
  call Start 'oossa{sv}' $o/request/t/r3 $o/session/t/s1 t '' 0
  ```

  The stream stays suspended while nothing reads it. Killing that backend removes it.

## The login screen

`setup/system/usr/local/share/greeter/` is a Quickshell config of its own. It runs as
another user, who can read nothing in a home folder, and it is copied to `/usr/local`, not
linked.

`.claude/skills/quickshell-dev/scripts/greeter-test` shows it in a window against a pretend
login that speaks greetd's protocol: "test" logs in, "locked" is a locked account, anything
else is wrong, and the power buttons only say what they would do. For an offscreen test put
`Login.qml` in a rig with `GREETD_SOCK` set to the script's socket. Format it in a rig copy
too.
