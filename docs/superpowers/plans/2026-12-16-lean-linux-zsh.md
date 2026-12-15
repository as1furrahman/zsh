# Lean Linux zsh Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `~/Projects/zsh` lean (no dead lines, 3 plugins instead of 5) and working on every Linux, fixing the audit's defects.

**Architecture:** Same file layout (`.zshenv`, `.zshrc`, `aliases.zsh`, `bindings.zsh`, `fzf.zsh`, `plugins.zsh`, `prompt.zsh`). Plugins are git submodules in `plugins/`. Every change is proven by a check in `tests/check.zsh` (pty-driven, throwaway `HOME`).

**Tech Stack:** zsh >= 5.8, git submodules, GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-15-lean-linux-zsh-design.md`

## Global Constraints
- Linux only; no Homebrew/macOS code paths.
- No network access at shell start; no startup output on a normal machine.
- Startup <= 0.1s on this machine (`startup_time` check, today 0.05s).
- No `zcompile` anywhere in the config.
- Plugins after this plan: `fzf-tab` (24105b1, unchanged), `zsh-autosuggestions` (85919cd, unchanged), `zsh-syntax-highlighting` at tag `0.8.0` (peeled commit; URL `https://github.com/zsh-users/zsh-syntax-highlighting`).
- Only GNU-or-BusyBox-common options in aliases (`ls --color=auto`, `grep --color=auto`, `df -h` ok; no `diff --color`).
- Prompt unchanged: `PROMPT='%~ %(?..%F{red}[%?]%f )%# '`.
- Commits are local and signed: prefix with `SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/gcr/ssh` if unset. Nothing is pushed.
- Never run checks against the real `HOME`; `tests/check.zsh` already isolates each check.

## Review Focus
1. Ctrl+R / Ctrl+T still fzf after `ZSH_VI=1` (keymap switched after fzf bound its keys) -> Task 1 check `vi_mode`.
2. Up/Down with an empty line walks history; with `git` typed finds `git push` -> Task 1 check `history_search` (binding) + manual pty check in Task 5.
3. Syntax highlighting loads after all widgets (else Up/Down or fzf widgets break highlighting redraw) -> Task 1 check `plugin_order`.
4. Machine without `rg`: no `rgi` alias; `r` is zsh's builtin again -> Task 3 check `aliases_lean`.
5. User-set `XDG_CONFIG_HOME` survives -> Task 3 check `xdg_respected`.

---

### Task 0: Baseline commit

**Files:** `tests/check.zsh` (pending `$PC` fix), delete `docs/superpowers/specs/2026-12-15-universal-zsh-design.md`, `docs/superpowers/plans/2026-12-15-universal-zsh.md` (already staged), add the new spec and this plan.

- [ ] Step 1: `zsh tests/check.zsh` -> only known failure allowed is the intermittent `silent_start` (fsh download).
- [ ] Step 2: commit `chore: new lean-linux spec and plan; test prompt char for root`.

### Task 1: Plugins 5 -> 3, built-in vi mode and history search

**Files:** `.gitmodules`, `plugins/` (submodules), `plugins.zsh`, `bindings.zsh`, `.zshrc:131`, `tests/check.zsh`, `.github/workflows/ci.yml` (vi-mode step)

**Interfaces:**
- Produces: `_zplugin_load <name>` (one arg; sources `plugins/<name>/<name>.plugin.zsh`, else `<name>.zsh`; on miss appends to `_zplugin_missing`, returns 1). `_zsh_bindings` (no args) called once from `.zshrc` after `plugins.zsh` in both modes.

- [ ] Step 1: add checks to `tests/check.zsh` (and to `ALL`):
  - `no_network`: fake bin dir first in PATH with `curl` and `wget` scripts that append to a log; cold pty start (fresh HOME) -> log file absent/empty.
  - `history_search`: probe `$(bindkey '^[[A')` == `"^[[A" up-line-or-beginning-search` and `^[OB` -> `down-line-or-beginning-search`.
  - `vi_mode`: `ENV_EXTRA=(ZSH_VI=1)` -> `$(bindkey -lL main)` contains `viins`; when fzf exists `$(bindkey -M viins '^R')` contains `fzf-history-widget`; `$(bindkey -M vicmd k)` contains `up-line-or-beginning-search`.
  - `plugin_order`: `${+functions[_zsh_highlight]}` == 1 and `ZSH_HIGHLIGHT_VERSION` set; `${+functions[zvm_init]}` == 0; `${+FAST_HIGHLIGHT}` == 0.
