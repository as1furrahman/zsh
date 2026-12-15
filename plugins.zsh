# Plugins: git submodules in plugins/, pinned by the repo. Never clones: startup stays offline.
# Update: git -C "$ZDOTDIR" submodule update --remote plugins/<name>, test, commit.

typeset -ga _zplugin_missing=()

_zplugin_load() {
  local f=$ZDOTDIR/plugins/$1/$1.plugin.zsh
  [[ -f $f ]] || f=$ZDOTDIR/plugins/$1/$1.zsh
  if [[ -f $f ]]; then source $f; else _zplugin_missing+=$1; return 1; fi
}

# fzf-tab first; it replaces the native menu, so turn that off only when it loads
(( $+commands[fzf] )) && _zplugin_load fzf-tab && zstyle ':completion:*' menu no

ZSH_AUTOSUGGEST_USE_ASYNC=1
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200
_zplugin_load zsh-autosuggestions

# Must be last: it wraps every widget defined so far
_zplugin_load zsh-syntax-highlighting

(( $#_zplugin_missing )) && print -u2 "zsh: missing plugins ($_zplugin_missing); run: git -C $ZDOTDIR submodule update --init"
