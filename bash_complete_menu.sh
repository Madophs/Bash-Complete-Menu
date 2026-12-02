#!/usr/bin/env bash

__NOCURSOR='\e[?25l'            ## Make cursor invisible
__SHOWCURSOR='\e[?25h'          ## Make cursor visible
__CLEAR_LINE='\e[K'
__CLEAR_2BOTTOM_SCREEN='\e[0J'
__SAVE_CURSOR='\e7'
__RESTORE_CURSOR='\e8'

: "${BASH_COMP_INPUT_TIMEOUT:=0.05}"        # 50ms is enough room to capture special chars on low end PCs
: "${BASH_COMP_OUTPUT_BUFFERING:=1}"        # Buffering prevents flickering and tearing on low-end PCs or certain terminals

declare -g -i BASH_COMP_OUTPUT_BUFFERING
declare -g -i __BASH_COMPLETION_AVAIL=1

# load bash-completion if necessary
if ! declare -F _completion_loader &> /dev/null;
then
    source /usr/share/bash-completion/bash_completion &> /dev/null || {
        __BASH_COMPLETION_AVAIL=0
    }
fi

function __get_cursor_position() {
    local -n crow_ref=${1}
    local -n ccol_ref=${2}

    # Save current terminal settings and set raw mode, no echo
    exec 3<&0 < /dev/tty
    local old_stty="$(stty -g)"
    stty raw -echo min 0

    # Request cursor position (ESC[6n)
    printf "\e[6n" > /dev/tty

    # Read the response from the terminal: ESC[row;columnR
    local -a pos=()
    IFS=';' read -d 'R' -ra pos

    # Restore stty input
    exec 0<&3 3<&-

    # Restore terminal settings
    stty "${old_stty}"

    # Extract row and column, adjusting for 0-based indexing if needed (terminal is 1-based)
    crow_ref=${pos[0]:2} # Strip the leading "ESC["
    ccol_ref=${pos[1]}
}

# TODO: test cases agains '\''
# TODO: test cases for ``
# TODO: implement support $(( )) (( )) ${ cmd;} ${| cmd;} [[ ]]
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

    local IFS=$' \t\n'
    local completion COMP_CWORD COMP_LINE COMP_POINT COMP_WORDS COMPREPLY=()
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

        local first_arg=${COMP_WORDS[0]}
        completion=$(complete -p "${first_arg}" 2>/dev/null | awk '{print $(NF-1)}')

        if [[ -z "${completion}" && ${__BASH_COMPLETION_AVAIL} -ne 0 ]]
        then
            _completion_loader "${first_arg}"
            completion=$(complete -p "${first_arg}" 2>/dev/null | awk '{print $(NF-1)}')
        fi

        if [[ -n "${completion}" && "${completion}" != "_comp_complete_minimal" ]]
        then
            COMP_WORDS=( "${COMP_WORDS[@]//$'\x1f'/\\ }" )
            ${completion} 2> /dev/null
        elif [[ "${COMP_LINE}" == '' ]]
        then
            COMPREPLY=( "$(compgen -d "${COMP_LINE}")" )
        elif (( ${#COMP_WORDS[@]} == 1 ))
        then
            COMP_WORDS=( "${COMP_WORDS[@]//[$'\x1f'=]/ }" )
            COMPREPLY=( "$(compgen -c -v "${COMP_WORDS[*]}")" )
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
                    COMPREPLY=( $(compgen -d) )
                elif [[ "${READLINE_LINE:command_parent_pos:1}" == '"' ]]
                then
                    COMPREPLY=( $(compgen -c "${COMP_LINE}") )
                else
                    COMPREPLY=( $(compgen -f "${COMP_LINE}") )
                fi
                ;;
            CTX_VAR_TYPE*|CTX_ARITHMETIC)
                COMPREPLY=( $(compgen -v "${COMP_LINE}") )
                ;;
            CTX_CONDITION)
                COMPREPLY=( $(compgen -f "${COMP_LINE}") )
                ;;
        esac
    fi

    if [[ "${command_context}" == CTX_REGULAR_STR ]]
    then
        mapfile -t complist < <(printf "%s\n" "${COMPREPLY[@]}" | sort -u)
    else
        # current command is not quoted ∴ escape spaces
        mapfile -t complist < <(printf "%s\n" "${COMPREPLY[@]}" | sort -u | sed 's/\([^\]\) \([^ .]\)/\1\\ \2/g')
    fi
}

