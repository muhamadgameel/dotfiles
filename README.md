# Dotfiles

Configs and a bootstrap script for my Arch Linux laptop, plus a smaller set for
macOS. The laptop is a Lenovo Legion Pro 7 (16IRX8H: i9-13900HX, RTX 4080
Laptop GPU, 32 GB, 2560x1600 at 240 Hz) running Hyprland under uwsm, with a
Quickshell bar. Its GPU MUX is set to discrete only; [hypr/README.md](hypr/README.md#gpu)
explains what that means and how to switch to hybrid.

Each top-level directory is a GNU stow package that mirrors `$HOME`.
`setup.sh` installs packages, stows the configs, copies a few system files and
enables services.

## Packages

| Package | Configures | macOS |
|---|---|---|
| `aerospace` | AeroSpace, the tiling window manager, laid out like the Hyprland binds | only |
| `alacritty` | Alacritty, in the shell's theme, plus `xdg-terminal-exec` so apps opened from Thunar find it | |
| `bat` | bat, in the terminal's colours | yes |
| `btop` | btop, in the terminal's colours, with the GPU | yes |
| `claude` | Claude Code's settings and its instructions for every project | |
| `desktop` | Default apps, Chromium's flags (video decoding, two-finger swipe back and forward, overlay scrollbars), hidden launcher entries, and WhatsApp, YouTube, Proton Mail and Anghami as Chromium app windows | |
| `editors` | Code - OSS and Zed settings | |
| `fontconfig` | Noto fonts for Arabic, Japanese and Chinese | |
| `gamemode` | GameMode | |
| `ghostty` | Ghostty, the terminal on macOS | only |
| `gitconfig` | git settings and aliases ([README](gitconfig/README.md)) | yes |
| `hypr` | Hyprland, hypridle, hyprlock, hyprsunset, awww, the clipboard watchers ([README](hypr/README.md)) | |
| `lazygit` | lazygit, with diffs rendered through delta | yes |
| `mpv` | mpv | yes |
| `nvim` | Neovim | yes |
| `pacman` | makepkg settings for AUR builds | |
| `pipewire`, `wireplumber` | Audio drop-ins (see [Audio](#audio)) | |
| `quickshell` | The bar, panels, launcher, OSD and notifications ([README](quickshell/README.md)) | |
| `starship` | The prompt | yes |
| `swappy` | swappy, saving edited screenshots next to the originals | |
| `tealdeer` | `tldr`, which refreshes its examples by itself | |
| `thunar` | Thunar's terminal action and its F4 shortcut, and Send with LocalSend | |
| `tmux` | tmux, in the shell's theme and with Neovim's look and keys, a floating terminal, a project picker and sessions that survive a restart; [its keys](tmux/README.md) | yes |
| `uwsm` | The session environment | |
| `zsh` | zsh and its plugins ([README](zsh/README.md)) | yes |

`setup/` isn't stowed. It holds the package lists (`setup/packages/*.txt`, with
`aur/` marking AUR packages; `setup.sh` adds the `cpu-*` and `gpu-*` lists that
match the machine's processor and graphics cards), the units to enable (`services.txt`), the system
files (`system/`), GTK settings (`dconf/`), the Brewfile (`macos/`) and the
answer file for archinstall (`archinstall.json`).

## Fresh install

Before leaving the old machine, run `./setup.sh pack` there. It writes
`~/moving-box.tar.gpg`, one file encrypted with a passphrase you choose, with
what this repo can't hold: `~/.ssh`, `~/.gnupg`, `~/.gitconfig`,
`setup/home-networks.txt`, the shell's settings and the wallpapers. Carry it
over on a USB stick.

1. Boot the Arch ISO, connect to the network and start archinstall with this
   repo's answer file (written for archinstall 4.5):

   ```bash
   archinstall --config-url https://raw.githubusercontent.com/muhamadgameel/dotfiles/main/setup/archinstall.json
   ```

   It presets systemd-boot, both kernels, NetworkManager, the US locale and
   git, and leaves swap to `setup.sh`. The menu opens with those filled in and
   asks for the rest: the disk (take the default layout with Btrfs, and turn on
   disk encryption: the current install has neither), the host name, the time
   zone, and a user with sudo.
2. Clone the repo and let `setup.sh` bring the machine in line:

   ```bash
   git clone https://github.com/muhamadgameel/dotfiles.git ~/Projects/dotfiles
   cd ~/Projects/dotfiles
   ./setup.sh unpack     # with ~/moving-box.tar.gpg in place: restore it
   ./setup.sh            # report what's missing; changes nothing
   ./setup.sh install    # fix it, asking per item
   ```

   `unpack` puts the box's files back where they were. A file it replaces is
   kept beside the new one as `<name>.~1~`.

   `install` asks for sudo once, then works through its steps in order:
   pacman (multilib, coloured output and verbose package lists, mirrors),
   packages, stow, AUR (it builds yay first), system files, user settings,
   services. Whatever fails is marked "not fixed" and the rest goes on: run
   `./setup.sh install` again for what is left. Ctrl+C stops all of it.
3. Reboot, so zram, the new initramfs and the audio settings apply. The login
   screen starts Hyprland through uwsm. If it can't start itself, a text login
   takes its place and gives a shell; `journalctl -t greeter` says why.
4. Without a box, restore your SSH and GPG keys by hand and set your git
   identity ([gitconfig/README.md](gitconfig/README.md)). `./setup.sh` reports
   what is still missing. At the first commit and the first push, tick "Automatically
   unlock this key": the login keyring then keeps the passphrase, and neither
   key asks again.

## Day to day

- `./setup.sh` checks packages, configs, system files and services. It also
  notes installed packages that aren't in any list, failed units, pending `.pacnew` files,
  and Wi-Fi networks missing from the firewall's home zone.
- `./setup.sh install [step]` fixes what the check reports; `-y` skips the
  prompts. `SETUP_GROUPS="base dev" ./setup.sh install` limits it to
  exactly those package groups, with no hardware detection.
- `./setup.sh lint` runs bash -n, shellcheck, shfmt, zsh -n, stylua and
  `qs-fmt --strict`.
- `./setup.sh stale` names the packages in `setup/packages/` that the
  repositories or the AUR no longer have. GitHub runs it and the lint every
  Monday in an Arch container (`.github/workflows/check.yml`), so a renamed
  package shows up before the next installation. GitHub switches a scheduled
  check off after 60 days without a push; the Actions tab turns it back on.
- `./setup.sh pack` and `./setup.sh unpack` write and restore the moving box
  ([Fresh install](#fresh-install)).
- A new package goes in a list under `setup/packages/`; a new config becomes a
  top-level directory mirroring `$HOME`. Then run `./setup.sh install`.
- Hyprland and Quickshell reload when a file changes. Quickshell can miss an
  edit: [quickshell/README.md](quickshell/README.md#editing-and-hot-reload) has
  the checks.
- Logs: `journalctl --user -u <unit>` for awww-daemon, hypridle, hyprsunset and
  quickshell.

## Keys

SUPER+D finds every keybind by what it does, and Enter runs the one you pick.
[hypr/README.md](hypr/README.md#keybinds) has the full
table. The ones to know first:

| Keys | Does |
|---|---|
| SUPER+Return | Terminal |
| SUPER+D | Launcher: apps, projects, files, windows and commands |
| SUPER+E | Files |
| SUPER+B | Browser |
| SUPER+Q | Close window |
| SUPER+1 … 0 | Workspace 1 to 10; with SHIFT, send the window there |
| SUPER+W | Every workspace at once; drag a window to another |
| SUPER+V | Clipboard history |
| SUPER+Space | Switch keyboard layout (English, Arabic) |
| SUPER+A | Quick settings |
| SUPER+comma | Settings |
| SUPER+Z | System: processor, memory, apps and games |
| Print | Screenshot the screen |
| SUPER+Print | Record the screen; again to stop |
| SHIFT+Print | Capture bar: a region, a window, the screen, text or a recording |
| SUPER+Escape | Lock |
| SUPER+CTRL+SHIFT+Escape | Power menu |

## System changes

`setup.sh` copies these from `setup/system/` (they aren't links, so editing
the repo copy changes nothing until the next `./setup.sh install system`):

| File | Does |
|---|---|
| `/etc/modprobe.d/audio-powersave.conf` | Keeps the sound card powered, so audio doesn't crackle or pop when it starts. |
| `/etc/systemd/zram-generator.conf`, `/etc/sysctl.d/99-zram.conf` | Swap in compressed RAM (twice the size of RAM), with the Arch wiki's sysctl values for it. |
| `/etc/systemd/user/app-.scope.d/10-oom-policy.conf` | When the kernel kills an app's process for memory, the rest of the app keeps running. systemd's default stopped the whole app, so a script Claude ran took Claude down with it. |
| `/etc/mkinitcpio.conf.d/10-no-kms.conf` | Takes `kms` out of the initramfs hooks when the NVIDIA driver is installed: it only added about 105 MiB of firmware for nouveau, which is blacklisted, and the NVIDIA driver isn't in the image. Every other hook stays, so an encrypted disk still unlocks. |
| `/etc/xdg/reflector/reflector.conf` | HTTPS mirrors from three countries, ordered by measured download speed and refreshed weekly by reflector.timer. |
| `/etc/systemd/system/pkgfile-update.timer.d/10-weekly.conf` | pkgfile downloads its list of every package's files, about 50 MB, weekly instead of daily. |
| `/etc/systemd/system/paccache.service.d/10-yay.conf` | The weekly clean-up of the package cache also covers what yay built, keeping the newest of each package. |
| `/etc/systemd/resolved.conf.d/10-dns-over-tls.conf` | DNS to Cloudflare over TLS through systemd-resolved, plain only where a network blocks TLS. `setup.sh` points `/etc/resolv.conf` at resolved's stub, and NetworkManager then hands it each network's DNS. |
| `/etc/NetworkManager/dispatcher.d/09-timezone` | Sets the time zone each time Wi-Fi or Ethernet connects, from the country Cloudflare places the public IP in, when that country has a single zone in `zone.tab`. While a VPN carries the traffic the lookup would give the server's country, so it waits for a connect without one. It also leaves the zone alone when the lookup fails or the country has several zones. |
| `/etc/firewalld/zones/home.xml` | The home zone: the stock services except ssh, plus Metro for React Native (8081), Steam Remote Play and LAN transfers, and LocalSend (53317). |
| `/etc/firewalld/zones/public.xml` | The public zone, for every other network: the stock one without ssh. |
| `/etc/firewalld/zones/trusted.xml` | Trusts Waydroid's network bridge. |
| `/etc/systemd/logind.conf.d/10-power-key.conf` | A short press of the power button opens the Power panel instead of shutting down; holding it for five seconds still powers off. |
| `/usr/local/share/wayland-sessions/hyprland.desktop` | Hides the plain Hyprland session. uwsm launches this same file, so it must keep its `Exec` line. |
| `/etc/greetd/`, `/etc/pam.d/greetd`, `/usr/local/bin/greeter`, `/usr/local/share/greeter/` | The login: greetd shows a Quickshell screen in the look of the lock screen, in a small Hyprland of its own, and the password also opens the login keyring. `sudo systemctl enable --force sddm` goes back to SDDM at the next boot. |
| `/etc/pam.d/hyprlock` | The lock screen's password also opens the login keyring, which is locked again after its daemon crashes. |

It also adds a boot entry for the LTS kernel, as a fallback when an update
breaks the main one, hides the boot menu, downloads pkgfile's first list of
files, enables the locale in `/etc/locale.gen`, and sets
`/etc/security/faillock.conf` to lock the account for two minutes after ten
failed passwords, instead of ten minutes after three.

**Boot menu.** The main kernel starts at once; the menu added three seconds to
every start. To pick the LTS kernel, tap Space again and again from power-on
until the menu shows. Holding it down isn't enough: in a virtual machine the
firmware mostly missed a held key. From a running system,
`systemctl reboot --boot-loader-entry=arch-lts.conf` starts it once (`=help`
lists the names: archinstall gives its own entry another one), and
`sudo bootctl set-timeout ''` brings the menu back for good.

**Firewall.** Networks use the public zone unless you trust them. List the
name of each trusted Wi-Fi network in `setup/home-networks.txt`, one per
line, and `./setup.sh install system` puts it in the home zone once it is
saved; the zone follows the network, not the Wi-Fi card. The file stays out
of git: the repo is public, and a network's name can be looked up on a map.
Neither zone lets ssh in, so turning sshd on exposes nothing until a zone
allows it.

**Battery.** `setup.sh` turns on UPower's charge limit, which on this laptop is
Lenovo's conservation mode: the battery stops charging before full, which
slows its wear on a laptop that mostly stays plugged in. Before a trip, charge
to full by switching it off, and back on afterwards (`./setup.sh` reports it as
missing until then). The Battery Protect tile in quick settings does that; from
a terminal:

```bash
busctl call org.freedesktop.UPower /org/freedesktop/UPower/devices/battery_BAT0 \
  org.freedesktop.UPower.Device EnableChargeThreshold b false   # b true to restore
```

## Audio

The PipeWire and WirePlumber packages hold drop-ins that change single keys.
Never copy a whole packaged config into `~/.config`: the copy stops following
the package and rots across updates.

- `default.clock.max-quantum = 8192` lets clients that ask for big buffers get
  them, which stops crackling under heavy CPU load. It's a ceiling, so
  low-latency clients still get small buffers.
- `default.clock.allowed-rates = [ 48000 44100 ]` lets PipeWire follow 44.1 kHz
  music instead of resampling it, for Bluetooth AAC and USB DACs. It doesn't
  help the laptop's speakers, which only run at 48 kHz.
- When headphones go mid-playback, what plays is paused and nothing is muted.
  WirePlumber does it for Bluetooth and USB ones (`linking.pause-playback`, on by
  default). A pulled plug leaves the sound card where it is, so
  `device/pause-on-unplug.lua`, a script of this package, does it for those. A
  program that takes no pause, such as a game, plays on over the speakers.

Left at WirePlumber's defaults on purpose:

- `bluetooth.autoswitch-to-headset-profile` stays on. That's why AirPods drop
  to mono call quality whenever an app opens the microphone; turning it off
  keeps stereo but loses the Bluetooth microphone.
- `bluetooth.profile-preference` stays at quality, which prefers AAC.
- Bluetooth outputs suspend after 5 seconds of silence, which clips the start
  of the next sound. Turning that off holds the stream open and drains the
  headphones' battery; if the clipping bothers you more, add this to the
  WirePlumber drop-in:

  ```
  monitor.bluez.rules = [
    {
      matches = [ { node.name = "~bluez_output.*" } ]
      actions = { update-props = { session.suspend-timeout-seconds = 0 } }
    }
  ]
  ```

## Gaming

Set each Steam game's launch options to:

```
gamemoderun mangohud %command%
```

- **Game mode** comes on by itself while a game is open: it sets the power you
  picked for games (full power unless you change it), holds notifications back,
  and gives the game about nine tenths of any processor core that something else
  wants too, such as a build. The shell knows Windows games by their window; a
  native one needs the launch options.
- **GameMode**, through `gamemoderun`, also keeps the screen from dimming while
  you play with a controller. By gamemode's default the game runs only on the
  P-cores; `pin_cores=no` in `gamemode.ini` gives it the E-cores too.
  `gamemoded -s` says whether it's active. The CPU governor stays at powersave on
  purpose: the platform profile is what raises this laptop's power limits and fan
  curve, and forcing the performance governor would only add heat.
- **MangoHud** caps the frames and shows them with the heat. The shell writes
  its settings to `~/.config/MangoHud/MangoHud.conf` from the Game page of the
  System panel, and a running game follows them at once. The overlay starts
  hidden: Right Shift+F12 shows it, and Left Shift+F1 cycles the cap.
- 32-bit games need `lib32-gamemode` and `lib32-mangohud`, which are in the
  package lists.
- **Proton:** Steam's own Proton Experimental runs everything here. For a game it
  can't run, or whose videos don't play, **ProtonPlus** installs Proton-GE builds;
  choose one under the game's Properties → Compatibility.
- **NTSYNC and Wayland** need no setting. Proton Experimental and GE-Proton use
  the kernel's NTSYNC by themselves. Games draw through XWayland, and native
  Wayland was no faster at normal frame rates. Only GE-Proton has it: to try it
  on a game that misbehaves, put `PROTON_ENABLE_WAYLAND=1` before the launch
  options above.
- **Heroic** runs Epic and GOG games, on GE-Proton through umu. Its Wine Manager
  installs and updates GE-Proton; choose it once under Settings → Game Defaults,
  where a Wine from the system comes first if there is one, and turn on GameMode
  and MangoHud there too, the same as the launch options above. Its games get
  Proton's window class (`steam_app_0`), so the rules below treat them like
  Steam's.

Fullscreen games skip vsync and keep the screen awake; see
[hypr/README.md](hypr/README.md#games).

## Maintenance

- **Updates:** `sys-update` runs `yay -Syu`, which updates the repo packages
  and the AUR ones together. The bar counts what is waiting, asking every six
  hours; a click on the count runs the same command in a terminal, and then
  warns when a new kernel or Hyprland needs a restart. Both hold off the idle
  dim and lock until the upgrade ends.
- **`.pacnew` files:** review them with `sudo DIFFPROG='nvim -d' pacdiff`, and
  merge rather than overwrite `pacman.conf`, `mirrorlist` and `locale.gen`.
  Overwriting them drops multilib, pacman's output options, the mirrors and
  your locale. `./setup.sh` counts pending ones.
- **Package cache:** paccache.timer trims it weekly, keeping three versions of
  each package, and the newest of each that yay built. `sudo paccache -ruk0`
  drops the cache of uninstalled packages.
- **Other caches:** `uv cache clean`, `npm cache clean --force` and
  `yarn cache clean` give back the most. A project that needs something again
  downloads it again.
- **Orphans:** read `pacman -Qdtq` before removing anything, and never pipe it
  straight into `pacman -Rns -`. Everything these configs rely on is listed and
  marked explicit, but the orphan list can still hold something you use.
- **BIOS updates:** Lenovo ships them for this model as Windows installers
  only; fwupd has none. `cat /sys/class/dmi/id/bios_version` shows the
  installed version.

## macOS

On macOS, `./setup.sh install` installs Homebrew if it's missing, runs
`brew bundle --file setup/macos/Brewfile`, and stows aerospace, bat, btop,
ghostty, gitconfig, lazygit, mpv, nvim, starship, tmux and zsh. AeroSpace uses
Alt where Hyprland uses SUPER, Ghostty is the terminal, and Raycast is the
launcher.

## Considered and not installed

| Tool | Why not |
|---|---|
| mise | fnm, rustup and go already manage the toolchains in use. |
| direnv | No project needs per-directory environments yet. |
| Docker, Podman | No container workflow on this machine. |
| atuin | zsh history with fzf on Ctrl+R covers it. |
| udiskie | Thunar and thunar-volman already mount drives. |
| hyprshot | The shell's screenshot service covers it. |
| network-manager-applet | Its tray icon and Wi-Fi password prompt duplicate the shell's. Saved networks keep their password in the profile, so no agent has to supply it. |
| nvtop | btop shows the GPU. |
| Lutris | Heroic covers Epic and GOG. Lutris would add Battle.net and Ubisoft, but needs a system Wine for them. |
| yazi | Ran once in a year of zsh history; Thunar and the terminal cover it. |
| nushell | Ran once in a year of zsh history. It comes back only if reading up on it shows it worth switching to. |
| Jellyfin, Kodi | mpv and the browser cover playback. |
| LenovoLegionLinux | It needs an out-of-tree kernel module; UPower and power-profiles-daemon cover the battery and power modes. |
| qt6ct, Kvantum | Not needed for the few Qt apps here. |
| fwupd | It has no firmware for this model. |
| voxtype | Dictation, tried for two months and removed. |
| A clipboard panel | Declined; SUPER+V covers it. |
| Backups | Declined for now. The GPG signing key exists only on this machine. |

## License

[MIT](LICENSE).
