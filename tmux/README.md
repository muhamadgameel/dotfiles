# tmux

The bar at the top is drawn like Neovim's: a block with the session's name, then
the tabs, then the folder. The block is yellow while tmux waits for a key and
purple in copy mode. The colours are the desktop theme's, from a file that
quickshell writes, also in a tmux that runs already; without that file, as on
macOS, they are the terminal's own.

## Keys

Press the backtick, let go, then press the key. The bar shows the main ones while
it waits. Two backticks type one.

| Key | Does |
|---|---|
| `v` / `h` | Split side by side / one below the other, as Space `s` `v` and Space `s` `h` do in Neovim. |
| `x` | Close the pane. It asks first while a program runs in it. |
| `m` / `e` | Maximise the pane or put it back / make the panes equal. |
| `H` `J` `K` `L` | Move the border left, down, up or right. |
| `c` / `r` | New tab in the same folder / rename the tab. |
| `n` / `p` / Tab | Next tab / previous tab / find a tab by typing. |
| `f` | Floating terminal, here or away. It keeps what it shows. |
| `s` | Pick a project or an open session. A project opens as a session of its own. |
| `g` | lazygit for the folder. |
| `y` | Scroll back and copy: move as in Vim, `v` to select, `y` to copy. |
| `d` | Leave tmux with everything running. SUPER+SHIFT+Return comes back to it. |
| `R` / `?` | Read `tmux.conf` again / list every key. |

Without the backtick:

| Key | Does |
|---|---|
| Ctrl+`h` `j` `k` `l` | Go to the pane left, down, up or right, through Neovim's windows on the way. |
| Alt+`1` to `9` | Go to that tab. |

The Ctrl keys go to the program where there is no pane on that side, so Ctrl+L
still clears a pane that has none to its right. fzf, lazygit, Claude Code, less and
man always get them. The other half is in Neovim's `lua/core/keymaps.lua`.

The mouse works too: click a tab or a pane, drag a border, scroll back with the
wheel. Selecting text copies it. Ctrl+click opens a link, also one that goes on in the
next line: web addresses, `file://` and `mailto:`, through `open-link`. Holding Shift
gives the mouse to Alacritty, which underlines the link first.

## After a restart

The first tmux after a login brings back the sessions, tabs, splits and folders from
before, 0.4 s after it opens. nvim, vim, man, less, tail, top, htop, btop and lazygit
start again; anything else is a plain shell in its folder, and what was on the screen
is gone. The list is `@resurrect-default-processes` in `tmux.conf`.

`sessions` does this with [tmux-resurrect](https://github.com/tmux-plugins/tmux-resurrect),
which `./setup.sh install user` downloads on Linux; without it nothing is saved. It
saves a minute after a change, and at once when the terminal closes, to
`~/.local/state/tmux/sessions`. Delete that file to start empty after the next
login. The command lines of other programs are never written there, since they can
hold a password. The floating terminal is not saved.

`projects` is the picker behind `s`. It lists what the desktop's launcher does: the
folders in the projects folder from the desktop's settings, and the repositories in
them.
