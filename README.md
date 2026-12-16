# zsh [![CI](https://github.com/as1furrahman/zsh/actions/workflows/ci.yml/badge.svg)](https://github.com/as1furrahman/zsh/actions/workflows/ci.yml)

Minimal, classic zsh configuration for Fedora (including Atomic) and Arch. No installer, no frameworks,
no icon fonts. It adapts to whatever is installed: missing tools fall back to
the plain commands, never to errors.

```
~/Projects/zsh %            normal prompt
~/Projects/zsh [1] %        after a failed command (exit code in red)
(.venv) ~/Projects/zsh %    inside a Python virtualenv
```

## Install

```sh
git clone --recurse-submodules https://github.com/as1furrahman/zsh ~/.config/zsh
echo 'export ZDOTDIR="$HOME/.config/zsh"; . "$ZDOTDIR/.zshenv"' > ~/.zshenv
chsh -s "$(command -v zsh)"
```

Log out and back in. Nothing needs root, nothing is written to `/etc`.

### Optional tools

All optional. Install what you like; the config picks up whatever is present.

| System | Command |
|---|---|
| Arch | `sudo pacman -S --needed zsh git eza bat fd fzf zoxide neovim` |
| Fedora | `sudo dnf install zsh git eza bat fd-find fzf zoxide neovim` |
| Fedora Atomic | `rpm-ostree install zsh eza bat fd-find fzf zoxide neovim`, then reboot |

Fedora Atomic tip: neovim's weak dependencies pull in gcc and nodejs. Set
`Recommends=false` in `/etc/rpm-ostreed.conf` (then `rpm-ostree reload`) to skip them.

## What adapts

| Feature | With the tool | Without it |
|---|---|---|
| `ls`, `ll`, `la` | eza (no icons) | `ls --color=auto` |
| `help <cmd>`, man pages | bat | pager, man |
| `vim`, `$EDITOR` | nvim | vim, then vi |
| Ctrl+R / Ctrl+T, Tab | fzf (+ fzf-tab) | zsh's own history search and completion |
| file search in fzf | fd | find |
| `z <dir>` | zoxide | - |
| `f` (file manager, cd on exit) | fff | - |

## Shortcuts

- `Tab` - fuzzy completion (fzf-tab); `**<Tab>` - fzf file completion
- `Ctrl+R` - search history (fzf)
- `Ctrl+T` - find files, including hidden ones (fd)
- `Alt+C` - fuzzy cd into a subfolder (fzf)
- `Up` / `Down` - history search by the start of what you have typed
- `Right` / `Ctrl+F` - accept the grey suggestion; `Ctrl+\` - toggle suggestions
- `Ctrl+Left` / `Ctrl+Right` - jump by word
- `Home` / `End` / `Delete` / `Ctrl+Delete` - work in every terminal
- ` command` (leading space) - not saved to history

Vi mode is opt-in: `export ZSH_VI=1` before zsh starts (e.g. in `~/.zshenv`). It is zsh's built-in vi mode, no plugin. Without it the shell is always emacs mode, even when
`$EDITOR` is vim/nvim (zsh would otherwise switch to vi mode on its own).

## Aliases

- `ll`, `la` - long listing (eza with git status, or ls)
- `-` - previous directory; `d` - directory stack; `1`..`4` - jump to a stack entry
- `help <cmd>` - colored `--help` output
- `rgi` - case-insensitive ripgrep; `gadog` - graph of all git branches
- `dotfiles <git args>` - git for this config's repo

## Local overrides

Put machine-specific settings in `~/.config/zsh/local.zsh` (git-ignored, loaded last).

## Plugins

Git submodules in `plugins/`, pinned to exact commits: fzf-tab (only used with
fzf), zsh-autosuggestions, zsh-syntax-highlighting. Startup never touches the network.

- Cloned without `--recurse-submodules`? `git -C ~/.config/zsh submodule update --init`
- Update one: `git -C ~/.config/zsh submodule update --remote plugins/<name>`, test, commit.

## System files

Terminals skip the distro's interactive rc files (`/etc/zshrc` on Fedora):
the session already has their environment, and Fedora's would add a `which`
alias and about 25 ms per terminal. Login shells (display manager, TTY, SSH)
still read `/etc/zprofile` and `/etc/profile`.

## Uninstall

```sh
chsh -s /bin/bash
rm ~/.zshenv
rm -rf ~/.config/zsh ~/.cache/zsh ~/.local/state/zsh
```

## Tests

`zsh tests/check.zsh` runs every check (needs python3 or `script`). Each check
uses a throwaway `HOME`, so your history is never touched.
