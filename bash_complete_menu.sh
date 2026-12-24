#!/usr/bin/env bash

: "${BCM_INPUT_TIMEOUT:=0.05}"              # 50ms is enough room to capture special chars on low end PCs
: "${BCM_OUTPUT_BUFFERING:=1}"              # Buffering prevents flickering and tearing on low-end PCs or certain terminals
: "${BCM_AUTOSELECT_SINGLE_COMPLETION:=1}"  # Select and closes the menu on a single completion
: "${BCM_RESTORE_READLINE_ON_ESC:=0}"

declare -gi BCM_OUTPUT_BUFFERING
declare -gi BCM_AUTOSELECT_SINGLE_COMPLETION
declare -gi BCM_RESTORE_READLINE_ON_ESC

declare -gi __BCM__COMP_FUNC_LOADER_TYPE=0
declare -gi __BCM__COMPLETION_AVAIL=0

declare -gA __BCM__COMPSPECS_HASH=()

__BCM__ROOT=${BASH_SOURCE[0]%/*}
[[ "${__BCM__ROOT}" == "${BASH_SOURCE[0]}" ]] && __BCM__ROOT=${PWD}
source "${__BCM__ROOT}/colors.sh"
source "${__BCM__ROOT}/computils.sh"

# try to load either _completion_loader or _comp_load
__bcm__setup_comp_loader

# TODO: test cases agains '\''
function __bcm__get_command_at_cursor() {
    local -r readline=${1}
    local -i cpos=${2:-${#readline}} cexppos=0
    local -a group_delim_stack=('&') cmd_offset=(0)
    local -i stack_index=0 i=0
    local open_delim close_delim
	local c n l
    local -A open_close_group_delim=(
        ['$(']=')' ['${']='}' ['(']=')' ['<(']=')' ['`']='`' ['[[']=']]'
        ['"']='"' ["'"]="'" ['$']=' ' ["$'"]="'" ['$((']='))' ['${ ']='}' ['${|']='}')

    local expanded_readline
    local -a alias_ranges=()
    __bcm__expand_readline_aliases expanded_readline alias_ranges "${readline:0:cpos}"
    cexppos=${#expanded_readline}
    expanded_readline+=${readline:cpos}
    command_at_cursor="" expanded_command_at_cursor=""
    command_context=CTX_COMMAND
    for (( i=0; i<cexppos; ++i ))
    do
        c=${expanded_readline:i:1}
        n=${expanded_readline:i+1:1}
        case "${c}" in
            '"'|")"|'}'|"'"|'`'|']')
                open_delim=${group_delim_stack[stack_index]}
                close_delim=${open_close_group_delim[${open_delim}]}
                if [[ "${c}" == "${close_delim}" || "${c}${n}" == "${close_delim}" ]]
                then
                    (( --stack_index ))
                    case "${group_delim_stack[stack_index]}" in
                        '${')  command_context=CTX_VAR_TYPE1   ;;
                        '$')   command_context=CTX_VAR_TYPE2   ;;
                        "'")   command_context=CTX_LITERAL_STR ;;
                        '"')   command_context=CTX_REGULAR_STR ;;
                        "[[")  command_context=CTX_CONDITION   ;;
                        "$'")  command_context=CTX_ANSI_C_STR  ;;
                        '((')  command_context=CTX_ARITHMETIC  ;;
                        '$((') command_context=CTX_ARITHMETIC  ;;
                        *)     command_context=CTX_COMMAND
                    esac
                    [[ "${c}${n}" == "${close_delim}" ]] && (( ++i ))
                    continue
                fi
                ;;
        esac

        if [[ "${command_context}" == CTX_COMMAND ||
              "${command_context}" == CTX_REGULAR_STR ||
              "${command_context}" == CTX_CONDITION ||
              "${command_context}" == CTX_ARITHMETIC ||
              "${command_context}" == CTX_ANSI_C_STR ]]
        then
            if [[ "${c}" == '\' ]]
            then
                (( i+1 < cexppos )) && (( ++i ))
            elif [[ "${c}" == "$" ]]
            then
                l=${expanded_readline:i+2:1}
                if [[ "${n}" ==  "(" && "${l}" == "(" ]]
                then
                    group_delim_stack[++stack_index]='$(('
                    (( i+=2, cmd_offset[stack_index] = i + 1 ))
                    command_context=CTX_ARITHMETIC
                elif [[ "${n}" == "(" ]]
                then
                    group_delim_stack[++stack_index]='$('
                    (( ++i, cmd_offset[stack_index] = i + 1 ))
                    command_context=CTX_COMMAND
                elif [[ "${n}" == "{" ]]
                then
                    case "${l}" in
                        ' '|'|')
                            group_delim_stack[++stack_index]="\${${l}"
                            (( ++i, cmd_offset[stack_index] = i + 1 ))
                            command_context=CTX_COMMAND
                            ;;
                        *)
                            group_delim_stack[++stack_index]='${'
                            (( ++i, cmd_offset[stack_index] = i + 1 ))
                            command_context=CTX_VAR_TYPE1
                            ;;
                    esac
                elif [[ "${n}" == "'" ]]
                then
                    group_delim_stack[++stack_index]="$'"
                    (( ++i, cmd_offset[stack_index] = i + 1 ))
                    command_context=CTX_ANSI_C_STR
                else
                    group_delim_stack[++stack_index]='$'
                    (( cmd_offset[stack_index] = i + 1 ))
                    command_context=CTX_VAR_TYPE2
                fi
            elif [[ "${c}" == "'" && "${command_context}" != CTX_REGULAR_STR ]]
            then
                group_delim_stack[++stack_index]="'"
                (( cmd_offset[stack_index] = i + 1 ))
                command_context=CTX_LITERAL_STR
            elif [[ "${c}" == '"' ]]
            then
                group_delim_stack[++stack_index]='"'
                (( cmd_offset[stack_index] = i + 1 ))
                command_context=CTX_REGULAR_STR
            elif [[ "${c}" == '`' ]]
            then
                group_delim_stack[++stack_index]='`'
                (( cmd_offset[stack_index] = i + 1 ))
                command_context=CTX_COMMAND
            elif [[ "${c}" ==  "<" && "${n}" == "(" ]]
            then
                group_delim_stack[++stack_index]='<('
                (( ++i, cmd_offset[stack_index] = i + 1 ))
                command_context=CTX_COMMAND
            elif [[ "${c}" ==  "[" && "${n}" == "[" ]]
            then
                group_delim_stack[++stack_index]='[['
                (( ++i, cmd_offset[stack_index] = i + 1 ))
                command_context=CTX_CONDITION
            elif [[ "${c}" ==  "(" && "${n}" == "(" && "${command_context}" == CTX_COMMAND ]]
            then
                group_delim_stack[++stack_index]='(('
                (( ++i, cmd_offset[stack_index] = i + 1 ))
                command_context=CTX_ARITHMETIC
            elif [[ "${c}" == '(' && "${command_context}" == CTX_COMMAND ]]
            then
                group_delim_stack[++stack_index]='('
                (( cmd_offset[stack_index] = i + 1 ))
            elif [[ "${command_context}" == CTX_COMMAND ]]
            then
                case "${c}" in
                    '|'|';'|'&')
                        group_delim_stack[++stack_index]="${c}"
                        (( cmd_offset[stack_index] = i + 1 ))
                    ;;
                esac
            elif [[ "${command_context}" == CTX_ARITHMETIC ]]
            then
                case "${c}" in
                    '+'|'-'|'*'|'/'|'('|')'|'%'|'='|'<'|'>'|'&'|'|'|'^'|'!'|'~'|'?'|':'|',')
                        (( cmd_offset[stack_index] = i + 1 )) ;;
                esac
            elif [[ "${c}" == ' ' && "${command_context}" == CTX_CONDITION ]]
            then
                (( cmd_offset[stack_index] = i + 1 ))
            fi
        elif [[ "${command_context}" == CTX_VAR_TYPE2 ]]
        then
            case "${c}" in
                [^a-zA-Z0-9_])
                    (( --stack_index, --i ))
                    case "${group_delim_stack[stack_index]}" in
                        '${')  command_context=CTX_VAR_TYPE1   ;;
                        '$')   command_context=CTX_VAR_TYPE2   ;;
                        "'")   command_context=CTX_LITERAL_STR ;;
                        '"')   command_context=CTX_REGULAR_STR ;;
                        "[[")  command_context=CTX_CONDITION   ;;
                        "$'")  command_context=CTX_ANSI_C_STR  ;;
                        '((')  command_context=CTX_ARITHMETIC  ;;
                        '$((') command_context=CTX_ARITHMETIC  ;;
                        *)     command_context=CTX_COMMAND
                    esac
                ;;
            esac
        fi
    done

    if (( ! ${#alias_ranges[@]} ))
    then
        local -i inner_cmd=$(( i - cmd_offset[stack_index] ))
        command_at_cursor=${expanded_readline:${cmd_offset[stack_index]}:inner_cmd}
        command_at_cursor=${command_at_cursor#"${command_at_cursor%%[![:space:]]*}"}
        (( command_at_cursor_start = cmd_offset[stack_index] + (inner_cmd - ${#command_at_cursor}) ))
        local rest=${expanded_readline:i}
        command_at_cursor+=${rest%%[ ()$/{\"\`\}]*}
        expanded_command_at_cursor=${command_at_cursor}
    else
        local -i inner_cmd=$(( i - cmd_offset[stack_index] ))
        expanded_command_at_cursor=${expanded_readline:${cmd_offset[stack_index]}:inner_cmd}
        expanded_command_at_cursor=${expanded_command_at_cursor#"${expanded_command_at_cursor%%[![:space:]]*}"}
        local -i expanded_command_at_cursor_start=$(( cmd_offset[stack_index] + (inner_cmd - ${#expanded_command_at_cursor}) ))
        local rest=${expanded_readline:i}
        expanded_command_at_cursor+=${rest%%[ ()$/{\"\`\}]*}

        local -i x=0
        for (( ; x<${#alias_ranges[@]}; x += 4 ))
        do
            if (( alias_ranges[x]  <= expanded_command_at_cursor_start &&
                  alias_ranges[x+1] > expanded_command_at_cursor_start ))
            then
                (( command_at_cursor_start = alias_ranges[x+2] ))
                command_at_cursor=${readline:command_at_cursor_start:cpos - command_at_cursor_start}
                rest=${readline:cpos - command_at_cursor_start}
                command_at_cursor+=${rest%%[ ()$/{\"\`\}]*}
                break
            fi
        done

        if [[ -z "${command_at_cursor}" ]]
        then
            (( command_at_cursor_start = expanded_command_at_cursor_start - (${#expanded_readline} - ${#readline}) ))
            command_at_cursor=${readline:command_at_cursor_start:cpos - command_at_cursor_start}
            rest=${readline:command_at_cursor_start+${#command_at_cursor}}
            command_at_cursor+=${rest%%[ ()$/{\"\`\}]*}
        fi
    fi

    if [[ "${command_context}" == CTX_REGULAR_STR ]]
    then
        command_parent_pos=0
        local -i j=stack_index
        for (( --j; j>0; --j ))
        do
            case "${group_delim_stack[j]}" in
                '$('|'`'|';'|'&'|'|'|'${ '|'${|'|'(')
                    command_parent_pos=${cmd_offset[j]}
                    break
                    ;;
            esac
        done
        (( inner_cmd = command_at_cursor_start - command_parent_pos ))
        local command_parent=${expanded_readline:command_parent_pos:inner_cmd}
        command_parent=${command_parent#"${command_parent%%[![:space:]]*}"}
        command_parent_pos+=$(( inner_cmd - ${#command_parent} )) # hop leading spaces
    fi
}

function __bcm__get_completions() {
    [[ "${command_context}" == CTX_LITERAL_STR ]] && return
    local -
    local -n COMPREPLY=complist ; COMPREPLY=()
    local COMP_LINE=${expanded_command_at_cursor}

    ((
        comp_bashdefault = 0, comp_default = 0, comp_dirnames = 0, comp_filenames = 0,
        comp_fullquote = 0, comp_noquote = 0, comp_nosort = 0, comp_nospace = 0, comp_plusdirs = 0
    ))

    local IFS=$' \t\n'
    local compfunc COMP_CWORD COMP_POINT COMP_WORDS
    if [[ "${command_context}" == CTX_COMMAND ]]
    then
        COMP_POINT=${#COMP_LINE}
        set -f; COMP_WORDS=(${COMP_LINE//\\ /$'\x1f'}); set +f
        # To complete commands like 'cd '
        if [[ ${COMP_LINE[*]: -1} == ' ' && ${COMP_LINE[*]: -2} != '\ ' ]]
        then
            COMP_WORDS+=('')
        fi
        (( ${#COMP_WORDS[@]} == 0 )) && COMP_WORDS+=('')
        COMP_CWORD=$(( ${#COMP_WORDS[@]} - 1 ))

        if (( ${#COMP_WORDS[@]} > 1)) && __bcm__comp_load compfunc "${COMP_WORDS[0]}";
        then
            COMP_WORDS=( "${COMP_WORDS[@]//$'\x1f'/\\ }" )
            local cmd=${COMP_WORDS[0]} cur=${COMP_WORDS[COMP_CWORD]} prev=""
            (( COMP_CWORD > 1 )) && prev=${COMP_WORDS[COMP_CWORD-1]}

            # Call the famous complete function
            ${compfunc} "${cmd}" "${cur}" "${prev}" 2> /dev/null

            if (( comp_plusdirs ))
            then
                local -a plusdirs_arr=()
                compgen -V plusdirs_arr -d "${COMP_WORDS[COMP_CWORD]}"
                COMPREPLY+=("${plusdirs_arr[@]}")
                (( comp_dirnames = 0 ))
            fi

            if (( ! ${#COMPREPLY[@]} )) && (( comp_bashdefault || comp_default || comp_dirnames ))
            then
                if (( comp_bashdefault || comp_default ))
                then
                    compgen -V COMPREPLY -f -U "${COMP_WORDS[COMP_CWORD]}"
                else
                    compgen -V COMPREPLY -d "${COMP_WORDS[COMP_CWORD]}"
                fi
                (( comp_nosort = 1 ))
            fi
        elif [[ "${COMP_LINE}" == '' ]]
        then
            compgen -V COMPREPLY -d
            (( comp_nosort = 1 ))
        elif (( ${#COMP_WORDS[@]} == 1 ))
        then
            # Useful to assign variables; var=/home/path/config.cfg
            if [[ "${COMP_LINE}" == *=* && "${COMP_LINE}" =~ ^[a-zA-Z0-9_]+= ]]
            then
                set -f; COMP_WORDS=( ${COMP_WORDS[@]//=/ } ) COMP_WORDS=( "${COMP_WORDS[@]//[$'\x1f']/\\ }" ); set +f
                compgen -V COMPREPLY -f -U "${COMP_WORDS[-1]}"
                (( comp_nosort = 1 ))
            elif [[ "${COMP_LINE}" == */* ]]
            then
                compgen -V COMPREPLY -f -R -U "${COMP_LINE}"
                (( comp_nosort = 1 ))
            else
                compgen -V COMPREPLY -c -v "${COMP_LINE}"
            fi
        else
            COMP_WORDS=( "${COMP_WORDS[@]//$'\x1f'/\\ }" )
            compgen -V COMPREPLY -f -U "${COMP_WORDS[-1]}"
            (( comp_nosort = 1 ))
        fi
    else
        IFS=$'\n'
        case "${command_context}" in
            CTX_REGULAR_STR)
                if [[ "${COMP_LINE}" == "" ]]
                then
                    compgen -V COMPREPLY -d "${COMP_LINE}"
                elif [[ "${READLINE_LINE:command_parent_pos:1}" == '"' ]]
                then
                    compgen -V COMPREPLY -f -R -U "${COMP_LINE}"
                else
                    compgen -V COMPREPLY -f -U "${COMP_LINE}"
                fi
                (( comp_nosort = 1 ))
                ;;
            CTX_VAR_TYPE*)
                compgen -V COMPREPLY -v "${COMP_LINE}"
                (( comp_nospace = 1 ))
                ;;
            CTX_ARITHMETIC)
                compgen -V COMPREPLY -v "${COMP_LINE}"
                ;;
            CTX_CONDITION)
                compgen -V COMPREPLY -f -U "${COMP_LINE}"
                (( comp_nosort = 1 ))
                ;;
        esac
    fi

    if (( ! comp_nosort ))
    then
        mapfile -t COMPREPLY < <(printf "%s\n" "${COMPREPLY[@]}" | sort -u)
    fi
}

