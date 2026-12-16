# zsh [![CI](https://github.com/as1furrahman/zsh/actions/workflows/ci.yml/badge.svg)](https://github.com/as1furrahman/zsh/actions/workflows/ci.yml)

Minimal zsh configuration for Fedora (including Atomic) and Arch. No frameworks, no icon fonts;
missing tools fall back to plain commands.

```
~/Projects/zsh %            prompt
~/Projects/zsh [1] %        after a failed command
(.venv) ~/Projects/zsh %    inside a Python virtualenv
```

## Install

```sh
git clone --recurse-submodules https://github.com/as1furrahman/zsh ~/.config/zsh
echo 'export ZDOTDIR="$HOME/.config/zsh"; . "$ZDOTDIR/.zshenv"' > ~/.zshenv
chsh -s "$(command -v zsh)"
```

Optional tools:

| System | Command |
|---|---|
| Arch | `sudo pacman -S --needed eza bat fd fzf zoxide ripgrep neovim` |
| Fedora | `sudo dnf install eza bat fd-find fzf zoxide ripgrep neovim` |
| Fedora Atomic | `rpm-ostree install eza bat fd-find fzf zoxide ripgrep neovim` |

## Keys

| Key | Action |
|---|---|
| `Tab`, `**<Tab>` | Fuzzy completion |
| `Ctrl+R` / `Ctrl+T` / `Alt+C` | History / files / directories (fzf) |
| `Up` / `Down` | History search by prefix |
| `Right`, `Ctrl+F` / `Ctrl+\` | Accept / toggle suggestion |
| `Ctrl+Left` / `Ctrl+Right` | Move by word |
| `Home` / `End` / `Delete` / `Ctrl+Delete` | Line navigation |

## Aliases

| Alias | Action |
|---|---|
| `ll`, `la` | Long listing |
| `-`, `d`, `1`..`4` | Previous directory, directory stack, jump |
| `z <dir>` | Jump to a frequent directory (zoxide) |
| `f` | File manager, cd on exit (fff) |
| `help <cmd>` | Highlighted `--help` |
| `rgi`, `gadog`, `dotfiles` | `rg -i`, git graph, git for this repo |

## Configuration

- `ZSH_VI=1`: vi mode (default: emacs)
- `local.zsh`: machine-specific settings, git-ignored, loaded last
- Commands with a leading space are not saved to history
- Terminals skip `/etc/zshrc`; login shells still read `/etc/profile`

## Plugins

fzf-tab, zsh-autosuggestions and zsh-syntax-highlighting, as pinned git submodules in `plugins/`.

```sh
git -C ~/.config/zsh submodule update --init                       # after a plain clone
git -C ~/.config/zsh submodule update --remote plugins/<name>      # update one
```

## Tests

```sh
zsh tests/check.zsh
```

## Uninstall

```sh
chsh -s /bin/bash
rm -rf ~/.zshenv ~/.config/zsh ~/.cache/zsh ~/.local/state/zsh
```
