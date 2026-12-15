# Universal zsh config Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `~/Projects/zsh` a self-adapting, icon-free, installer-free zsh config that works on any Linux machine, with docs and CI that match the code.

**Architecture:** Runtime guards (`(( $+commands[x] ))`) pick the best available tool per feature; plugins are git submodules; install is 3 documented commands. A small portable test script (`tests/check.zsh`) is the per-task gate and runs in CI.

**Tech Stack:** zsh ≥ 5.8, git submodules, GitHub Actions, podman (local fallback test).

**Spec:** `docs/superpowers/specs/2026-12-15-universal-zsh-design.md`

## Global Constraints
- No startup output on a machine where tools are present (checked in a pty; non-tty runs print `can't change option: zle` from plugins — not a failure).
- Startup ≤ 0.1s on this machine (today 0.05s).
- Nothing writes to `/etc`; nothing needs root.
- No icon glyphs: plain ASCII + standard Unicode only.
- Prompt is exactly `PROMPT='%~ %(?..%F{red}[%?]%f )%# '`.
- Plugin commits: fzf-tab `24105b15714bfec37989ed5c5b6e60f572253019`, fast-syntax-highlighting `4672ad5dd9ad68a7effc1476d65afb7c584ce2b3`, zsh-autosuggestions `85919cd1ffa7d2d5412f6d3fe437ebdbeeec4fc5`, zsh-history-substring-search `a0bdb0d47dbaba31dba2db7af8c48a5d9c74049a`, zsh-vi-mode `91cafe4a09b6670cb8e761aa413e5f7b9e00816f`; URLs `https://github.com/<owner>/<name>`.
- Commits are local and signed; nothing is pushed in this plan. The executor's shell has no `SSH_AUTH_SOCK` (verified) → prefix commits with `SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/gcr/ssh`.

## Review Focus
1. Terminal opened at `/var/home/asif/...` (file manager "open terminal here") → prompt shows `~/...`, dir stack has no `/var/home` entry. → Task 3 test `home_symlink`.
2. Fresh clone without `--recurse-submodules` → exactly one hint line, shell still usable. → Task 2 test `missing_plugins`.
3. Machine with only zsh+git → no output, `ls`/`cat`/`vim`/`man`/Tab/Ctrl+F don't error. → Task 8 container test.
4. `DOCKER_HOST` already set by the user → left untouched. → Task 5 test `docker_host`.
5. Ubuntu `batcat`/`fdfind` names → `cat`/fzf use them. → Task 4 test `debian_names`.

---

### Task 0: Baseline

- [ ] Step 1: commit the existing uncommitted work as one baseline commit `chore: minimal prompt, drop lf and nvm/opencode leftovers` (prompt.zsh, .zshrc, aliases.zsh, install.sh, lf/icons deletion), so every later task's diff is reviewable on its own. `docs/` is committed with Task 6.

### Task 1: Test harness

**Files:** Create `tests/check.zsh`

**Interfaces:**
- Produces: `zsh tests/check.zsh [name...]` — runs named checks (all if none), prints `ok <name>` / `FAIL <name>: <why>`, exits non-zero on any failure. Helper `_pty_zsh <script>`: runs `zsh -i` in a pty (python3 `pty` if present, else `script -qec`), feeds `<script>` lines, returns de-ANSI'd output. Prototyped (works, isolated, silent). Parsing rules from the prototype: zsh redraws each typed line (syntax highlighting) and draws a `%` + padding PROMPT_SP marker, so checks never compare raw lines — they print sentinels (`print -r -- "@@ls=${aliases[ls]}@@"`) and match those; `silent_start` = no text outside prompts/echoed input/sentinels. Two more rules from the 2nd prototype: (a) build each sentinel so its literal text never appears in the typed line (e.g. `print -r -- "@""@pwd=$PWD@@"`), else the echoed input matches too; (b) the ANSI stripper must handle colon-form SGR (`\e[38:5:180m`, emitted by fast-syntax-highlighting) as well as `;` form. Uses `ZDOTDIR` = repo dir (so it tests the checkout, not the live config) **and a fresh `mktemp -d` `HOME` per check** (also `XDG_*` unset): `.zshenv` resets `XDG_*` to `$HOME/...` and `.zshrc` writes history/zoxide/compdump there, so a real `HOME` would pollute the user's history (verified in the code). `PATH` keeps the real tool dirs unless a check overrides it.

- [ ] Step 1: write checks `syntax` (`zsh -n` every `*.zsh`, `.zshrc`, `.zshenv`), `silent_start` (pty start + `exit` → output empty except prompts), `startup_time` (median of 5 `zsh -i -c exit` < `${CHECK_MAX_STARTUP:-0.1}`s; CI sets 0.5 — shared runners are slower, the 0.1s rule is for this machine), `prompt` (`false` → line ends `[1] % `; `true` → no `[`).
- [ ] Step 2: run `zsh tests/check.zsh` → expect `prompt` FAIL (current prompt is `user@host:...`) and `silent_start` FAIL (repo has no `plugins/` yet → missing-plugins hint); `syntax`, `startup_time` ok.
- [ ] Step 3: commit `test: add portable check script`.

