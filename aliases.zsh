# Aliases

# Listing
if (( $+commands[eza] )); then
  alias ls='eza'
  alias ll='eza -l --git'
  alias la='eza -la --git'
else
  alias ls='ls --color=auto'
  alias ll='ls -lh'
  alias la='ls -lAh'
fi

# Core utilities
alias grep='grep --color=auto'
alias df='df -h'
(( $+commands[rg] )) && alias rgi='rg -i'
(( $+aliases[which] )) && unalias which

# Navigation
alias -- -='cd -'
alias d='dirs -v | head -10'
alias 1='cd +1'
alias 2='cd +2'
alias 3='cd +3'
alias 4='cd +4'

# File manager
if (( $+commands[fff] )); then
  export FFF_LS_COLORS=1 FFF_COL1=4 FFF_COL2=7 FFF_COL3=2 FFF_COL4=1 FFF_COL5=5
  f() {
    fff "$@"
    local cdfile="${XDG_CACHE_HOME:-$HOME/.cache}/fff/.fff_d" dest
    [[ -f $cdfile ]] && dest=$(< $cdfile)
    [[ -d $dest && $dest != $PWD ]] || return 0
    cd -- "$dest"
  }
fi

# Editor
(( $+commands[nvim] )) && alias vim='nvim'

# Git
alias gadog='PAGER="less -F -X" git log --all --decorate --oneline --graph'
[[ -d "$ZDOTDIR/.git" ]] && alias dotfiles='git -C "$ZDOTDIR"'

# Help
if (( $+commands[bat] )); then
  help() { "$@" --help 2>&1 | bat --plain --language=help }
else
  help() { "$@" --help 2>&1 | ${PAGER:-${commands[less]:-more}} }
fi
