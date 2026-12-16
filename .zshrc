# Interactive shell

# Home path (/var/home -> /home)
() {
  setopt localoptions noautopushd
  local real=${HOME:A}
  [[ $real != $HOME && ( $PWD == $real || $PWD == $real/* ) ]] && cd -q -- "$HOME${PWD#$real}"
}

# Directories
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
[[ -d "${HISTFILE:h}" ]] || mkdir -p "${HISTFILE:h}"
[[ -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh" ]] || mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"

# History
HISTSIZE=1000000
SAVEHIST=1000000
setopt HIST_IGNORE_DUPS
setopt HIST_FIND_NO_DUPS
setopt EXTENDED_HISTORY
setopt SHARE_HISTORY
setopt HIST_REDUCE_BLANKS
setopt HIST_IGNORE_SPACE

# Options
setopt AUTOCD
setopt NOBEEP
setopt NUMERIC_GLOB_SORT
setopt INTERACTIVE_COMMENTS
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT

# Completion
autoload -Uz compinit
_zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
_zcompdump_fresh=("$_zcompdump"(N.mh-20))
if (( $#_zcompdump_fresh )); then
  compinit -C -d "$_zcompdump"
else
  compinit -d "$_zcompdump" && touch "$_zcompdump"
fi
unset _zcompdump _zcompdump_fresh

zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

# Completion colors
[[ -z $LS_COLORS ]] && (( $+commands[dircolors] )) && eval "$(dircolors -b)"
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}

# zoxide
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

# Keymap
[[ -n $ZSH_VI ]] && bindkey -v || bindkey -e

# fzf
if (( $+commands[fzf] )); then
  () {
    local d
    for d in /usr/share/fzf/shell /usr/share/fzf; do
      [[ -f $d/key-bindings.zsh ]] || continue
      source $d/key-bindings.zsh
      [[ -f $d/completion.zsh ]] && source $d/completion.zsh
      return
    done
    local s; s=$(fzf --zsh 2>/dev/null) && eval "$s"
  }
  source "$ZDOTDIR/fzf.zsh"
fi

# Modules
source "$ZDOTDIR/aliases.zsh"
source "$ZDOTDIR/plugins.zsh"
source "$ZDOTDIR/bindings.zsh"
source "$ZDOTDIR/prompt.zsh"

# Local overrides
[[ -f "$ZDOTDIR/local.zsh" ]] && source "$ZDOTDIR/local.zsh"
true
