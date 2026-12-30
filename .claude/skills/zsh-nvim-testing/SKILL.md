---
name: zsh-nvim-testing
description: Testing changes to the zsh, Neovim and other terminal configs (zsh/, nvim/, tmux/, starship/, alacritty/, gitconfig/, lazygit/) without touching the owner's history, clipboard, caches, sessions, zoxide data or plugin installs - scratch XDG directories, a pty harness for interactive zsh and Neovim, A/B runs of two config versions, start-up and prompt timing, and proving that a removed option or plugin setting was a no-op. Use it for any edit under those packages, for speed questions about the shell, prompt or editor, and before claiming that a removal changes nothing.
---

# Testing the terminal configs

These configs are live through stow links, and most of them write state as they run. A
test that starts the real shell or the real editor carelessly leaves history lines, a
session or installed parsers behind. Isolate first, then measure old against new.

## zsh

`.claude/skills/zsh-nvim-testing/scripts/ptyshell.py` starts an interactive zsh in a pty,
with its cache, history and zoxide data in a scratch directory and no display, so nothing
reaches the clipboard. Each argument is typed and its output printed:

```bash
python3 -u .claude/skills/zsh-nvim-testing/scripts/ptyshell.py 'echo $ZSH_CONF_DIR' 'alias ls'
```

As a module (`from ptyshell import Pty, isolated_env`) it sends keys (`\t`, `\r`, `\x03` for
Ctrl+C, `\x15` to clear the line) and reads what the terminal shows.

- **Plugins are shared,** from `~/.local/share/zpm/plugins`. For anything that types
  `zpm …`, set `ZPM_PLUGIN_DIR` to a copy.
- **Two versions side by side:** copy `zsh/.config/zsh` to a scratch directory, with the old
  files from `git show HEAD:<path>`, and start with `ZDOTDIR=<copy>`. `ZDOTDIR` is already
  exported in the tool's environment, so an `XDG_CONFIG_HOME` override does nothing. Print
  `$ZSH_CONF_DIR` inside the shell under test to prove which config ran.
- **Proving a reorder changes nothing:** from each copy dump `alias`, `$path`, `export -p`,
  `zstyle -L`, `functions`, `setopt` and `bindkey` to files and diff them, after replacing
  what differs at every start: fnm's multishell path, `STARSHIP_SESSION_KEY`, the scratch
  directory and the `orig-s000-r<n>` widget names. An old-against-old control must come out
  empty.
- **Never let it hang.** An open fzf or fzf-tab menu swallows keys, the final `exit`
  included. Leave a menu with Ctrl+C, not Escape; run under `timeout`. `starship config`
  opens an editor.
- **Probes:** `${_comps[cmd]}` names the function that completes a command;
  `zsh -f -c 'set -o'` lists the defaults, to show that a removed `setopt` only restated
  one.
- **A widget at Enter** goes in the `zle-line-finish` function `core/input.zsh` already
  defines. A second `add-zle-hook-widget line-finish` recurses with the highlighter.
- **What a real terminal shows** (a title, a colour): start
  `alacritty --class qsprobe` as the hyprland-lua skill's window nobody sees.
- **The macOS branches cannot run here, but their order can.** In a copy, turn `_os=Linux`
  into `Darwin` in `core/settings.zsh`, point `/opt/homebrew/bin/brew` at a stand-in that
  prints an `export PATH=…` line, and take the tools under test off PATH except where that
  line puts them. Report it as emulated.

## Speed

What the owner feels is the first prompt, each new prompt after a command, and the first
paint of a file, not `zsh -i -c exit`. One script times them, HEAD against the working tree:

```bash
.claude/skills/zsh-nvim-testing/scripts/measure.py prompt git nvim    # 20 s; --against <commit>
```

- **Run it before handing over a step** that touches zsh, starship, gitconfig or nvim, and
  give both columns. It starts old and new in turns inside a sandbox, so even a
  changed install-on-start list installs nothing.
- **Only the two columns of one run compare.** Timing follows the CPU's power state: the same
  `git status` took 48 ms one day and 97 the next.
- For anything else, do the same by hand: old, new, old, new, 20 times, with an old-against-old
  control.
- `ZSH_PROFILE=1 zsh -i -c exit` prints zprof, with `late.zsh` in it, which a prompt does not
  wait for. `starship timings` names the slow module; run it in a repository of the kind that
  module is for.
- `hyperfine` is not needed: `$EPOCHREALTIME` after `zmodload zsh/datetime` is exact.
- Git runs in every prompt. Time `git status` in this repo with one setting overridden,
  `git -c status.submoduleSummary=false status`, before blaming the prompt.
