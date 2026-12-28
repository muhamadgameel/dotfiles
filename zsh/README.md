# zsh

Interactive zsh with a small plugin manager (zpm), cached tool start-up and the
starship prompt. Everything lives in `~/.config/zsh` except `~/.zshenv`. With
warm caches the first prompt shows after about 20 ms on the balanced power
profile, and the plugins are there 40 ms later.

## Startup order

1. **`~/.zshenv`** runs for every zsh, scripts included. It only sets the XDG
   base directories and `ZDOTDIR=~/.config/zsh`, so zsh looks for the rest
   there.
2. **`.zshrc`** runs for interactive shells. It sets up the profiling hook and
   the config and cache paths, then sources `init.zsh`.
3. **`init.zsh`** loads what the first prompt needs. It adds `completions/` and
   `functions/` to `fpath`, autoloads the functions, and sources these `core/`
   files in this order:

   | File | Holds |
   |---|---|
   | `core/settings.zsh` | Shell options, history, which is kept in `~/.local/state/zsh/history`, and the terminal's window title: the folder at a prompt, the command while one runs. A command typed after a space stays out of both, and so does one with a password, a token or a key in it (see [History](#history)). Under Hyprland, a command that ran for 30 seconds or more sends a notification when it ends while another window has the focus; inside tmux also while another pane has it, or no terminal shows the session. |
   | `core/cache.zsh` | `cached-eval` (see [Cached start-up](#cached-start-up)). |
   | `core/input.zsh` | Key bindings, with sequences for both terminal key modes. |
   | `core/env.zsh` | PATH, an `EDITOR` fallback for the console and SSH, the man pager (bat), `GPG_TTY`, the Android SDK and fnm. |
   | `core/aliases.zsh` | Aliases and `sys-update` for each OS. Some depend on a command being installed, so PATH is complete first. `cp` and `mv` ask before overwriting a file, and `rm` asks once before deleting more than three files or a folder; `-f` skips the question, so `rm -rf` never asks. |

   starship comes last, with its empty right prompt removed: rendering it cost
   about 5 ms per prompt for nothing. Once a line is entered, its prompt shrinks
   to the prompt character, red after a failed command, so the scrollback is
   commands and their output. The folder, the branch and a command's duration
   show only on the current prompt.
4. **`late.zsh`** loads the rest, as soon as the first prompt shows and before
   any key is read: `zle-line-init` in `core/input.zsh` sources it once. Keys
   typed earlier wait for it, so Tab, history and `cd` work on the first line
   too. The order matters: `core/fzf.zsh` (fzf defaults, previews and key
   bindings, in the desktop theme's colours from a file quickshell writes), then
   zpm and the plugins. zsh-completions adds to `fpath`, so it loads before
   `core/completion.zsh` runs compinit; zoxide and fzf-tab need compinit, zoxide
   to register its `cd` completion; fast-syntax-highlighting wraps every widget,
   so it loads last.

   `init.zsh` sources it at once where there is no prompt to wait for (`zsh -i
   -c`, commands from a pipe) and on a new machine, where the plugins are still
   to be cloned.

   So what goes in `init.zsh` is paid for before every first prompt: put a new
   plugin or tool in `late.zsh`.

`completions/` holds zpm's completion. A `functions/` directory next to it is
autoloaded when it exists: one file per function, named after the function.

## History

All terminals share one history. Two kinds of lines stay in the terminal they were
typed in, where Up still finds them, and never reach the file: one that holds a
password, a token or a key, and one whose command does not exist, so that a typo
is not suggested later. `_history_filter` in `core/settings.zsh` decides, by names
(`API_TOKEN=…`, `--password …`), by places (`https://user:password@host`,
`curl -u`, an `Authorization` header) and by the form of the usual services' keys.
It cannot know a secret that looks like any other word: type a space first, and
the line is kept nowhere. A value that comes from a variable or a command, such as
`TOKEN=$(gh auth token)`, is no secret, and the line is saved.

## Plugins (zpm)

`zpm.zsh` is a small plugin manager in the style of Zap. Each `Plug "owner/repo"`
line in `late.zsh` clones that GitHub repository into
`~/.local/share/zpm/plugins` on first use and sources it.

| Command | Does |
|---|---|
| `zpm list` | List the declared plugins. |
| `zpm update` | Update every plugin in parallel. |
| `zpm clean` | Remove plugins that are no longer declared. |
| `zpm compile` | Rebuild the `.zwc` byte-code cache. |
| `zpm doctor` | Report problems with the setup. |

The plugins are zsh-completions, fzf-tab, zsh-autosuggestions,
zsh-history-substring-search and fast-syntax-highlighting.

## Cached start-up

`eval "$(tool init zsh)"` starts the tool on every new shell just to print the
same code again. `cached-eval <name> <command...>` saves that output to
`~/.cache/zsh/init/<name>.zsh`, compiles it and sources the file instead. The
file's first line records the command and the binary's modification time,
and the file is regenerated when either one changes. starship, zoxide and fzf
start this way. `zsh-cache-clear` deletes the cache, and the next shell
rebuilds it.

Don't cache output that depends on the session: `fnm env` embeds a per-shell
directory under `/run/user`, so it runs live.

## Profiling

```zsh
ZSH_PROFILE=1 zsh -i -c exit             # zprof: time spent in each function
.claude/skills/zsh-nvim-testing/scripts/measure.py prompt   # HEAD against your edits; from the repo root
starship timings                         # cost of each prompt module
```

## Keys

Emacs mode. On top of zsh's defaults:

| Keys | Does |
|---|---|
| Up / Down | Search history for lines that start with what's typed. |
| Tab | Completion menu in fzf (fzf-tab). Shift+Tab goes back. |
| Ctrl+R | Search history in fzf. Ctrl+Y copies the selected command. |
| Ctrl+T | Insert a path picked in fzf. |
| Alt+C | `cd` into a directory picked in fzf. |
| Ctrl+Space | Expand aliases, global ones included. |
| Alt+Up | `cd ..` |
| Alt+Left | Back to the previous directory. |
| Ctrl+X Ctrl+E | Edit the command line in `$EDITOR`. |
| Alt+Q | Park the current line, run another command, then get it back. |
| Alt+M | Repeat the previous word. |
| Alt+E | Expand the command name to its full path. |
| Alt+S | Put `sudo` before the line, or before the last command when the line is empty. Again takes it out. |
| Alt+K | Delete to the start of the line. |
| Ctrl+Left / Ctrl+Right | Move by word. |
| Space | Expand history references such as `!!` and `!$`. |

Inside fzf, Ctrl+/ toggles the preview, Alt+Up and Alt+Down scroll it, and
Alt+A selects everything. F1–F12, Page Up, Page Down and Insert do nothing
rather than typing a `~`.

Tab after `git switch`, `checkout`, `merge`, `rebase` or `log` previews the
last commits of the branch, tag or commit under the cursor, and the diff of a
changed file.

`cd` itself is zoxide: `cd foo` jumps to the most-used directory matching
`foo`, `cd foo` then Space and Tab lists every match to pick from, and `cdi`
picks one in fzf.
