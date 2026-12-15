# ~/.config/zsh/.zshenv

# ---------- Deduplicate PATH and path array ----------
# In Zsh, scalar $PATH and array $path are linked. Setting -U ensures
# every entry is unique, preventing duplicates across subshells.
typeset -U PATH path

# ---------- XDG base directories ----------
# Centralizes config/cache/data locations
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"

# ---------- GPG ----------
[[ -t 0 && -n "$TTY" ]] && export GPG_TTY="$TTY"

# ---------- Native Suckless Prompt ----------
export ZSH_PROMPT="native"

# ---------- Completion Optimization ----------
# Ubuntu's /etc/zsh/zshrc runs compinit unless this is set; .zshrc runs it again
# with a cache and a 20-hour audit guard. Stand the system one down so there is
# one dump to build and one directory scan at startup, not two.
skip_global_compinit=1

# ---------- fff (Fast File Manager) ----------
export DWL_FILEMGR="fff"
export FFF_LS_COLORS=1
export FFF_COL1=4
export FFF_COL2=7
export FFF_COL3=2
export FFF_COL4=1
export FFF_COL5=5

# ---------- PATH ----------
# Personal binaries/scripts
export PATH="$HOME/.local/bin:$PATH"

# ---------- Tools (detected, never assumed) ----------
# Editor used by git, crontab, etc.: nvim > vim > vi
if (( $+commands[nvim] )); then export EDITOR=nvim
elif (( $+commands[vim] )); then export EDITOR=vim
else export EDITOR=vi; fi
export VISUAL=$EDITOR

# bat is "batcat" on Debian/Ubuntu. Empty when neither exists.
typeset -g _bat=''
(( $+commands[bat] )) && _bat=bat || { (( $+commands[batcat] )) && _bat=batcat; }
if [[ -n $_bat ]]; then
  export MANPAGER="$_bat -l man -p"
  export MANROFFOPT=-c   # plain text from groff so bat does the highlighting
fi

# ---------- Docker / Podman Compatibility ----------
if [[ -S "${XDG_RUNTIME_DIR:-/run/user/${EUID}}/podman/podman.sock" ]]; then
  export DOCKER_HOST="unix://${XDG_RUNTIME_DIR:-/run/user/${EUID}}/podman/podman.sock"
fi
# ---------- Cargo / Rust ----------
[[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

