#!/usr/bin/env bash
# setup.sh - bring a machine in line with this repo: packages, configs, system
# files and services. Written for Arch Linux; on macOS it runs the Brewfile and
# stows the portable configs.
#
# Usage
#   ./setup.sh [check]               report what is missing; changes nothing
#   ./setup.sh install [-y] [step]   fix what check reports, asking per item;
#                                    -y answers yes and passes --noconfirm on.
#                                    What fails is counted, and the rest goes on
#   ./setup.sh lint                  syntax and style checks for the repo
#   ./setup.sh stale                 name the listed packages that the repositories
#                                    or the AUR no longer have; needs the network
#   ./setup.sh pack                  write ~/moving-box.tar.gpg, one encrypted file
#                                    with what the repo can't hold: SSH and GPG
#                                    keys, git identity, home networks, the
#                                    shell's settings and the wallpapers
#   ./setup.sh unpack                restore it on a new machine; a file it
#                                    replaces is kept as <name>.~1~
#
# Steps, in order: pacman packages stow aur system user services
# Package groups are setup/packages/*.txt. The default set includes the cpu-*
# and gpu-* groups for the hardware found; SETUP_GROUPS names an exact set, e.g.
#   SETUP_GROUPS="base desktop dev" ./setup.sh install
# Exit status: 0 nothing missing, 1 something missing, 2 tooling missing.

# shellcheck disable=SC2046 # package and unit lists are split on purpose

set -Eeuo pipefail
cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
trap 'die "failed at line $LINENO"' ERR
trap 'exit 130' INT # pacman and yay catch Ctrl+C, and the next item would start

mode=check yes=0 ok=0 fixed=0 missing=0 warned=0 reboot=0 broke=0 steps=()

