# zsh [![CI](https://github.com/as1furrahman/zsh/actions/workflows/ci.yml/badge.svg)](https://github.com/as1furrahman/zsh/actions/workflows/ci.yml)

Minimal, classic zsh configuration for any Linux (Linux only; macOS is not supported). No installer, no frameworks,
no icon fonts. It adapts to whatever is installed: missing tools fall back to
the plain commands, never to errors.

```
~/Projects/zsh %            normal prompt
~/Projects/zsh [1] %        after a failed command (exit code in red)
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
| Ubuntu / Debian | `sudo apt install zsh git bat fd-find fzf zoxide neovim` (+ `eza` where available) |
| Alpine | `doas apk add zsh git eza bat fd fzf zoxide neovim` |

Fedora Atomic tip: neovim's weak dependencies pull in gcc and nodejs. Set
`Recommends=false` in `/etc/rpm-ostreed.conf` (then `rpm-ostree reload`) to skip them.

## What adapts

| Feature | With the tool | Without it |
|---|---|---|
| `ls`, `ll`, `la`, `tree` | eza (no icons) | `ls --color=auto`; no `tree` alias |
| `cat`, `help <cmd>`, man pages | bat (or `batcat` on Debian/Ubuntu) | plain `cat`, pager, man |
| `vim`, `$EDITOR` | nvim | vim, then vi |
| Ctrl+R / Ctrl+T / Ctrl+F, Tab | fzf (+ fzf-tab) | zsh's own history search and completion |
| file search in fzf | fd (or `fdfind`) | find |
| `z <dir>` | zoxide | - |
| `f` (file manager, cd on exit) | fff | - |

## Shortcuts

- `Tab` - fuzzy completion (fzf-tab)
- `Ctrl+R` - search history (fzf)
- `Ctrl+T` / `Ctrl+F` - find files, with / without hidden ones (fd)
- `Up` / `Down` - history search by the start of what you have typed
- `Ctrl+\` - toggle autosuggestions
- `Home` / `End` / `Delete` / `Ctrl+Delete` - work in every terminal
- ` command` (leading space) - not saved to history

Vi mode is opt-in: `export ZSH_VI=1` before zsh starts (e.g. in `~/.zshenv`). It is zsh's built-in vi mode, no plugin. Without it the shell is always emacs mode, even when
`$EDITOR` is vim/nvim (zsh would otherwise switch to vi mode on its own).

## Local overrides

Put machine-specific settings in `~/.config/zsh/local.zsh` (git-ignored, loaded last).

## Plugins

Git submodules in `plugins/`, pinned to exact commits: fzf-tab (only used with
fzf), zsh-autosuggestions, zsh-syntax-highlighting. Startup never touches the network.

- Cloned without `--recurse-submodules`? `git -C ~/.config/zsh submodule update --init`
- Update one: `git -C ~/.config/zsh submodule update --remote plugins/<name>`, test, commit.

## Upgrading from the old installer

Older versions installed `/etc/zsh/zshenv` (and `/etc/zshenv` on Fedora) and kept
a copy as `<file>.bak.<date>`. This version doesn't need it: restore the backup
(`sudo mv /etc/zshenv.bak.<date> /etc/zshenv`) or delete the file if your distro
didn't ship one.

## Uninstall

```sh
chsh -s /bin/bash
rm ~/.zshenv
rm -rf ~/.config/zsh ~/.cache/zsh ~/.local/state/zsh
```

## Tests

`zsh tests/check.zsh` runs every check (needs python3 or `script`). Each check
uses a throwaway `HOME`, so your history is never touched.
