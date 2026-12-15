# Home/End/Delete in every terminal — short design (approved 2026-12-16)

**Why:** the config must behave the same in any terminal (Ghostty, kitty, foot, Alacritty,
VTE, Konsole, xterm, tmux/screen, Linux console). Measured: Home/End do nothing, Delete
types `~`, Ctrl+Delete breaks the line, in every terminal. Nothing binds them (not the
config, not Fedora's /etc/zshrc, not zsh's defaults); Debian/Arch bind them in /etc,
so behaviour differed per distro.

**Approaches:** (chosen) bind every known sequence explicitly + terminfo's value as a
fallback — no hooks. Rejected: toggle keypad mode (smkx/rmkx) in zle-line-init/finish
like Debian/oh-my-zsh — a per-prompt hook to make one sequence set reliable.

**Design (bindings.zsh, `_zsh_bindings`, keymaps emacs viins vicmd):**
- Home -> beginning-of-line: `^[[H ^[OH ^[[1~ ^[[7~` + `$terminfo[khome]`
- End -> end-of-line: `^[[F ^[OF ^[[4~ ^[[8~` + `$terminfo[kend]`
- Delete -> delete-char: `^[[3~` + `$terminfo[kdch1]`
- Ctrl+Delete -> kill-word: `^[[3;5~`

**Test:** `nav_keys` in tests/check.zsh presses each sequence in a pty (emacs and ZSH_VI=1)
and checks the edited line. Ships with the fix; fails before it.

**Verification already done:** Ghostty's and kitty's zsh integration `.zshenv` (read from
upstream) restore/unset ZDOTDIR and then source the user's `.zshenv`, so this config loads
unchanged under both. Not run live (simulation was blocked).
