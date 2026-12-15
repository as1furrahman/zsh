#!/usr/bin/env zsh
# Portable checks for this zsh config. Usage: zsh tests/check.zsh [name...]
# Every check runs the repo checkout (ZDOTDIR=<repo>) with a fresh temporary HOME,
# so the user's history, zoxide db and caches are never touched.
# Needs python3 (pty) or script(1) for the interactive checks.

emulate -L zsh
setopt err_return no_unset pipe_fail

typeset -g REPO=${${0:A}:h:h}
typeset -gi FAILS=0
typeset -g PC; (( EUID == 0 )) && PC='#' || PC='%'   # %# shows # for root
typeset -g TMPROOT=$(mktemp -d)
unset XDG_CONFIG_HOME XDG_CACHE_HOME XDG_DATA_HOME XDG_STATE_HOME   # each check derives them from its own HOME
trap 'rm -rf -- $TMPROOT' EXIT

ok()   { print -r -- "ok   $1" }
fail() { print -r -- "FAIL $1: $2"; (( ++FAILS )); return 0 }

# New empty HOME for one check; prints its path.
newhome() { local h=$(mktemp -d -p $TMPROOT); print -r -- $h }

# Run an interactive zsh in a pty.
#   _pty <home> <cwd> <stderr-file> <line>...   (extra env via ENV_EXTRA array)
# Prints the session output with ANSI sequences removed; the shell's stderr
# (startup warnings) goes to <stderr-file>, so "silent" = that file is empty.
typeset -ga ENV_EXTRA=()
_pty() {
  local home=$1 cwd=$2 errf=$3; shift 3
  local -a envv=(HOME=$home ZDOTDIR=${ZDOTDIR_UNDER_TEST:-$REPO} TERM=xterm-256color $ENV_EXTRA)
  if (( $+commands[python3] )); then
    python3 -I - $cwd $errf "${(pj:\x1f:)envv}" "${(pj:\x1f:)@}" <<'PY'
import os, pty, re, select, sys, time
cwd, errf, envs, lines = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
# clean environment: nothing the config sets may leak in from the caller's shell
env = {k: os.environ[k] for k in ('PATH', 'USER', 'LOGNAME', 'LANG', 'LC_ALL') if k in os.environ}
for kv in envs.split('\x1f'):
    if kv:
        k, v = kv.split('=', 1); env[k] = v
pid, fd = pty.fork()
if pid == 0:
    os.chdir(cwd)
    err = os.open(errf, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    os.dup2(err, 2)
    os.execvpe('zsh', ['zsh', '-i'], env)
def rd(t):
    out = b''; end = time.time() + t
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.05)
        if r:
            try: d = os.read(fd, 65536)
            except OSError: break
            if not d: break
            out += d
    return out
out = rd(2.0)
for line in [l for l in lines.split('\x1f') if l]:
    os.write(fd, (line + '\n').encode()); out += rd(0.8)
os.write(fd, b'exit\n'); out += rd(0.6)
txt = re.sub(rb'\x1b\[[0-9;:?]*[A-Za-z]|\x1b[=>()][0-9A-Za-z]?|\x1b\][^\x07]*\x07|\r|\x08', b'', out)
sys.stdout.write(txt.decode(errors='replace'))
PY
  else
    local f=$TMPROOT/in.$$; print -rl -- $@ exit >| $f
    ( cd $cwd && env -i PATH=$PATH USER=${USER:-} LANG=${LANG:-C.UTF-8} $envv \
        script -qec "zsh -i 2>$errf" /dev/null < $f ) | sed -E 's/\x1b\[[0-9;:?]*[A-Za-z]//g; s/\r//g'
  fi
}

