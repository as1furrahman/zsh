# fzf

# File list
if (( $+commands[fd] )); then
  export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git --strip-cwd-prefix'
else
  export FZF_DEFAULT_COMMAND='find . -name .git -prune -o -type f -print'
fi
export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND

# Appearance
export FZF_DEFAULT_OPTS='
  --height=60%
  --layout=reverse
  --border=rounded
  --prompt="> "
  --pointer=">"
  --preview-window=right:65%:wrap:border-left
'

# Previews
() {
  local file='cat' dir='ls -1 --color=always'
  (( $+commands[bat] )) && file='bat --color=always --style=plain,numbers --line-range=:500'
  (( $+commands[eza] )) && dir='eza -1 --color=always'

  export FZF_CTRL_T_OPTS="--preview '$file {}'"

  # fzf-tab
  zstyle ':completion:*:git-checkout:*' sort false
  zstyle ':completion:*:descriptions' format '[%d]'
  zstyle ':fzf-tab:*' switch-group '<' '>'
  zstyle ':fzf-tab:complete:cd:*' fzf-preview "$dir \$realpath"
  zstyle ':fzf-tab:complete:*:*' fzf-preview \
    "if [[ -f \$realpath ]]; then $file \$realpath; elif [[ -d \$realpath ]]; then $dir \$realpath; fi"
  zstyle ':fzf-tab:complete:kill:*' fzf-preview '[[ $group == "[process ID]" ]] && ps -p "$word" -o command='
  zstyle ':fzf-tab:complete:kill:*' fzf-flags '--preview-window=down:3:wrap'
}