### Task 2: Plugins as submodules, remove installer

**Files:** Create `.gitmodules`; Modify `plugins.zsh`, `.gitignore`; Delete `install.sh`, `plugins.lock`, `system/`

- [ ] Step 1: add check `missing_plugins` (copy repo to temp dir without `plugins/`, pty start → exactly one stderr line containing `git -C` and `submodule update --init`; `ls` works).
- [ ] Step 2: run → FAIL (old hint text says `./install.sh --config`).
- [ ] Step 3: remove `plugins/` from `.gitignore`; `git submodule add https://github.com/<o>/<n> plugins/<n>` ×5 and `git -C plugins/<n> checkout <sha>` then `git add plugins/<n>` (records the SHA) per Global Constraints; `git config -f .gitmodules submodule.plugins/<n>.ignore dirty` ×5; delete `zplugin-update`, `ZPLUGINLOCK`; new hint text; `git rm` `install.sh plugins.lock system`.
- [ ] Step 4 (prototyped in a repo copy: `submodule add` + checkout + `git add` records the 5 SHAs; a `--recurse-submodules` clone gets them; `ignore = dirty` hides an untracked `.zwc` in zsh-vi-mode): checks ok; `git submodule status` shows the 5 exact SHAs; `git status` clean after a shell start (zwc ignored).
- [ ] Step 5: commit `refactor: plugins as git submodules, remove installer`.

### Task 3: Minimal prompt + symlinked-home fix

**Files:** Modify `prompt.zsh` (replace whole file); Modify `.zshrc` (home fix near top, before `setopt AUTO_PUSHD`)

- [ ] Step 1: add check `home_symlink`: build `T/real/Projects` and symlink `T/link -> real`; `HOME=T/link`, start pty zsh with cwd `T/real/Projects`; expect prompt `~/Projects % ` and `dirs -v | wc -l` = 1. (Self-contained, so it also runs in CI, not only on Atomic.)
- [ ] Step 2: run → FAIL.
- [ ] Step 3 (prototyped: works, `dirs -v` = 1): `prompt.zsh` = `VIRTUAL_ENV_DISABLE_PROMPT=1` export + the PROMPT line + `RPROMPT=''`. In `.zshrc`: anonymous function, `setopt localoptions noautopushd`, if `$HOME:A != $HOME` and `$PWD == ${HOME:A}(/*|)` → `cd -q "$HOME${PWD#${HOME:A}}"`.
- [ ] Step 4: `zsh tests/check.zsh prompt home_symlink silent_start` → ok.
- [ ] Step 5: commit `feat(prompt): minimal classic prompt, fix ~ on symlinked home`.

### Task 4: Runtime adaptation + no icons

**Files:** Modify `aliases.zsh`, `fzf.zsh`, `bindings.zsh`, `plugins.zsh` (load fzf-tab only with fzf), `.zshrc` (zoxide path), `.zshenv` (EDITOR/MANPAGER/`_bat`)

**Interfaces:**
- Produces: `_has <cmd>` is NOT added — use `(( $+commands[x] ))` inline. `$_bat` = `bat`|`batcat`|empty, set in `.zshenv`, used by aliases/fzf previews.

- [ ] Step 1: add checks `aliases_full` (for each tool that is installed: `ls`→eza without `--icons`, `cat`→bat/batcat, `vim`→nvim, `f` defined with fff; tools absent → assertion skipped, so it passes on any machine), `no_glyphs` (scan `*.zsh .zshrc .zshenv README.md` for Private-Use codepoints U+E000–U+F8FF and U+F0000+ (Nerd Font ranges) → none; standard Unicode like ↑↓ allowed), `debian_names` (fake PATH dir with `batcat`/`fdfind` shims and no `bat`/`fd` → `cat` alias uses batcat, `FZF_DEFAULT_COMMAND` starts with `fdfind`), `no_tools` (temp bin dir = symlinks to every executable in the real `PATH` **except** eza bat batcat fd fdfind fzf zoxide nvim fff, `PATH` = that dir only → pty start silent, `ls`/`cat` not eza/bat, `bindkey '^F'` not `_fzf_file_no_hidden`). A bare `zsh,git,ls,cat` PATH would fail for the wrong reason: `.zshrc` calls `mkdir` at startup (verified) — a real machine always has coreutils.
- [ ] Step 2: run → FAIL (icons present, no guards).
- [ ] Step 3: implement per spec §1 table and §3: guard every alias/function/binding; ls fallback `ls --color=auto`, `ll='ls -lh'`, `la='ls -lAh'`; `tree` alias only with eza (`eza --tree`), else none (real `tree` used if installed); `compdef _eza ls` only with eza; `f()` only with fff; `help()` uses `$_bat` or plain `--help`; fzf widgets + `_fzf_init` + fzf-tab only with fzf; previews `$_bat`→cat, eza→`ls -1`; fzf `--prompt='> ' --pointer='>'`; zoxide cache check uses `$commands[zoxide]`; EDITOR/VISUAL nvim→vim→vi; MANPAGER only with `$_bat`, plus `MANROFFOPT=-c`.
- [ ] Step 4: `zsh tests/check.zsh` → all ok.
- [ ] Step 5: commit `feat: adapt to available tools, remove icon glyphs`.