# The groups for this machine's CPU and for each graphics card's vendor.
hardware() {
  local d
  case $(grep -m1 vendor_id /proc/cpuinfo 2>/dev/null || true) in
    *Intel*) echo cpu-intel ;;
    *AMD*) echo cpu-amd ;;
  esac
  for d in /sys/bus/pci/devices/*; do
    [[ -r $d/class && $(<"$d/class") == 0x03* ]] || continue
    case $(<"$d/vendor") in
      0x10de) echo gpu-nvidia ;;
      0x1002) echo gpu-amd ;;
      0x8086) echo gpu-intel ;;
    esac
  done | sort -u
}
read -ra groups <<<"${SETUP_GROUPS:-base hardware $(hardware | xargs) desktop dev gaming apps}"

# --- output -------------------------------------------------------------------
# Colour only on a terminal (NO_COLOR turns it off). Nerd Font icons, except on
# the Linux console, where a fresh install first runs this and has no such font.

if [[ -t 1 && -z ${NO_COLOR:-} ]]; then
  bold=$'\e[1m' dim=$'\e[2m' red=$'\e[31m' green=$'\e[32m' yellow=$'\e[33m' blue=$'\e[34m' reset=$'\e[0m'
else
  bold='' dim='' red='' green='' yellow='' blue='' reset=''
fi
if [[ ${TERM:-} == linux ]]; then
  nerd=0 i_ok=+ i_miss=x i_warn=! i_run='$' i_ask='?'
else
  nerd=1 i_ok=$'' i_miss=$'' i_warn=$'' i_run=$'' i_ask=$''
fi

step() { # step <nerd icon> <title>
  local icon=$1
  ((nerd)) || icon='::'
  printf '\n%s%s %s%s\n' "$bold$blue" "$icon" "$2" "$reset"
}
die() {
  printf '%s%s setup: %s%s\n' "$red" "$i_miss" "$*" "$reset" >&2
  exit 1
}
warn() {
  printf '  %s%s%s %s\n' "$yellow" "$i_warn" "$reset" "$*"
  warned=$((warned + 1))
}
run() {
  printf '      %s%s %s%s\n' "$dim" "$i_run" "$*" "$reset"
  [[ $mode == check ]] || "$@" || {
    broke=1
    return 1
  }
}
confirm() {
  ((yes)) && return
  local answer
  read -rp "  $blue$i_ask$reset fix $1? [Y/n] " answer </dev/tty || return 1
  [[ ${answer:-y} == [Yy]* ]]
}
summary() {
  local line
  line="$green$i_ok $ok ok$reset"
  ((fixed == 0)) || line+="   $green$i_ok $fixed fixed$reset"
  ((missing == 0)) || line+="   $red$i_miss $missing missing$reset"
  ((warned == 0)) || line+="   $yellow$i_warn $warned warning(s)$reset"
  printf '\n  %s\n' "$line"
}
noconfirm() { if ((yes)); then echo --noconfirm; fi; }
want() { ((${#steps[@]} == 0)) || [[ " ${steps[*]} " == *" $1 "* ]]; }

# item <label> <check> <fix>: check and fix are a function name plus plain
# arguments. In check mode the fix only prints its commands.
item() {
  if $2; then
    printf '  %s%s%s %s\n' "$green" "$i_ok" "$reset" "$1"
    ok=$((ok + 1))
    return
  fi
  printf '  %s%s %s%s\n' "$red" "$i_miss" "$1" "$reset"
  if [[ $mode == check ]] || ! confirm "$1"; then
    [[ $mode == install ]] || $3
    missing=$((missing + 1))
    return
  fi
  broke=0
  if $3 && $2 && ((broke == 0)); then
    printf '  %s%s %s fixed%s\n' "$green" "$i_ok" "$1" "$reset"
    fixed=$((fixed + 1))
  else
    printf '  %s%s %s not fixed%s\n' "$red" "$i_miss" "$1" "$reset"
    missing=$((missing + 1))
  fi
}

# --- packages -----------------------------------------------------------------

list() { sed 's/#.*//; s/[[:space:]]*$//; /^$/d' "setup/packages/$1.txt"; }
listed() { for g in "${groups[@]}"; do list "$g"; done | sed 's|^aur/||' | sort -u; }
absent() { if (($#)); then pacman -T "$@" || true; fi; }
repo_missing() { absent $(list "$1" | grep -v '^aur/'); }
aur_missing() { absent $(list "$1" | sed -n 's|^aur/||p'); }

multilib_ok() { grep -q '^\[multilib\]' /etc/pacman.conf; }
multilib_add() { run sudo sed -i '/^#\[multilib\]/,/^#Include/s/^#//' /etc/pacman.conf; }
pacopts_ok() { grep -q '^Color' /etc/pacman.conf && grep -q '^VerbosePkgLists' /etc/pacman.conf; }
pacopts_set() { run sudo sed -i 's/^#\(Color\|VerbosePkgLists\)$/\1/' /etc/pacman.conf; }
mirrors_ok() { grep -q '^Server' /etc/pacman.d/mirrorlist; }
mirrors_fix() { run sudo systemctl start reflector.service; }

repo_ok() { [[ -z $(repo_missing "$1") ]]; }
repo_add() { run sudo pacman -Syu --needed $(noconfirm) $(repo_missing "$1"); }

as_deps() { comm -12 <(pacman -Qqd | sort) <(listed); }
reasons_ok() { [[ -z $(as_deps) ]]; }
reasons_fix() { run sudo pacman -D --asexplicit $(as_deps); }

yay_ok() { command -v yay >/dev/null; }
yay_get() { run bash -c 'd=$(mktemp -d) && git clone -q --depth 1 https://aur.archlinux.org/yay.git "$d" && cd "$d" && makepkg -si --noconfirm'; }
yay_tidy_ok() { [[ $(yay -Pg 2>/dev/null) == *'"cleanAfter": true'* ]]; }
yay_tidy() { run yay --save --cleanafter --removemake; }
aur_ok() { [[ -z $(aur_missing "$1") ]]; }
aur_add() { run yay -S --needed $(noconfirm) $(aur_missing "$1"); }

every_listed() {
  local f
  for f in setup/packages/*.txt; do
    [[ $f == */code-extensions.txt ]] || list "$(basename "$f" .txt)"
  done | sort -u
}
# These print the listed names that are gone, and fail when there are any.
repo_gone() { ! comm -23 <(every_listed | grep -v '^aur/') <(pacman -Slq | sort -u) | grep .; }
aur_gone() {
  local names have
  mapfile -t names < <(every_listed | sed -n 's|^aur/||p')
  have=$(curl -fsS -G https://aur.archlinux.org/rpc/v5/info $(printf -- '--data-urlencode arg[]=%s ' "${names[@]}") |
    jq -r '.results[].Name' | sort) || {
      echo "the AUR did not answer (this needs curl and jq)"
      return 1
    }
  ! comm -23 <(printf '%s\n' "${names[@]}") <(echo "$have") | grep .
}

# --- configs ------------------------------------------------------------------

# aerospace and ghostty are the macOS desktop; see mac().
packages() { for d in */; do case $d in setup/ | aerospace/ | ghostty/) ;; *) echo "${d%/}" ;; esac; done; }
stow_pending() { stow -n -v -d "$PWD" -t "$HOME" -S "$@" 2>&1 | grep -v '^WARNING: in simulation mode' || true; }
# Real directories, so `systemctl --user enable` and apps never write into the repo.
# ~/.claude holds Claude Code's credentials and history.
real_dirs=(
  "$HOME/.config/systemd/user" "$HOME/.config/Thunar" "$HOME/.config/Code - OSS/User"
  "$HOME/.config/zed" "$HOME/.claude"
  "$HOME/.local/bin" "$HOME/.local/share/applications"
)
stowed() {
  local d
  for d in "${real_dirs[@]}"; do [[ -d $d && ! -L $d ]] || return 1; done
  [[ -z $(stow_pending $(packages)) ]]
}
stow_all() {
  [[ $mode == install ]] || stow_pending $(packages) | sed 's/^/      /'
  run mkdir -p "${real_dirs[@]}"
  run stow -d "$PWD" -t "$HOME" -S $(packages) || {
    warn "move the conflicting files aside, or stow --adopt them and review with git diff"
    return 1
  }
}

