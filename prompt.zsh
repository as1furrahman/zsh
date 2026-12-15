# ~/.config/zsh/prompt.zsh
# Minimal classic Unix prompt, one line, plain text:
#   asif@urek-mazino:~/Projects/zsh (main*+) %
# git: branch, * = unstaged changes, + = staged changes (classic __git_ps1 markers).
# [exit] in red only after a failure. Pure native zsh.

export VIRTUAL_ENV_DISABLE_PROMPT=1
autoload -Uz add-zsh-hook

typeset -g _prompt_rc=0

# Must run first: other precmd hooks (zoxide) would overwrite $?
_prompt_rc_capture() { _prompt_rc=$? }

_prompt_git() {
  REPLY=''
  local out line head='' oid='' mark=''
  out=$(GIT_OPTIONAL_LOCKS=0 command timeout 1 git status --porcelain=v2 --branch 2>/dev/null) || return
  for line in ${(f)out}; do
    case $line in
      '# branch.oid '*)  oid=${line#\# branch.oid } ;;
      '# branch.head '*) head=${line#\# branch.head } ;;
      '1 '*|'2 '*|'u '*)
        [[ ${line[4]} != . && $mark != *'*'* ]] && mark+='*'
        [[ ${line[3]} != . && $mark != *+* ]]   && mark+='+'
        ;;
    esac
  done
  [[ -z $head ]] && return
  [[ $head == '(detached)' ]] && head=${oid[1,7]}
  REPLY=" (${head//\%/%%}${mark})"
}

_prompt_precmd() {
  _prompt_git
  local rc=''
  (( _prompt_rc )) && rc=" %F{#ea6962}[${_prompt_rc}]%f"
  PROMPT="%F{#a9b665}%n@%m%f:%F{#7daea3}%~%f${REPLY}${rc} %# "
  RPROMPT=''
}

precmd_functions=( _prompt_rc_capture ${precmd_functions:#_prompt_rc_capture} )
add-zsh-hook precmd _prompt_precmd
