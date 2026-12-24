---
name: setup-and-stow
description: How this dotfiles repo installs itself and what may be run - adding a package to setup/packages, a new stow package for an app's config, a system file under setup/system, a systemd unit, a launcher entry or a check in setup.sh, what stow links and which directories must stay real, keeping a fresh install working from a clone, and what only the owner runs. Use it whenever a change adds or removes a package, creates a config for another app, touches setup.sh, setup/ or anything that ends up in /etc, and before any command that installs, needs sudo or enables a unit.
---

# setup.sh and stow

Each top-level directory is a GNU stow package that mirrors `$HOME`. `setup.sh` and
`setup/` bring a machine in line and are not stowed. Stow has already linked the
packages, most of them as whole directories, so the repo is the running system.

The goal to keep in mind: on a new machine, a clone and `./setup.sh install` give the whole
setup. Anything done by hand on this laptop, and not by an `item`, is missing there.

## Who runs what

- **The owner runs** everything that installs or needs root: `./setup.sh install [step]`,
  `pacman`, `yay`, `sudo`. List the commands and wait.
- **Never raise a password prompt.** A polkit prompt nobody answers and a `sudo` without a
  terminal both count as failed logins, and ten lock sudo, polkit and the lock screen for
  two minutes. `firewall-cmd --list-all` as a plain user does it: read
  `/etc/firewalld/zones/` instead.
- **Free to run:** `./setup.sh`, which reports what is missing and changes nothing (exit 0
  nothing missing, 1 something missing), `./setup.sh lint`, and
  `systemctl --user daemon-reload`. Restart a user unit when the step needs it; for the
  shell, read the quickshell-dev skill first.

## Before adding a package or a service

- Say what it costs: `pacman -Si <name>` for the size and what it pulls in, and for
  something that stays running, its memory and wake-ups. Prefer a tool that is already
  installed, a systemd timer or socket over a daemon, and the repositories over the AUR.
- An AUR build runs its author's script as the user. Name what the package is, who
  maintains it and why nothing in the repositories does.
- The repo is public. Wi-Fi names, addresses, tokens and hostnames go in a gitignored file
  (`setup/home-networks.txt` is one) or in `pack`'s encrypted box, never in a tracked file.

## Adding things

| Adding | Do |
|---|---|
| A package | A line in `setup/packages/<group>.txt` (`base`, `hardware`, `desktop`, `dev`, `gaming`, `apps`; a driver goes in `cpu-<vendor>` or `gpu-<vendor>`, which `setup.sh` picks by the hardware it finds), with an `aur/` prefix for the AUR and the reason after `#` when it is not obvious. On macOS, `setup/macos/Brewfile`. |
| A config for an app | A new top-level directory that mirrors `$HOME` (`foo/.config/foo/…`). Add it to the table in `README.md`, and to `mac_packages` in `setup.sh` if macOS uses it too. `./setup.sh` then shows what stow would link. |
| A file for `/etc` or `/usr/local` | Under `setup/system/`, mirroring `/`. It is copied, not linked: nothing changes until the owner runs `./setup.sh install system`, which also rebuilds the initramfs or reloads sysctl, firewalld or logind when a file of that kind changed. Add a row to "System changes" in `README.md`. |
| A unit to enable | `setup/services.txt`, as `system <unit>` or `user <unit>`. A unit the repo ships lives in the package it belongs to (`hypr/.config/systemd/user/`). Enable only: `disable` and `reenable` delete a stowed unit's link. |
| Something to check or fix | One `item <label> <check> <fix>` line in the step it belongs to (pacman, packages, stow, aur, system, user, services) and two small functions. Something to mention with no fix is a `warn`. |
| A launcher entry, or hiding one | `desktop/.local/share/applications/<name>.desktop`. To hide a packaged entry, a three-line stub with `Hidden=true`, never a copy of the packaged file. |

A new item shows as missing on this machine until the owner runs its step.

## Writing a check and a fix

- The fix runs its commands through `run`, which only prints them in check mode. It reads
  the global `mode`, and bash looks variables up through the callers: a `local mode` in a fix
  makes check mode run the real command. The same goes for the other globals at the top of
  `setup.sh`.
- After an edit to `setup.sh`, run it on a pretend new machine, then the plain
  `./setup.sh`. Never try `install` itself outside that sandbox, not even with a wrong
  argument: it asks for sudo.

  ```bash
  .claude/skills/setup-and-stow/scripts/fresh-install                     # check, install -y, reboot, check
  FAIL="chsh steam" .claude/skills/setup-and-stow/scripts/fresh-install   # those two fail
  ```

  It ends with what is still missing, which should be nothing. A new command that needs
  root or a running service gets a stand-in there.
- `item` runs the check again after the fix. When that still fails, or any command under
  `run` did, the item counts as not fixed and the next one gets its turn. So a check must
  read what the fix changes, at once: not this login's groups, and nothing that only a
  reboot refreshes.
- errexit is off inside a fix. Where one command must not run after another failed, join
  them with `&&`, as `resolv_fix` does.
- A check for something that belongs to an optional package passes when its tool is not
  there: `SETUP_GROUPS="base dev"` has no Thunar.
- A check that reads a command's output captures it first
  (`have=$(cmd) && [[ $have == *x* ]]`). The script sets `pipefail`, and `cmd | grep -q x`
  fails when grep stops reading before `cmd` has finished writing.
- A check is quick and works offline: the whole run is what the owner types to see whether
  all is well.

## What stow does with a careless file

- **A package root holds its `$HOME` mirror and an optional `README.md`, nothing else.**
  Stow links every other entry into `~`: a notes file, a nested `CLAUDE.md`, a stray
  `.claude/`. Never `cd` into a package, which can leave a lock directory there; use
  absolute paths and `git -C`.
- **A missing target directory gets linked whole,** and whatever an app later writes into
  it lands in the repo. `real_dirs` in `setup.sh` lists the directories that must be real
  before stow runs. Add to it when a new package puts a file where an app, or
  `systemctl --user enable`, writes.
- **systemd does not follow a drop-in directory that is a symlink,** which is what stow
  makes. Ship a whole unit instead.
- **Apps write into the linked directories.** An untracked file, or a diff nobody made, can
  be an app's doing. Check its time and what the app does before trimming it; state files
  go in `.gitignore`. Thunar rewrites its `accels.scm` whole.
- **Where an app reads drop-ins (`*.conf.d/`), change single keys there.** A full copy of a
  packaged config stops following the package: stale PipeWire copies once broke Bluetooth
  sound.
- **`~/.gitconfig` is a real file** that holds the identity. The tracked git config is
  `~/.config/git/config`.

## Checks

```bash
./setup.sh           # everything in place?
./setup.sh lint      # bash -n, shellcheck, shfmt, zsh -n, stylua, qs-fmt
./setup.sh stale     # listed packages that no longer exist; needs the network
```

A shell script added to the repo joins the `sh` list in `lint()` in `setup.sh`.
