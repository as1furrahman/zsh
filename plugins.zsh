# Plugins (git submodules in plugins/)

# Autosuggestions
ZSH_AUTOSUGGEST_USE_ASYNC=1
ZSH_AUTOSUGGEST_MANUAL_REBIND=1
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200

# Load (syntax highlighting last)
() {
  local p f missing=()
  for p in $@; do
    f=$ZDOTDIR/plugins/$p/$p.plugin.zsh
    [[ -f $f ]] || f=$ZDOTDIR/plugins/$p/$p.zsh
    if [[ -f $f ]]; then source $f; else missing+=$p; fi
  done
  (( $+widgets[fzf-tab-complete] )) && zstyle ':completion:*' menu no
  (( $#missing )) && print -u2 "zsh: missing plugins ($missing); run: git -C $ZDOTDIR submodule update --init"
} ${commands[fzf]:+fzf-tab} zsh-autosuggestions zsh-syntax-highlighting