function __insert_completion_into_readline() {
    local completion="${complist[${complist_index}]}"
    [[ -z "${completion}" || "${completion}" == '' ]] && return

    local -i i=$((READLINE_POINT-1))
    local -i command_at_cursor_pos_end=$(( command_at_cursor_pos + ${#command_at_cursor} ))

    if [[ "${command_context}" == CTX_REGULAR_STR ]]
    then
        i=command_at_cursor_pos
    fi

    for (( ; i>=command_at_cursor_pos; i-=1 ))
    do
        [[ "${READLINE_LINE:${i}:1}" == " "  && "${READLINE_LINE:$(( i -1 )):1}" != '\' ]] && break
        [[ "${READLINE_LINE:${i}:1}" == "=" ]] && break
    done

    if [[ "${command_context}" == CTX_VAR_TYPE1 && "${READLINE_LINE:${command_at_cursor_pos_end}:1}" != '}' ]]
    then
        completion+="}"
    fi

    if [[ "${completion: -1}" == ' ' && "${READLINE_LINE:command_at_cursor_pos_end:1}" == ' ' ]]
    then
        (( ++command_at_cursor_pos_end ))
    fi
    READLINE_LINE="${READLINE_LINE:0:$((i+1))}${completion}${READLINE_LINE:${command_at_cursor_pos_end}}"
    READLINE_POINT=$(( i + 1 + ${#completion} ))
    is_job_done=1
}

function __input_handling() {
    # Read a single character
    local IFS=
    local key key2
    read -r -s -n 1 key
    # Capture trailing characters (arrow keys/Home/End)
    if [[ "${key}" == $'\e' ]]
    then
        read -r -s -N 2 -t "${BASH_COMP_INPUT_TIMEOUT}" key2
        key+=${key2}
    fi
    case "${key}" in
        $'\e[A') # Move Up
            complist_index=$(( complist_index - num_cols ))
            if (( complist_index < 0 ))
            then
                complist_index+=num_cols
                local -i rem=$(( complist_index % num_cols ))
                complist_index=$(( num_cols * num_rows + rem ))
                while (( complist_index >= complist_size ))
                do
                    complist_index=$(( complist_index - num_cols ))
                done
            fi
            ;;
        $'\e[B') # Move Down: down arrow
            complist_index+=num_cols
            if (( complist_index >= complist_size ))
            then
                complist_index=$(( complist_index % num_cols ))
            fi
            ;;
        $'\e[D'|$'\e[Z') # Move left: <-,left-tab
            complist_index=$(( complist_index - 1 ))
            (( complist_index < 0 )) && complist_index=$(( complist_size - 1 ))
            ;;
        $'\e[C'|$'\t') # Move right: <-,tab
            complist_index=$(( (complist_index + 1) % complist_size ))
            ;;
        $'\e[H') # Home: menu's beginning
            complist_index=0
            ;;
        $'\e[F') # End: menu's end
            complist_index=$(( complist_size - 1))
            ;;
        $'\e') # Quit: ESC
            is_job_done=1
            ;;
        $'\x7f'|$'\b') # backspace
            READLINE_LINE="${READLINE_LINE:0:$((READLINE_POINT-1))}${READLINE_LINE:$((READLINE_POINT))}"
            READLINE_POINT=$(( READLINE_POINT - 1))
            are_completions_updated=0
            if (( READLINE_POINT <= 0 ))
            then
                # we deleted the entire command no need for more completions
                is_job_done=1
            fi
            ;;
        [a-zA-Z0-9_/\.]) # add user input to readline
            READLINE_LINE="${READLINE_LINE:0:${READLINE_POINT}}${key}${READLINE_LINE:${READLINE_POINT}}"
            READLINE_POINT=$(( READLINE_POINT + 1))
            are_completions_updated=0
            ;;
        ""|' ')
            __insert_completion_into_readline
            ;;
    esac
}

