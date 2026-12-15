# =========================================================
# Plugins (git submodules in plugins/, pinned by the repo)
# =========================================================

ZPLUGINDIR="${ZDOTDIR:-$HOME/.config/zsh}/plugins"
typeset -ga _zplugin_missing=()

# Source a plugin from its submodule. Never clones: startup must not touch the network.
# Update: git -C "$ZDOTDIR" submodule update --remote plugins/<name>, test, commit.
_zplugin_load() {
  local plugin_path="${ZPLUGINDIR}/${2}"
  local plugin_file="${plugin_path}/${2}.plugin.zsh"
  [[ -f "$plugin_file" ]] || plugin_file="${plugin_path}/${2}.zsh"

  if [[ ! -f "$plugin_file" ]]; then
    _zplugin_missing+=("$2")
    return 1
  fi

  # Bytecode compile if missing or modified
  if [[ ! -f "${plugin_file}.zwc" || "$plugin_file" -nt "${plugin_file}.zwc" ]]; then
    zcompile "$plugin_file" 2>/dev/null
  fi
  source "$plugin_file"
}

# 1. Interactive fuzzy tab completion (must load before syntax-highlighting & autosuggestions)
if (( $+commands[fzf] )) && _zplugin_load Aloxaf fzf-tab; then
  # Disable native completion menu only when fzf-tab is successfully active
  zstyle ':completion:*' menu no
fi

# 2. Syntax highlighting & line suggestions
_zplugin_load zdharma-continuum fast-syntax-highlighting

# Zero-latency asynchronous autosuggestions (never blocks keystrokes)
export ZSH_AUTOSUGGEST_USE_ASYNC=1
export ZSH_AUTOSUGGEST_MANUAL_REBIND=1
export ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=200
_zplugin_load zsh-users zsh-autosuggestions
_zplugin_load zsh-users zsh-history-substring-search

# 3. Vi mode (opt-in: ZSH_VI=1; see bindings.zsh)
[[ -n $ZSH_VI ]] && _zplugin_load jeffreytse zsh-vi-mode

(( $#_zplugin_missing )) && print -u2 "zsh: missing plugins (${_zplugin_missing}); run: git -C ${ZDOTDIR:-$HOME/.config/zsh} submodule update --init"
