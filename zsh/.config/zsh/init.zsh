# ZSH_CONF_DIR is already set by .zshrc; derive it from this file's own path so
# init.zsh also works when sourced directly.
typeset -g ZSH_CONF_DIR=${0:a:h}

# Load custom completions
fpath+=$ZSH_CONF_DIR/completions

# Load custom functions. With none, skip the call: a bare `autoload` lists every function.
fpath+=$ZSH_CONF_DIR/functions
() { (( $# )) && autoload -Uz -- "$@" } "$ZSH_CONF_DIR"/functions/[^_]*(N:t)

# Load configs.
#
# Order matters: settings first (options everything else assumes), then input,
# then env before aliases, which test for commands and need the whole PATH.
# Completion is deliberately loaded *after* the plugins below
# so that plugins contributing to $fpath are registered before compinit runs.
sources=(
  "settings"
  "cache"
  "input"
  "env"
  "aliases"
  "fzf"
)

for src in ${sources[@]}; do
  source $ZSH_CONF_DIR/core/$src.zsh
done
unset src sources

# load Zpm package manager
source $ZSH_CONF_DIR/zpm.zsh

# Plugins that add completions must load before compinit.
Plug "zsh-users/zsh-completions"

# Completion system (compinit). Everything above has finished touching $fpath.
source $ZSH_CONF_DIR/core/completion.zsh

# zoxide as `cd`. After compinit, because it registers its completion through compdef.
cached-eval zoxide zoxide init zsh --cmd cd

# fzf-tab must come after compinit and before any plugin that wraps ZLE widgets.
Plug "Aloxaf/fzf-tab"

# Remaining plugins. fast-syntax-highlighting wraps widgets and must stay last.
Plug "zsh-users/zsh-autosuggestions"
Plug "zsh-users/zsh-history-substring-search"
Plug "zdharma-continuum/fast-syntax-highlighting"
# Its default for comments is bold black, which is invisible on a dark background.
FAST_HIGHLIGHT_STYLES[comment]='fg=8'

# History substring search. Bind both the normal and application-mode cursor
# sequences so this works regardless of terminfo/smkx state.
bindkey-seq history-substring-search-up   "$key_info[Up]"   "$key_alt[Up]"
bindkey-seq history-substring-search-down "$key_info[Down]" "$key_alt[Down]"

# Auto Suggestions (fall back to completion engine when history has no match)
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
# Rebind widgets once at startup instead of on every precmd -- a measurable
# startup and per-prompt saving. Safe as long as no widget is defined later.
ZSH_AUTOSUGGEST_MANUAL_REBIND=1

# Load starship Prompt (cached; see core/cache.zsh)
cached-eval starship starship init zsh

# starship's init sets RPROMPT to a second `starship prompt --right` command
# substitution, which zsh runs on every prompt. right_format is empty, so that
# whole process renders nothing -- measured at ~5ms per prompt, roughly a third
# of the total. Drop it. If right_format is ever set in starship.toml, delete
# these two lines to get the right prompt back.
RPROMPT=''

# zle-line-finish (core/input.zsh) shrinks the prompt of an entered line to the
# prompt character, so the scrollback is commands and their output.
_prompt_full=$PROMPT
_prompt_restore() { PROMPT=$_prompt_full }
precmd_functions+=(_prompt_restore)

# Startup profiling: ZSH_PROFILE=1 zsh -i -c exit
# An `if`, not `&&`: as the file's last line, a false test left every new shell at status 1.
if (( ${+ZSH_PROFILE} )); then zprof; fi