function __print_completions() {
    (( num_cols = COLUMNS / col_width ))
    num_rows=$(( complist_size / num_cols ))
    scroll_slice=$(( num_rows / 2 ))
    (( (complist_size % num_cols) != 0 )) && num_rows+=1 # Round up
    local -i cols_padding=$(( (COLUMNS % col_width) / num_cols )) # space between cols
    local -i avail_lines=$(( LINES - BOTTOM_PADDING - crow ))

    end_index=$(( num_rows * num_cols ))
    (( end_index > complist_size )) && end_index=complist_size

    if (( num_rows > (LINES - BOTTOM_PADDING) ))
    then
        local -i scroll_window_size=$(( LINES - BOTTOM_PADDING - 2 ))
        local -i current_row=$(( complist_index / num_cols ))

        # upper/lower item padding
        scroll_slice=$(( scroll_window_size / 2 ))

        local -i row_index=0
        # update row if position is beyond scroll slice (upper bound)
        (( current_row - scroll_slice > 0 )) && row_index=$(( current_row - scroll_slice ))

        end_index=$(( (row_index + scroll_window_size) * num_cols ))
        start_index=$(( row_index * num_cols ))

        # Print all possible items above index in case we're near the list's end (bottom)
        (( end_index > complist_size )) && start_index=$(( (num_rows - scroll_window_size) * num_cols ))
        (( end_index > complist_size )) && end_index=$(( complist_size ))

        if (( is_cursor_repositioned == 0 && crow > 1 ))
        then
            local -i downward_scrolls=$(( crow - 1 ))
            echo -ne "${__RESTORE_CURSOR}"
            echo -ne "\e[${downward_scrolls}S\e[$(( downward_scrolls ))A"
            echo -e "${__SAVE_CURSOR}"
            crow=1
            is_cursor_repositioned=1
        fi
    else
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

    local buffer=$'\e[K' chunk=""
    local -a buffer_cmdline_params=()
    #           \n & CLEAR_LINE,   INVERT           INVERT_CLEAR
    local -a a1=('' $'\n\e[K') a2=('' $'\e[7m') a3=('' $'\e[27m')
    local -ir cpi=complist_index nc=num_cols
    local -i items=$((end_index - start_index)) w=$(( col_width + cols_padding ))
    local -i i=j=start_index c=0

    if (( BASH_COMP_OUTPUT_BUFFERING ))
    then
        buffer_cmdline_params=(-v chunk)
    else
        printf $'\e[K'
    fi

    # Looks heavy but is simple, we know that Bash is slow, printing in small chunks is slow as
    # well. With this approach I tried to solve these main issues: multibyte chars (áéíóú hablo Español)
    # slow Bash's array (double linked lists) and if statement to check for the selected item, all in one go.
    # I designed this algorithm by myself and did a lot benchmark on old PCs and modern ones so far seems
    # the most stable and fast compared to my previous attempts, may not be good looking but works.

    # Print new line,    Location to print (col * width) | Is selected then invert and increment
    #"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"
    while (( items ))
    do
        if (( items > 31 ))
        then
            printf "${buffer_cmdline_params[@]}" \
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
            (( items-=32 ))
        elif (( items > 15 ))
        then
            printf "${buffer_cmdline_params[@]}" \
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
            (( items-=16 ))
        elif (( items > 7 ))
        then
            printf "${buffer_cmdline_params[@]}" \
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
            (( items-=8 ))
        elif (( items > 3 ))
        then
            printf "${buffer_cmdline_params[@]}" \
"${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}" \
                "${complist[j++]}" "${complist[j++]}" "${complist[j++]}" "${complist[j++]}"
            (( items-=4 ))
        elif (( items > 1 ))
        then
            printf "${buffer_cmdline_params[@]}" \
                "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}""${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}"\
                "${complist[j++]}" "${complist[j++]}"
            (( items-=2 ))
        else
            printf "${buffer_cmdline_params[@]}" \
                "${a1[c==nc]}"$'\e'"[$((c=c>=nc?0:c,(w*c++)+1))G${a2[cpi==i]}%s${a3[cpi==i++]}" "${complist[j++]}"
            (( --items ))
        fi
        buffer+=${chunk}
    done

    if (( BASH_COMP_OUTPUT_BUFFERING ))
    then
        printf "%s" "${buffer}"
    fi
}

function __compute_col_width() {
    col_width=0
    for item in "${complist[@]}"
    do
        if (( col_width < (${#item}+2) ))
        then
            col_width=$(( ${#item} + 2 )) # 2 columns for padding
        fi
    done
}

function bash_complete_menu() {
    trap 'trap - SIGINT; is_job_done=1; return' SIGINT

    local -i crow=0 ccol=0
    __get_cursor_position crow ccol

    # Create some space if we're at the very bottom
    # scroll down to create space, them move cursor up
    (( crow == LINES )) && printf "\e[1S\e[1A"

    # Useful margin to manipulate cursor downwards motion (\n or \e[B)
    # as they don't have any affect if bottom lines are already reached
    local -i BOTTOM_PADDING=1
    local user_prompt="${PS1@P}"
    user_prompt=${user_prompt##*$'\n'}

    local -i complist_size=0
    local -i start_index=0 end_index=0
    local -i num_rows=0 num_cols=0 col_width=0
    local -i scroll_slice=0

    # cursor reposition only need once if required
    local -i is_cursor_repositioned=0
    local -i complist_index=0
    local -i is_job_done=0

    local -i are_completions_updated=0
    local command_at_cursor="" command_context=""
    local -i command_at_cursor_pos=0 command_parent_pos=0
    local -a complist=()
    echo -ne "${__NOCURSOR}"
    local IFS=$'\n'
    while (( is_job_done == 0 ))
    do
        if (( ! are_completions_updated ))
        then
            echo -ne "${__CLEAR_LINE}${__CLEAR_2BOTTOM_SCREEN}"

            __get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
            __get_completions "${command_at_cursor}"
            complist_size=${#complist[@]}
            [[ ${complist_size} == 0 || "${complist[*]}" == "''" ]] && break

            # In a single result case, append it to user input and leave
            if (( complist_size == 1 ))
            then
                __insert_completion_into_readline
                break
            fi

            #__compute_col_width
            col_width=$(printf '%s\n' "${complist[@]}" | wc -L)
            col_width+=2
            are_completions_updated=1
        fi

        echo -e "${__SAVE_CURSOR}${user_prompt}${READLINE_LINE}"
        __print_suggestions
        __input_handling
        echo -ne "${__RESTORE_CURSOR}"
    done
    echo -ne "${__SHOWCURSOR}${__CLEAR_LINE}${__CLEAR_2BOTTOM_SCREEN}"
    IFS=$' \t\n'
    trap - SIGINT
}

