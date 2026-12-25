#!/usr/bin/env bash

[[ -v __BCM__MAX_EXPANSION_DEPTH ]] || declare -gri __BCM__MAX_EXPANSION_DEPTH=8

# At the beginning I didn't plan to override compgen -d and -f options but
# compopt doesn't have any effect outside bash-complete not to mention
# all quote/escape issues. Finally append '/' at the end of directories (easy coloring)
# These functions are not intended to replace compgen entirely
# but complement fallbacks and trivial cases

function compopt() {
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

function compgen() {
    if (( ! __bcm__in_bash_complete_menu ))
    then
        builtin compgen "${@}"
        return
    fi

    local -a compgen_original_args=("${@}")
    local -a compgen_args=() compgen_compopts=() __bcm__args=()
    local -i has_file_option=0 has_directory_option=0
    local compgen_arg=""

    local -i is_nocasematch_enabled=0
    local -i has_variable_param=0
    local -A assoc_args=()
    shopt -q nocasematch
    (( is_nocasematch_enabled = ! $? )) && shopt -u nocasematch
    while (( $# ))
    do
        case "${1}" in
            -[abcegjksuv])  compgen_args+=("${1}") ;;
            -R)             __bcm__args+=("${1}")  ;;
            -U)             __bcm__args+=("${1}")  ;;
            -d)             has_directory_option=1 ;;
            -f)             has_file_option=1 ;;
            -A)
                case "${2}" in
                    "directory") has_directory_option=1 ;;
                    "file")      has_file_option=1 ;;
                    *)
                        compgen_args+=("${1}" "${2}")
                        assoc_args["${1}"]="${2}"
                esac
                ;;
            -[GPSX])    assoc_args["${1}"]="${2}"        ; shift ;;
            -o)         compgen_compopts+=("${1}" "${2}"); shift ;;
            -[WF])
                compgen_args+=("${1}" "${2}")
                assoc_args["${1}"]="${2}"
                shift
                ;;
            -V)
                assoc_args["${1}"]="${2}"
                has_variable_param=1
                shift
                ;;
            *)
                compgen_arg="${1}"
                if [[ "${compgen_arg}" == "''" || "${compgen_arg}" == "--" ]]
                then
                    compgen_arg=""
                fi
            ;;
        esac
        shift
    done
    (( is_nocasematch_enabled )) && shopt -s nocasematch

    if (( has_directory_option || has_file_option ))
    then
        local -a provisional_arr=()
        (( has_variable_param )) || assoc_args[-V]="provisional_arr"
        __bcm__args+=(-V "${assoc_args[-V]}")
        __bcm__args+=(-X "${assoc_args[-X]}")
        if (( has_file_option ))
        then
            __bcm__files "${__bcm__args[@]}" "${compgen_arg}"
        else
            __bcm__dirs "${__bcm__args[@]}" "${compgen_arg}"
        fi

        if [[ ( -v assoc_args[-P] || -v assoc_args[-S] ) && "${assoc_args[-S]}" != '/' ]]
        then
            local -n indirect_ref=${assoc_args[-V]}
            local -i i=0
            for (( ; i<${#indirect_ref[@]}; ++i ))
            do
                indirect_ref[i]="${assoc_args[-P]}${indirect_ref[i]}${assoc_args[-S]}"
            done
        fi

        (( ${#compgen_compopts[@]} )) && compopt "${compgen_compopts[@]}"

        if (( has_variable_param ))
        then
            if (( ${#compgen_args[@]} ))
            then
                local -n indirect_ref=${assoc_args[-V]}
                local -a tmp_arr=()
                if (( BASH_VERSINFO[0] >= 5 && BASH_VERSINFO[1] >= 3 ))
                then
                    builtin compgen -V tmp_arr "${compgen_args[@]}" \
                        -X "${assoc_args[-X]}" -P "${assoc_args[-P]}" -S "${assoc_args[-S]}" -- "${compgen_arg}"
                else
                    mapfile -t tmp_arr < <(builtin compgen \
                        -V tmp_arr "${compgen_args[@]}" -X "${assoc_args[-X]}" \
                        -P "${assoc_args[-P]}" -S "${assoc_args[-S]}" -- "${compgen_arg}" )
                fi
                indirect_ref+=("${tmp_arr[@]}")
            fi
        else
            if (( ${#provisional_arr[@]} ))
            then
                printf "%s\n" "${provisional_arr[@]}"
            fi

            if (( ${#compgen_args[@]} ))
            then
                builtin compgen "${compgen_args[@]}" -X "${assoc_args[-X]}" \
                    -P "${assoc_args[-P]}" -S "${assoc_args[-S]}" -- "${compgen_arg}"
            fi
        fi
    else
        (( ${#compgen_compopts[@]} )) && compopt "${compgen_compopts[@]}"
        if (( has_variable_param ))
        then
            if (( BASH_VERSINFO[0] >= 5 && BASH_VERSINFO[1] >= 3 ))
            then
                builtin compgen -V "${assoc_args[-V]}" "${compgen_args[@]}" \
                    -X "${assoc_args[-X]}" -P "${assoc_args[-P]}" -S "${assoc_args[-S]}" -- "${compgen_arg}"
            else
                local -n indirect_ref=${assoc_args[-V]}
                mapfile -t indirect_ref < <(builtin compgen "${compgen_args[@]}" \
                    -X "${assoc_args[-X]}" -P "${assoc_args[-P]}" -S "${assoc_args[-S]}" -- "${compgen_arg}")
            fi
        else
            builtin compgen "${compgen_original_args[@]}"
        fi
    fi
}

function __bcm__escape() {
    local -n escaped_ref=${1}
    local str=${2}

    if (( comp_fullquote ))
    then
        printf -v escaped_ref "%q" "${str}"
        return
    fi

    local -r var_type_regex='(\$\{[a-zA-Z0-9_]+\}|\$[a-zA-Z0-9_]+)'
    if [[ "${str}" =~  ${var_type_regex} ]]
    then
        local -a matches=("${BASH_REMATCH[0]}")
        str=${str/"${BASH_REMATCH[0]}"/__bcm__madophs}
        while [[ "${str}" =~  ${var_type_regex} ]]
        do
            matches+=("${BASH_REMATCH[0]}")
            str=${str/"${BASH_REMATCH[0]}"/__bcm__madophs}
        done
        printf -v escaped_ref "%q" "${str}"
        local item
        for item in "${matches[@]}"
        do
            escaped_ref=${escaped_ref/__bcm__madophs/"${item}"}
        done
    else
        printf -v escaped_ref "%q" "${str}"
    fi

    if [[ "${escaped_ref:0:2}" == '\~' ]]
    then
        escaped_ref=${escaped_ref:1}
    fi
}

function __bcm__expand_path() {
    local -
    local IFS='/'
    set -f
    local -n expanded_path_ref=${1}
    local path=${2}
    local -i is_expansion=0
    if [[ "${path:0:2}" == '~/' ]] && (( is_expansion = 1 ))
    then
        path=${HOME}/${path:2}
    elif [[ "${path}" == '~' ]] && (( is_expansion = 1 ))
    then
        path="${HOME}"
    elif [[ "${path}" =~ ^~([a-zA-Z0-9._-]+)(/.*)?$ ]]
    then
        local user=${BASH_REMATCH[1]}
        IFS=':'
        local -a user_entries=($(getent passwd "${user}"))
        local home_dir=${user_entries[5]}
        if [[ -n "${home_dir}" && "${home_dir}" != '/' ]]
        then
            path="${home_dir}${BASH_REMATCH[2]}"
            (( is_expansion = 1 ))
        fi
    fi

    if [[ -z "${path}" || "${path}" != *"$"* ]]
    then
        expanded_path_ref="${path}"
        return ${is_expansion}
    fi

    IFS='/'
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
        expanded_path_ref=${elements[*]}
        return 1 # expansion was needed
    fi
    expanded_path_ref=${path}
    return 0
}

#@option -V variable (mandatory)
#@option -X filter out pattern
#@option -R include executables (runnables)
#@option -U disable double escaping, bash-complete escapes filenames ∴ double escaping needed when bash's internals call compgen
function __bcm__files() {
    local -n out_ref
    local -i is_include_exec_enabled=0 is_double_unescape_enabled=1
    local filterpat="" arg=""

    while (( $# ))
    do
        case "${1}" in
            -V) out_ref=${2}; shift ;;
            -X) filterpat=${2}; shift ;;
            -R) is_include_exec_enabled=1 ;;
            -U) is_double_unescape_enabled=0 ;;
            *) arg=${1}
        esac
        shift
    done

    local -i is_nullglob_enabled=0
    local -i is_dotglob_enabled=0

    shopt -q nullglob
    (( is_nullglob_enabled = ! $? )) || shopt -s nullglob
    shopt -q dotglob
    (( is_dotglob_enabled = ! $? ))  || shopt -s dotglob

    # bash-complete internally pre-escape arguments
    (( is_double_unescape_enabled )) &&
    [[ "${arg}" == *\\* ]] && arg=${arg//\\\\/$'\x1f'} arg=${arg//\\/} arg=${arg//$'\x1f'/\\}
    [[ "${arg}" == *\\* ]] && arg=${arg//\\\\/$'\x1f'} arg=${arg//\\/} arg=${arg//$'\x1f'/\\}

    local expanded_path=""
    __bcm__expand_path expanded_path "${arg}"
    local -i is_expanded=$?

    if [[ -n "${filterpat}" ]]
    then
        local globignore_prev=${GLOBIGNORE}
        GLOBIGNORE=${filterpat}
    fi

    local dirs=("${expanded_path}"*/)
    out_ref=("${expanded_path}"*)

    [[ -n "${filterpat}" ]] && GLOBIGNORE=${globignore_prev}

    local -i dirs_len=${#dirs[@]} files_len=${#out_ref[@]}
    local -i i=0 j=0
    while (( i<files_len ))
    do
        if (( j < dirs_len )) && [[ "${out_ref[i]}/" == "${dirs[j]}" ]]
        then
            out_ref[i]+="/"
            (( ++j ))
        elif (( is_include_exec_enabled )) && [[ ! -x "${out_ref[i]}" ]]
        then
            unset 'out_ref[i]'
        fi
        (( ++i ))
    done

    if (( is_expanded ))
    then
        out_ref=( "${out_ref[@]/"${expanded_path}"/"${arg}"}" )
    elif (( is_include_exec_enabled ))
    then
        out_ref=( "${out_ref[@]}" )
    fi

    (( is_nullglob_enabled )) || shopt -u nullglob
    (( is_dotglob_enabled ))  || shopt -u dotglob
}

function __bcm__dirs() {
    local -n out_ref
    local filterpat="" arg=""
    while (( $# ))
    do
        case "${1}" in
            -V) out_ref=${2}; shift ;;
            -X) filterpat=${2}; shift ;;
            *) arg=${1}
        esac
        shift
    done

    local -i is_nullglob_enabled=0
    local -i is_dotglob_enabled=0

    shopt -q nullglob
    (( is_nullglob_enabled = ! $? )) || shopt -s nullglob
    shopt -q dotglob
    (( is_dotglob_enabled = ! $? ))  || shopt -s dotglob

    [[ "${arg}" == *\\* ]] && arg=${arg//\\\\/$'\x1f'} arg=${arg//\\/} arg=${arg//$'\x1f'/\\}

    local expanded_path=""
    __bcm__expand_path expanded_path "${arg}"
    local is_expanded=$?

    if [[ -n "${filterpat}" ]]
    then
        local globignore_prev=${GLOBIGNORE}
        GLOBIGNORE=${filterpat}
    fi

    out_ref=( "${expanded_path}"*/ )

    [[ -n "${filterpat}" ]] && GLOBIGNORE=${globignore_prev}

    if (( is_expanded ))
    then
        out_ref=( "${out_ref[@]/"${expanded_path}"/"${arg}"}" )
    fi

    (( is_nullglob_enabled )) || shopt -u nullglob
    (( is_dotglob_enabled ))  || shopt -u dotglob
}

function __bcm__find_prefix_pos() {
    local -n prefix_pos_iref=${1}
    local -nr comp_ref=${2}
    local -nr cmd_ref=${3}
    local -nr cmd_ctx_ref=${4}

    if [[ -z "${cmd_ref}" ]]
    then
        (( prefix_pos_iref = 0 ))
        return
    fi

    if [[ "${cmd_ref: -1}" == ' ' && "${cmd_ref: -2:1}" != '\' && "${cmd_ctx_ref}" != CTX_REGULAR_STR ]]
    then
        (( prefix_pos_iref = ${#cmd_ref} ))
        return
    fi

    local -
    set -f

    local -i is_nocasematch_enabled=0
    shopt -q nocasematch
    (( is_nocasematch_enabled = ! $? )) || shopt -s nocasematch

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
        (( prefix_pos_iref = ${#cmd_ref} - ${#cword} ))
        (( is_nocasematch_enabled )) || shopt -u nocasematch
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

    (( prefix_pos_iref = ${#cmd_ref} - longest_prefix_len ))
    (( is_nocasematch_enabled )) || shopt -u nocasematch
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

#NOTE: I used Bash's alias.c:alias_expand function as reference.
# I just added a single addition which is recursive alias expansion.
# Although is not 100% accurate with Bash's actual lexer, my decision to leave it this way
# is due to pragmatic reasons: combining lexer + alias expansion
# would make the code much more complex and slower for diminishing returns.
# Most users use rather simple and practical aliases unless they are some kind of POSIX creep.
function __bcm__expand_readline_aliases() {
    [[ -n "${1}" ]] && local -n __bcm__readline_ref=${1}
    [[ -n "${2}" ]] && { local -n __bcm__alias_ranges_aref=${2} ; __bcm__alias_ranges_aref=(); }
    local readline=${3}
    local -i curr_depth=${4:-0}
    if (( curr_depth >= __BCM__MAX_EXPANSION_DEPTH ))
    then
        __bcm__readline_ref="${readline}"
        return
    fi

    local -i len=${#readline} displacement=0
    local -i is_command=1 expand_next=0
    local c n
    local token="" alias_value=""
    local -i i=0
    for (( ; i < len; ++i ))
    do
        c=${readline:i:1}
        case "${c}" in
            [[:space:]]) continue ;;
            \||\;|\&|\(|\)) (( is_command = 1 )) ; continue ;;
        esac

        if [[ "${c}" == '"' || "${c}" == "'" ]]
        then
            n=${readline:((++i)):1}
            while (( i < len )) && [[ "${n}" != "${c}" ]]
            do
                [[ "${n}" == '\\' ]] && (( ++i ))
                n=${readline:((++i)):1}
            done
            (( i == len )) && break
            (( is_command = expand_next = 0 ))
            continue
        fi
        token=${readline:i}
        token=${token%%[[:space:]\|\;\&\(\)]*}

        # Don't expand the very last token, there is where the cursor is supposed to be sitting
        if (( curr_depth == 0 && (i + ${#token}) >= len ))
        then
            (( is_command = expand_next = 0 ))
        fi

        if (( is_command || expand_next )) && [[ -n "${token}" && -n "${BASH_ALIASES["${token}"]+set}" ]]
        then
            __bcm__expand_readline_aliases "" "" "${BASH_ALIASES["${token}"]}" $(( curr_depth + 1 ))
            alias_value=${__bcm__readline_ref}
            readline=${readline:0:i}${alias_value}${readline:i+${#token}}
            if (( curr_depth == 0 ))
            then
                # tuple expand_start expand_end origin_start origin_end
                __bcm__alias_ranges_aref+=( ${i} $(( i + ${#alias_value} )) $(( i - displacement )) $(( i + ${#token} - displacement )) )
                (( displacement += ${#alias_value} - ${#token} ))
            fi
            ((
                i += ${#alias_value} - 1,
                len = ${#readline}
            ))
        else
            (( i += ${#token} - 1 ))
            [[ "${token: -1}" == '\' ]] && (( ++i ))
        fi

        # We already passed the main command and thus next would be the arguments
        (( is_command = expand_next = 0 ))
        case "${alias_value: -1}" in
            [[:space:]]|\||\;|\&|\(|\)) (( expand_next = 1 )) ;;
        esac
        alias_value=""
    done
    __bcm__readline_ref="${readline}"
}

# Not intended to be used outside __bcm__get_completions
function __bcm__comp_load() {
    (( __BCM__COMPLETION_AVAIL )) || return 1
    local -n func_ref=${1}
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
                func_ref=${2}
                shift
                ;;
        esac
        shift
    done

    [[ "${func_ref}" != "_comp_complete_minimal" ]]
}

function __bcm__setup_comp_loader() {
    if ! declare -F _completion_loader &> /dev/null;
    then
        source /usr/share/bash-completion/bash_completion &> /dev/null || return
    fi
    declare -F _comp_load &> /dev/null && (( __BCM__COMP_FUNC_LOADER_TYPE = 1 ))
    (( __BCM__COMPLETION_AVAIL = 1 ))
}
