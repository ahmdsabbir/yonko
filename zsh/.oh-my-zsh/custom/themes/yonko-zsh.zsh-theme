# yonko-zsh: boxed two-line zsh prompt.
#
#   ╭─  Downloads
#   ╰─❯                               user@host
#
#   ╭─  yonko/hypr   main ✚6 ●3 ?1 ⇡1       in a git repo
#   ╰─❯
#
#   ╭─  yonko   main ●1   api               failed, slow command
#   ╰─✗ 1 ❯             took 3.2s   user@host
#
#   yonko ❯ git push                             past prompts shrink (transient)
#
# Icons come from a Nerd Font. Colors default to the terminal's 16 theme
# colors (blue folder, magenta branch, green/red arrow, faint frame); the
# yonko dotfiles swap in their monochrome palette, and you can override any
# part with YONKO_ZSH_COLORS (see "Colors" below).
#
# Git: ✚ staged  ● modified  ? untracked  ✖ conflicts  ⇡ ahead  ⇣ behind
#      ≡ stashes  local = branch never pushed; yellow while rebasing/merging.
# `git status` runs in the background, so big repos never slow the prompt: it
# appears at once and the counts fill in (the last known ones show meanwhile).
#
# Failed commands show their exit code, or the signal (✗ INT after Ctrl+C).
# On the right: user@host (yellow with an SSH icon over SSH, red as root).
# Shown only when relevant: Python virtualenv, background jobs (✦1), root.
#
# Settings (in ~/.zshrc, before oh-my-zsh is sourced):
#   YONKO_ZSH_TRANSIENT=0   keep past prompts in full
#   YONKO_ZSH_TOOK=5        seconds a command must run before "took" shows (2)
#   YONKO_ZSH_COLORS=(folder blue branch '#b48ead')   recolor parts (see below)

setopt prompt_subst
zmodload zsh/datetime 2>/dev/null   # $EPOCHREALTIME for command timing
autoload -Uz add-zsh-hook add-zle-hook-widget

VIRTUAL_ENV_DISABLE_PROMPT=1        # the prompt shows the venv itself

: ${YONKO_ZSH_TRANSIENT:=1}
: ${YONKO_ZSH_TOOK:=2}

typeset -g  _yonko_git_top="" _yonko_gitdir="" _yonko_branch="" _yonko_op=""
typeset -g  _yonko_status="" _yonko_status_top="" _yonko_took="" _yonko_cmd_start=""
typeset -gi _yonko_stashes=0 _yonko_exit=0 _yonko_fd=0 _yonko_first_prompt=1

# --- Colors --------------------------------------------------------------------
# Each part of the prompt has a color role. Defaults are the terminal's 16
# colors, so the prompt follows any terminal theme. Override them with:
#   1. ~/.config/yonko-zsh/colors.zsh, which sets _yonko_theme_colors. The yonko
#      dotfiles' `yonko-theme` writes it to match the desktop theme; open shells
#      pick up a change at their next prompt.
#   2. YONKO_ZSH_COLORS in ~/.zshrc, e.g. YONKO_ZSH_COLORS=(folder blue err 1).
# Values: color names, 0-255, or '#rrggbb' (needs a truecolor terminal).

typeset -gA _yonko_c _yonko_theme_colors
typeset -g  _yonko_colors_file=${XDG_CONFIG_HOME:-$HOME/.config}/yonko-zsh/colors.zsh
typeset -g  _yonko_colors_stamp="unset"
zmodload -F zsh/stat b:zstat 2>/dev/null

