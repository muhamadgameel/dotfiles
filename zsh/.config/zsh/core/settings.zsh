autoload -Uz zmv

# Cache OS detection globally (used by aliases.zsh, env.zsh).
# $OSTYPE is a zsh builtin parameter, so this costs no fork.
case $OSTYPE in
  linux*)  typeset -g _os=Linux ;;
  darwin*) typeset -g _os=Darwin ;;
  *)       typeset -g _os=${(C)OSTYPE%%[0-9.]*} ;;
esac

# ===== Basics
setopt no_beep              # do not beep on error
setopt interactive_comments # Enable comments in interactive shell.
unsetopt clobber            # Do not overwrite existing files with > and >>.  Use >! and >>! to bypass.

# ===== Changing Directories
setopt auto_cd           # Auto changes to a directory without typing cd.
setopt auto_pushd        # cd automatically pushes old dir onto dir stack
setopt pushd_ignore_dups # No duplicate entries in dir stack
setopt pushd_silent      # Don't print dir stack after pushd/popd

# ===== Expansion and Globbing
setopt extended_glob # Use extended globbing syntax.

# ===== Printing
setopt combining_chars # Combine zero-length punctuation characters (accents) with the base character
setopt rc_quotes       # Allow 'Henry''s Garage' instead of 'Henry'\''s Garage'.

# ===== Jobs
setopt long_list_jobs # List jobs in the long format by default.
setopt auto_resume    # Resume existing job from background before creating a new process by typing its name
unsetopt bg_nice      # Do not run all background jobs at a lower priority
unsetopt hup          # Do not kill jobs on shell exit

# ===== Prompt
# starship's init sets this too, but cached-eval sources it with local options, so it wouldn't stick.
setopt prompt_subst

# ===== Pager
export LESS="--RAW-CONTROL-CHARS --use-color --quit-if-one-screen --no-init"