- Neovim: `--startuptime` names the slow plugin, but a headless start leaves out the first
  paint, where syntax and language servers work.
- Neovim at rest should do next to nothing: read `voluntary_ctxt_switches` of the
  `nvim --embed` process twice, some seconds apart. To find a plugin's timer, wrap
  `getmetatable(vim.uv.new_timer()).__index.start` and `vim.uv.timer_start` in a `--cmd` and
  count the calls by their `debug.traceback()`.

## Neovim

- **Isolate the config, and know what stays real.** Seed a scratch `XDG_CONFIG_HOME` with
  `git archive HEAD nvim/.config/nvim | tar -x -C <scratch>` (or a copy that carries the
  change), and point `XDG_CACHE_HOME` and `XDG_STATE_HOME` at scratch too. Plugin data stays
  in the real `~/.local/share/nvim`. To try new plugins give it a scratch `XDG_DATA_HOME`
  with copies of `lazy` and `site`; a symlinked plugin counts as missing.
- **It yanks into the desktop clipboard,** headless too. Start outside `ptyshell` with
  `env -u WAYLAND_DISPLAY -u DISPLAY`.
- **Install-on-start lists** (nvim-treesitter's parsers, mason-tool-installer's tools)
  install at every start. After editing such a list, do not start the real config: test
  with `install_dir = '<scratch>'` in a scratch copy, and leave the real download to the
  owner's next start.
- **Start outside `~/Projects`.** auto-session saves per directory, and a start there can
  overwrite a saved session. `-i NONE` keeps shada out.
- **Driving it:** start `nvim --listen $XDG_RUNTIME_DIR/<short>.sock` inside the pty (a
  socket under a long scratch path fails with E247), send keys through the pty, and read
  state with `nvim -u NONE --headless --server <sock> --remote-expr "luaeval(\"…\")"`
  returning `vim.json.encode{…}`. `vim.fn.screenstring(row, col)` reads the screen as drawn.
  Read `:messages` as well as the notifier's history: an autocmd that errors shows only
  there.
- **Proving a removal is a no-op.** Measure the "after" before editing: switch a required
  module off with `--cmd "lua package.loaded['core.x'] = true"`, an autocmd group with
  `-c "autocmd! Group"`. For an option that restates a default, quote the plugin's own
  default from `~/.local/share/nvim/lazy/<plugin>/`, file and line. For anything that
  touches behaviour, dump the plugins, commands, maps, LSP configs and autocmd groups from a
  scratch copy before and after, and diff.
- **Replacing a plugin:** list what the old one does that the owner can see, its look and its
  keys included, and reproduce all of it before calling the swap equal. Try it on this
  repo's layout, where nearly everything sits under hidden `.config` directories, not on a
  toy folder.
- **Test files under `/tmp` keep no marks, cursor position, undo file or safety copy,** by
  the default `shada` and `backupskip` and the `NoUndoFile` autocmd. Use `$XDG_RUNTIME_DIR`
  for marks, and a folder in a bubblewrap overlay of the home for the rest.
- Format: `stylua --check --search-parent-directories nvim/.config/nvim/init.lua`; the
  config has its own `.stylua.toml`.

## The other tools

- **tmux:** a server of its own, `tmux -L probe -f tmux/.config/tmux/tmux.conf new -d`, read
  with `tmux -L probe show -g` and `capture-pane -p`, and ended with
  `tmux -L probe kill-server`. Never a bare `kill-server`. The floating terminal and the
  project picker call plain `tmux`: to test those, give everything a `TMUX_TMPDIR` of its own
  in place of `-L`.
  A server that lives a minute saves its sessions over the owner's, and the first client uses
  up the restore of that login: set `XDG_STATE_HOME` and `XDG_RUNTIME_DIR` to scratch too.
- **git:** build test repositories with
  `git -c commit.gpgsign=false -c tag.gpgsign=false`, or they are signed with the owner's
  key. A scratch `HOME` does not isolate gpg: it needs a `GNUPGHOME` that is not
  `$HOME/.gnupg`, or a test key lands in the real keyring.
- **The clipboard:** put a stand-in `wl-copy` first on PATH. `wl-copy` with no input empties
  the clipboard, and everything copied lands in cliphist's history. Never print
  `cliphist list` or an entry; test edits to it with `cliphist -db-path <scratch db>`.
- **alacritty** reloads its config on save, in every open window. Try a change with
  `--config-file <copy>` on a window nobody sees.