# A real ~/.gitconfig holds your identity, and `git config --global` writes there
# instead of through the stowed ~/.config/git into the repo.
gitlocal_ok() { [[ -f $HOME/.gitconfig ]]; }
gitlocal_fix() { run touch "$HOME/.gitconfig"; }
git_identity() {
  [[ -n $(git config --get user.name || true) && -n $(git config --get user.email || true) ]] ||
    warn "git has no identity: git config --global user.name 'Your Name' && git config --global user.email you@example.com"
}

# --- system -------------------------------------------------------------------

sys_stale() { for f in $(find setup/system -type f | sort); do cmp -s "$f" "/${f#setup/system/}" || echo "$f"; done; }
sys_ok() { [[ -z $(sys_stale) ]]; }
sys_install() {
  local f perm initramfs=0 sysctl=0 firewall=0 logind=0 resolved=0 units=0 user=0
  for f in $(sys_stale); do
    if [[ -x $f ]]; then perm=755; else perm=644; fi
    run sudo install -Dm$perm "$f" "/${f#setup/system/}"
    case $f in
      */mkinitcpio.conf.d/*) initramfs=1 ;;
      */sysctl.d/*) sysctl=1 ;;
      */firewalld/*) firewall=1 ;;
      */logind.conf.d/*) logind=1 ;;
      */resolved.conf.d/*) resolved=1 ;;
      */systemd/system/*) units=1 ;;
      */systemd/user/*) user=1 ;;
      */modprobe.d/* | */zram-generator.conf) reboot=1 ;;
    esac
  done
  if ((initramfs)); then run sudo mkinitcpio -P; fi
  if ((sysctl)); then run sudo sysctl --system; fi
  if ((firewall)) && systemctl is-active -q firewalld; then run sudo firewall-cmd --reload; fi
  if ((logind)); then run sudo systemctl reload systemd-logind; fi
  if ((resolved)) && systemctl is-active -q systemd-resolved; then run sudo systemctl restart systemd-resolved; fi
  if ((units)); then run sudo systemctl daemon-reload; fi
  if ((user)); then run systemctl --user daemon-reload; fi
}

