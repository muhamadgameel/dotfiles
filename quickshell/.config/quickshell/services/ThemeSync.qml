pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "../config" as Config
import "../core" as Core

/**
* ThemeSync - carries the shell's theme to Hyprland, hyprlock, Alacritty, tmux, fzf and Neovim
*
* The shell owns the palettes and which one is active. Hyprland's borders and
* the lock screen kept their own hardcoded copies, so switching theme recoloured
* the shell and nothing else. This writes the active colours where each can
* read them, into the shell's state directory:
*
*   hyprlock-colors.conf    sourced by hyprlock.conf, read at every lock
*   hyprland-colors.lua     merged by settings/theme.lua at startup
*   hypridle-times.conf     sourced by hypridle.conf, read when hypridle starts
*   alacritty-colors.toml   for alacritty.toml to import; Alacritty reloads it live
*   tmux-colors.conf        sourced by tmux.conf, and by a running tmux at each switch
*   fzf-colors              fzf's FZF_DEFAULT_OPTS_FILE, set in zsh; read at every start
*   theme-name              the theme's name; Neovim watches it and picks a colour scheme
*
* All only override: each config defines its own colours first, so a missing
* file - a fresh install, the shell not running - changes nothing. A switch
* also recolours Hyprland's borders and groupbar straight away rather than
* waiting for its next start, through paint() in settings/look.lua, which sets
* only the colour options and the corners. The amount of motion, the gaps, the pointer and
* the other settings Hyprland acts on go the same way, and hypridle is restarted for its own.
*
* GTK apps, browsers and other toolkits only need to know dark or light, and whether to
* animate. That goes into GTK's own settings, which they read live.
*/
Singleton {
  id: root

  // "rrggbb", for hyprlang and Hyprland's Lua config to put rgb(...) around, or rgba(...)
  // with an alpha after it.
  function _hex(color) {
    return String(color).slice(1);
  }

  // A Lua table: the file returns it, and a change hands it to paint() in settings/look.lua,
  // move() in settings/animations.lua and point() in settings/input.lua.
  readonly property string _hyprlandColors: `{
	accent = "rgb(${_hex(Core.Theme.accent)})",
	accentAlt = "rgb(${_hex(Core.Theme.accentAlt)})",
	accentAlpha = "rgba(${_hex(Core.Theme.accent)}ee)",
	inactive = "rgb(${_hex(Core.Theme.overlayLight)})",
	surface = "rgb(${_hex(Core.Theme.bg)})",
	text = "rgb(${_hex(Core.Theme.text)})",
	rounding = ${Math.round(12 * Core.Style.cornerShare)},
	glass = ${Config.Config.surfaceOpacity < 0.95},
	gaps = ${Config.Config.windowGaps},
	dim = ${Config.Config.windowDim},
	pointer = ${Config.Config.pointerSpeed},
	scroll = ${Config.Config.scrollSpeed},
	naturalMouse = ${Config.Config.naturalScroll === "both"},
	naturalTouchpad = ${Config.Config.naturalScroll !== "none"},
	motion = "${Core.Style.motionEnabled ? Config.Config.motion : "none"}",
}`

  // Eight "name = colour" lines of the terminal palette, from index `from`.
  function _ansi(from) {
    const names = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"];
    return names.map((name, i) => `${name} = "${Core.Theme.term[from + i]}"`).join("\n");
  }

  // What each file holds, by its name.
  readonly property var _files: ({
      "hyprlock-colors.conf": `# Written by quickshell (services/ThemeSync.qml) from the active theme.
$accent = rgb(${_hex(Core.Theme.accent)})
$accentAlpha = rgba(${_hex(Core.Theme.accent)}ee)
$surface = rgba(${_hex(Core.Theme.bg)}e6)
$text = rgb(${_hex(Core.Theme.text)})
$subtext = rgb(${_hex(Core.Theme.textDim)})
$error = rgb(${_hex(Core.Theme.error)})
$success = rgb(${_hex(Core.Theme.success)})
$warning = rgba(${_hex(Core.Theme.warning)}e6)
$border = rgb(${_hex(Core.Theme.surfaceHover)})
$rounding = ${Math.round(27 * Core.Style.cornerShare)}
$clock = ${Config.Config.clock24 ? "$TIME" : 'cmd[update:5000] date +"%-I:%M"'}
`,
      "hyprland-colors.lua": `-- Written by quickshell (services/ThemeSync.qml) from the active theme.
return ${_hyprlandColors}
`,
      "hypridle-times.conf": `# Written by quickshell (services/ThemeSync.qml), in seconds.
$dimAfter = ${Config.Config.lockAfter * 30}
$lockAfter = ${Config.Config.lockAfter * 60}
`,
      "alacritty-colors.toml": `# Written by quickshell (services/ThemeSync.qml) from the active theme.
[colors.primary]
background = "${Core.Theme.bg}"
foreground = "${Core.Theme.text}"

[colors.cursor]
text = "${Core.Theme.bg}"
cursor = "${Core.Theme.text}"

[colors.vi_mode_cursor]
text = "${Core.Theme.bg}"
cursor = "${Core.Theme.accentAlt}"

[colors.selection]
text = "CellForeground"
background = "${Core.Theme.selection}"

[colors.normal]
${_ansi(0)}

[colors.bright]
${_ansi(8)}

[bell]
color = "${Core.Theme.accent}"
`,
      "tmux-colors.conf": `# Written by quickshell (services/ThemeSync.qml) from the active theme.
set -g @accent "${Core.Theme.accent}"
set -g @accentAlt "${Core.Theme.accentAlt}"
set -g @warning "${Core.Theme.warning}"
set -g @bar "${Core.Theme.bgDark}"
set -g @surface "${Core.Theme.surface}"
set -g @text "${Core.Theme.text}"
set -g @muted "${Core.Theme.textMuted}"
set -g @border "${Core.Theme.surfaceHover}"
set -g @selection "${Core.Theme.selection}"
set -g @shade "${Qt.darker(Core.Theme.bg, 1.15)}"
`,
      "fzf-colors": `# Written by quickshell (services/ThemeSync.qml) from the active theme.
--color=bg+:${Core.Theme.selection},fg+:${Core.Theme.text},hl:${Core.Theme.accent},hl+:${Core.Theme.accent},prompt:${Core.Theme.accent},pointer:${Core.Theme.accent},spinner:${Core.Theme.accent},info:${Core.Theme.textMuted},header:${Core.Theme.textMuted},border:${Core.Theme.overlayLight},marker:${Core.Theme.success},gutter:-1
`,
      "theme-name": `${Core.Theme.name}\n`
    })

  on_FilesChanged: Qt.callLater(root.sync)

  Variants {
    id: files

    model: Object.keys(root._files)

    FileView {
      property string modelData

      path: `${Config.Settings.directory}/${modelData}`
      blockLoading: true
      printErrors: false
      onSaved: {
        if (modelData === "tmux-colors.conf")
          Quickshell.execDetached(["tmux", "source-file", path]);
      }
    }
  }

  // Only writes what differs, so an ordinary shell start touches nothing.
  function sync() {
    // It is not there yet on a first run. Settings creates it and says when.
    if (!Config.Settings.directoryReady)
      return;

    for (const file of files.instances) {
      const text = root._files[file.modelData];
      if (file.text() === text)
        continue;
      file.setText(text);

      if (file.modelData === "hyprland-colors.lua") {
        _applyBorders.command = ["hyprctl", "eval", `local theme = ${root._hyprlandColors} package.loaded["settings.look"].paint(theme) package.loaded["settings.animations"].move(theme.motion) package.loaded["settings.input"].point(theme)`];
        _applyBorders.running = true;
        Core.Logger.i("ThemeSync", `theme colours written for ${Core.Theme.name}`);
      } else if (file.modelData === "hypridle-times.conf") {
        restartIdle.restart();
      }
    }
  }

  Connections {
    target: Config.Settings

    function onDirectoryReadyChanged() {
      root.sync();
    }
  }

  // Once for several clicks. systemd leaves a unit that starts too often stopped, and
  // without hypridle nothing locks the screen, so its count is cleared first.
  Timer {
    id: restartIdle
    interval: 500
    onTriggered: _restartIdle.running = true
  }

  Core.Command {
    id: _restartIdle
    tag: "ThemeSync"
    label: "hypridle"
    command: ["sh", "-c", "systemctl --user reset-failed hypridle; systemctl --user try-restart hypridle"]
  }

  // Dark or light for everything outside the shell: GTK 4 and browsers read the
  // colour scheme, GTK 3 goes by the theme's name, and Papirus has a set for each.
  readonly property var _gtk: (Core.Theme.isDark ? ["prefer-dark", "Adwaita-dark", "Papirus-Dark"] : ["prefer-light", "Adwaita", "Papirus-Light"]).concat(String(Core.Style.motionEnabled))

  on_GtkChanged: Qt.callLater(() => _applyGtk.running = true)

  Core.Command {
    id: _applyGtk
    tag: "ThemeSync"
    label: "gsettings"
    command: ["sh", "-c", "s=org.gnome.desktop.interface; gsettings set $s color-scheme \"$1\" && gsettings set $s gtk-theme \"$2\" && gsettings set $s icon-theme \"$3\" && gsettings set $s enable-animations \"$4\"", "sh"].concat(root._gtk)
  }

  Core.Command {
    id: _applyBorders
    tag: "ThemeSync"
    label: "hyprctl"
  }
}
