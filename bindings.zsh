# Keybindings. Vi mode is opt-in (ZSH_VI=1, keymap set in .zshrc): in normal mode a terminal paste
# is read as vi commands instead of text.

KEYTIMEOUT=5   # 50 ms escape delay; still survives multi-byte keys over SSH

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
  # Home/End/Delete: every sequence terminals send (xterm normal + keypad mode,
  # VTE/tmux/linux console, rxvt), plus whatever terminfo says for this TERM
  local k
  for km in emacs viins vicmd; do
    for k in '^[[H' '^[OH' '^[[1~' '^[[7~' $terminfo[khome]; do bindkey -M $km $k beginning-of-line; done
    for k in '^[[F' '^[OF' '^[[4~' '^[[8~' $terminfo[kend]; do bindkey -M $km $k end-of-line; done
    for k in '^[[3~' $terminfo[kdch1]; do bindkey -M $km $k delete-char; done
    bindkey -M $km '^[[3;5~' kill-word   # Ctrl+Delete
  done
  for k in k '^[[A' '^[OA'; do bindkey -M vicmd $k up-line-or-beginning-search; done
  for k in j '^[[B' '^[OB'; do bindkey -M vicmd $k down-line-or-beginning-search; done
  # Shift+Tab: previous entry in the native menu (fzf-tab's fzf menu handles keys itself)
  (( $+widgets[fzf-tab-complete] )) || { bindkey -M emacs '^[[Z' reverse-menu-complete; bindkey -M viins '^[[Z' reverse-menu-complete; }
}
