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
sources=(
  "settings"
  "cache"
  "input"
  "env"
  "aliases"
)

for src in ${sources[@]}; do
  source $ZSH_CONF_DIR/core/$src.zsh
done
unset src sources

# Load starship Prompt (cached; see core/cache.zsh). Its init runs starship once more, only
# for the prompt of a line that goes on: a function under its path answers in its place.
if (( $+commands[starship] )); then
  function $commands[starship] { print -rn -- '%F{8}∙%f ' }
  cached-eval starship starship init zsh
  unfunction $commands[starship]
fi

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

# late.zsh loads in zle-line-init (core/input.zsh): the first prompt shows by then, and no
# key has been read. At once where no prompt comes (zsh -i -c, commands from a pipe), and on
# a new machine, where the plugins are still to be cloned.
if [[ -o zle && -t 0 && -z $ZSH_EXECUTION_STRING && -s $ZSH_CACHE_DIR/compdump ]]; then
  _late=$ZSH_CONF_DIR/late.zsh
else
  source $ZSH_CONF_DIR/late.zsh
fi

# Startup profiling: ZSH_PROFILE=1 zsh -i -c exit
# An `if`, not `&&`: as the file's last line, a false test left every new shell at status 1.
if (( ${+ZSH_PROFILE} )); then zprof; fi