lang() { sed -n 's/^LANG=//p' /etc/locale.conf 2>/dev/null | tr -d '"'; }
locale_ok() { [[ -z $(lang) ]] || grep -q "^$(lang) " /etc/locale.gen; }
locale_fix() {
  run sudo sed -i "s/^#$(lang) /$(lang) /" /etc/locale.gen
  run sudo locale-gen
}

# An unanswered polkit prompt and a password typed in the wrong layout count as
# failures, and the default locks sudo, polkit and the lock screen after three.
faillock_ok() { grep -qx 'deny = 10' /etc/security/faillock.conf && grep -qx 'unlock_time = 120' /etc/security/faillock.conf; }
faillock_fix() { run sudo sed -i -e 's/^#\? *deny *=.*/deny = 10/' -e 's/^#\? *unlock_time *=.*/unlock_time = 120/' /etc/security/faillock.conf; }

# /boot is root's alone; systemd-boot's EFI variables are not. LoaderEntries is
# from the last boot, so an entry written now shows up in it after a reboot.
loader_var() { tail -c +5 /sys/firmware/efi/efivars/"$1"-* 2>/dev/null | iconv -f UTF-16LE -t UTF-8 | tr '\0' '\n'; }

# systemd-boot has no entry for linux-lts until one is written; copy the
# linux entry's options, which carry this machine's root partition.
lts_new=0
lts_ok() { ((lts_new)) || ! pacman -Q linux-lts >/dev/null 2>&1 || [[ $(loader_var LoaderEntries) == *lts* ]]; }
# shellcheck disable=SC2016 # expanded by the root shell
lts_add() {
  run sudo sh -c 'src=$(grep -ls "vmlinuz-linux\$" /boot/loader/entries/*.conf | head -1) && [ -n "$src" ] &&
    sed -e "s/^title .*/title Arch Linux (LTS)/" -e "s/vmlinuz-linux\$/vmlinuz-linux-lts/" -e "s/initramfs-linux\.img/initramfs-linux-lts.img/" "$src" > /boot/loader/entries/arch-lts.conf' && lts_new=1 reboot=1
}
# Overrides the timeout in loader.conf.
menu_ok() { [[ $(loader_var LoaderConfigTimeout) == menu-hidden ]]; }
menu_hide() { run sudo bootctl set-timeout menu-hidden; }
# The timer's first run can be a week away.
pkgfile_ok() { compgen -G '/var/cache/pkgfile/*.files' >/dev/null; }
pkgfile_fill() { run sudo pkgfile --update; }

# --- user ---------------------------------------------------------------------

# Asked by name: this login keeps the groups it started with.
gamemode_ok() { ! getent group gamemode >/dev/null || [[ " $(id -nG "$USER") " == *" gamemode "* ]]; }
gamemode_join() { run sudo usermod -aG gamemode "$USER"; }
zsh_ok() { [[ $(getent passwd "$USER" | cut -d: -f7) == */zsh ]]; }
zsh_use() { run sudo chsh -s /usr/bin/zsh "$USER"; }
gtk_ok() { ! command -v dconf >/dev/null || ! grep -qvxFf <(dconf dump /org/gnome/desktop/interface/) setup/dconf/interface.ini; }
gtk_set() { run sh -c 'dconf load /org/gnome/desktop/interface/ < setup/dconf/interface.ini'; }
thunar_prefs=(
  "thunar /misc-single-click bool true"
  "thunar /misc-show-delete-action bool false"
  "thunar /misc-transfer-verify-file string THUNAR_VERIFY_FILE_MODE_ALWAYS"
  "thunar /last-show-hidden bool true"
  "thunar-volman /automount-drives/enabled bool true"
  "thunar-volman /automount-media/enabled bool true"
)
thunar_ok() {
  command -v xfconf-query >/dev/null || return 0
  local pref c p v
  for pref in "${thunar_prefs[@]}"; do
    read -r c p _ v <<<"$pref"
    [[ $(xfconf-query -c "$c" -p "$p" 2>/dev/null) == "$v" ]] || return 1
  done
}
thunar_set() {
  local pref c p t v
  for pref in "${thunar_prefs[@]}"; do
    read -r c p t v <<<"$pref"
    run xfconf-query -c "$c" -p "$p" -n -t "$t" -s "$v"
  done
}
home_dirs=(TEMPLATES PUBLICSHARE MUSIC VIDEOS)
dirs_ok() {
  command -v xdg-user-dir >/dev/null || return 0
  local d p
  for d in "${home_dirs[@]}"; do
    p=$(xdg-user-dir "$d")
    [[ ${p%/} == "$HOME" ]] || return 1
  done
}
dirs_set() { for d in "${home_dirs[@]}"; do run xdg-user-dirs-update --set "$d" "$HOME"; done; }

