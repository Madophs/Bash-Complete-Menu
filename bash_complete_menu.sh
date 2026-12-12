#!/usr/bin/env bash

: "${BASH_COMP_INPUT_TIMEOUT:=0.05}"        # 50ms is enough room to capture special chars on low end PCs
: "${BASH_COMP_OUTPUT_BUFFERING:=1}"        # Buffering prevents flickering and tearing on low-end PCs or certain terminals
: "${BASH_COMP_AUTO_SPACE:=0}"              # Appends a space after completions, disabled as I don't use it.

declare -gi BASH_COMP_OUTPUT_BUFFERING
declare -gi BASH_COMP_AUTO_SPACE

declare -gi __BCM__COMP_FUNC_LOADER_TYPE=0
declare -gi __BCM__COMPLETION_AVAIL=1

declare -gA __BCM__COMPSPECS_HASH=()

__NOCURSOR='\e[?25l'            ## Make cursor invisible
__SHOWCURSOR='\e[?25h'          ## Make cursor visible
__CLEAR_LINE='\e[K'
__CLEAR_SCREEN_TO_BOTTOM='\e[0J'
__SAVE_CURSOR='\e7'
__RESTORE_CURSOR='\e8'
__DELETE_CHAR_AHEAD=$'\e[1P'

__BCM__ROOT=${BASH_SOURCE[0]%/*}
[[ "${__BCM__ROOT}" == "${BASH_SOURCE[0]}" ]] && __BCM__ROOT=${PWD}
source "${__BCM__ROOT}/colors.sh"
source "${__BCM__ROOT}/computils.sh"

# try to load either _completion_loader or _comp_load
__bcm__setup_comp_loader


# TODO: test cases agains '\''
function __get_command_at_cursor() {
    local -r cmdline=${1}
    local -i cpos=${2:-${#cmdline}}
    local -a group_delim_stack=('&') cmd_offset=(0)
    local -i offset_index=0 i=0
    local open_delim close_delim
	local c n l
    local -A open_close_group_delim=(
        ['$(']=')' ['${']='}' ['(']=')' ['<(']=')' ['`']='`' ['[[']=']]'
        ['"']='"' ["'"]="'" ['$']=' ' ["$'"]="'" ['$((']='))' ['${ ']='}' ['${|']='}')
    command_at_cursor=""
    command_context=CTX_COMMAND
    for (( i=0; i<cpos; ++i ))
    do
        c=${cmdline:i:1}
        n=${cmdline:i+1:1}
        case "${c}" in
            '"'|")"|'}'|"'"|'`'|']')
                open_delim="${group_delim_stack[-1]}"
                close_delim="${open_close_group_delim[${open_delim}]}"
                if [[ "${c}" == "${close_delim}" || "${c}${n}" == "${close_delim}" ]]
                then
                    unset 'group_delim_stack[-1]'
                    unset "cmd_offset[${offset_index}]"
                    (( --offset_index ))
                    case "${group_delim_stack[-1]}" in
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
                (( i+1 < cpos )) && (( ++i ))
            elif [[ "${c}" == "$" ]]
            then
                l=${cmdline:i+2:1}
                if [[ "${n}" ==  "(" && "${l}" == "(" ]]
                then
                    group_delim_stack+=( '$((' )
                    (( ++offset_index, i+=2, cmd_offset[offset_index] = i + 1 ))
                    command_context=CTX_ARITHMETIC
                elif [[ "${n}" == "(" ]]
                then
                    group_delim_stack+=( '$(' )
                    (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                    command_context=CTX_COMMAND
                elif [[ "${n}" == "{" ]]
                then
                    case "${l}" in
                        ' '|'|')
                            group_delim_stack+=( "\${${l}" )
                            (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                            command_context=CTX_COMMAND
                            ;;
                        *)
                            group_delim_stack+=( '${' )
                            (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                            command_context=CTX_VAR_TYPE1
                            ;;
                    esac
                elif [[ "${n}" == "'" ]]
                then
                    group_delim_stack+=( "$'" )
                    (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                    command_context=CTX_ANSI_C_STR
                else
                    group_delim_stack+=( '$' )
                    (( ++offset_index, cmd_offset[offset_index] = i + 1 ))
                    command_context=CTX_VAR_TYPE2
                fi
            elif [[ "${c}" == "'" && "${command_context}" != CTX_REGULAR_STR ]]
            then
                group_delim_stack+=( "'" )
                (( ++offset_index, cmd_offset[offset_index] = i + 1 ))
                command_context=CTX_LITERAL_STR
            elif [[ "${c}" == '"' ]]
            then
                group_delim_stack+=( '"' )
                (( ++offset_index, cmd_offset[offset_index] = i + 1 ))
                command_context=CTX_REGULAR_STR
            elif [[ "${c}" == '`' ]]
            then
                group_delim_stack+=( '`' )
                (( ++offset_index, cmd_offset[offset_index] = i + 1 ))
                command_context=CTX_COMMAND
            elif [[ "${c}" ==  "<" && "${n}" == "(" ]]
            then
                group_delim_stack+=( '<(' )
                (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                command_context=CTX_COMMAND
            elif [[ "${c}" ==  "[" && "${n}" == "[" ]]
            then
                group_delim_stack+=( '[[' )
                (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                command_context=CTX_CONDITION
            elif [[ "${c}" ==  "(" && "${n}" == "(" && "${command_context}" == CTX_COMMAND ]]
            then
                group_delim_stack+=( '((' )
                (( ++offset_index, ++i, cmd_offset[offset_index] = i + 1 ))
                command_context=CTX_ARITHMETIC
            elif [[ "${c}" == '(' && "${command_context}" == CTX_COMMAND ]]
            then
                group_delim_stack+=( '(' )
                (( ++offset_index, cmd_offset[offset_index] = i + 1 ))
            elif [[ "${command_context}" == CTX_COMMAND ]]
            then
                case "${c}" in
                    '|'|';'|'&')
                        group_delim_stack+=( "${c}" )
                        (( ++offset_index, cmd_offset[offset_index] = i + 1 ))
                    ;;
                esac
            elif [[ "${command_context}" == CTX_ARITHMETIC ]]
            then
                case "${c}" in
                    '+'|'-'|'*'|'/'|'('|')'|'%'|'='|'<'|'>'|'&'|'|'|'^'|'!'|'~'|'?'|':'|',')
                        (( cmd_offset[offset_index] = i + 1 )) ;;
                esac
            elif [[ "${c}" == ' ' && "${command_context}" == CTX_CONDITION ]]
            then
                (( cmd_offset[offset_index] = i + 1 ))
            fi
        elif [[ "${command_context}" == CTX_VAR_TYPE2 ]]
        then
            case "${c}" in
                [^a-zA-Z0-9_])
                    unset 'group_delim_stack[-1]'
                    unset "cmd_offset[${offset_index}]"
                    (( --offset_index, --i ))
                    case "${group_delim_stack[-1]}" in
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

    local -i inner_cmd=$(( i - ${cmd_offset[-1]} ))
    command_at_cursor=${cmdline:${cmd_offset[-1]}:inner_cmd}
    command_at_cursor=${command_at_cursor#"${command_at_cursor%%[![:space:]]*}"}
    command_at_cursor_pos=${cmd_offset[-1]}
    command_at_cursor_pos+=$(( inner_cmd - ${#command_at_cursor} )) # hop leading spaces
	local rest=${cmdline:i}
	command_at_cursor+=${rest%%[ ()$/{\"\`\}]*}

    if [[ "${command_context}" == CTX_REGULAR_STR ]]
    then
        command_parent_pos=0
        local -i j=${#group_delim_stack[@]}
        for (( --j; j>0; --j ))
        do
            case "${group_delim_stack[j]}" in
                '$('|'`'|';'|'&'|'|'|'${ '|'${|'|'(')
                    command_parent_pos=${cmd_offset[j]}
                    break
                    ;;
            esac
        done
        (( inner_cmd = command_at_cursor_pos - command_parent_pos ))
        local command_parent=${cmdline:command_parent_pos:inner_cmd}
        command_parent=${command_parent#"${command_parent%%[![:space:]]*}"}
        command_parent_pos+=$(( inner_cmd - ${#command_parent} )) # hop leading spaces
    fi
}

function __get_completions() {
    [[ "${command_context}" == CTX_LITERAL_STR ]] && return

    comp_bashdefault=0 comp_default=0 comp_dirnames=0 comp_filenames=0
    comp_fullquote=0 comp_noquote=0 comp_nosort=0 comp_nospace=0 comp_plusdirs=0

    #shellcheck disable=SC2329
    compopt() {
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

    local IFS=$' \t\n'
    local compfunc COMP_CWORD COMP_LINE COMP_POINT COMP_WORDS COMPREPLY=()
    COMP_LINE="${*}"
    if [[ "${command_context}" == CTX_COMMAND ]]
    then
        COMP_POINT=${#COMP_LINE}
        COMP_WORDS=(${COMP_LINE//\\ /$'\x1f'})
        # To complete commands like 'cd '
        if [[ ${COMP_LINE[*]: -1} == ' ' && ${COMP_LINE[*]: -2} != '\ ' ]]
        then
            COMP_WORDS+=('')
        fi
        (( ${#COMP_WORDS[@]} == 0 )) && COMP_WORDS+=('')
        # COMP_CWORD is supposed to hold the word's index where the cursor is at instead of words' count (bash docs are awful)
        COMP_CWORD=$(( ${#COMP_WORDS[@]} - 1 ))

        if __bcm__comp_load compfunc "${COMP_WORDS[0]}";
        then
            local cmd=${COMP_WORDS[0]} cur=${COMP_WORDS[COMP_CWORD]} prev=""
            (( COMP_CWORD > 1 )) && prev=${COMP_WORDS[COMP_CWORD-1]}
            COMP_WORDS=( "${COMP_WORDS[@]//$'\x1f'/\\ }" )
            ${compfunc} "${cmd}" "${cur}" "${prev}" 2> /dev/null
        elif [[ "${COMP_LINE}" == '' ]]
        then
            COMPREPLY=( "$(compgen -d "${COMP_LINE}")" )
        elif (( ${#COMP_WORDS[@]} == 1 ))
        then
            if [[ ${COMP_LINE} == *\\* ]]
            then
                local -i is_complex_regex=0
                COMP_LINE="${*}"
                if [[ "${COMP_LINE}" =~ \\\\ ]]
                then
                    # escape escapes as compgen -f will unescape them for further processing
                    COMP_LINE="${COMP_LINE//\\/\\\\}"
                    is_complex_regex=1
                else
                    COMP_LINE="${*}"
                    # compgen -c need unescape spaces to work properly, -d does not
                    COMP_LINE="${COMP_LINE//\\ / }"
                fi
                if (( is_complex_regex ))
                then
                    COMPREPLY=( "$(compgen -f -- "${COMP_LINE}")" )
                else
                    #TODO: replace with my own custom compgen -d as it's behavior is inconsistent with escaping
                    # and I don't want to call compgen multiple times and merge the results.
                    COMPREPLY=( "$(compgen -d -c -- "${COMP_LINE}")" )
                fi
            else
                COMPREPLY=( "$(compgen -c -v "${COMP_LINE}")" )
            fi
        else
            COMP_WORDS=( "${COMP_WORDS[@]//[$'\x1f'=]/ }" )
            COMPREPLY=( "$(compgen -f "${COMP_WORDS[-1]}")" )
        fi
    else
        IFS=$'\n'
        case "${command_context}" in
            CTX_REGULAR_STR)
                if [[ "${COMP_LINE}" == "" ]]
                then
                    COMPREPLY=( "$(compgen -d)" )
                elif [[ "${READLINE_LINE:command_parent_pos:1}" == '"' ]]
                then
                    COMPREPLY=( "$(compgen -d -c -- "${COMP_LINE}")" )
                else
                    COMPREPLY=( "$(compgen -f -- "${COMP_LINE}")" )
                fi
                ;;
            CTX_VAR_TYPE*|CTX_ARITHMETIC)
                COMPREPLY=( "$(compgen -v "${COMP_LINE}")" )
                ;;
            CTX_CONDITION)
                COMPREPLY=( "$(compgen -f "${COMP_LINE}")" )
                ;;
        esac
    fi

    mapfile -t complist < <(printf "%s\n" "${COMPREPLY[@]}" | sort -u)
}

function __insert_completion_into_readline() {
    local completion=${complist[complist_index]}
    [[ -z "${completion}" || "${completion}" == '' ]] && return

    local -i i=$((READLINE_POINT-1))
    local -i command_at_cursor_pos_end=$(( command_at_cursor_pos + ${#command_at_cursor} ))

    if [[ "${command_context}" == CTX_REGULAR_STR ]]
    then
        i=command_at_cursor_pos
    fi

    for (( ; i>=command_at_cursor_pos; i-=1 ))
    do
        [[ "${READLINE_LINE:i:1}" == " "  && "${READLINE_LINE:i-1:1}" != '\' ]] && break
        [[ "${READLINE_LINE:i:1}" == "/" && "${command_context}" == CTX_COMMAND ]] && break
        [[ "${READLINE_LINE:i:1}" == "=" && "${completion}" != */* ]] && break
    done

    local completion_prefix=""
    if [[ "${command_context}" == CTX_VAR_TYPE1 && "${READLINE_LINE:command_at_cursor_pos_end:1}" != '}' ]]
    then
        completion+="}"
    elif [[ "${command_context}" != CTX_REGULAR_STR && "${completion: -1}" != ' ' ]]
    then
        # TODO: handle ~ edge cases properly
        # NOTE: for now I'll be treating ~ as $HOME and not escape it
        local -r var_type_regex='\$\{?[a-zA-Z0-9_]+\}?'
        if [[ "${completion}" == */* ]]
        then
            local -i has_trailing_slash=0
            if [[ "${completion: -1}" == '/' ]]
            then
                completion=${completion:0:-1}
                completion_prefix="${completion%/*}/"
                completion=${completion##*/}
                has_trailing_slash=1
            else
                completion_prefix="${completion%/*}/"
                completion=${completion##*/}
            fi
            if [[ ! "${completion}" =~  ^${var_type_regex}$ ]]
            then
                printf -v completion "%q" "${completion}"
                [[ "${completion:0:2}" == '\~' ]] && completion=${completion:1}
            fi
            (( has_trailing_slash )) && completion+='/'
        else
            if [[ "${completion}" =~  ${var_type_regex} ]]
            then
                local -a matches=("${BASH_REMATCH[0]}")
                completion=${completion/"${BASH_REMATCH[0]}"/__bcm__}
                while [[ "${completion}" =~  ${var_type_regex} ]]
                do
                    matches+=("${BASH_REMATCH[0]}")
                    completion=${completion/"${BASH_REMATCH[0]}"/__bcm__}
                done
                printf -v completion "%q" "${completion}"
                while (( ${#matches[@]} ))
                do
                    completion=${completion/__bcm__/"${matches[-1]}"}
                    unset 'matches[-1]'
                    matches=( "${matches[@]}" )
                done
            else
                printf -v completion "%q" "${completion}"
                [[ "${completion:0:2}" == '\~' ]] && completion=${completion:1}
            fi
        fi
    fi

    if [[ "${completion: -1}" == ' ' && "${READLINE_LINE:command_at_cursor_pos_end:1}" == ' ' ]]
    then
        (( ++command_at_cursor_pos_end ))
    fi

    if [[ "${completion: -1}" != '/' && "${command_context}" == CTX_COMMAND ]]
    then
        local expanded_completion
        __bcm__expand_vars_in_path expanded_completion "${completion_prefix}${completion}"
        [[ -d "${expanded_completion}" ]] && completion+='/'
    fi

    READLINE_LINE=${READLINE_LINE:0:i+1}${completion}${READLINE_LINE:command_at_cursor_pos_end}
    (( READLINE_POINT = i + 1 + ${#completion} ))
    is_job_done=1
}

function __input_handling() {
    (( is_job_done )) && return
    local IFS=
    local key key2
    read -r -s -d '' -n 1 key
    # Capture trailing characters (arrow keys/Home/End)
    if [[ "${key}" == $'\e' ]]
    then
        read -r -s -N 2 -t "${BASH_COMP_INPUT_TIMEOUT}" key2
        key+=${key2}
    fi
    case "${key}" in
        $'\e[A') # Move Up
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
            (( complist_index_prev = complist_index ))
            (( complist_index = 0 ))
            (( start_index_prev = end_index_prev = -1 ))
            ;;
        $'\e[F') # End: menu's end
            (( complist_index_prev = complist_index ))
            (( complist_index = complist_size - 1 ))
            (( start_index_prev = end_index_prev = -1 ))
            ;;
        $'\e') # Quit: ESC
            is_job_done=1
            ;;
        $'\x7f'|$'\b') # backspace
            READLINE_LINE=${READLINE_LINE:0:READLINE_POINT-1}${READLINE_LINE:READLINE_POINT}
            is_completion_update_needed=1
            if (( --READLINE_POINT <= 0 ))
            then
                # we deleted the entire command no need for more completions
                is_job_done=1
            fi
            ;;
        [a-zA-Z0-9_/\.-]) # add user input to readline
            READLINE_LINE=${READLINE_LINE:0:READLINE_POINT}${key}${READLINE_LINE:READLINE_POINT}
            (( ++READLINE_POINT, is_completion_update_needed=1 ))
            ;;
        $'\x0a'|$'\x0d'|' ')
            __insert_completion_into_readline
            ;;
    esac
}

function __print_completions() {
    if (( col_width == -1 ))
    then
        col_width=$(printf '%s\n' "${complist[@]}" | wc -L) # Overall faster than looping on large directories
        col_width+=2
    fi
    (( num_cols = COLUMNS / col_width )) || kill -s SIGINT ${BASHPID} # No space to print
    num_rows=$(( complist_size / num_cols ))
    (( (complist_size % num_cols) != 0 )) && num_rows+=1 # Round up
    local -i cols_padding=$(( (COLUMNS % col_width) / num_cols )) # space between cols
    local -i avail_lines=$(( LINES - BOTTOM_PADDING - crow ))

    if (( num_rows > (LINES - BOTTOM_PADDING) ))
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

        if (( is_cursor_repositioned == 0 && crow > 1 ))
        then
            local -i downward_scrolls=$(( crow - 1 ))
            echo -ne "${__RESTORE_CURSOR}"
            echo -ne "\e[${downward_scrolls}S\e[$(( downward_scrolls ))A"
            echo -e "${__SAVE_CURSOR}"
            crow=1
            is_cursor_repositioned=1
        fi
    elif (( start_index_prev == -1 || end_index_prev == -1 ))
    then
        start_index=0
        (( end_index = num_rows * num_cols ))
        (( end_index > complist_size )) && end_index=complist_size
        # if there's no space to print, then we will scroll and reposition
        if (( avail_lines < num_rows && is_cursor_repositioned == 0 ))
        then
            if (( avail_lines > 0 ))
            then
                local -i downward_scrolls=$(( num_rows - avail_lines ))
            else
                local -i downward_scrolls=$(( num_rows + BOTTOM_PADDING ))
            fi
            echo -ne "${__RESTORE_CURSOR}"
            echo -ne "\e[${downward_scrolls}S\e[$(( downward_scrolls ))A"
            echo -e "${__SAVE_CURSOR}"
            crow=$(( crow - downward_scrolls ))
            is_cursor_repositioned=1
        fi
    fi

    local -i ci=0 cend=-1
    if (( start_index <= color_sentinela && color_sentinela < color_sentineli ))
    then
        (( ci = color_sentinela ))
        (( cend = end_index <= color_sentineli ? end_index : color_sentineli ))
        color_sentinela=cend
    elif (( end_index >= color_sentineli && color_sentineli > color_sentinela ))
    then
        (( cend = color_sentineli ))
        (( ci = start_index <= color_sentinela ? color_sentinela : start_index ))
        color_sentineli=ci
    fi

    local file_ext="" expanded_path=""
    local file="" dir_prefix="" dir_prefix_prev=""
    local -i is_dir_prefix=0
    for (( ; ci<cend; ++ci ))
    do
        #TODO: improve directory coloring currently is a performance killer on large directories
        if [[ "${complist[ci]: -1}" != '/' ]]
        then
            if [[ "${complist[ci]}" == */* ]]
            then
                dir_prefix=${complist[ci]%/*}
                file=${complist[ci]##*/}
                if [[ "${dir_prefix}" != "${dir_prefix_prev}" ]]
                then
                    dir_prefix_prev=${dir_prefix}
                    __bcm__expand_vars_in_path expanded_path "${dir_prefix}"
                    [[ -d "${expanded_path}" ]] && is_dir_prefix=1 || is_dir_prefix=0
                fi
                (( is_dir_prefix )) && [[ -d "${expanded_path}/${file}" ]] && complist[ci]+='/'
            else
                [[ -d "${complist[ci]}" ]] && complist[ci]+='/'
            fi
        fi

        if [[ "${complist[ci]: -1}" == '/' ]]
        then
            cl[${ci}]=${__BCM__COLORS_MAP['/']}"%s"$'\e[0m'
        else
            file_ext=${complist[ci]##*[./]}
            file_ext=${file_ext% }
            cl[${ci}]=${__BCM__COLORS_MAP[${file_ext}]}"%s"$'\e[0m'
        fi
    done

    cl[${complist_index_prev}]=${cl[${complist_index_prev}]#$'\e[7m'}
    cl[${complist_index}]=$'\e[7m'"${cl[${complist_index}]}" # Invert selected

    #           \n & CLEAR_LINE
    local -a a1=('' $'\n\e[K')
    local -ir nc=num_cols
    local -i items=$((end_index - start_index)) w=$(( col_width + cols_padding ))
    local -i i=j=start_index c=0 b=1
    local -a buffer=($'\e[K') buffer_params=()

    if (( start_index == start_index_prev && end_index == end_index_prev ))
    then
        (( i = complist_index <= complist_index_prev ? complist_index : complist_index_prev ))
        (( j = complist_index >= complist_index_prev ? complist_index : complist_index_prev ))
        (( items = (j-i)+1, c = i % num_cols, j = i ))
        a1=('' $'\n') buffer=()
        local -i new_lines=$(( (i / num_cols) - (start_index / num_cols) ))
        while (( new_lines-- ))
        do
            printf $'\n'
        done
    fi

    if (( BASH_COMP_OUTPUT_BUFFERING ))
    then
        buffer_params=(-v 'buffer[b++]')
    elif (( start_index != start_index_prev || end_index_prev != end_index_prev ))
    then
        printf $'\e[K'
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

    if (( BASH_COMP_OUTPUT_BUFFERING ))
    then
        local IFS=''
        printf "%s" "${buffer[*]}"
    fi

    if (( num_rows != num_rows_prev ))
    then
        echo -ne "${__CLEAR_SCREEN_TO_BOTTOM}"
        num_rows_prev=num_rows
    fi
}

function bash_complete_menu() {
    local user_prompt="${PS1@P}"
    user_prompt=${user_prompt##*$'\n'}
    echo -ne "${user_prompt}${READLINE_LINE}"$'\e[1G'"${__NOCURSOR}"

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
        echo -ne "${__SHOWCURSOR}"
        return
    fi
    # Create some space if we're at the very bottom
    # scroll down to create space, them move cursor up
    (( crow == LINES )) && printf "\e[1S\e[1A"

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
    local command_at_cursor="" command_context=""
    local -i command_at_cursor_pos=0 command_parent_pos=0
    local -a complist=()
    local IFS=$'\n'
    while (( is_job_done == 0 ))
    do
        if (( is_completion_update_needed ))
        then
            __get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
            __get_completions "${command_at_cursor}"
            complist_size=${#complist[@]}
            [[ ${complist_size} -eq 0 || "${complist[0]}" == "" ]] && break

            (( complist_index = 0, complist_index_prev = 0, col_width = -1 ))
            (( start_index = 0, end_index = 0, start_index_prev = -1, end_index_prev = -1 ))
            # In a single result case, append it to user input and leave
            if (( complist_size == 1 ))
            then
                __insert_completion_into_readline
                break
            fi
            is_completion_update_needed=0
            cl=()
            (( color_sentinela = 0, color_sentineli = complist_size ))
        fi

        echo -e "${__SAVE_CURSOR}${user_prompt}${READLINE_LINE}${__DELETE_CHAR_AHEAD}"
        __print_completions
        __input_handling
        echo -ne "${__RESTORE_CURSOR}"
    done
    echo -ne "${__SHOWCURSOR}${__CLEAR_SCREEN_TO_BOTTOM}"
    trap - SIGINT
}