_yonko_load_colors() {
    local stamp="" ; local -a mt
    if [[ -r $_yonko_colors_file ]] && zstat -A mt +mtime -- $_yonko_colors_file 2>/dev/null; then
        stamp=${mt[1]}
    fi
    [[ $stamp == $_yonko_colors_stamp ]] && return   # unchanged since last prompt
    _yonko_colors_stamp=$stamp

    _yonko_theme_colors=()
    [[ -n $stamp ]] && source $_yonko_colors_file
    _yonko_c=(
        frame 8   folder blue   branch magenta   faint 8
        staged green   modified yellow   untracked 8   conflict red
        sync cyan   op yellow   venv yellow   ssh yellow   root red
        ok green   err red
        ${(kv)_yonko_theme_colors}
        ${(kv)YONKO_ZSH_COLORS}
    )
}

# Nerd Font icons: folder, branch, Python, SSH, home, user.
typeset -g _yonko_i_folder=$'\uf07c' _yonko_i_branch=$'\ue0a0'
typeset -g _yonko_i_python=$'\ue73c' _yonko_i_ssh=$'\U000f08c0'
typeset -g _yonko_i_home=$'\uf015' _yonko_i_user=$'\uf007'

# --- Git: repo, branch, operation (fast, every prompt) --------------------------
# One `git rev-parse`; branch, stashes and rebase/merge state come from files.

