# Universal, conflict-free zsh config — design

Repo: `~/Projects/zsh` (github.com/as1furrahman/zsh). Live copy: `~/.config/zsh/*` are symlinks to the repo.

## Intent
Clone the repo on any Linux machine (three commands, no installer), and the shell works — adapting to whatever is installed, never breaking a command, never fighting the system. Plus: classic plain-text look (no icon glyphs), and repo notes that match the code.

## Goals
1. **Adapts at runtime.** Every optional tool is detected; missing tools fall back to the plain command or are skipped silently. No command (`ls`, `cat`, `vim`, `man`, Ctrl+T, Tab) may break because a tool is absent.
2. **No installer.** Install = `git clone --recurse-submodules` into `~/.config/zsh`, a one-line `~/.zshenv`, `chsh`. Packages are the user's choice (README lists them per distro); the config adapts to whatever is there.
3. **No conflicts** with system files, other shells' config, or other dotfiles.
4. **No icon glyphs anywhere** (suckless / classic old-school): plain ASCII/standard Unicode only, renders in any font and terminal (incl. a Linux TTY).
5. **Docs = code.** README and a current description replace the stale branch notes; CI tests what the config really does.

## Non-goals
- macOS/BSD support (paths for Homebrew fzf can stay, but are not tested).
- New features: no new plugins, no new tools, no theme frameworks.
- Changing key bindings, history policy or the plugin set.

