#!/usr/bin/env bash

# At the beginning I didn't plan to override compgen -d and -f options but
# compopt doesn't have any effect outside bash-complete not to mention
# all quote/escape issues. Finally append '/' at the end of directories (easy coloring)
# These functions are not intended to replace compgen entirely
# but complement fallbacks and trivial cases

function __bcm__expand_path() {
    local -n __bcm__expanded_path_ref=${1}
    local path=${2}

    if [[ "${path:0:2}" == '~/' ]]
    then
        path=${HOME}/${path:2}
    elif [[ "${path}" == '~' ]]
    then
        path="${HOME}"
    fi

    if [[ -z "${path}" || "${path}" != *"$"* ]]
    then
        __bcm__expanded_path_ref="${path}"
        return 0 # expansion not need it
    fi

    local -
    local IFS='/'
    set -f
    local -i is_expansion=0
    local -a tokens=(${path}) elements=()
    for element in "${tokens[@]}"
    do
        if [[ "${element}" == \$[a-zA-Z0-9_]* || "${element}" == '${'[a-zA-Z0-9_]*'}' ]]
        then
           element=${element//[\$\{\}]/}
           element=${!element}
           is_expansion=1
        fi
        elements+=("${element}")
    done

    if (( is_expansion ))
    then
        [[ "${path: -1}" == '/' ]] && elements+=('')
        __bcm__expanded_path_ref=${elements[*]}
        return 1 # expansion was needed
    fi
    __bcm__expanded_path_ref=${path}
    return 0
}

function __bcm__files() {
    local -n __bcm__files_ref=${1}
    local path=${2}
    local is_filter_exec_enabled=${3:-0}
    local -i is_nullglob_enabled=0
    local -i is_dotglob_enabled=0

    shopt -q nullglob
    (( is_nullglob_enabled = ! $? ))
    shopt -q dotglob
    (( is_dotglob_enabled = ! $? ))

    (( is_nullglob_enabled )) || shopt -s nullglob
    (( is_dotglob_enabled ))  || shopt -s dotglob

    if [[ "${path}" == *\\* ]]
    then
        path=${path//\\\\/$'\x1f'}
        path=${path//\\/}
        path=${path//$'\x1f'/\\}
    fi
    local expanded_path=""
    __bcm__expand_path expanded_path "${path}"
    local -i is_expanded=$?

    local dirs=("${expanded_path}"*/)
    __bcm__files_ref=("${expanded_path}"*)

    #NOTE: I will reconsider utilizing this approach as is still slow on large directories
    local -i dirs_len=${#dirs[@]} files_len=${#__bcm__files_ref[@]}
    local -i i=0 j=0
    while (( i<files_len ))
    do
        if (( j < dirs_len )) && [[ "${__bcm__files_ref[i]}/" == "${dirs[j]}" ]]
        then
            __bcm__files_ref[i]+="/"
            (( ++j ))
        elif (( is_filter_exec_enabled )) && [[ ! -x "${__bcm__files_ref[i]}" ]]
        then
            unset '__bcm__files_ref[i]'
        fi
        (( ++i ))
    done

    if (( is_expanded ))
    then
        __bcm__files_ref=( "${__bcm__files_ref[@]/"${expanded_path}"/"${path}"}" )
    elif (( is_filter_exec_enabled ))
    then
        __bcm__files_ref=( "${__bcm__files_ref[@]}" )
    fi

    (( is_nullglob_enabled )) || shopt -u nullglob
    (( is_dotglob_enabled ))  || shopt -u dotglob
}

function __bcm__dirs() {
    local -n __bcm__dirs_ref=${1}
    local path=${2}
    local expanded_path=""
    local -i is_nullglob_enabled=0
    local -i is_dotglob_enabled=0

    shopt -q nullglob
    (( is_nullglob_enabled = ! $? ))
    shopt -q dotglob
    (( is_dotglob_enabled = ! $? ))

    (( is_nullglob_enabled )) || shopt -s nullglob
    (( is_dotglob_enabled ))  || shopt -s dotglob

    __bcm__expand_path expanded_path "${path}"
    local is_expanded=$?

    __bcm__dirs_ref=( "${expanded_path}"*/ )
    if (( is_expanded ))
    then
        __bcm__dirs_ref=( "${__bcm__dirs_ref[@]/"${expanded_path}"/"${path}"}" )
    fi

    (( is_nullglob_enabled )) || shopt -u nullglob
    (( is_dotglob_enabled ))  || shopt -u dotglob
}

# Not intended to be used outside __bcm__get_completions
function __bcm__comp_load() {
    (( __BCM__COMPLETION_AVAIL )) || return 1
    local -n __bcm__func_ref=${1}
    local command=${2}
    [[ -z "${command}" || "${command: -1}" == '/' ]] && return 1

    local compspecs=${__BCM__COMPSPECS_HASH["${command}"]}
    if [[ -z "${compspecs}" ]]
    then
        if (( __BCM__COMP_FUNC_LOADER_TYPE ))
        then
            _comp_load -- "${command}"
        else
            _completion_loader "${command}"
        fi
        compspecs=$(complete -p "${command}" 2>/dev/null) || return 1
        __BCM__COMPSPECS_HASH["${command}"]=${compspecs}
    fi

    local -
    set -f
    set -- ${compspecs}
    while (( $# ))
    do
        case "${1}" in
            -o)
                compopt -o "${2}"
                shift
                ;;
            +o)
                compopt +o "${2}"
                shift
                ;;
            -F)
                __bcm__func_ref=${2}
                shift
                ;;
        esac
        shift
    done

    [[ "${__bcm__func_ref}" != "_comp_complete_minimal" ]]
}

function __bcm__setup_comp_loader() {
    if ! declare -F _completion_loader &> /dev/null;
    then
        source /usr/share/bash-completion/bash_completion &> /dev/null || return
    fi
    declare -F _comp_load &> /dev/null && __BCM__COMP_FUNC_LOADER_TYPE=1
    __BCM__COMPLETION_AVAIL=1
}
