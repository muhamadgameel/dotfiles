# git

The global git config: shared settings and aliases in `~/.config/git/config`,
plus `~/.config/git/attributes` and `~/.config/git/ignore`.

Your identity and anything for one machine only live in `~/.gitconfig`, a
plain file outside this repo. git reads it after the shared file, so it wins
where both set the same key. `git config --global` writes there, and so do
tools such as `gh auth setup-git`, so nothing edits the repo behind your back.
To add a setting on every machine, edit `.config/git/config` here.

`./setup.sh` creates `~/.gitconfig` and warns while the identity is missing:

```bash
git config --global user.name 'Your Name'
git config --global user.email you@example.com
git config --global user.signingkey <key id>
```

`git config --global --list` shows only that local file.
`git config --list --show-origin` shows every setting and the file it comes
from.

## What it changes

- Commits and tags are GPG-signed.
- `git pull` rebases. A rebase stashes uncommitted work first, applies
  `fixup!` commits, and moves stacked branches along with it.
- `git push` pushes the current branch, sets its upstream the first time, and
  sends tags that point at pushed commits.
- `git fetch` fetches every remote in parallel and prunes branches that were
  deleted upstream. Tags are left alone: pruning them also deletes every local
  tag that isn't pushed yet. A tag deleted upstream stays until you delete it.
- Conflicts show the common ancestor (`zdiff3`), and rerere replays
  resolutions you have made before.
- Diffs use the histogram algorithm, colour moved lines and detect copies.
  Neovim is the diff and merge tool: its folder diff for `git difftool`,
  nvimdiff for `git mergetool`.
- On a terminal, diffs render through [delta](https://github.com/dandavison/delta):
  syntax colours from the terminal palette, no `+`/`-` column, line numbers,
  and `n` and `N` jump between files. A file name is a link: a click opens the
  file in the default app. `git add -p` and lazygit use it too. Piped output stays
  plain, and without delta installed git falls back to no pager.
- GitHub remotes cloned over HTTPS push over SSH. HTTPS credentials come from
  the keyring (libsecret).
- The untracked cache speeds up `git status` everywhere. The file watcher
  (`core.fsmonitor`) stays off: killed at shutdown, it leaves its socket behind,
  and git waits a second on that before it starts a new one. starship gives git
  half a second, so the watcher never starts and every prompt stalls.
- git refuses to work in a bare repository that it merely finds itself in
  (`safe.bareRepository`): a cloned project can hide one in a folder, and its
  config would run a command at the first `git status` there. In a bare
  repository of your own, name it: `git --git-dir=. log`.
- Branch lists sort by last commit, tag lists by version.
- `attributes` puts function names in diff hunk headers for C, Go, Python,
  Rust, Kotlin, TypeScript, Lua, QML and more, and collapses lockfiles and
  `go.sum` in diffs. Shell files keep git's default: its bash driver doesn't
  recognise function names with a hyphen, which the zsh config uses.
- `ignore` covers OS and editor clutter, `.env` and other local environment
  files (`git add -f` commits one all the same), caches and logs, and scratch
  files (`scratch/`, `*.local`). A ctags `tags` file is
  ignored only at a repo's root, so a folder named `tags` is not.

## Aliases

`git aliases` lists them all. Several use `dbr`, which finds origin's default
branch (main, master, trunk or develop) even when `origin/HEAD` is unset.

### Status and branches

| Alias | Does |
|---|---|
| `s`, `st` | Short status with the branch line. |
| `root` | Path of the repository's top directory. |
| `sha` | Short hash of HEAD. |
| `dbr` | Name of origin's default branch. |
| `sw`, `sc` | `switch`, and `switch -c` to create a branch. |
| `br` | Branches with their upstreams. |
| `recent` | Branches by last commit, with their subject lines. |
| `home` | Switch to the default branch. |

### Committing and undoing

| Alias | Does |
|---|---|
| `ci`, `cm` | `commit`, `commit -m`. |
| `ca`, `can` | Amend; amend without editing the message. |
| `fixup <sha>`, `squash <sha>` | Make a `fixup!` or `squash!` commit; `git ri <sha>~1` folds it in. |
| `wip`, `unwip` | Commit everything as `WIP`, skipping hooks; undo that commit if HEAD is one. |
| `undo` | Drop the last commit and keep its changes staged. |
| `uncommit` | Drop the last commit and keep its changes unstaged. |
| `unstage <path>`, `discard <path>` | `restore --staged`; `restore`. |
| `nevermind` | Throw away all uncommitted work and untracked files. Destructive. |

### Diffs and history

| Alias | Does |
|---|---|
| `d`, `ds`, `dw` | Diff; staged diff; word diff. |
| `dt` | `difftool -d`: every changed file in one Neovim, as a list with old and new side by side. `]q` and `[q` step through the list, and an edit on the right is an edit of the working file. Takes what `git diff` takes, such as `--staged` or two commits. |
| `dbranch` | Everything this branch changed against the default branch. |
| `changed`, `changed-branch` | Changed file names, in the working tree or on this branch. |
| `l`, `lg`, `lga` | Graph log, one line per commit; `lga` includes every branch. |
| `last` | The last commit with its file stats. |
| `unmerged` | Commits on this branch that aren't on the default branch. |
| `standup` | Your commits since yesterday, across all branches. |
| `filelog <path>` | Full history of one file, following renames. |
| `bl <path>` | Blame that ignores whitespace and moved code, and honours `.git-blame-ignore-revs`. |
| `who`, `contributors` | Commit counts per author; `contributors` includes every branch. |

### Rebasing and pushing

| Alias | Does |
|---|---|
| `ri <base>` | Interactive rebase that folds in `fixup!` and `squash!` commits. |
| `rc`, `ra`, `rs` | Continue, abort or skip a rebase. |
| `sync` | Fetch every remote, then rebase onto the upstream. |
| `update` | Fetch origin, then rebase onto its default branch. |
| `p` | `push`. |
| `pf` | Force-push, but only if the remote hasn't moved since your last fetch. |

### Everything else

| Alias | Does |
|---|---|
| `sta`, `stash-all` | Stash, untracked files included. |
| `stl`, `stp`, `sts` | List stashes; pop; show a stash's patch. |
| `wt`, `wtl`, `wta`, `wtr` | `worktree`, and its list, add and remove. |
| `g <pattern>` | `grep`, grouped by file. |
| `f <pattern>` | Tracked files whose path matches. |
| `bs`, `bgood`, `bbad`, `breset` | Start, mark and reset a bisect. |
| `cleanup` | Delete local branches already merged into the default branch. |
| `gone`, `prune-gone` | List, or delete, branches whose upstream was deleted. |
| `aliases` | List every alias. |
