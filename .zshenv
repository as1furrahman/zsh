# Environment for zsh

# System rc files: login shells only
[[ -o login ]] || setopt NO_GLOBAL_RCS

# Unique PATH
typeset -U PATH path

# XDG directories
export XDG_CONFIG_HOME=${XDG_CONFIG_HOME:-$HOME/.config}
export XDG_CACHE_HOME=${XDG_CACHE_HOME:-$HOME/.cache}
export XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
export XDG_STATE_HOME=${XDG_STATE_HOME:-$HOME/.local/state}

# PATH: local and cargo binaries
path=(~/.local/bin ~/.cargo/bin(N/) $path)

# Editor
if (( $+commands[nvim] )); then export EDITOR=nvim
elif (( $+commands[vim] )); then export EDITOR=vim
else export EDITOR=vi; fi
export VISUAL=$EDITOR

# Man pager
if (( $+commands[bat] )); then
  export MANPAGER="bat -l man -p"
  export MANROFFOPT=-c
fi

# SSH agent
if [[ -z ${SSH_AUTH_SOCK-} ]]; then
  for _sock in "${XDG_RUNTIME_DIR:-/run/user/${EUID}}"/{gcr/ssh,ssh-agent.socket}; do
    [[ -S $_sock ]] && { export SSH_AUTH_SOCK=$_sock; break; }
  done
  unset _sock
fi