## Anti-goals (failure even if it "works")
- Any startup output (warnings, hints) on a normal machine where tools are present. (The one-line missing-plugins hint stays: it only appears when the submodules were not fetched.)
- Startup slower than ~0.1s on this machine (today 0.05s).
- Requiring root for the shell config itself (nothing in the install needs root; `chsh` asks the user's own password).
- Overwriting a file owned by a distro package.

## Targets
Any Linux with zsh ≥ 5.8 and git. README gives the optional package list per distro:
| System | Command (user runs it) |
|---|---|
| Arch | `sudo pacman -S --needed zsh git eza bat fd fzf zoxide neovim` |
| Fedora | `sudo dnf install zsh git eza bat fd-find fzf zoxide neovim` |
| Fedora Atomic | `rpm-ostree install zsh eza bat fd-find fzf zoxide neovim` + reboot (git is in the base image; tip: `Recommends=false` in `/etc/rpm-ostreed.conf` keeps neovim from pulling gcc/nodejs) |
| Ubuntu/Debian | `sudo apt install zsh git bat fd-find fzf zoxide neovim` (+ `eza` where available; `batcat`/`fdfind` names are detected) |

## Approaches (user picked A, then chose "no installer")
- **A. Self-adapting config** — runtime guards with fallbacks; ZDOTDIR via `~/.zshenv` (no root). Chosen: only option where "apply anywhere" holds when a tool or sudo is missing; removes the `/etc/zshenv` conflict.
  - Install path, sub-choice: **no installer** (chosen) — plugins as git submodules, 3-command install — vs a slim ~60-line installer. Reason: with runtime adaptation the installer's only real job was pinned plugin fetching, which git submodules do natively; deletes `install.sh`, `plugins.lock`, `zplugin-update`.
- B. Keep current design + per-distro patches — less code, but missing tool ⇒ broken `ls`/`cat`; root-file conflict remains.
- C. Per-machine `local.zsh` overrides — flexible, not automatic.

## Design

### 1. Runtime adaptation (config)
Detect once per shell with `(( $+commands[x] ))` (no subprocess). Rules:
| Feature | Preferred | Fallback |
|---|---|---|
| `ls`, `ll`, `la`, `tree` | eza (no `--icons`) | `ls --color=auto -h` variants; `tree` alias only if eza or `tree` exists |
| `cat` alias | `bat` / `batcat` (`--style=plain --paging=never`) | no alias |
| `MANPAGER` | `bat`/`batcat -l man -p` + `MANROFFOPT=-c` | unset (system pager) |
| `EDITOR`/`VISUAL`, `vim` alias | nvim | vim → vi; `vim` alias only when nvim exists |
| fzf integration, fzf-tab, Ctrl+T/F/R | fzf present | skip fzf-tab + fzf widgets; Tab = native menu completion |
| fd for fzf | `fd` / `fdfind` | `find` (already) |
| zoxide | present | skip |
| `compdef _eza ls` | only if eza and `_eza` completion exist | — |
| fff `f()` | defined only if `fff` exists | — |
| `help()`/`bathelp` | bat present | plain `--help` |
| previews (fzf-tab / Ctrl+T) | bat/eza | `cat`/`ls -1` |
Hard-coded `/usr/bin/zoxide` in the cache check → use `$commands[zoxide]`.

### 2. Startup files / no conflicts
- The user writes `~/.zshenv` once: `export ZDOTDIR="$HOME/.config/zsh"; . "$ZDOTDIR/.zshenv"` (README). Nothing ever writes to `/etc`.
- When `ZDOTDIR` is already in the environment (children of the login shell), zsh reads `$ZDOTDIR/.zshenv` directly and skips `~/.zshenv` — so everything a session needs must live in the repo `.zshenv`, never only in `~/.zshenv`.
- `system/etc/zsh/zshenv` is deleted from the repo. Machines that used the old `--system` step: README "Upgrading" note with the restore command (`.bak.*` copy). *(my call)*
- `$ZDOTDIR/.zshenv` must stay safe for non-interactive shells (no output, no tty assumptions) — already true; remove the dead `export ZSH_PROMPT="native"` (nothing reads it).
- Keep `skip_global_compinit=1` (Ubuntu) — harmless elsewhere.
- `DOCKER_HOST` → Podman socket: today it's set whenever the Podman socket exists, overriding a `DOCKER_HOST` the user set themselves. Change: only when `DOCKER_HOST` is unset **and** there is no real Docker socket (`/var/run/docker.sock`), so machines with Docker are left alone.
- Ghostty still works without the system file: its integration unsets its own `ZDOTDIR` when `GHOSTTY_ZSH_ZDOTDIR` is absent, so zsh falls back to `~/.zshenv`, which sets ours (verified against Ghostty's `shell-integration/zsh/.zshenv`).
- SSH agent: a generic guarded block in the repo `.zshenv` sets `SSH_AUTH_SOCK` only if it is unset **and** a known agent socket exists (`$XDG_RUNTIME_DIR/gcr/ssh`, then `$XDG_RUNTIME_DIR/ssh-agent.socket`). Not `local.zsh`: that file is interactive-only and the export must reach the login session.

### 2b. Plugins as git submodules
- `plugins/<name>` → submodules at today's pinned commits (fzf-tab 24105b1, fast-syntax-highlighting 4672ad5, zsh-autosuggestions 85919cd, zsh-history-substring-search a0bdb0d, zsh-vi-mode 91cafe4).
- Remove `plugins/` from `.gitignore`; delete `plugins.lock` and `zplugin-update`; `_zplugin_load` keeps loading from `$ZDOTDIR/plugins/<name>`.
- Missing-plugin hint (one line) now says: `git -C ~/.config/zsh submodule update --init`.
- Update plugins: `git submodule update --remote <name>` → test → commit (README).
- `.zwc` files are created next to plugin sources. Verified: 4 plugins ignore them via their own `.gitignore`, but **zsh-vi-mode does not** (2 untracked `.zwc` without a global gitignore) → would show as a dirty submodule on any machine. Add `ignore = dirty` to every submodule in `.gitmodules`. *(my call)*
- Verified all 5 pinned commits are on their upstream default branch (4 = current HEAD, zsh-vi-mode 125 commits behind master), so `--recurse-submodules` can fetch them. Submodule URLs use `https://github.com/...` so anyone can clone without SSH.

### 3. Icons → classic plain text
- eza: drop `--icons` everywhere (aliases, previews).
- fzf `--prompt`/`--pointer`: Nerd glyphs → `'> '` / `'>'`.
- prompt.zsh: already plain (↑↓ arrows removed with the minimal rewrite).
- Machine side (this desktop, **in scope**, separate step after the repo work): remove `~/.local/share/fonts/nerd-symbols` + `fc-cache`, remove the `Symbols Nerd Font Mono` fallback from `~/.config/foot/foot.ini` (foot `--check-config` after). *(my call: user asked for no bloat)*

### 4. Prompt (user's choice: path only)
`~/Projects/zsh %` — terminal's default color. No user/host, no git, no duration, no right prompt.
After a failed command: `~/Projects/zsh [1] %` with `[1]` in basic red (works on any terminal and a Linux TTY; no hex colors). `%#` gives `#` for root.

Implementation: one static line, no hooks — `PROMPT='%~ %(?..%F{red}[%?]%f )%# '`.
Verified in a pty with the real plugins loaded: `false` → `[1]`, `(exit 42)` → `[42]`, `true` → nothing. The old `_prompt_rc_capture`/precmd machinery and the per-prompt `git status` call are deleted (prompt.zsh shrinks to ~5 lines; per-prompt cost → zero).

Symlinked home (Fedora Atomic/Silverblue: `/home → /var/home`): a terminal opened at a resolved path (e.g. a file manager's "open terminal here") starts in `/var/home/asif/...`, and `%~` then shows the full path instead of `~/...` (verified). Fix at startup, only when `${HOME:A} != $HOME` and `$PWD` is under `${HOME:A}`: `cd -q` to the same directory spelled under `$HOME`. No effect on normal systems. Must run with `AUTO_PUSHD` off (e.g. in an anonymous function with `setopt localoptions noautopushd`), or before `.zshrc` sets it: verified that `cd -q` still pushes the old path onto the dir stack, so `dirs -v`/`cd +1` would otherwise show the `/var/home/...` spelling.

### 5. Docs and CI
- Delete `CHANGES.md` (branch review notes for `fahmid`, stale).
- README: what it is, install, supported systems table, what adapts, shortcuts (Tab/Ctrl+R/T/F, ↑↓, Ctrl+\), `ZSH_VI=1`, `local.zsh`, manual uninstall steps (no `--uninstall` flag: non-goal).
- `.zshrc`: decide `EXTENDED_GLOB` → **remove** (so `HEAD^`, `~`, `#` work unquoted; nothing in the repo needs it — verified no `(#…)`/`^` glob usage).
- CI: checkout with `submodules: true`; drop installer steps; fix key-binding test (`zvm_init` only exists with `ZSH_VI=1`); add a "minimal" job (zsh only, no eza/bat/fzf) asserting startup prints nothing and `ls`/`cat` work. Every "prints nothing" check must run zsh **in a pty** (`script -qec 'zsh -i -c true' /dev/null`): without a tty, the plugins print `can't change option: zle` (verified), so a plain `zsh -i -c` check would always fail; add Fedora Atomic is not testable in CI → document.

### 6. Install on this machine (migration)
- `~/.config/zsh` today = real dir of per-file symlinks + fetched `plugins/`. Replace with one symlink `~/.config/zsh → ~/Projects/zsh` (repo stays where the user edits it). *(my call)*
- Replace the hand-written `~/.zshenv` with the README one-liner (SSH-agent block now lives in the repo `.zshenv`).
- Login shell is already zsh.

## Order
1. Repo work (sections 1–6) + verification on this machine. 2. Desktop cleanup (fonts/foot). 3. Then commit & push to GitHub (separate task, after user review). Whether this design doc (`docs/superpowers/…`) is published in the public repo is decided at that step.

## Verification (builder)
- `zsh -n` all files.
- Interactive start in a pty: no output, ≤0.1s, on this machine.
- Fallback test: in a throwaway container with only zsh + git (`podman run --rm fedora` — podman ships with Atomic), do the README's 3-command install and an interactive start in a pty → no output except the one missing-plugins hint if offline, `ls`/`cat`/`vim`/`man`/Tab work. (Hiding tools via PATH doesn't work here: they all live in `/usr/bin`.)
- Fresh-clone test: README install into a temp `HOME` on this machine; and the migration result (`~/.config/zsh` symlink) starts clean.

## Left to the builder
Exact guard code, alias definitions for the `ls` fallback, README wording, CI job layout.