battery=/org/freedesktop/UPower/devices/battery_BAT0
upower_prop() { busctl get-property org.freedesktop.UPower "$battery" org.freedesktop.UPower.Device "$1" 2>/dev/null || true; }
charge_ok() { [[ $(upower_prop ChargeThresholdSupported) != "b true" || $(upower_prop ChargeThresholdEnabled) == "b true" ]]; }
charge_cap() { run busctl call org.freedesktop.UPower "$battery" org.freedesktop.UPower.Device EnableChargeThreshold b true; }

walls_ok() { compgen -G "$HOME/Pictures/Wallpapers/*" >/dev/null; }
walls_seed() { run install -Dm644 hypr/.config/hypr/wallpaper.jpg "$HOME/Pictures/Wallpapers/wallpaper.jpg"; }
# rustup's default profile has neither rust-analyzer nor rust-src, and Neovim's Rust setup needs both.
rust_ok() {
  command -v rustup >/dev/null || return 0
  local have
  have=$(rustup component list --installed 2>/dev/null) && [[ $have == *rust-analyzer* && $have == *rust-src* ]]
}
rust_set() {
  rustup default >/dev/null 2>&1 || run rustup default stable
  run rustup component add rust-analyzer rust-src
}
# By commit: the last release goes back to the wrong tab, and the project has stood still since 2023.
resurrect=$HOME/.local/share/tmux-resurrect
resurrect_rev=cff343cf9e81983d3da0c8562b01616f12e8d548
resurrect_ok() { [[ $(git -C "$resurrect" rev-parse HEAD 2>/dev/null) == "$resurrect_rev" ]]; }
resurrect_get() {
  [[ -d $resurrect ]] || run git clone -q https://github.com/tmux-plugins/tmux-resurrect.git "$resurrect"
  run git -C "$resurrect" checkout -q "$resurrect_rev"
}
ext_missing() { comm -23 <(sort setup/packages/code-extensions.txt) <(code --list-extensions 2>/dev/null | sort); }
ext_ok() { ! command -v code >/dev/null || [[ -z $(ext_missing) ]]; }
ext_add() { for e in $(ext_missing); do run code --install-extension "$e"; done; }

# --- services -----------------------------------------------------------------

# Names (SSIDs) of trusted Wi-Fi networks, one per line. Not in git: the repo is
# public, and a network's name can be looked up on a map.
home_networks=setup/home-networks.txt

# Saved Wi-Fi profiles listed there whose zone isn't home yet.
home_zone_missing() {
  [[ -r $home_networks ]] || return 0
  local uuid type ssid
  while IFS=: read -r uuid type; do
    [[ $type == 802-11-wireless ]] || continue
    ssid=$(nmcli -e no -g 802-11-wireless.ssid connection show "$uuid")
    [[ -n $ssid ]] || continue
    grep -qxF -- "$ssid" "$home_networks" || continue
    [[ $(nmcli -g connection.zone connection show "$uuid") == home ]] || echo "$uuid"
  done < <(nmcli -t -f UUID,TYPE connection show 2>/dev/null)
}
home_zone_ok() { [[ -z $(home_zone_missing) ]]; }
# NetworkManager lets the wheel group change saved networks without a password.
home_zone_fix() {
  local c
  for c in $(home_zone_missing); do run nmcli connection modify "$c" connection.zone home; done
}

