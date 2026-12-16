# Key bindings

# Escape delay
KEYTIMEOUT=5

# History search
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search

() {
  local km k

  # Insert modes
  for km in emacs viins; do
    bindkey -M $km '^[[1;5C' forward-word
    bindkey -M $km '^[[1;5D' backward-word
    for k in '^[[A' '^[OA'; do bindkey -M $km $k up-line-or-beginning-search; done
    for k in '^[[B' '^[OB'; do bindkey -M $km $k down-line-or-beginning-search; done
    (( $+widgets[autosuggest-toggle] )) && bindkey -M $km '^\' autosuggest-toggle
    (( $+widgets[fzf-tab-complete] )) || bindkey -M $km '^[[Z' reverse-menu-complete
  done

  # Navigation keys
  for km in emacs viins vicmd; do
    for k in '^[[H' '^[OH' '^[[1~' '^[[7~' $terminfo[khome]; do bindkey -M $km $k beginning-of-line; done
    for k in '^[[F' '^[OF' '^[[4~' '^[[8~' $terminfo[kend]; do bindkey -M $km $k end-of-line; done
    for k in '^[[3~' $terminfo[kdch1]; do bindkey -M $km $k delete-char; done
    bindkey -M $km '^[[3;5~' kill-word
  done

  # Vi normal mode
  for k in k '^[[A' '^[OA'; do bindkey -M vicmd $k up-line-or-beginning-search; done
  for k in j '^[[B' '^[OB'; do bindkey -M vicmd $k down-line-or-beginning-search; done
}
