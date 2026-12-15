# Listing: eza when installed (no icons), else plain ls with colors
if (( $+commands[eza] )); then
  alias ls='eza'
  alias ll='eza -lh --git'
  alias la='eza -lah --git'
  alias tree='eza --tree'
else
  alias ls='ls --color=auto'
  alias ll='ls -lh'
  alias la='ls -lAh'
fi

# Better cat when bat/batcat exists; pipe- and script-safe (no decoration, no pager)
[[ -n $_bat ]] && alias cat="$_bat --style=plain --paging=never"

# =========================================================
# Core utilities
# =========================================================

alias grep='grep --color=auto'
(( $+commands[rg] )) && alias rgi='rg -i'
alias df='df -h'

# =========================================================
# Navigation
# =========================================================

alias -- -='cd -'            # cd - jumps to previous directory
alias d='dirs -v | head -10'  # Show directory stack

# Positive indices match the numbers dirs -v shows
alias 1='cd +1'
alias 2='cd +2'
alias 3='cd +3'
alias 4='cd +4'

# fff integration (suckless fast file manager with cd on exit)
(( $+commands[fff] )) && f() {
  fff "$@"
  local cdfile="${XDG_CACHE_HOME:-$HOME/.cache}/fff/.fff_d"
  if [[ -f "$cdfile" ]]; then
    local dest
    dest=$(< "$cdfile")
    [[ -d "$dest" && "$dest" != "$PWD" ]] && cd "$dest"
  fi
}

# =========================================================
# Editor
# =========================================================

(( $+commands[nvim] )) && alias vim='nvim'

# =========================================================
# Git
# =========================================================

alias gadog='PAGER="less -F -X" git log --all --decorate --oneline --graph'

# This config's own repo
[[ -d "$ZDOTDIR/.git" ]] && alias dotfiles='git -C "$ZDOTDIR"'

# =========================================================
# Help Formatter (BreadOnPenguins bathelp)
# =========================================================

# help <cmd>: --help output, syntax-highlighted when bat/batcat exists
if [[ -n $_bat ]]; then
  alias bathelp="$_bat --plain --language=help"
  help() { "$@" --help 2>&1 | bathelp }
else
  help() { "$@" --help 2>&1 | ${PAGER:-${commands[less]:-more}} }
fi
