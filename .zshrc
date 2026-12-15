# Powerful but tastefully minimal zsh configuration
# Follows the XDG Base Directory specification

# =========================================================
# ZDOTDIR Fallback
# =========================================================

# /etc/zsh/zshenv exports ZDOTDIR pointing to ~/.config/zsh.
# Fall back if invoked directly or variable was cleared.
if [[ -z "$ZDOTDIR" ]]; then
  ZDOTDIR="$HOME/.config/zsh"
fi

# =========================================================
# Symlinked home (e.g. Fedora Atomic: /home -> /var/home)
# =========================================================

# A terminal opened at the resolved path would show /var/home/... instead of ~.
# Re-spell the start directory under $HOME (AUTO_PUSHD off so the dir stack stays clean).
() {
  setopt localoptions noautopushd
  local real=${HOME:A}
  [[ $real != $HOME && ( $PWD == $real || $PWD == $real/* ) ]] && cd -q -- "$HOME${PWD#$real}"
}

# =========================================================
# History
# =========================================================

HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
[[ -d "${HISTFILE:h}" ]] || mkdir -p "${HISTFILE:h}"
[[ -d "${XDG_CACHE_HOME:-$HOME/.cache}/zsh" ]] || mkdir -p "${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
HISTSIZE=1000000
SAVEHIST=1000000

setopt APPEND_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_FIND_NO_DUPS
setopt EXTENDED_HISTORY         # Record timestamp (epoch) and execution duration
setopt SHARE_HISTORY            # Share history live between sessions (implies incremental append)
setopt HIST_REDUCE_BLANKS       # Remove superfluous blanks from history commands

# =========================================================
# Shell Behaviour
# =========================================================

setopt AUTOCD
setopt NOBEEP
setopt NUMERIC_GLOB_SORT       # Sort file10 after file9, not after file1
setopt INTERACTIVE_COMMENTS    # '#' at the prompt starts a comment
setopt AUTO_PUSHD              # Make cd push old directory to stack
setopt PUSHD_IGNORE_DUPS       # Don't push duplicate directories to stack
setopt PUSHD_SILENT            # Don't print directory stack after pushd/popd

# =========================================================
# Completion System
# =========================================================

autoload -Uz compinit

# Full check (compaudit) once every 20 hours, else reuse the dump (-C)
_zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
# (N.mh-20): plain file modified within the last 20 hours; needs no EXTENDED_GLOB
_zcompdump_fresh=("$_zcompdump"(N.mh-20))
if (( $#_zcompdump_fresh )); then
  compinit -C -d "$_zcompdump"
else
  compinit -d "$_zcompdump" && touch "$_zcompdump"   # compinit keeps the old mtime when nothing changed
fi
unset _zcompdump _zcompdump_fresh

zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'   # doc matches Documents

# Colored completion lists (and fzf-tab); fill LS_COLORS if the system didn't
[[ -z $LS_COLORS ]] && (( $+commands[dircolors] )) && eval "$(dircolors -b)"
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}

# zoxide after compinit, so `z` gets completion. Init script cached: no fork per start.
if (( $+commands[zoxide] )); then
  _zoxide_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zoxide.zsh"
  [[ -f $_zoxide_cache && $_zoxide_cache -nt $commands[zoxide] ]] || zoxide init zsh >| $_zoxide_cache
  source $_zoxide_cache
  unset _zoxide_cache
fi

# =========================================================
# Fuzzy Finder (fzf key-bindings and completion)
# =========================================================

# fzf's shell integration from wherever this distro ships it; else ask fzf itself (>= 0.48)
_fzf_init() {
  local d
  for d in /usr/share/fzf/shell /usr/share/fzf /usr/share/doc/fzf/examples \
           /usr/share/zsh/plugins/fzf $HOME/.fzf/shell; do
    if [[ -f $d/key-bindings.zsh ]]; then
      source $d/key-bindings.zsh
      [[ -f $d/completion.zsh ]] && source $d/completion.zsh
      return
    fi
  done
  local s; s=$(fzf --zsh 2>/dev/null) && eval "$s"
}

(( $+commands[fzf] )) && { _fzf_init; unfunction _fzf_init }

# =========================================================
# Modular Config Modules
# =========================================================

(( $+commands[fzf] )) && source "$ZDOTDIR/fzf.zsh"
source "$ZDOTDIR/aliases.zsh"
source "$ZDOTDIR/bindings.zsh"
source "$ZDOTDIR/plugins.zsh"
_zsh_bindings
source "$ZDOTDIR/prompt.zsh"

# =========================================================
# Machine-Local Overrides
# =========================================================

if [[ -f "$ZDOTDIR/local.zsh" ]]; then
  source "$ZDOTDIR/local.zsh"
fi

# =========================================================
# Background Bytecode Compilation (.zwc)
# =========================================================

# Auto-compile modified config files to bytecode in background for instant sub-70ms startup
() {
  local f
  for f in "$ZDOTDIR"/.zshrc "$ZDOTDIR"/.zshenv "$ZDOTDIR"/*.zsh; do
    if [[ -f "$f" && (! -f "${f}.zwc" || "$f" -nt "${f}.zwc") ]]; then
      zcompile "$f" 2>/dev/null &!
    fi
  done
}