- [ ] Step 2: run `zsh tests/check.zsh no_network history_search vi_mode plugin_order` -> all FAIL.
- [ ] Step 3: submodules: `git submodule deinit -f` + `git rm` for `fast-syntax-highlighting`, `zsh-vi-mode`, `zsh-history-substring-search`; `rm -rf .git/modules/plugins/<those>`; `git submodule add https://github.com/zsh-users/zsh-syntax-highlighting plugins/zsh-syntax-highlighting`, checkout `0.8.0`, `git add`. Remove every `ignore = dirty` line from `.gitmodules`.
- [ ] Step 4: `plugins.zsh`: one-arg `_zplugin_load`, no zcompile, no `export` on `ZSH_AUTOSUGGEST_*`; order fzf-tab (only with fzf) -> zsh-autosuggestions -> zsh-syntax-highlighting; keep the one-line missing hint.
- [ ] Step 5: `bindings.zsh`: drop all `ZVM_*`, `zvm_after_init`, `_fzf_init keys`; top level (before plugins load): `autoload -Uz up-line-or-beginning-search down-line-or-beginning-search`, `zle -N` both; `[[ -n $ZSH_VI ]] && bindkey -v || bindkey -e` at top level. Order vs fzf doesn't matter: fzf's key-bindings bind `-M emacs`, `-M viins`, `-M vicmd` explicitly (verified in fzf 0.75 source), and `bindkey -v` only selects the keymap. `_zsh_bindings` binds Up/Down (`^[[A ^[OA` / `^[[B ^[OB`) in emacs and viins, `k`/`j` in vicmd, plus existing Ctrl+arrows, `^F`, `^\`, Tab->fzf-tab.
- [ ] Step 6: `.zshrc:131`: call `_zsh_bindings` unconditionally.
- [ ] Step 7: CI: replace the "Vi mode loads" step's `zvm_init` test with `bindkey -lL main | grep -q viins`.
- [ ] Step 8: `zsh tests/check.zsh` -> all ok (run 3 times; `silent_start` must be stable now).
- [ ] Step 9: commit `refactor(plugins): 5 -> 3; built-in vi mode and history search; no network at start`.

### Task 2: fzf, zoxide, completion fixes

**Files:** `.zshrc` (fzf search list, zoxide position, compdump, completion colors), `fzf.zsh`, `tests/check.zsh`

- [ ] Step 1: add checks:
  - `fzf_once` (skip if no fzf): `zsh -ixc exit` in a fresh HOME -> output has at most one `key-bindings.zsh` source or `fzf --zsh` line (count with grep on xtrace; expect exactly 1).
  - `fzf_no_git` (skip if no fzf): probe `FZF_DEFAULT_COMMAND` contains `--exclude .git` (fd/fdfind) or `-name .git -prune` (find).
  - `z_completion` (skip if no zoxide): probe `${_comps[z]-}` == `__zoxide_z_complete`.
  - `compdump_fresh`: start once, `touch -d '2 days ago'` the dump, start again -> dump mtime within the last minute.
  - `list_colors_no_fzf`: `fakebin fzf` PATH -> `$(zstyle -L ':completion:*' list-colors)` non-empty when `dircolors` exists.
- [ ] Step 2: run them -> FAIL.
- [ ] Step 3: `_fzf_init` (no args now): dirs `/usr/share/fzf/shell`, `/usr/share/fzf`, `/usr/share/doc/fzf/examples`, `/usr/share/zsh/plugins/fzf`, `$HOME/.fzf/shell`; source `key-bindings.zsh` + `completion.zsh` from the first hit; else `fzf --zsh` only if it succeeds (`fzf --zsh 2>/dev/null` non-empty). Called once.
- [ ] Step 4: move zoxide block after `compinit`; drop its `zcompile`; after full `compinit` run `touch "$_zcompdump"`, drop the dump's `zcompile`; move `dircolors`/`list-colors` lines from `fzf.zsh` into the completion section.
- [ ] Step 5: `fzf.zsh`: fd commands get `--exclude .git`; find fallback `find . -name .git -prune -o -type f -print`; `_fzf_file_no_hidden` keeps working with both (find no-hidden: `find . -name '.*' -not -name . -prune -o -type f -print`); `_FZF_PREVIEW_CMD` not exported.
- [ ] Step 6: `zsh tests/check.zsh` -> all ok.
- [ ] Step 7: commit `fix: fzf sourced once on every distro, z completion, fresh compdump, no .git in Ctrl+T`.

### Task 3: Dead lines out, XDG, BusyBox-safe aliases

**Files:** `.zshenv`, `.zshrc`, `aliases.zsh`, `prompt.zsh`, `tests/check.zsh`

- [ ] Step 1: add checks:
  - `xdg_respected`: `zenv XDG_CONFIG_HOME=/x/cfg -- 'print -r -- $XDG_CONFIG_HOME'` == `/x/cfg`; unset -> `$HOME/.config`.
  - `aliases_lean`: probe -> no aliases `diff r glog ghostcfg`; `rgi` present iff `rg` installed; `${+functions[f]}` iff fff.
  - extend `no_dead_vars`: `DWL_FILEMGR` unset; `FFF_COL1` unset when `fakebin fff`.
  - `no_zwc`: after a pty start, `find $REPO -name '*.zwc'` (excluding nothing) -> none newer than the start time; and `grep -rn zcompile *.zsh .zshrc .zshenv` -> none.
- [ ] Step 2: run -> FAIL.
- [ ] Step 3: `.zshenv`: XDG via `: ${XDG_x:=...}` + `export`; delete `DWL_FILEMGR`; `FFF_*` exports inside `(( $+commands[fff] ))`; move `GPG_TTY` to `.zshrc`.
- [ ] Step 4: `.zshrc`: delete ZDOTDIR fallback (lines 4-12), `APPEND_HISTORY`, the zcompile block (lines 142-154).
- [ ] Step 5: `aliases.zsh`: delete `compdef _eza ls`, `diff` alias, `NO_PUSHD_MINUS`, `glog`, `ghostcfg`, `r`; `rgi` only with rg; `help()` fallback pager `${PAGER:-less}` -> `less` if installed else `more`. `prompt.zsh`: delete `RPROMPT=''`.
- [ ] Step 6: delete stray `*.zwc` in the repo and plugins (`git clean -X` scoped to `*.zwc`).
- [ ] Step 7: `zsh tests/check.zsh` -> all ok; startup <= 0.1s.
- [ ] Step 8: commit `refactor: remove dead and default-restating lines; respect XDG; BusyBox-safe aliases`.

### Task 4: Docs and CI

**Files:** `README.md`, `.github/workflows/ci.yml`

- [ ] Step 1: README: plugin list = 3; Up/Down = "history search by the start of what you typed"; vi mode = built-in (`ZSH_VI=1`); "Linux only"; package table adds Alpine `apk add zsh git eza bat fd fzf zoxide neovim`; remove fsh/vi-mode/substring mentions.
- [ ] Step 2: CI: add job `Alpine (busybox)` image `alpine:latest`, setup `apk add zsh git python3 eza bat fd fzf zoxide neovim`; job runs `zsh tests/check.zsh` like the others.
- [ ] Step 3: `grep -rniE 'fast-syntax|zsh-vi-mode|substring|homebrew|macos|zcompile' README.md .github *.zsh .zshrc .zshenv` -> only the "Linux only" line.
- [ ] Step 4: commit `docs: README for lean config; ci: add Alpine`.

### Task 5: Verify on this machine and clean leftovers

**Files (outside repo):** `~/.zsh_history`, `~/.cache/fsh`, `~/.local/share/fonts/nerd-symbols`, `~/.config/foot/foot.ini`

- [ ] Step 1: `zsh tests/check.zsh` 3 runs -> all passed each time.
- [ ] Step 2: manual pty session against the live config (`~/.config/zsh`): Tab menu (fzf-tab), Ctrl+R/T/F, Up with `git` typed, grey suggestion, colored command, `z <Tab>`; repeat with `ZSH_VI=1`. Record results.
- [ ] Step 3: `rm ~/.zsh_history; rm -rf ~/.cache/fsh ~/.local/share/fonts/nerd-symbols; fc-cache -f`; edit foot.ini font line to `font=IBM Plex Mono:pixelsize=20`; `foot --check-config` -> exit 0.
- [ ] Step 4: append results to `~/Documents/rice/plans/progress.md`.
