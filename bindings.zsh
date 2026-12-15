# Keybindings. Vi mode is opt-in (ZSH_VI=1): in normal mode a terminal paste
# is read as vi commands instead of text.

KEYTIMEOUT=5   # 50 ms escape delay; still survives multi-byte keys over SSH

[[ -n $ZSH_VI ]] && bindkey -v || bindkey -e

# Up/Down search history by the start of the typed line (built in, no plugin)
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

# Called from .zshrc once plugins are loaded, so their widgets exist.
_zsh_bindings() {
  local km
  for km in emacs viins; do
    (( $+widgets[fzf-tab-complete] )) && bindkey -M $km '^I' fzf-tab-complete
    bindkey -M $km '^[[1;5C' forward-word    # Ctrl+Right
    bindkey -M $km '^[[1;5D' backward-word   # Ctrl+Left
    (( $+widgets[_fzf_file_no_hidden] )) && bindkey -M $km '^F' _fzf_file_no_hidden
    (( $+widgets[autosuggest-toggle] )) && bindkey -M $km '^\' autosuggest-toggle
    # normal and application cursor mode
    bindkey -M $km '^[[A' up-line-or-beginning-search
    bindkey -M $km '^[OA' up-line-or-beginning-search
    bindkey -M $km '^[[B' down-line-or-beginning-search
    bindkey -M $km '^[OB' down-line-or-beginning-search
  done
  bindkey -M vicmd 'k' up-line-or-beginning-search
  bindkey -M vicmd 'j' down-line-or-beginning-search
}