### Task 5: Environment cleanup

**Files:** Modify `.zshenv`, `.zshrc`

- [ ] Step 1: add checks `docker_host` (env `DOCKER_HOST=tcp://x` → unchanged after `zsh -c`), `ssh_agent` (unset `SSH_AUTH_SOCK`, with fake `$XDG_RUNTIME_DIR/gcr/ssh` socket → set to it; already set → unchanged), `no_extended_glob` (`[[ -o extendedglob ]]` false in interactive shell), `no_dead_vars` (`ZSH_PROMPT` unset).
- [ ] Step 2: run → FAIL.
- [ ] Step 3: `.zshenv`: delete `ZSH_PROMPT`; DOCKER_HOST guard per spec §2; SSH block (gcr, then `ssh-agent.socket`). `.zshrc`: delete `setopt EXTENDED_GLOB`.
- [ ] Step 4: all checks ok.
- [ ] Step 5: commit `fix(env): no-conflict DOCKER_HOST/SSH agent, drop EXTENDED_GLOB and dead ZSH_PROMPT`.

### Task 6: Docs + CI

**Files:** Delete `CHANGES.md`; Rewrite `README.md`; Modify `.github/workflows/ci.yml`

- [ ] Step 1: README per spec §5 (install 3 commands, package table from spec Targets, what adapts, shortcuts, `ZSH_VI=1`, `local.zsh`, updating plugins, Upgrading note for old `/etc/zshenv`, manual uninstall). No glyphs.
- [ ] Step 2: CI: `actions/checkout` with `submodules: true`; jobs ubuntu/arch/fedora install their package list **plus `python3`** (the harness's pty helper; Fedora/Arch container images don't ship it), then `CHECK_MAX_STARTUP=0.5 zsh tests/check.zsh`; job `minimal` (**container `ubuntu:24.04`**, not the runner itself — GitHub's runner image ships many CLI tools, so it isn't minimal; install only `zsh git python3`) runs `zsh tests/check.zsh syntax silent_start prompt missing_plugins no_tools`; vi-mode test sets `ZSH_VI=1`.
- [ ] Step 3: `grep -rnwE "install\.sh|plugins\.lock|lf|starship|nvm" README.md .github` → none (`-w`: plain `lf\b` also matched "self", verified).
- [ ] Step 4: commit `docs: README matches code; ci: run tests/check.zsh on 3 distros + minimal`.

### Task 7: Migrate this machine

**Files (outside repo):** `~/.config/zsh`, `~/.zshenv`

- [ ] Step 1: `mv ~/.config/zsh ~/.config/zsh.old-<date>`; `ln -s ~/Projects/zsh ~/.config/zsh`; `~/.zshenv` = README one-liner.
- [ ] Step 2: simulated SDDM login (`env -i HOME USER XDG_RUNTIME_DIR zsh -l -c ...`) → `ZDOTDIR`, `SSH_AUTH_SOCK`, `PATH` has `~/.local/bin`; `zsh tests/check.zsh` against live config → all ok.
- [ ] Step 3: remove `~/.config/zsh.old-*` after Step 2 passes.

### Task 8: Fallback container test + desktop cleanup

- [ ] Step 1: `podman run --rm --security-opt label=disable -v ~/Projects/zsh:/src:ro registry.fedoraproject.org/fedora:45` (tag verified; `label=disable` instead of `:Z`, which would relabel the host repo's SELinux context) with only `zsh git python3`: README 3-command install from `/src` (clone `--recurse-submodules`), then `zsh ~/.config/zsh/tests/check.zsh syntax silent_start prompt home_symlink no_tools missing_plugins` from the **clone** (not read-only `/src`, where `zcompile` can't write) → ok.
- [ ] Step 2: remove `~/.local/share/fonts/nerd-symbols`, `fc-cache -f`; drop `,Symbols Nerd Font Mono:pixelsize=20` from `~/.config/foot/foot.ini`; `foot --check-config` → ok.
- [ ] Step 3: record results in `~/Documents/rice/plans/progress.md`.
