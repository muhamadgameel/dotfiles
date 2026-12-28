# What the first prompt does not wait for: completion, and the plugins of the line editor.
# It loads right after that prompt shows; see the end of init.zsh.

source $ZSH_CONF_DIR/core/fzf.zsh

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
typeset -gA FAST_HIGHLIGHT_STYLES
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

# It would bind the widgets at the first prompt, which has been.
(( $+functions[_zsh_autosuggest_start] )) && _zsh_autosuggest_start