# ===== History
# HISTSIZE is deliberately larger than SAVEHIST: hist_expire_dups_first only has
# room to drop duplicates ahead of unique entries when the in-memory list is
# bigger than what gets written to disk.
HISTSIZE=120000
SAVEHIST=100000
# Under state, not cache: clearing ~/.cache must not take the history with it.
HISTFILE=${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history
[[ -d ${HISTFILE:h} ]] || command mkdir -p ${HISTFILE:h}

setopt extended_history       # Write the history file in the ":start:elapsed;command" format
setopt share_history          # Share history between all sessions (implies inc_append_history_time)
setopt hist_expire_dups_first # Delete duplicates first when HISTFILE size exceeds HISTSIZE.
setopt hist_ignore_all_dups   # Delete old recorded entry if new entry is a duplicate (implies hist_ignore_dups)
setopt hist_fcntl_lock        # Use fcntl locking on the history file; safer with many concurrent shells
setopt hist_ignore_space      # Ignore commands that start with space
setopt hist_save_no_dups      # Do not write duplicate entries in the history file
setopt hist_verify            # Show command with history expansion to user before running it
setopt hist_find_no_dups      # When searching history do not display results already cycled through twice
setopt hist_reduce_blanks     # Remove extra blanks from each command line being added to history

# Lines that stay in this terminal, where Up still finds them, and out of the history
# file: one with a password, a token or a key in it, and one whose command does not exist,
# or its typo would be suggested from then on. A value that comes from a variable or a
# command, as in TOKEN=$(...), is no secret.
() {
  local name='(token|secret|passw(or)?d|passphrase|[_?&-]pass|_pwd|(api|access|secret|private|auth)[_-]?key|_key)'
  local quote=$'["\']?' value=$'[^]["\'$`<>=(){}[:space:]-]'
  local -a secrets=(
    "$name$quote *[=:] *$quote$value"                       # NAME=value, --name=value, "name": "value"
    "-[a-z-]*$name +$quote$value"                           # --name value
    '://[^/@:[:space:]]*:[^/@$[:space:]][^/@[:space:]]*@'   # https://user:password@host
    'authorization: *([a-z]+ +)?[^$[:space:]]{12}'
    "curl .*-(u|-user)[ =]*$quote"'[^$:[:space:]]+:[^$[:space:]]'
    '(mysql|mariadb|7z)[a-z-]* .* -p[^$[:space:]]'
    '(sshpass|wpa_passphrase|htpasswd) |nmcli .*(password|psk) +[^$]|pass:[^$[:space:]]'
    'aws configure set .*(key|token) +[^$]'
    '(echo|print|printf) .*[|] *.*(sudo -s|-stdin|--with-token|chpasswd|secret)'
    # The forms that GitHub, GitLab, OpenAI, Anthropic, Slack, AWS, Google, npm, Hugging
    # Face, Stripe and Docker give their keys, a JWT and a private key.
    '(^|[^a-z0-9])(gh[a-z]_[a-z0-9]{16}|github_pat_|glpat-|sk-[a-z0-9_-]{20}|xox[a-z]-|akia[a-z0-9]{16}|aiza[a-z0-9_-]{30}|npm_[a-z0-9]{30}|hf_[a-z0-9]{30}|[sr]k_(live|test)_|dckr_pat_|eyj[a-z0-9_-]{10,}[.]|-----begin)'
  )
  typeset -g _secrets=${(j:|:)secrets}
}

# Runs at Enter, before the preexec functions, which read _secret too.
_history_filter() {
  setopt local_options no_case_match
  local MATCH MBEGIN MEND
  local -a match mbegin mend words=(${(z)1})
  typeset -gi _secret=0
  if [[ $1 =~ $_secrets ]]; then
    _secret=1
    return 2 # kept in memory only
  fi
  [[ $words[1] != [[:alnum:]_-]## || -d $words[1] ]] || whence -- $words[1] >/dev/null || return 2
}
autoload -Uz add-zsh-hook
add-zsh-hook zshaddhistory _history_filter

# ===== Window title
# The folder at a prompt, the command while one runs; a line that starts with a
# space or holds a secret stays out, as it does of the history. (V) spells out
# control characters, so a folder or an argument can't end the escape sequence early.
if [[ $TERM != (dumb|linux) ]]; then
  _title() { print -rn -- $'\e]2;'${(V)1}$'\a' }
  _title_precmd() { _title ${(%):-%~} }
  _title_preexec() { [[ $1 == ' '* ]] || (( _secret )) || _title $2 }
  add-zsh-hook precmd _title_precmd
  add-zsh-hook preexec _title_preexec
fi

# ===== Long commands
# A notification when a command that ran for 30 s or more ends while another
# window has the focus: the focused window's process has to be one of this
# shell's parents. Inside tmux, which knows it by itself, another pane counts too.
if [[ -n $HYPRLAND_INSTANCE_SIGNATURE ]] && (( $+commands[notify-send] )); then
  _long_preexec() {
    _long_start=$SECONDS _long_cmd=$2
    [[ $1 == ' '* ]] || (( _secret )) && _long_cmd='a command'
  }
  _long_precmd() {
    local code=$? took=$(( SECONDS - ${_long_start:-$SECONDS} )) pid=$$ focused
    unset _long_start
    (( took >= 30 )) || return 0
    if [[ -n $TMUX ]]; then
      focused=$(tmux display -p -t $TMUX_PANE '#{window_active}#{pane_active}#{client_flags}')
      [[ $focused == 11*focused* ]] && return 0
    else
      focused=${${(M)${(f)"$(hyprctl activewindow 2>/dev/null)"}:#[[:space:]]#pid: *}##* }
      while (( pid > 1 )); do
        (( pid == focused )) && return 0
        pid=${${"$(</proc/$pid/stat)"##*\) }[(w)2]}
      done
    fi
    notify-send -a Terminal -- "${${code:#0}:+Failed: }$_long_cmd" \
      "$(( took / 60 ))m $(( took % 60 ))s in ${(%):-%~}${${code:#0}:+, exit $code}"
  }
  preexec_functions+=(_long_preexec)
  precmd_functions+=(_long_precmd)
fi

# ===== Missing commands
# pkgfile's handler names the packages that have a command that is not installed.
if [[ -r /usr/share/doc/pkgfile/command-not-found.zsh ]]; then
  source /usr/share/doc/pkgfile/command-not-found.zsh
fi