# Sentinel helper: the typed line contains @""@ so its echo never matches @@.
S() { print -r -- "print -r -- \"@\"\"@$1@@\"" }
sentinel() { print -r -- ${(M)${(f)1}:#*@@$2=*} | sed -nE "s/.*@@$2=([^@]*)@@.*/\1/p" | tail -1 }

# ---------------------------------------------------------------- checks
check_syntax() {
  local f bad=()
  for f in $REPO/*.zsh $REPO/.zshrc $REPO/.zshenv(N); do
    zsh -n $f 2>/dev/null || bad+=${f:t}
  done
  (( $#bad )) && fail syntax "$bad" || ok syntax
}

check_silent_start() {
  local h=$(newhome) e=$TMPROOT/err.$RANDOM
  _pty $h $h $e "$(S ready=1)" >/dev/null
  [[ -s $e ]] && fail silent_start "stderr: $(head -c 300 $e)" || ok silent_start
}

check_startup_time() {
  local h=$(newhome) i t; local -a ts
  for i in {1..6}; do
    t=$( { TIMEFMT=%E; time (HOME=$h ZDOTDIR=$REPO zsh -i -c exit >/dev/null 2>&1) } 2>&1 )
    ts+=${t%s}
  done
  ts=(${(n)ts[2,-1]})                       # drop the first (cold cache) run
  local med=${ts[$(( ($#ts + 1) / 2 ))]} max=${CHECK_MAX_STARTUP:-0.1}
  (( med <= max )) && ok "startup_time (${med}s)" || fail startup_time "${med}s > ${max}s"
}

check_prompt() {
  local h=$(newhome) e=$TMPROOT/err.$RANDOM out
  out=$(_pty $h $h $e 'false' "$(S p1=\$PROMPT)")
  # after `false` the next prompt must end with "[1] % "; a clean prompt has no "["
  if [[ $out == *"~ [1] $PC "* && $out != *'@'*':~'* ]]; then
    out=$(_pty $h $h $e 'true')
    [[ $out == *"~ $PC "* && $out != *'~ ['* ]] && ok prompt || fail prompt "clean prompt shows a status"
  else
    fail prompt "expected '~ [1] $PC ' after false; got: $(print -r -- $out | tr '\n' ' ' | tail -c 200)"
  fi
}

check_missing_plugins() {
  # a clone without --recurse-submodules: plugins/ dirs are empty
  local copy=$TMPROOT/noplug.$RANDOM h=$(newhome) e=$TMPROOT/err.$RANDOM out lines
  mkdir -p $copy && cp -R $REPO/*.zsh $REPO/.zshrc $REPO/.zshenv $copy/ && mkdir -p $copy/plugins
  out=$(ZDOTDIR_UNDER_TEST=$copy _pty $h $h $e "$(S 'ls=${aliases[ls]-none}')")
  lines=$(grep -c . $e || true)
  if (( lines != 1 )); then fail missing_plugins "expected 1 stderr line, got $lines: $(head -c 300 $e)"
  elif ! grep -q 'git -C .*submodule update --init' $e; then fail missing_plugins "hint lacks the submodule command: $(cat $e)"
  elif [[ -z $(sentinel "$out" ls) ]]; then fail missing_plugins "shell unusable after hint"
  else ok missing_plugins; fi
}

check_home_symlink() {
  # HOME is a symlink (like Fedora Atomic /home -> /var/home); shell starts at the resolved path
  local t=$TMPROOT/hs.$RANDOM e=$TMPROOT/err.$RANDOM out pwd dirs
  mkdir -p $t/real/Projects && ln -s real $t/link
  out=$(_pty $t/link $t/real/Projects $e "$(S 'pwd=$PWD')" "$(S 'dirs=$(dirs -v | wc -l)')")
  pwd=$(sentinel "$out" pwd); dirs=$(sentinel "$out" dirs)
  if [[ $pwd != $t/link/Projects ]]; then fail home_symlink "PWD=$pwd (want $t/link/Projects)"
  elif (( ${dirs:-0} != 1 )); then fail home_symlink "dir stack has $dirs entries"
  elif [[ $out != *"~/Projects $PC "* ]]; then fail home_symlink "prompt does not show ~/Projects"
  else ok home_symlink; fi
}

# Fake bin dir: everything on the real PATH except the named tools (first match wins).
fakebin() {
  local d=$TMPROOT/bin.$RANDOM dir f; mkdir -p $d
  local -a skip=($@)
  for dir in $path; do
    for f in $dir/*(N-*); do
      [[ -e $d/${f:t} || ${skip[(Ie)${f:t}]} -gt 0 ]] || ln -s $f $d/${f:t}
    done
  done
  print -r -- $d
}
typeset -ga OPTIONAL=(eza bat batcat fd fdfind fzf zoxide nvim fff)

# Ask a pty shell for alias/var values via sentinels; sets assoc GOT.
typeset -gA GOT
probe() {
  local h=$(newhome) e=$1; shift
  local out=$(_pty $h $h $e \
    "$(S 'ls=${aliases[ls]-}')" "$(S 'cat=${aliases[cat]-}')" "$(S 'vim=${aliases[vim]-}')" \
    "$(S 'f=${+functions[f]}')" "$(S 'ed=$EDITOR')" "$(S 'fzfcmd=${FZF_DEFAULT_COMMAND-}')" \
    "$(S 'ctrlf=$(bindkey "^F")')" "$(S 'tab=$(bindkey "^I")')" "$(S 'man=${MANPAGER-}')" $@)
  GOT=()
  local k; for k in ls cat vim f ed fzfcmd ctrlf tab man; do GOT[$k]=$(sentinel "$out" $k); done
}

check_aliases_full() {
  local e=$TMPROOT/err.$RANDOM bad=(); probe $e
  [[ $GOT[ls] == *--icons* ]] && bad+="ls has --icons"
  (( $+commands[eza] )) && [[ $GOT[ls] != eza* ]] && bad+="ls!=eza ($GOT[ls])"
  (( $+commands[bat] )) && [[ $GOT[cat] != bat* ]] && bad+="cat!=bat"
  (( $+commands[nvim] )) && [[ $GOT[vim] != nvim ]] && bad+="vim!=nvim"
  (( $+commands[fff] )) && [[ $GOT[f] != 1 ]] && bad+="f() missing"
  (( $#bad )) && fail aliases_full "${(j:; :)bad}" || ok aliases_full
}

check_no_glyphs() {
  local hits
  hits=$(python3 -I - $REPO/*.zsh(N) $REPO/.zshrc $REPO/.zshenv $REPO/README.md(N) <<'PY'
import sys
for p in sys.argv[1:]:
    for n, line in enumerate(open(p, encoding='utf-8'), 1):
        if any(0xE000 <= ord(c) <= 0xF8FF or ord(c) >= 0xF0000 for c in line):
            print(f"{p.rsplit('/',1)[-1]}:{n}")
PY
)
  [[ -n $hits ]] && fail no_glyphs "${(f)hits}" || ok no_glyphs
}

check_debian_names() {
  (( $+commands[bat] && $+commands[fd] )) || { ok "debian_names (skipped: needs bat+fd to fake)"; return }
  local d=$(fakebin bat batcat fd fdfind) e=$TMPROOT/err.$RANDOM
  ln -s $commands[bat] $d/batcat; ln -s $commands[fd] $d/fdfind
  ENV_EXTRA=(PATH=$d); probe $e; ENV_EXTRA=()
  local bad=()
  [[ $GOT[cat] == batcat* ]] || bad+="cat=($GOT[cat])"
  [[ $GOT[fzfcmd] == fdfind* ]] || bad+="FZF_DEFAULT_COMMAND=($GOT[fzfcmd])"
  [[ $GOT[man] == *batcat* ]] || bad+="MANPAGER=($GOT[man])"
  (( $#bad )) && fail debian_names "${(j:; :)bad}" || ok debian_names
}

check_no_tools() {
  local d=$(fakebin $OPTIONAL) e=$TMPROOT/err.$RANDOM bad=()
  ENV_EXTRA=(PATH=$d); probe $e; ENV_EXTRA=()
  [[ -s $e ]] && bad+="stderr: $(head -c 200 $e)"
  [[ $GOT[ls] == eza* ]] && bad+="ls=eza"
  [[ $GOT[cat] == bat* ]] && bad+="cat=bat"
  [[ $GOT[vim] == nvim ]] && bad+="vim=nvim"
  [[ $GOT[ed] == nvim ]] && bad+="EDITOR=nvim"
  [[ $GOT[ctrlf] == *_fzf_file_no_hidden* ]] && bad+="^F bound to fzf widget"
  [[ $GOT[tab] == *fzf-tab* ]] && bad+="Tab bound to fzf-tab"
  [[ -n $GOT[man] ]] && bad+="MANPAGER set ($GOT[man])"
  ENV_EXTRA=(PATH=$d); pget 'st=$(bindkey "^[[Z")'; ENV_EXTRA=()
  [[ $GOT[st] == *reverse-menu-complete ]] || bad+="Shift+Tab ($GOT[st])"
  (( $#bad )) && fail no_tools "${(j:; :)bad}" || ok no_tools
}

# Non-interactive shell with a clean env: zenv <VAR=val>... -- <command>
zenv() {
  local -a kv; while [[ $1 != -- ]]; do kv+=$1; shift; done; shift
  env -i PATH=$PATH HOME=$(newhome) ZDOTDIR=$REPO $kv zsh -c "$1" 2>&1
}
mksock() { python3 -I -c 'import socket,sys; s=socket.socket(socket.AF_UNIX); s.bind(sys.argv[1])' $1 }

check_docker_host() {
  local r=$TMPROOT/run.$RANDOM bad=() v; mkdir -p $r/podman; mksock $r/podman/podman.sock
  v=$(zenv XDG_RUNTIME_DIR=$r DOCKER_HOST=tcp://mine:2375 -- 'print -r -- $DOCKER_HOST')
  [[ $v == tcp://mine:2375 ]] || bad+="user DOCKER_HOST overridden -> $v"
  if [[ ! -S /var/run/docker.sock ]]; then
    v=$(zenv XDG_RUNTIME_DIR=$r -- 'print -r -- ${DOCKER_HOST-}')
    [[ $v == unix://$r/podman/podman.sock ]] || bad+="podman default not set ($v)"
  fi
  (( $#bad )) && fail docker_host "${(j:; :)bad}" || ok docker_host
}

check_ssh_agent() {
  local r=$TMPROOT/run.$RANDOM bad=() v; mkdir -p $r/gcr; mksock $r/gcr/ssh
  v=$(zenv XDG_RUNTIME_DIR=$r -- 'print -r -- ${SSH_AUTH_SOCK-}')
  [[ $v == $r/gcr/ssh ]] || bad+="gcr socket not used ($v)"
  v=$(zenv XDG_RUNTIME_DIR=$r SSH_AUTH_SOCK=/mine -- 'print -r -- $SSH_AUTH_SOCK')
  [[ $v == /mine ]] || bad+="existing SSH_AUTH_SOCK overridden ($v)"
  v=$(zenv XDG_RUNTIME_DIR=$TMPROOT/none -- 'print -r -- ${SSH_AUTH_SOCK-}')
  [[ -z $v ]] || bad+="set without a socket ($v)"
  (( $#bad )) && fail ssh_agent "${(j:; :)bad}" || ok ssh_agent
}

check_no_extended_glob() {
  local h=$(newhome) e=$TMPROOT/err.$RANDOM out
  out=$(_pty $h $h $e "$(S 'eg=$options[extendedglob]')")
  [[ $(sentinel "$out" eg) == off ]] && ok no_extended_glob || fail no_extended_glob "extendedglob is $(sentinel "$out" eg)"
}

check_no_dead_vars() {
  local v=$(zenv -- 'print -r -- ${+ZSH_PROMPT}${+DWL_FILEMGR}')
  local fff=$(PATH=$(fakebin fff) zenv -- 'print -r -- ${+FFF_COL1}')
  [[ $v == 00 && $fff == 0 ]] && ok no_dead_vars || fail no_dead_vars "ZSH_PROMPT,DWL_FILEMGR=$v FFF_COL1 without fff=$fff"
}

check_no_network() {
  # curl/wget shims first in PATH log every call; a cold start must make none
  local d=$TMPROOT/net.$RANDOM h=$(newhome) e=$TMPROOT/err.$RANDOM t; mkdir -p $d
  for t in curl wget; do print -r -- "#!/bin/sh
echo $t >> $d/log" > $d/$t; chmod +x $d/$t; done
  ENV_EXTRA=(PATH=$d:$PATH); _pty $h $h $e "$(S ready=1)" >/dev/null; ENV_EXTRA=()
  [[ -s $d/log ]] && fail no_network "called: $(tr '\n' ' ' < $d/log)" || ok no_network
}

# One pty shell, sentinels for the given name=expr pairs; fills GOT.
pget() {
  local h=$(newhome) e=$TMPROOT/err.$RANDOM kv out; local -a lines
  for kv in $@; do lines+="$(S $kv)"; done
  out=$(_pty $h $h $e $lines)
  GOT=(); for kv in $@; do GOT[${kv%%=*}]=$(sentinel "$out" ${kv%%=*}); done
}

check_history_search() {
  pget 'up=$(bindkey "^[[A")' 'up2=$(bindkey "^[OA")' 'dn=$(bindkey "^[OB")'
  if [[ $GOT[up] == *' up-line-or-beginning-search' && $GOT[up2] == *' up-line-or-beginning-search' \
     && $GOT[dn] == *' down-line-or-beginning-search' ]]; then ok history_search
  else fail history_search "up=($GOT[up]) up2=($GOT[up2]) dn=($GOT[dn])"; fi
}

check_vi_mode() {
  local bad=()
  ENV_EXTRA=(ZSH_VI=1)
  pget 'main=$(bindkey -lL main)' 'cr=$(bindkey -M viins "^R")' 'k=$(bindkey -M vicmd k)'
  ENV_EXTRA=()
  [[ $GOT[main] == *viins* ]] || bad+="main keymap ($GOT[main])"
  (( $+commands[fzf] )) && [[ $GOT[cr] != *fzf-history-widget* ]] && bad+="viins ^R ($GOT[cr])"
  [[ $GOT[k] == *up-line-or-beginning-search* ]] || bad+="vicmd k ($GOT[k])"
  (( $#bad )) && fail vi_mode "${(j:; :)bad}" || ok vi_mode
}

check_plugin_order() {
  pget 'hl=${+functions[_zsh_highlight]}' 'zvm=${+functions[zvm_init]}' 'fsh=${+FAST_HIGHLIGHT}' \
       'hss=${+functions[history-substring-search-up]}'
  local bad=()
  [[ $GOT[hl] == 1 ]] || bad+="zsh-syntax-highlighting not loaded"
  [[ $GOT[zvm] == 0 ]] || bad+="zsh-vi-mode loaded"
  [[ $GOT[fsh] == 0 ]] || bad+="fast-syntax-highlighting loaded"
  [[ $GOT[hss] == 0 ]] || bad+="history-substring-search loaded"
  (( $#bad )) && fail plugin_order "${(j:; :)bad}" || ok plugin_order
}

check_fzf_once() {
  (( $+commands[fzf] )) || { ok "fzf_once (skipped: no fzf)"; return }
  local x=$(HOME=$(newhome) ZDOTDIR=$REPO zsh -ixc exit 2>&1 | grep -E '^\+[^ ]*> (source .*key-bindings\.zsh|fzf --zsh)')
  local -a l=(${(f)x}) f=(/usr/share/fzf/shell/key-bindings.zsh(N)); local n=$#l
  if (( n != 1 )); then fail fzf_once "fzf integration loaded $n times"
  elif (( $#f )) && [[ $x != *source* ]]; then fail fzf_once "forks fzf --zsh although $f exists"
  else ok fzf_once; fi
}

check_fzf_no_git() {
  (( $+commands[fzf] )) || { ok "fzf_no_git (skipped: no fzf)"; return }
  pget 'cmd=$FZF_DEFAULT_COMMAND'
  [[ $GOT[cmd] == *'--exclude .git'* || $GOT[cmd] == *'-name .git -prune'* ]] \
    && ok fzf_no_git || fail fzf_no_git "FZF_DEFAULT_COMMAND=$GOT[cmd]"
}

check_z_completion() {
  (( $+commands[zoxide] )) || { ok "z_completion (skipped: no zoxide)"; return }
  pget 'z=${_comps[z]-}'
  [[ $GOT[z] == __zoxide_z_complete ]] && ok z_completion || fail z_completion "_comps[z]=($GOT[z])"
}

check_compdump_fresh() {
  local h=$(newhome) d
  HOME=$h ZDOTDIR=$REPO zsh -ic exit >/dev/null 2>&1
  d=$h/.cache/zsh/zcompdump; touch -d @$(( $(date +%s) - 172800 )) $d   # @epoch: GNU and BusyBox
  HOME=$h ZDOTDIR=$REPO zsh -ic exit >/dev/null 2>&1
  local age=$(( $(date +%s) - $(stat -c %Y $d) ))
  (( age < 60 )) && ok compdump_fresh || fail compdump_fresh "dump is ${age}s old after a full compinit"
}

check_list_colors_no_fzf() {
  (( $+commands[dircolors] )) || { ok "list_colors_no_fzf (skipped: no dircolors)"; return }
  local d=$(fakebin fzf)
  ENV_EXTRA=(PATH=$d LS_COLORS=); pget 'lc=$(zstyle -L ":completion:*" list-colors)'; ENV_EXTRA=()
  [[ $GOT[lc] == *di=* ]] && ok list_colors_no_fzf || fail list_colors_no_fzf "list-colors empty without fzf"
}

check_xdg_respected() {
  local v=$(zenv XDG_CONFIG_HOME=/x/cfg -- 'print -r -- $XDG_CONFIG_HOME')
  local d=$(zenv -- 'print -r -- ${XDG_CONFIG_HOME#$HOME}')
  [[ $v == /x/cfg && $d == /.config ]] && ok xdg_respected || fail xdg_respected "set->$v unset->$d"
}

check_aliases_lean() {
  pget 'a=${(k)aliases[(I)(diff|r|glog|ghostcfg)]}' 'rgi=${+aliases[rgi]}' 'f=${+functions[f]}'
  local bad=()
  [[ -n $GOT[a] ]] && bad+="dead aliases: $GOT[a]"
  [[ $GOT[rgi] == $(( $+commands[rg] )) ]] || bad+="rgi=$GOT[rgi] but rg installed=$(( $+commands[rg] ))"
  [[ $GOT[f] == $(( $+commands[fff] )) ]] || bad+="f()=$GOT[f] but fff installed=$(( $+commands[fff] ))"
  (( $#bad )) && fail aliases_lean "${(j:; :)bad}" || ok aliases_lean
}

check_no_zwc() {
  local hits=$(grep -ln zcompile $REPO/*.zsh $REPO/.zshrc $REPO/.zshenv)
  local h=$(newhome) e=$TMPROOT/err.$RANDOM; _pty $h $h $e "$(S ready=1)" >/dev/null; sleep 1
  local zwc=$(find $REPO $h -name '*.zwc' -newer $e 2>/dev/null)
  [[ -z $hits && -z $zwc ]] && ok no_zwc || fail no_zwc "zcompile in: ${hits//$'\n'/ } new: ${zwc//$'\n'/ }"
}

check_fzf_tab_completion() {
  # fzf's completion.zsh binds Tab in the *main* keymap; fzf-tab must fall back to it
  (( $+commands[fzf] )) || { ok "fzf_tab_completion (skipped: no fzf)"; return }
  pget 'w=${_ftb_orig_widget-}' 'm=$(bindkey -lL main)'
  [[ $GOT[w] == fzf-completion && $GOT[m] == *emacs* ]] && ok fzf_tab_completion \
    || fail fzf_tab_completion "fzf-tab falls back to ($GOT[w]); main=($GOT[m])"
}

check_nav_keys() {
  # Home/End/Delete/Ctrl+Delete as sent by xterm-likes (normal + keypad mode), VTE/tmux/linux, rxvt
  local -a lines bad; local m k v h e out
  local -A home=(h1 $'\e[H' h2 $'\eOH' h3 $'\e[1~' h4 $'\e[7~') end=(e1 $'\e[F' e2 $'\eOF' e3 $'\e[4~' e4 $'\e[8~')
  for k v in ${(kv)home}; do lines+="X@@${v}print -r -- @\"\"@$k="; done          # Home, then type the command before X@@
  for k v in ${(kv)end}; do lines+="@\"\"@$k=X"$'\e[H'"print -r -- ${v}@@"; done   # Home, type, End, close sentinel
  lines+="print -r -- @\"\"@del=XY@@"$'\e[D\e[D\e[D\e[3~'                        # Delete removes Y
  lines+="print -r -- @\"\"@cdel=X junk@@"$'\e[1;5D\e[3;5~'                       # Ctrl+Delete kills junk
  for m in emacs vi; do
    [[ $m == vi ]] && ENV_EXTRA=(ZSH_VI=1)
    h=$(newhome) e=$TMPROOT/err.$RANDOM; out=$(_pty $h $h $e $lines); ENV_EXTRA=()
    for k in ${(k)home} ${(k)end} del; do [[ $(sentinel "$out" $k) == X ]] || bad+="${m}:${k}=($(sentinel "$out" $k))"; done
    [[ $(sentinel "$out" cdel) == 'X ' ]] || bad+="${m}:ctrl-del=($(sentinel "$out" cdel))"
  done
  (( $#bad )) && fail nav_keys "${(j: :)bad}" || ok nav_keys
}

check_comfort() {
  # history skips space-prefixed commands; vicmd arrows search like insert mode; Shift+Tab goes back
  # in the native menu (with fzf-tab, fzf handles keys itself)
  ENV_EXTRA=(ZSH_VI=1)
  pget 'his=$options[histignorespace]' 'va=$(bindkey -M vicmd "^[[A")' 'vb=$(bindkey -M vicmd "^[OB")' \
       'st=$(bindkey -M viins "^[[Z")' 'ftb=${+widgets[fzf-tab-complete]}'
  ENV_EXTRA=()
  local bad=()
  [[ $GOT[his] == on ]] || bad+="HIST_IGNORE_SPACE=$GOT[his]"
  [[ $GOT[va] == *up-line-or-beginning-search ]] || bad+="vicmd Up ($GOT[va])"
  [[ $GOT[vb] == *down-line-or-beginning-search ]] || bad+="vicmd Down ($GOT[vb])"
  [[ $GOT[ftb] == 1 || $GOT[st] == *reverse-menu-complete ]] || bad+="Shift+Tab ($GOT[st])"
  (( $#bad )) && fail comfort "${(j:; :)bad}" || ok comfort
}

check_plugin_error_not_missing() {
  # a plugin that exists but fails while loading must not be reported as "missing"
  local copy=$TMPROOT/perr.$RANDOM h=$(newhome) e=$TMPROOT/err.$RANDOM
  mkdir -p $copy/plugins/zsh-autosuggestions && cp -R $REPO/*.zsh $REPO/.zshrc $REPO/.zshenv $copy/
  print 'return 1' > $copy/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  ZDOTDIR_UNDER_TEST=$copy _pty $h $h $e "$(S ready=1)" >/dev/null
  grep -q 'missing plugins.*zsh-autosuggestions' $e && fail plugin_error_not_missing "reported as missing: $(cat $e)" || ok plugin_error_not_missing
}

check_zoxide_cache_heal() {
  (( $+commands[zoxide] )) || { ok "zoxide_cache_heal (skipped: no zoxide)"; return }
  local h=$(newhome) e=$TMPROOT/err.$RANDOM out
  mkdir -p $h/.cache/zsh && : > $h/.cache/zsh/zoxide.zsh   # empty, newer than the binary
  out=$(_pty $h $h $e "$(S 'z=${+functions[z]}')")
  [[ $(sentinel "$out" z) == 1 ]] && ok zoxide_cache_heal || fail zoxide_cache_heal "empty cache kept, no z"
}

# ---------------------------------------------------------------- runner
typeset -a ALL=(syntax silent_start startup_time prompt missing_plugins home_symlink aliases_full no_glyphs debian_names no_tools docker_host ssh_agent no_extended_glob no_dead_vars no_network history_search vi_mode plugin_order fzf_once fzf_no_git z_completion compdump_fresh list_colors_no_fzf xdg_respected aliases_lean no_zwc fzf_tab_completion nav_keys comfort plugin_error_not_missing zoxide_cache_heal)
typeset -a todo=(${@:-$ALL})
local c
for c in $todo; do
  if (( $+functions[check_$c] )); then check_$c || fail $c "aborted (a command inside the check failed)"; else fail $c "no such check"; fi
done
(( FAILS )) && { print -r -- "$FAILS check(s) failed"; exit 1 } || print -r -- "all passed"