function __bcm__insert_completion() {
    local completion=${complist[complist_index]}
    if [[ -z "${completion}" ]]
    then
        (( is_job_done = 1 ))
        return
    fi

    if (( ! comp_noquote )) && [[ "${command_context}" == CTX_COMMAND ]]
    then
        [[ "${completion: -1}" == ' ' ]] && completion=${completion% } && (( comp_nospace = 0 ))
        completion=${completion//\\ / }
        __bcm__escape completion "${completion}"
    fi

    local -i insert_end=$(( command_at_cursor_start + ${#command_at_cursor} ))
    local -i insert_start=0 prefix_pos=0
    __bcm__find_prefix_pos prefix_pos completion command_at_cursor command_context
    (( insert_start = command_at_cursor_start + prefix_pos ))

    __bcm__apply_pending_compopts completion command_context insert_end

    READLINE_LINE=${READLINE_LINE:0:insert_start}${completion}${READLINE_LINE:insert_end}
    (( READLINE_POINT = insert_start + ${#completion} ))
    (( is_job_done = 1 ))
}

function __bcm__handle_input() {
    (( is_job_done )) && return
    local IFS=
    local key key2
    read -r -s -d '' -n 1 key
    # Capture trailing characters (arrow keys/Home/End)
    if [[ "${key}" == $'\e' ]]
    then
        read -r -s -N 2 -t "${BCM_INPUT_TIMEOUT}" key2
        key+=${key2}
    fi
    case "${key}" in
        $'\e[A') # Move Up
            # TODO: improve this formula
            (( complist_index_prev = complist_index ))
            if (( (complist_index -= num_cols), complist_index < 0 ))
            then
                local -i rem=$(( (complist_index+num_cols) % num_cols ))
                (( complist_index = num_cols * (num_rows+1) + rem ))
                while (( complist_index >= complist_size ))
                do
                    (( complist_index = complist_index - num_cols ))
                done
                (( start_index_prev = end_index_prev = -1 ))
            fi
            ;;
        $'\e[B') # Move Down: down arrow
            (( complist_index_prev = complist_index ))
            if (( complist_index += num_cols, complist_index >= complist_size ))
            then
                (( complist_index = complist_index % num_cols ))
                (( start_index_prev = end_index_prev = -1 ))
            fi
            ;;
        $'\e[D'|$'\e[Z') # Move left: <-,left-tab
            (( complist_index_prev = complist_index ))
            if (( --complist_index < 0 ))
            then
                (( complist_index = 0 ))
            fi
            ;;
        $'\e[C'|$'\t') # Move right: <-,tab
            (( complist_index_prev = complist_index ))
            if (( ++complist_index >= complist_size ))
            then
                (( --complist_index ))
            fi
            ;;
        $'\e[H') # Home: menu's beginning
            ((
                complist_index_prev = complist_index,
                complist_index = 0,
                start_index_prev = end_index_prev = -1
            ))
            ;;
        $'\e[F') # End: menu's end
            ((
                complist_index_prev = complist_index,
                complist_index = complist_size - 1,
                start_index_prev = end_index_prev = -1
            ))
            ;;
        $'\e') # Quit: ESC
            if (( BCM_RESTORE_READLINE_ON_ESC ))
            then
                READLINE_LINE=${READLINE_ORIG}
                (( READLINE_POINT = READLINE_POINT_ORIG ))
            fi
            (( is_job_done = 1 ))
            ;;
        $'\x7f'|$'\b') # backspace
            (( ! READLINE_POINT && (is_job_done = 1) )) && return
            READLINE_LINE=${READLINE_LINE:0:READLINE_POINT-1}${READLINE_LINE:READLINE_POINT}
            ((
                is_completion_update_needed = 1,
                is_job_done = ( --READLINE_POINT <= 0 )
            ))
            ;;
        [a-zA-Z0-9_/\.-]) # add user input to readline
            READLINE_LINE=${READLINE_LINE:0:READLINE_POINT}${key}${READLINE_LINE:READLINE_POINT}
            (( ++READLINE_POINT, is_completion_update_needed = 1 ))
            ;;
        $'\x0a'|$'\x0d'|' ') # Enter / select
            __bcm__insert_completion
            ;;
    esac
}

