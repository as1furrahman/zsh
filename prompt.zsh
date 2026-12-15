# ~/.config/zsh/prompt.zsh
# Minimal classic prompt:  ~/Projects/zsh %
# After a failed command:  ~/Projects/zsh [1] %   ([1] in basic red: works on any terminal and a TTY)
# %# is # for root. Static string, no hooks.

export VIRTUAL_ENV_DISABLE_PROMPT=1
PROMPT='%~ %(?..%F{red}[%?]%f )%# '
RPROMPT=''