# Per network, not the current one: a café's Wi-Fi rightly stays public.
home_zone_set() {
  local c
  for c in $(nmcli -g UUID connection show 2>/dev/null); do
    [[ $(nmcli -g connection.zone connection show "$c") == home ]] && return 0
  done
  return 1
}

sc() { if [[ $1 == user ]]; then systemctl --user "${@:2}"; else systemctl "${@:2}"; fi; }
unit_ok() { sc "$1" is-enabled -q "$2"; }
unit_on() { if [[ $1 == user ]]; then run systemctl --user enable "$2"; else run sudo systemctl enable "$2"; fi; }

# NetworkManager hands its DNS to systemd-resolved once /etc/resolv.conf points at
# the stub, and the stub exists only while resolved runs: start it first.
resolv_ok() { [[ $(readlink /etc/resolv.conf) == /run/systemd/resolve/stub-resolv.conf ]]; }
resolv_fix() {
  run sudo systemctl enable --now systemd-resolved &&
    run sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf &&
    run sudo systemctl reload NetworkManager
}

# --- moving box ---------------------------------------------------------------

box=$HOME/moving-box.tar.gpg
boxed=(.ssh .gnupg .gitconfig .local/state/quickshell/settings.json Pictures/Wallpapers "${PWD#"$HOME/"}/setup/home-networks.txt")
gpg_box() { gpg --quiet --pinentry-mode loopback --no-symkey-cache "$@"; }
pack() {
  local p have=()
  for p in "${boxed[@]}"; do if [[ -e $HOME/$p ]]; then have+=("$p"); fi; done
  umask 077
  # Started here, not by the gpg below: starting it writes into ~/.gnupg, and
  # tar fails on a folder that changes while it is read.
  gpgconf --launch gpg-agent
  printf 'Choose a passphrase for the box.\n'
  # A lock file from this machine would keep gpg waiting on the next one.
  tar -C "$HOME" --exclude='*.lock' -cz "${have[@]}" | gpg_box --symmetric --cipher-algo AES256 --yes -o "$box.new"
  # gpg asked for the passphrase once: opening the box proves it was typed as meant.
  printf 'Once more, to check that the box opens.\n'
  gpg_box --decrypt "$box.new" | tar -tz &>/dev/null || {
    rm -f "$box.new"
    die "the box doesn't open with that passphrase: pack again"
  }
  mv "$box.new" "$box"
  printf '  %s%s%s %s holds %s\n' "$green" "$i_ok" "$reset" "$box" "${have[*]}"
}
unpack() {
  [[ -r $box ]] || die "no box at $box"
  gpg_box --decrypt "$box" | tar -C "$HOME" --backup=numbered -xzv || die "$box didn't open"
  gpgconf --kill all # so that gpg's daemons read the restored ~/.gnupg
}

# --- commands -----------------------------------------------------------------

