# Lean, Linux-wide zsh config — design

Repo: `~/Projects/zsh` (branch `universal`). Live: `~/.config/zsh -> ~/Projects/zsh`.
Supersedes `2026-12-15-universal-zsh-design.md` (deleted in this change).

## Intent
The user wants the config clean in the suckless sense — no bloat, no dead lines,
nothing that exists "just in case" — and working on every Linux distribution.
macOS was considered and dropped by the user: Linux only.

## Goals
1. Every line has a job. Remove dead, redundant and default-restating lines (list below).
2. Fewer moving parts: 5 plugins -> 3 (user picked approach B).
3. Works on any Linux with zsh >= 5.8: glibc and BusyBox userlands (Alpine), all common
   fzf install locations, with or without optional tools.
4. Fix the defects found in the audit (network at startup, Fedora fzf fork, `z` completion,
   `.git` in Ctrl+T, stale compdump).

## Non-goals
- macOS / BSD (user's decision). Homebrew paths in the fzf search list are removed.
- New features, new tools, new key bindings, prompt changes.
- Pushing to GitHub (separate step, user decides after review).

## Anti-goals (failure even if it works)
- Any network access at shell start.
- Any startup output on a normal machine.
- Startup slower than 0.1s on this machine (today 0.05s).
- A command (`ls`, `cat`, `diff`, `vim`, `man`, Tab, Ctrl+R/T/F, Up/Down) that errors because
  a tool or a GNU option is missing.

## Approaches (user picked B)
- A. Trim only — keep all 5 plugins, remove dead lines, block fsh's download. Least change, keeps bloat.
- **B. Lean (chosen)** — replace zsh-vi-mode with zsh's built-in vi mode, zsh-history-substring-search
  with zsh's built-in `up/down-line-or-beginning-search` (prefix match instead of substring, accepted),
  fast-syntax-highlighting with zsh-users/zsh-syntax-highlighting (no themes, no network). Keep
  zsh-autosuggestions and fzf-tab.
- C. Bare — no plugins. Rejected: loses daily comfort for purity.

## Design

### Plugins (submodules)
- Remove submodules: `fast-syntax-highlighting`, `zsh-vi-mode`, `zsh-history-substring-search`
  (`git submodule deinit` + `git rm`, clean `.git/modules/...`).
- Add `plugins/zsh-syntax-highlighting` = https://github.com/zsh-users/zsh-syntax-highlighting
  pinned to release tag `0.8.0` (peeled commit).
- Load order: fzf-tab (only with fzf), zsh-autosuggestions, zsh-syntax-highlighting **last**
  (its docs require it to load after every widget is defined).
- No `zcompile` of plugins; drop `ignore = dirty` from `.gitmodules` (it existed only for `.zwc`
  files). *(my call)*
- `_zplugin_load` takes just the plugin name (owner arg was unused). Keep the one-line missing-plugins hint.

### Built-in replacements (bindings.zsh)
- History search: `autoload -Uz up-line-or-beginning-search down-line-or-beginning-search`,
  `zle -N` both, bind to `^[[A`/`^[OA` and `^[[B`/`^[OB` in emacs and viins; in vicmd also `k`/`j`.
  Must be defined before zsh-syntax-highlighting loads.
- Vi mode: `ZSH_VI=1` -> `bindkey -v` (no plugin, no cursor shapes). Delete all `ZVM_*` lines and
  `zvm_after_init`. `_zsh_bindings` runs once after plugins in both modes.
- `_zsh_bindings` no longer re-sources fzf (that was only needed because zsh-vi-mode reset keymaps).
  It must set the keymap (`bindkey -e`/`-v`) **before** fzf's integration is sourced, or the
  fzf bindings must be (re)bound for viins — builder verifies Ctrl+R/T work in both modes.

### Removals (dead / redundant, verified in the audit)
- `.zshenv`: `DWL_FILEMGR`; `GPG_TTY` moves to `.zshrc`.
- `.zshrc`: ZDOTDIR fallback block (dead); `APPEND_HISTORY` (default); the whole background
  `zcompile` block; `zcompile` of the compdump and of the zoxide cache.
- `aliases.zsh`: `compdef _eza ls` (alias already completes as eza); `setopt NO_PUSHD_MINUS`
  (default); `glog` (git already pages with `less -FRX`); `ghostcfg` (target doesn't exist);
  `r` alias (shadows zsh's `r` builtin) — `rgi` kept only when `rg` exists.
- `plugins.zsh`: `export` on the three autosuggest variables.
- `prompt.zsh`: `RPROMPT=''` (default).
- `fzf.zsh`: `export` on `_FZF_PREVIEW_CMD` (only used in this shell).

### Fixes
- XDG vars: only default when unset (`: ${XDG_CONFIG_HOME:=$HOME/.config}` + export), never override.
- fzf integration search list (no Homebrew): `/usr/share/fzf/shell` (Fedora), `/usr/share/fzf` (Arch),
  `/usr/share/doc/fzf/examples` (Debian/Ubuntu), `/usr/share/zsh/plugins/fzf` (Alpine), `~/.fzf/shell`;
  then `fzf --zsh` if fzf supports it (NixOS, newer releases). Sourced once per start.
- zoxide init moves after `compinit` so `z` gets Tab completion. Keep the cached init file.
- Compdump: after a full `compinit`, `touch` the dump so the 20-hour check works.
- Ctrl+T/Ctrl+F: fd gets `--exclude .git`; `find` fallback prunes `.git`.
- Completion colors (`dircolors`, `list-colors`) move from `fzf.zsh` to the completion section of
  `.zshrc`, so they work without fzf.
- fff variables (`FFF_*`) only exported when fff is installed. *(my call)*

### Every-Linux (BusyBox) portability
- `ls` fallback: `ls --color=auto` works on GNU and BusyBox; keep.
- `diff --color=auto` alias: BusyBox diff has no `--color` -> remove the alias; `git diff` is already
  colored. *(my call)*
- `grep --color=auto`, `df -h`: supported by BusyBox; keep.
- `help()` fallback pager: `${PAGER:-less}` -> fall back to `more` when `less` is missing. *(my call)*
- `.zshenv` `/run/user/$EUID` fallbacks stay (guarded by `-S`, harmless where absent).

### Tests and CI (`tests/check.zsh`, `.github/workflows/ci.yml`)
- Commit the pending root-prompt fix (`$PC`) in `tests/check.zsh`.
- Update checks that name removed plugins; add `no_network` (fake `curl`/`wget` first in PATH log
  any call -> log must be empty after a cold start) and `z_completion` (`_comps[z]` set when zoxide exists).
- CI: replace the zsh-vi-mode step with a `ZSH_VI=1` check that `bindkey -lL main` reports `viins`;
  add an Alpine job (`alpine:latest`, BusyBox userland) with `zsh git python3` + optional tools.

### Docs
- README: plugin list (3), Up/Down = prefix history search, vi mode = built-in, "Linux only",
  remove Homebrew mention if any, keep install/uninstall.
- Delete old spec `2026-12-15-universal-zsh-design.md` (describes fsh, zcompile, zsh-vi-mode). *(my call)*

### Outside the repo (this machine)
- Remove leftovers: `~/.zsh_history` (1 line), `~/.cache/fsh`, generated `*.zwc` files in the repo.
- Remove `~/.local/share/fonts/nerd-symbols` + `fc-cache -f`; drop `,Symbols Nerd Font Mono:pixelsize=20`
  from `~/.config/foot/foot.ini`; `foot --check-config`. *(my call: carried over from the previous
  plan, which the user approved; no icons are used anywhere any more)*

## Verification
- `zsh tests/check.zsh` all ok on this machine (3 runs, no flakes); startup <= 0.1s.
- Manual pty check: Ctrl+R/T/F, Tab (fzf-tab), Up/Down prefix search, autosuggestions,
  highlighting, `z <Tab>`, in both emacs and `ZSH_VI=1` modes.
- No container tests (user's decision): the user will install on other distros later and test there.
  Other-distro coverage until then = the `no_tools` / `debian_names` checks here + CI after a push.

## Left to the builder
Exact code, commit split, README wording, CI job layout.