_yonko_git_repo() {
    _yonko_git_top="" _yonko_gitdir="" _yonko_branch="" _yonko_op=""
    _yonko_stashes=0

    local -a paths
    paths=( ${(f)"$(command git rev-parse --absolute-git-dir --show-toplevel 2>/dev/null)"} )
    (( ${#paths} == 2 )) || return
    local gitdir=${paths[1]}
    _yonko_gitdir=$gitdir
    _yonko_git_top=${paths[2]}

    local head=""
    [[ -r $gitdir/HEAD ]] && head=$(<$gitdir/HEAD)
    if [[ $head == "ref: refs/heads/"* ]]; then
        _yonko_branch=${head#ref: refs/heads/}
    else
        _yonko_branch="@${head[1,7]}"   # detached: short commit
    fi

    if [[ -f $gitdir/logs/refs/stash ]]; then
        local -a stash_lines=( ${(f)"$(<$gitdir/logs/refs/stash)"} )
        _yonko_stashes=${#stash_lines}
    fi

    if   [[ -d $gitdir/rebase-merge || -d $gitdir/rebase-apply ]]; then _yonko_op="rebasing"
    elif [[ -f $gitdir/MERGE_HEAD ]];       then _yonko_op="merging"
    elif [[ -f $gitdir/CHERRY_PICK_HEAD ]]; then _yonko_op="cherry-picking"
    elif [[ -f $gitdir/REVERT_HEAD ]];      then _yonko_op="reverting"
    elif [[ -f $gitdir/BISECT_LOG ]];       then _yonko_op="bisecting"
    fi
}

# --- Git: status counts (slow in big repos, so in the background) ---------------

# Runs in a background process. Prints one line:
#   ahead behind staged modified untracked conflicts has-upstream
_yonko_git_status_job() {
    local line ab
    local -i ahead=0 behind=0 staged=0 modified=0 untracked=0 conflicts=0 upstream=0
    # --no-optional-locks: never hold the index lock against your own git commands.
    for line in ${(f)"$(command git -C "$1" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null)"}; do
        case $line in
            "# branch.upstream "*) upstream=1 ;;
            "# branch.ab "*)       ab=${line#\# branch.ab }
                                   ahead=${${ab%% *}#+}; behind=${${ab##* }#-} ;;
            "1 "*|"2 "*)           [[ ${line[3]} != . ]] && (( staged++ ))
                                   [[ ${line[4]} != . ]] && (( modified++ )) ;;
            "u "*)                 (( conflicts++ )) ;;
            "? "*)                 (( untracked++ )) ;;
        esac
    done
    print -r -- "$ahead $behind $staged $modified $untracked $conflicts $upstream"
}

_yonko_async_stop() {
    (( _yonko_fd )) || return 0
    zle -F $_yonko_fd 2>/dev/null
    exec {_yonko_fd}<&-
    _yonko_fd=0
}

_yonko_async_start() {
    _yonko_async_stop
    exec {_yonko_fd}< <(_yonko_git_status_job "$_yonko_git_top")
    zle -F -w $_yonko_fd _yonko_async_done
}

# Called by zle when the background status is ready: redraw with the counts.
_yonko_async_done() {
    local out=""
    IFS= read -r -u $_yonko_fd out
    local top=$_yonko_git_top
    _yonko_async_stop
    [[ -n $out ]] || return 0
    _yonko_status=$out _yonko_status_top=$top
    _yonko_render
    zle reset-prompt
}
zle -N _yonko_async_done

_yonko_git_segment() {
    REPLY="%F{${_yonko_c[branch]}}${_yonko_i_branch} %B${_yonko_branch//\%/%%}%b%f"

    local st=""
    if [[ -n $_yonko_status ]]; then
        local -a c=( ${=_yonko_status} )   # ahead behind staged modified untracked conflicts upstream
        (( c[3] )) && st+=" %F{${_yonko_c[staged]}}✚${c[3]}%f"
        (( c[4] )) && st+=" %F{${_yonko_c[modified]}}●${c[4]}%f"
        (( c[5] )) && st+=" %F{${_yonko_c[untracked]}}?${c[5]}%f"
        (( c[6] )) && st+=" %F{${_yonko_c[conflict]}}✖${c[6]}%f"
        (( c[1] )) && st+=" %F{${_yonko_c[sync]}}⇡${c[1]}%f"
        (( c[2] )) && st+=" %F{${_yonko_c[sync]}}⇣${c[2]}%f"
        (( ! c[7] )) && [[ $_yonko_branch != @* ]] && st+=" %F{${_yonko_c[faint]}}local%f"
    fi
    (( _yonko_stashes )) && st+=" %F{${_yonko_c[faint]}}≡${_yonko_stashes}%f"
    [[ -n $_yonko_op ]]  && st+=" %F{${_yonko_c[op]}}${_yonko_op}%f"
    REPLY+=$st
}

# --- Folder --------------------------------------------------------------------
# In a repo: bold repo name + the path inside it. Under home: a home icon
# instead of ~ (last 3 folders). Elsewhere: the full path (last 3 folders).

_yonko_folder() {
    if [[ -n $_yonko_git_top ]]; then
        local rel=${PWD#$_yonko_git_top}
        REPLY="%F{${_yonko_c[folder]}}${_yonko_i_folder} %B${${_yonko_git_top:t}//\%/%%}${rel//\%/%%}%b%f"
    elif [[ $PWD == $HOME ]]; then
        REPLY="%F{${_yonko_c[folder]}}${_yonko_i_home}%f"
    elif [[ $PWD == $HOME/* ]]; then
        local -a parts=( ${(s:/:)${PWD#$HOME/}} )
        local rel=${(j:/:)parts}
        (( ${#parts} > 3 )) && rel="…/${(j:/:)parts[-3,-1]}"
        REPLY="%F{${_yonko_c[folder]}}${_yonko_i_home} %B${rel//\%/%%}%b%f"
    else
        REPLY="%F{${_yonko_c[folder]}}${_yonko_i_folder} %B%(4/|…/%3/|%/)%b%f"
    fi
}

# --- Timing --------------------------------------------------------------------

_yonko_duration() {
    _yonko_took=""
    [[ -n $_yonko_cmd_start ]] || return
    local -F elapsed=$(( EPOCHREALTIME - _yonko_cmd_start ))
    _yonko_cmd_start=""
    (( elapsed < YONKO_ZSH_TOOK )) && return
    local -i t=$elapsed
    if   (( t >= 3600 )); then _yonko_took="$(( t / 3600 ))h $(( t % 3600 / 60 ))m"
    elif (( t >= 60 ));   then _yonko_took="$(( t / 60 ))m $(( t % 60 ))s"
    elif (( t >= 10 ));   then _yonko_took="${t}s"
    else local -F 1 short=$elapsed; _yonko_took="${short}s"
    fi
}

# --- Assemble ------------------------------------------------------------------

_yonko_render() {
    local REPLY info="" input=""

    # Info line: ╭─ [root] [ssh] folder [branch status] [venv]
    info="%F{${_yonko_c[frame]}}╭─%f "
    info+="%(!.%B%F{${_yonko_c[root]}}root%f%b  .)"
    _yonko_folder; info+=$REPLY
    if [[ -n $_yonko_git_top ]]; then
        _yonko_git_segment; info+="  $REPLY"
    fi
    if [[ -n $VIRTUAL_ENV ]]; then
        # ".venv" / "venv" say nothing: show the project folder instead.
        local venv=${VIRTUAL_ENV:t}
        [[ $venv == (.venv|venv|env|.env) ]] && venv=${VIRTUAL_ENV:h:t}
        info+="  %F{${_yonko_c[venv]}}${_yonko_i_python} ${venv//\%/%%}%f"
    fi

    # Input line: ╰─[✦jobs] [✗ code|signal] ❯   (green on success, red on failure)
    input="%F{${_yonko_c[frame]}}╰─%f"
    input+="%(1j.%F{${_yonko_c[faint]}}✦%j%f .)"
    if (( _yonko_exit )); then
        local why=$_yonko_exit
        # 128+N = killed by signal N; $signals[N+1] is its name (INT, TERM, ...).
        (( _yonko_exit > 128 && _yonko_exit - 127 <= ${#signals} )) && why=${signals[_yonko_exit - 127]}
        input+="%F{${_yonko_c[err]}}✗ ${why} ❯%f "
    else
        input+="%F{${_yonko_c[ok]}}❯%f "
    fi

    PROMPT="${info}"$'\n'"${input}"

    # Right side: [took …]  user@host. Over SSH the SSH icon, in yellow, so a
    # remote shell stands out; root in red.
    local who="%F{${_yonko_c[faint]}}${_yonko_i_user} %n@%m%f"
    [[ -n $SSH_CONNECTION ]] && who="%F{${_yonko_c[ssh]}}${_yonko_i_ssh} %n@%m%f"
    who="%(!.%F{${_yonko_c[root]}}${_yonko_i_user} %n@%m%f.${who})"
    RPROMPT=$who
    [[ -n $_yonko_took ]] && RPROMPT="%F{${_yonko_c[faint]}}took ${_yonko_took}%f  ${RPROMPT}"
}

_yonko_precmd() {
    _yonko_exit=$?
    _yonko_load_colors
    _yonko_duration
    _yonko_async_stop
    _yonko_git_repo
    # Keep the last counts only while still in the same repo.
    [[ $_yonko_status_top == $_yonko_git_top ]] || _yonko_status=""

    # Blank line between commands (not before the very first prompt).
    if (( _yonko_first_prompt )); then _yonko_first_prompt=0; else print; fi

    _yonko_render
    [[ -n $_yonko_git_top ]] && _yonko_async_start
}

_yonko_preexec() {
    _yonko_async_stop
    _yonko_cmd_start=$EPOCHREALTIME
}

# Transient prompt: once a command is entered, shrink its prompt to
# "folder ❯" so scrollback stays readable.
_yonko_transient() {
    (( YONKO_ZSH_TRANSIENT )) || return 0
    local arrow="%F{${_yonko_c[ok]}}❯%f"
    (( _yonko_exit )) && arrow="%F{${_yonko_c[err]}}❯%f"
    local here=${PWD:t}
    [[ $PWD == $HOME ]] && here=$_yonko_i_home
    PROMPT="%F{${_yonko_c[faint]}}${here//\%/%%}%f ${arrow} "
    RPROMPT=""
    zle reset-prompt
}
zle -N _yonko_transient

add-zsh-hook precmd  _yonko_precmd
add-zsh-hook preexec _yonko_preexec
add-zle-hook-widget zle-line-finish _yonko_transient