each() { # each <command> <file...>: run the command on every file
  local cmd=$1 f rc=0
  shift
  for f; do $cmd "$f" || rc=1; done
  return $rc
}
lint_one() { # lint_one <label> <command...>
  local out
  if out=$("${@:2}" 2>&1); then
    printf '  %s%s%s %s\n' "$green" "$i_ok" "$reset" "$1"
    ok=$((ok + 1))
  else
    printf '  %s%s %s%s\n' "$red" "$i_miss" "$1" "$reset"
    printf '      %s\n' "${out//$'\n'/$'\n'      }"
    missing=$((missing + 1))
  fi
}
lint() {
  local f sh=(setup.sh quickshell/.config/quickshell/{qs-fmt,services/scripts/*.sh} tmux/.config/tmux/{open-link,projects,sessions} setup/system/etc/NetworkManager/dispatcher.d/* setup/system/usr/local/bin/* .claude/skills/*/scripts/{qs*,fresh-install})
  for f in shellcheck shfmt stylua zsh; do
    command -v $f >/dev/null || {
      printf '%s%s setup: lint needs %s%s\n' "$red" "$i_miss" "$f" "$reset" >&2
      exit 2
    }
  done
  step $'' lint
  lint_one "bash -n" each "bash -n" "${sh[@]}"
  lint_one shellcheck shellcheck "${sh[@]}"
  lint_one shfmt shfmt -d -i 2 -ci "${sh[@]}"
  lint_one "zsh -n" each "zsh -n" zsh/.zshenv zsh/.config/zsh/.zshrc zsh/.config/zsh/*.zsh zsh/.config/zsh/core/*.zsh
  lint_one stylua stylua --check --allow-hidden --search-parent-directories nvim hypr wireplumber setup/system/etc/greetd
  lint_one "qs-fmt --strict" quickshell/.config/quickshell/qs-fmt --strict
  summary
  ((missing == 0))
}
stale() {
  step $'\uf1b2' "package names"
  lint_one "the repositories have every listed package" repo_gone
  lint_one "the AUR has every listed package" aur_gone
  summary
  ((missing == 0))
}

mac() {
  brew_ok() { command -v brew >/dev/null; }
  brew_get() { run bash -c 'bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'; }
  bundle_ok() { brew bundle check --file setup/macos/Brewfile >/dev/null 2>&1; }
  bundle_run() { run brew bundle --file setup/macos/Brewfile; }
  local mac_packages=(aerospace bat btop ghostty gitconfig lazygit mpv nvim starship tmux zsh)
  mac_stowed() { [[ -z $(stow_pending "${mac_packages[@]}") ]]; }
  mac_stow() { run stow -d "$PWD" -t "$HOME" -S "${mac_packages[@]}"; }

  step $'\uf179' macOS
  item Homebrew brew_ok brew_get
  item Brewfile bundle_ok bundle_run
  item configs mac_stowed mac_stow
  item "a local ~/.gitconfig for the git identity" gitlocal_ok gitlocal_fix
  git_identity
}

case ${1:-check} in
  check) ;;
  install)
    mode=install
    shift
    for a; do
      case $a in
        -y) yes=1 ;;
        pacman | packages | stow | aur | system | user | services) steps+=("$a") ;;
        *) die "no step called $a (try --help)" ;;
      esac
    done
    ;;
  lint | stale) if $1; then exit 0; else exit 1; fi ;;
  pack | unpack)
    $1
    exit
    ;;
  -h | --help)
    awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"
    exit 0
    ;;
  *) die "unknown command $1 (try --help)" ;;
esac

printf '%ssetup%s %s%s · %s%s\n' "$bold" "$reset" "$dim" "$mode" "${groups[*]}" "$reset"
if [[ $(uname -s) == Darwin ]]; then
  mac
else
  [[ -e /etc/arch-release ]] || die "this is for Arch Linux and macOS"
  ((EUID != 0)) || die "run it as your user; it uses sudo where needed"
  for g in "${groups[@]}"; do [[ -r setup/packages/$g.txt ]] || die "no package group called $g"; done
  if [[ $mode == install ]]; then
    sudo -v
    # Downloads and builds outlast sudo's memory, and a prompt nobody answers fails the item.
    while sleep 60 && kill -0 $$ && sudo -nv; do :; done &>/dev/null &
  fi

  if want pacman; then
    step $'\uf1b3' pacman
    item "[multilib] in pacman.conf" multilib_ok multilib_add
    item "Color and VerbosePkgLists in pacman.conf" pacopts_ok pacopts_set
    item "active mirrors in the mirrorlist" mirrors_ok mirrors_fix
  fi
  if want packages; then
    step $'\uf1b2' packages
    for g in "${groups[@]}"; do item "$g" "repo_ok $g" "repo_add $g"; done
    item "listed packages marked explicit" reasons_ok reasons_fix
  fi
  if want stow; then
    step $'\uf0c1' stow
    item "configs stowed into ~" stowed stow_all
    item "a local ~/.gitconfig for the git identity" gitlocal_ok gitlocal_fix
  fi
  if want aur; then
    step $'\uf303' aur
    item yay yay_ok yay_get
    item "yay cleans up after builds" yay_tidy_ok yay_tidy
    for g in "${groups[@]}"; do
      if [[ $(list "$g") == *aur/* ]]; then item "$g (AUR)" "aur_ok $g" "aur_add $g"; fi
    done
  fi
  if want system; then
    step $'\uf013' system
    item "setup/system files in place" sys_ok sys_install
    item "home networks in the firewall's home zone" home_zone_ok home_zone_fix
    item "locale.gen enables $(lang)" locale_ok locale_fix
    item "faillock allows ten tries" faillock_ok faillock_fix
    item "boot entry for linux-lts" lts_ok lts_add
    item "boot menu hidden until a key is tapped" menu_ok menu_hide
    if command -v pkgfile >/dev/null; then item "pkgfile's list of files" pkgfile_ok pkgfile_fill; fi
  fi
  if want user; then
    step $'\uf007' user
    item "in the gamemode group" gamemode_ok gamemode_join
    item "zsh as login shell" zsh_ok zsh_use
    item "GTK settings" gtk_ok gtk_set
    item "Thunar preferences" thunar_ok thunar_set
    item "Templates, Public, Music, Videos point at ~" dirs_ok dirs_set
    item "battery charge limit" charge_ok charge_cap
    item "a wallpaper in ~/Pictures/Wallpapers" walls_ok walls_seed
    item "rust toolchain with rust-analyzer and rust-src" rust_ok rust_set
    item "Code - OSS extensions" ext_ok ext_add
    item "tmux-resurrect, for tmux sessions after a restart" resurrect_ok resurrect_get
    git_identity
    key=$(git config --get user.signingkey || true)
    [[ -z $key ]] || gpg --list-secret-keys "$key" >/dev/null 2>&1 ||
      warn "signing key $key is not in gpg; commits are signed, so import it"
    compgen -G "$HOME/.ssh/id_*.pub" >/dev/null || warn "no SSH key in ~/.ssh; GitHub pushes go over SSH"
  fi
  if want services; then
    step $'\uf233' services
    # pacman reloads the system manager after installing units, not yours
    [[ $mode == check ]] || systemctl --user daemon-reload
    mapfile -t units < <(sed 's/#.*//' setup/services.txt | awk 'NF == 2')
    for u in "${units[@]}"; do
      read -r scope unit <<<"$u"
      if sc "$scope" cat "$unit" >/dev/null 2>&1; then
        item "$unit" "unit_ok $scope $unit" "unit_on $scope $unit"
      else
        warn "$unit is not installed"
      fi
    done
    item "/etc/resolv.conf through systemd-resolved" resolv_ok resolv_fix
  fi

  notes=()
  if [[ -z ${SETUP_GROUPS:-} ]]; then
    extra=$(comm -23 <(pacman -Qqe | sort) <(listed) | tr '\n' ' ')
    [[ -z $extra ]] || notes+=("installed but not in setup/packages: $extra")
  fi
  pacnew=$(find /etc -name '*.pacnew' 2>/dev/null | wc -l || true)
  ((pacnew == 0)) || notes+=("$pacnew .pacnew file(s) in /etc; review each with sudo DIFFPROG='nvim -d' pacdiff, and keep your edits in pacman.conf, mirrorlist and locale.gen")
  failed=$({
    systemctl --failed --no-legend --plain
    systemctl --user --failed --no-legend --plain
  } | awk '{print $1}' | tr '\n' ' ')
  [[ -z $failed ]] || notes+=("failed units: $failed; systemctl --failed and systemctl --user --failed say why")
  if command -v firewall-cmd >/dev/null && ! home_zone_set; then
    notes+=("no saved network is in the firewall's home zone, so Metro and Steam LAN are blocked everywhere; add a trusted network's name to $home_networks, then ./setup.sh install system")
  fi
  if ((${#notes[@]})); then
    step $'\uf05a' notes
    for n in "${notes[@]}"; do warn "$n"; done
  fi
fi

if ((reboot)) && [[ $mode == install ]]; then warn "reboot to apply all of it"; fi
summary
((missing == 0)) || exit 1