function __bcm__render_completions() {
    if (( ! col_width ))
    then
        col_width=$(printf '%s\n' "${complist[@]}" | wc -L) # Overall faster than looping on large directories
        (( col_width += 2 ))
    fi
    local -i cols_padding=0 avail_lines=0
    (( num_cols = COLUMNS / col_width )) || kill -s SIGINT ${BASHPID} # No space to print
    ((
        num_rows = complist_size / num_cols,
        num_rows += (complist_size % num_cols != 0),
        cols_padding = (COLUMNS % col_width) / num_cols,
        avail_lines = LINES - BOTTOM_PADDING - crow
    ))

    if (( num_rows >= (LINES - BOTTOM_PADDING) ))
    then
        local -i scroll_window_size=$(( LINES - BOTTOM_PADDING - 2 ))
        local -i current_row=$(( complist_index / num_cols ))
        if (( start_index_prev == -1 || end_index_prev == -1 ))
        then
            if (( (num_rows - current_row) < 3 ))
            then
                (( start_index = (num_rows - scroll_window_size) * num_cols ))
            else
                (( start_index = current_row * num_cols ))
            fi
            if (( end_index = start_index + (scroll_window_size * num_cols), end_index > complist_size ))
            then
                (( end_index = complist_size ))
            fi
        else
            local -i start_row=$(( start_index_prev / num_cols ))
            local -i end_row=$(( end_index_prev / num_cols ))
            if (( start_row && (current_row - start_row) < 2 ))
            then
                (( start_index = start_index_prev - num_cols ))
                if (( (end_index % num_cols) == 0 ))
                then
                    (( end_index = (end_row - 1) * num_cols ))
                else
                    (( end_index -= (end_index % num_cols) ))
                fi
            elif (( (end_row - current_row) < 2 && end_index_prev != complist_size ))
            then
                if (( end_index = end_index_prev + num_cols, end_index > complist_size ))
                then
                    (( end_index = complist_size ))
                fi
                (( start_index = start_index_prev + num_cols ))
            fi
        fi

        if (( ! is_cursor_repositioned && crow > 1 ))
        then
            local -i downward_scrolls=$(( crow - 1 ))
            printf "${__BCM__RESTORE_CURSOR}\e[%dS\e[%dA${__BCM__SAVE_CURSOR}\n" ${downward_scrolls} ${downward_scrolls}
            (( crow = 1, is_cursor_repositioned = 1 ))
        fi
    elif (( start_index_prev == -1 || end_index_prev == -1 ))
    then
        (( start_index = 0, end_index = num_rows * num_cols ))
        (( end_index > complist_size && (end_index = complist_size) ))
        # if there's no space to print, then we will scroll and reposition
        if (( avail_lines < num_rows && ! is_cursor_repositioned ))
        then
            local -i downward_scrolls=0
            (( downward_scrolls = avail_lines > 0 ? num_rows - avail_lines : num_rows + BOTTOM_PADDING ))
            printf "${__BCM__RESTORE_CURSOR}\e[%dS\e[%dA${__BCM__SAVE_CURSOR}\n" ${downward_scrolls} ${downward_scrolls}
            (( crow -= (downward_scrolls + 1) ))
        fi
    fi

    # TODO: fix arithmetic comma-separated expression in tree-sitter-bash repo
    local -i ci=0 cend=-1
    if (( start_index <= color_sentinela && color_sentinela < color_sentineli ))
    then
        ((
            ci = color_sentinela,
            cend = end_index <= color_sentineli ? end_index : color_sentineli,
            color_sentinela = cend
        ))
    elif (( end_index >= color_sentineli && color_sentineli > color_sentinela ))
    then
        ((
            cend = color_sentineli,
            ci = start_index <= color_sentinela ? color_sentinela : start_index,
            color_sentineli = ci
        ))
    fi

    local file_ext="" expanded_path="" file="" dir_prefix="" dir_prefix_prev=""
    local -i is_dir_prefix=0 is_dir=0
    local -r dir_format=${__BCM__COLORS_MAP['/']}"%s"$'\e[0m'
    for (( ; ci<cend; ++ci ))
    do
        #TODO: improve directory coloring currently is a performance killer on large directories
        #NOTE: even if -o filenames or -o plusdirs is not set we will try to colorize any valid directory
        if [[ "${complist[ci]: -1}" == '/' ]]
        then
            (( is_dir = 1 ))
        else
            if [[ "${complist[ci]}" == */* ]]
            then
                dir_prefix=${complist[ci]%/*}
                file=${complist[ci]##*/}
                if [[ "${dir_prefix}" != "${dir_prefix_prev}" ]]
                then
                    dir_prefix_prev=${dir_prefix}
                    __bcm__expand_path expanded_path "${dir_prefix}"
                    [[ -d "${expanded_path}" ]] && is_dir_prefix=1 || is_dir_prefix=0
                fi
                (( is_dir_prefix )) && [[ -d "${expanded_path}/${file}" ]] && (( is_dir = 1 ))
            else
                [[ -d "${complist[ci]}" ]] && (( is_dir = 1 ))
            fi
            (( is_dir && comp_filenames )) && complist[ci]+='/'
        fi

        if (( is_dir ))
        then
            cl[${ci}]=${dir_format}
            (( is_dir = 0 ))
        else
            file_ext=${complist[ci]##*[./]}
            file_ext=${file_ext% }
            if [[ -n "${file_ext}" ]]
            then
                cl[${ci}]=${__BCM__COLORS_MAP[${file_ext}]}"%s"$'\e[0m'
            else
                cl[${ci}]="%s"$'\e[0m'
            fi
        fi
    done

    cl[${complist_index_prev}]=${cl[${complist_index_prev}]#$'\e[7m'}
    cl[${complist_index}]=$'\e[7m'"${cl[${complist_index}]}" # Invert selected

    #           \n & CLEAR_LINE
    local -a a1=('' $'\n\e[K')
    local -ir nc=num_cols
    local -i items=$((end_index - start_index)) w=$(( col_width + cols_padding ))
    local -i i=j=start_index c=0 b=1
    local first_ansi_action=$'\e[K' # Clear line
    local -a buffer=() buffer_params=()

    if (( start_index == start_index_prev && end_index == end_index_prev ))
    then
        local -i new_lines=0
        ((
            i = complist_index <= complist_index_prev ? complist_index : complist_index_prev,
            j = complist_index >= complist_index_prev ? complist_index : complist_index_prev,
            items = (j-i)+1, j = i,
            c = i % num_cols,
            new_lines = (i - start_index) / num_cols
        ))
        printf -v first_ansi_action "%*s" "${new_lines}" ''
        first_ansi_action=${first_ansi_action// /$'\n'}
        a1=('' $'\n')
    fi

    if (( BCM_OUTPUT_BUFFERING ))
    then
        buffer=("${first_ansi_action}")
        buffer_params=(-v 'buffer[b++]')
    else
        printf "${first_ansi_action}"
    fi

    (( start_index_prev = start_index, end_index_prev = end_index ))

    # Looks heavy but is simple, we know that Bash is slow, printing in small chunks is slow as
    # well. With this approach I tried to solve these main issues: multibyte chars (áéíóú hablo Español)
    # slow Bash's array (double linked lists) and if statement to check for the selected item, all in one go.
    # I designed this algorithm by myself and did a lot benchmark on old PCs and modern ones so far seems
    # the most stable and fast compared to my previous attempts, may not be good looking but works.

    # Print new line  |  Location (col*width)   |  Invert selected | colorize | revert color and increment
    #"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}"
    while (( items > 15 ))
    do
        printf "${buffer_params[@]}" \
        "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}"\
            "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" \
            "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
        (( items-=16 ))
    done

    if (( items & 8 ))
    then
        printf "${buffer_params[@]}" \
        "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}"\
            "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
    fi

    if (( items & 4 ))
    then
        printf "${buffer_params[@]}" \
        "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}"\
            "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
    fi

    if (( items & 2 ))
    then
        printf "${buffer_params[@]}" \
        "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}"\
            "${complist[j++]}" "${complist[j++]}"
    fi

    if (( items & 1 ))
    then
        printf "${buffer_params[@]}" "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${cl[$((i++))]}" "${complist[j++]}"
    fi

    if (( BCM_OUTPUT_BUFFERING ))
    then
        local IFS=''
        printf "%s" "${buffer[*]}"
    fi

    if (( num_rows != num_rows_prev ))
    then
        echo -ne "${__BCM__CLEAR_SCREEN_TO_BOTTOM}"
        num_rows_prev=num_rows
    fi
}

function bash_complete_menu() {
    [[ -v READLINE_LINE ]] || return

    local -r __BCM__NO_CURSOR=$'\e[?25l' __BCM__SHOW_CURSOR=$'\e[?25h' __BCM__CLEAR_SCREEN_TO_BOTTOM=$'\e[0J'
    local -r __BCM__SAVE_CURSOR=$'\e7'   __BCM__RESTORE_CURSOR=$'\e8'  __BCM__DELETE_CHAR_AHEAD=$'\e[1P'

    local user_prompt="${PS1@P}"
    user_prompt=${user_prompt##*$'\n'}
    echo -ne "${user_prompt}${READLINE_LINE}"$'\e[1G'"${__BCM__NO_CURSOR}"

    trap 'trap - SIGINT; is_job_done=1; return' SIGINT

    # Useful margin to manipulate cursor downwards motion (\n or \e[B)
    # as they don't have any affect if bottom lines are already reached
    local -ir BOTTOM_PADDING=1 MIN_LINES=10

    # Get cursor row position
    local -i crow=0
    local -a cpos=()
    printf $'\e[6n' > /dev/tty
    IFS=';' read -r -s -d 'R' -a cpos < /dev/tty
    crow=${cpos[0]:2}

    if (( LINES < MIN_LINES ))
    then
        echo -ne "${__BCM__SHOW_CURSOR}"
        return
    fi
    # Create some space if we're at the very bottom
    # scroll down to create space, them move cursor up
    (( crow == LINES )) && printf "\e[1S\e[1A"

    # Used by internal wrappers
    local -ri __bcm__in_bash_complete_menu=1

    local -r READLINE_ORIG=${READLINE_LINE}
    local -ri READLINE_POINT_ORIG=${READLINE_POINT}

    # compopt options
    local -i comp_bashdefault=0 comp_default=0 comp_dirnames=0 comp_filenames=0
    local -i comp_fullquote=0 comp_noquote=0 comp_nosort=0 comp_nospace=0 comp_plusdirs=0

    local -A cl=() # column cell format
    # helpers to track completion colorizing
    local -i color_sentinela=0 color_sentineli=0
    local -i complist_size=0
    local -i start_index=0 end_index=0 start_index_prev=-1 end_index_prev=-1
    local -i num_rows=0 num_rows_prev=0 num_cols=0 col_width=0

    # cursor reposition only need once if required
    local -i is_cursor_repositioned=0
    local -i complist_index=0 complist_index_prev=0
    local -i is_job_done=0

    local -i is_completion_update_needed=1
    local command_at_cursor="" command_context="" expanded_command_at_cursor=""
    local -i command_at_cursor_start=0 command_parent_pos=0
    local -a complist=()
    while (( ! is_job_done ))
    do
        if (( is_completion_update_needed ))
        then
            __bcm__get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
            __bcm__get_completions
            complist_size=${#complist[@]}
            [[ ${complist_size} -eq 0 || "${complist[0]}" == "" ]] && break

            ((
                complist_index = 0, complist_index_prev = 0, col_width = 0,
                start_index = 0, end_index = 0, start_index_prev = -1, end_index_prev = -1,
                color_sentinela = 0, color_sentineli = complist_size,
                is_completion_update_needed = 0
            ))

            if (( complist_size == 1 && BCM_AUTOSELECT_SINGLE_COMPLETION ))
            then
                __bcm__insert_completion
                break
            fi
            cl=()
        fi

        echo -e "${__BCM__SAVE_CURSOR}${user_prompt}${READLINE_LINE}${__BCM__DELETE_CHAR_AHEAD}"
        __bcm__render_completions
        __bcm__handle_input
        echo -ne "${__BCM__RESTORE_CURSOR}"
    done
    echo -ne "${__BCM__SHOW_CURSOR}${__BCM__CLEAR_SCREEN_TO_BOTTOM}"
    trap - SIGINT
}

