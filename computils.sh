#!/usr/bin/env bash

# At the beginning I didn't plan to override compgen -d and -f options but
# compopt doesn't have any effect outside bash-complete not to mention
# all quote/escape issues. Finally append '/' at the end of directories (easy coloring)
# These functions are not intended to replace compgen entirely
# but complement fallbacks and trivial cases

compopt() {
    if (( ! __bcm__in_bash_complete_menu ))
    then
        builtin compopt "${@}"
        return
    fi
    local -i opt=0
    while (( $# ))
    do
        case "${1}" in
            -o)             opt=1                   ;;
            +o)             opt=0                   ;;
            "bashdefault")  comp_bashdefault=opt    ;;
            "default")      comp_default=opt        ;;
            "dirnames")     comp_dirnames=opt       ;;
            "filenames")    comp_filenames=opt      ;;
            "fullquote")    comp_fullquote=opt      ;;
            "noquote")      comp_noquote=opt        ;;
            "nosort")       comp_nosort=opt         ;;
            "nospace")      comp_nospace=opt        ;;
            "plusdirs")     comp_plusdirs=opt       ;;
        esac
        shift
    done
}

function __bcm__escape() {
    local -n __bcm__escaped_ref=${1}
    local str=${2}

    if (( comp_fullquote ))
    then
        printf -v __bcm__escaped_ref "%q" "${str}"
        return
    fi

    local -r var_type_regex='(\$\{[a-zA-Z0-9_]*\}|\$[a-zA-Z0-9_]*)'
    if [[ "${str}" =~  ${var_type_regex} ]]
    then
        local -a matches=("${BASH_REMATCH[0]}")
        str=${str/"${BASH_REMATCH[0]}"/__bcm__madophs}
        while [[ "${str}" =~  ${var_type_regex} ]]
        do
            matches+=("${BASH_REMATCH[0]}")
            str=${str/"${BASH_REMATCH[0]}"/__bcm__madophs}
        done
        printf -v __bcm__escaped_ref "%q" "${str}"
        local item
        for item in "${matches[@]}"
        do
            __bcm__escaped_ref=${__bcm__escaped_ref/__bcm__madophs/"${item}"}
        done
    else
        printf -v __bcm__escaped_ref "%q" "${str}"
    fi

    if [[ "${__bcm__escaped_ref:0:2}" == '\~' ]]
    then
        __bcm__escaped_ref=${__bcm__escaped_ref:1}
    fi
}

function __bcm__expand_path() {
    local -n __bcm__expanded_path_ref=${1}
    local path=${2}
    local -i is_expansion=0
    if [[ "${path:0:2}" == '~/' ]]
    then
        path=${HOME}/${path:2}
        (( is_expansion = 1 ))
    elif [[ "${path}" == '~' ]]
    then
        path="${HOME}"
        (( is_expansion = 1 ))
    fi

    if [[ -z "${path}" || "${path}" != *"$"* ]]
    then
        __bcm__expanded_path_ref="${path}"
        return ${is_expansion}
    fi

    local -
    local IFS='/'
    set -f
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

    if [[ "${path}" == *\\* ]]
    then
        path=${path//\\\\/$'\x1f'}
        path=${path//\\/}
        path=${path//$'\x1f'/\\}
    fi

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

function __bcm__find_prefix_pos() {
    local -n prefix_pos_ref=${1}
    local -nr comp_ref=${2}
    local -nr cmd_ref=${3}
    local -nr cmd_ctx_ref=${4}

    if [[ -z "${cmd_ref}" ]]
    then
        (( prefix_pos_ref = 0 ))
        return
    fi

    if [[ "${cmd_ref: -1}" == ' ' && "${cmd_ref: -2:1}" != '\' && "${cmd_ctx_ref}" != CTX_REGULAR_STR ]]
    then
        (( prefix_pos_ref = ${#cmd_ref} ))
        return
    fi

    local -
    set -f
    local IFS=$' \t\n'
    local -a words=()
    if [[ "${cmd_ctx_ref}" == CTX_REGULAR_STR ]]
    then
        words=( "${cmd_ref}" )
    else
        words=( ${cmd_ref//\\ /$'\x1f'} ) words=( "${words[@]//$'\x1f'/\\ }" )
    fi

    local cword=${words[-1]}
    if [[ "${comp_ref}" == "${cword}"* ]]
    then
        (( prefix_pos_ref = ${#cmd_ref} - ${#cword} ))
        return
    fi

    local -r last_char=${cword: -1}
    local -i comp_len=${#comp_ref} longest_prefix_len=0 cprefix_len=0
    local -i i=$(( ${#cword} -1 )) j=0 ri=0 rj=0
    for (( ; j<comp_len; ++j ))
    do
        [[ "${last_char}" !=  "${comp_ref:j:1}" ]] && continue
        (( ri = i-1, rj = j-1, cprefix_len = 1))
        for (( ; ri > -1 && rj > -1 ; --ri, --rj, ++cprefix_len ))
        do
            [[ "${cword:ri:1}" != "${comp_ref:rj:1}" ]] && break
        done
        # Only full completion's prefixes should be considered
        if (( rj == -1 ))
        then
            (( longest_prefix_len = longest_prefix_len < cprefix_len ? cprefix_len : longest_prefix_len ))
        fi
    done

    (( prefix_pos_ref = ${#cmd_ref} - longest_prefix_len ))
}

function __bcm__apply_pending_compopts() {
    local -n comp_ref=${1}
    local -nr cmd_ctx_ref=${2}
    local -n insert_end_ref=${3}
    local -nr readline_ref=${4:-READLINE_LINE}

    if [[ "${cmd_ctx_ref}" == CTX_VAR_TYPE1 && "${readline_ref:insert_end_ref:1}" != '}' ]]
    then
        comp_ref+="}"
        return
    fi

    if (( comp_filenames || comp_dirnames )) &&
       [[ "${comp_ref: -1}" != '/' && "${cmd_ctx_ref}" == CTX_COMMAND ]]
    then
        local expanded_completion
        __bcm__expand_path expanded_completion "${complist[complist_index]}"
        #TODO: test this more in depth
        expanded_completion=${expanded_completion//\\\\/$'\x1f'}
        expanded_completion=${expanded_completion//\\/}
        expanded_completion=${expanded_completion//$'\x1f'/\\}
        [[ -d "${expanded_completion}" ]] && comp_ref+='/'
    fi

    if [[ "${comp_ref: -1}" == '/' && "${readline_ref:insert_end_ref:1}" == '/' ]]
    then
        (( ++insert_end_ref ))
    fi

    if (( ! comp_nospace )) && [[ "${comp_ref: -1}" != '/' ]]
    then
        comp_ref+=' '
    fi

    if [[ "${comp_ref: -1}" == ' ' && "${readline_ref:insert_end_ref:1}" == ' ' ]]
    then
        (( ++insert_end_ref ))
    fi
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
