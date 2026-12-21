#!/usr/bin/env bash

source ../../bash_complete_menu.sh
source ./utils.sh

function test_cd_completion() {
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir 'test dir'{0..3}
    create_test_dir 'test_dir'{0..3}
    create_test_dir 'test dir0/fotos'
    create_test_dir 'test dir0/videos'

    READLINE_LINE="cd ${TEST_TEMP_DIR}/"
    READLINE_EXPE="cd ${TEST_TEMP_DIR}/test_dir2/"
    assert_bash_completions "cd ${TEST_TEMP_DIR}/" "${TEST_TEMP_DIR}/test_dir2/" "${READLINE_EXPE}"

    READLINE_LINE="cd ${TEST_TEMP_DIR}/"
    READLINE_EXPE="cd ${TEST_TEMP_DIR}/test\\ dir2/"
    assert_bash_completions "cd ${TEST_TEMP_DIR}/" "${TEST_TEMP_DIR}/test dir2/" "${READLINE_EXPE}"

    # Uses __bcm__dirs
    READLINE_LINE="cd \"${TEST_TEMP_DIR}/"
    READLINE_EXPE="cd \"${TEST_TEMP_DIR}/test dir2/"
    assert_bash_completions "${TEST_TEMP_DIR}/" "${TEST_TEMP_DIR}/test dir2/" "${READLINE_EXPE}"

    READLINE_LINE='cd "'
    READLINE_EXPE='cd "test dir2/'
    assert_bash_completions "" "test dir2/" "${READLINE_EXPE}"

    READLINE_LINE='cd "test dir0/'
    READLINE_EXPE='cd "test dir0/videos/'
    assert_bash_completions "test dir0/" "test dir0/videos/" "${READLINE_EXPE}"
    pop_test_dir
}

function test_tilde() {
    guard_interactive_mode || return
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir 'test dir0'
    create_test_dir 'test dir0/~files'
    create_test_file 'test dir0/~files/~trash_file.txt'
    create_test_file '~executable'

    READLINE_LINE='cd ~/'
    READLINE_EXPE='cd ~/.config/'
    assert_bash_completions "cd ~/" "~/.config/" "${READLINE_EXPE}"

    READLINE_LINE='cd ~'
    READLINE_EXPE="cd ~${USER}/"
    assert_bash_completions "cd ~" "~${USER}" "${READLINE_EXPE}"

    READLINE_LINE="cd ~${USER}/"
    READLINE_EXPE="cd ~${USER}/.config/"
    assert_bash_completions "cd ~${USER}/" "~${USER}/.config/" "${READLINE_EXPE}"

    READLINE_LINE='cd ${TEST_TEMP_DIR}/test\ dir0/'
    READLINE_EXPE='cd ${TEST_TEMP_DIR}/test\ dir0/~files/'
    assert_bash_completions 'cd ${TEST_TEMP_DIR}/test\ dir0/' '${TEST_TEMP_DIR}/test dir0/~files/' "${READLINE_EXPE}"

    READLINE_LINE='cat ${TEST_TEMP_DIR}/test\ dir0/~files/'
    READLINE_EXPE='cat ${TEST_TEMP_DIR}/test\ dir0/~files/~trash_file.txt '
    assert_bash_completions 'cat ${TEST_TEMP_DIR}/test\ dir0/~files/' \
                            '${TEST_TEMP_DIR}/test dir0/~files/~trash_file.txt' \
                            "${READLINE_EXPE}"

    # Uses __bcm__dirs
    READLINE_LINE='~/'
    READLINE_EXPE='~/.config/'
    assert_bash_completions '~/' '~/.config/' "${READLINE_EXPE}"

    chmod +x "${TEST_TEMP_DIR}/~executable"
    local HOME_PREV=${HOME}
    HOME=${TEST_TEMP_DIR}
    READLINE_LINE='~/'
    READLINE_EXPE='~/~executable '
    assert_bash_completions '~/' '~/~executable' "${READLINE_EXPE}"
    HOME=${HOME_PREV}
    pop_test_dir
}

function test_cd_dir_backspace_completion() {
    push_test_dir
    clean_test_dir
    create_test_dir 'mega'{0..2}
    create_test_dir 'mga'{0..2}
    local -i is_job_done=0
    local command_at_cursor="" command_context=""
    local READLINE_LINE='cd me'
    local -i READLINE_POINT=${4:-${#READLINE_LINE}}
    local -a complist=()
    __bcm__get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
    __bcm__get_completions
    fwktest_assert_string_equals "${complist[*]}" "mega0/ mega1/ mega2/"
    # Deleting the last character yields "cd m"
    __bcm__handle_input <<< $'\x7f' # backspace
    __bcm__get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
    __bcm__get_completions
    fwktest_assert_string_equals "${READLINE_LINE}" "cd m"
    fwktest_assert_string_equals "${complist[*]}" "mega0/ mega1/ mega2/ mga0/ mga1/ mga2/"
    pop_test_dir
}

function test_cd_dir_backspace_in_the_middle_completion() {
    push_test_dir
    clean_test_dir
    create_test_dir 'mega'{0..2}
    create_test_dir 'mga'{0..2}
    local -i is_job_done=0
    local command_at_cursor="" command_context=""
    local READLINE_LINE='cd meg'
    local -i READLINE_POINT=5 # Cursor at «cd me|g»
    local -a complist=()
    __bcm__get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
    __bcm__get_completions
    fwktest_assert_string_equals "${complist[*]}" "mega0/ mega1/ mega2/"
    # Deleting "e" yields "cd mg" ∴ filtering out mega* directories
    __bcm__handle_input <<< $'\x7f' # backspace
    __bcm__get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
    __bcm__get_completions
    fwktest_assert_string_equals "${READLINE_LINE}" "cd mg"
    fwktest_assert_string_equals "${complist[*]}" "mga0/ mga1/ mga2/"
    pop_test_dir
}

function test_single_command_completion() {
    local READLINE_LINE="" READLINE_EXPE=""
    READLINE_LINE='gr'
    READLINE_EXPE='grep '
    assert_bash_completions 'gr' 'grep' "${READLINE_EXPE}"

    READLINE_LINE='  comp'
    READLINE_EXPE='  compgen '
    assert_bash_completions 'comp' 'compgen' "${READLINE_EXPE}"
}

function test_single_command_completion_with_params() {
    local READLINE_LINE="" READLINE_EXPE=""
    create_test_file "file.txt" "grep.txt"
    push_test_dir

    READLINE_LINE='git sta'
    READLINE_EXPE='git status '
    assert_bash_completions 'git sta' 'status ' "${READLINE_EXPE}"

    READLINE_LINE="grep 'pattern' -- "
    READLINE_EXPE="grep 'pattern' -- grep.txt "
    assert_bash_completions "grep 'pattern' -- " "grep.txt" "${READLINE_EXPE}"

    READLINE_LINE="[ -d file.t"
    READLINE_EXPE="[ -d file.txt "
    assert_bash_completions "[ -d file.t" "file.txt" "${READLINE_EXPE}" '' CTX_COMMAND

    pop_test_dir
}

function test_complete_varname() {
    local READLINE_LINE="" READLINE_EXPE=""
    READLINE_LINE='echo $BASH_VER'
    READLINE_EXPE='echo $BASH_VERSION'
    assert_bash_completions 'BASH_VER' 'BASH_VERSION' "${READLINE_EXPE}"

    READLINE_LINE='echo ${BASH_VER'
    READLINE_EXPE='echo ${BASH_VERSINFO}'
    assert_bash_completions 'BASH_VER' 'BASH_VERSINFO' "${READLINE_EXPE}"

    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='sed "s/bash/${BASH_VER}'
    READLINE_EXPE='sed "s/bash/${BASH_VERSION}'
    assert_bash_completions 'BASH_VER' 'BASH_VERSION' "${READLINE_EXPE}" 21

    READLINE_LINE='sed "s/bash/$BASH_VER'
    READLINE_EXPE='sed "s/bash/$BASH_VERSION'
    assert_bash_completions 'BASH_VER' 'BASH_VERSION' "${READLINE_EXPE}"
}

# Uses __bcm__files
function test_dir_completion() {
    guard_interactive_mode || return
    local READLINE_LINE="" READLINE_EXPE=""
    clean_test_dir
    create_test_dir "dir to file"
    create_test_dir "dir to file/another dir folder/and another one why not"
    create_test_dir "dir to file/another dir2 folder/and another one why not"
    create_test_file "dir to file2"
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='/'
    READLINE_EXPE='/etc/'
    assert_bash_completions '/' '/etc/' "${READLINE_EXPE}"

    READLINE_LINE='${TEST_TEMP_DIR}/dir\'
    READLINE_EXPE='${TEST_TEMP_DIR}/dir\'
    assert_bash_completions '${TEST_TEMP_DIR}/dir\' '' "${READLINE_EXPE}"

    READLINE_LINE='${TEST_TEMP_DIR}/dir\ '
    READLINE_EXPE='${TEST_TEMP_DIR}/dir\ to\ file/'
    assert_bash_completions '${TEST_TEMP_DIR}/dir\ ' '${TEST_TEMP_DIR}/dir to file/' "${READLINE_EXPE}"

    READLINE_LINE='${TEST_TEMP_DIR}/dir\ to\ file/another\ d/and\ another\ one\ why\ not'
    READLINE_EXPE='${TEST_TEMP_DIR}/dir\ to\ file/another\ dir2\ folder/and\ another\ one\ why\ not'
    assert_bash_completions '${TEST_TEMP_DIR}/dir\ to\ file/another\ d' \
                            '${TEST_TEMP_DIR}/dir to file/another dir2 folder/' \
                            "${READLINE_EXPE}" 40
}

# Uses __bcm__dirs
function test_quoted_dir_completion() {
    guard_interactive_mode || return
    local READLINE_LINE="" READLINE_EXPE=""
    clean_test_dir
    create_test_dir "dir to file"
    create_test_dir "dir to file/another dir folder/and another one why not"
    create_test_dir "dir to file/another dir2 folder/and another one why not"
    create_test_file "dir to file2"
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='"/'
    READLINE_EXPE='"/etc/'
    assert_bash_completions '/' '/etc/' "${READLINE_EXPE}"

    READLINE_LINE='"${TEST_TEMP_DIR}/dir'
    READLINE_EXPE='"${TEST_TEMP_DIR}/dir to file/'
    assert_bash_completions '${TEST_TEMP_DIR}/dir' '${TEST_TEMP_DIR}/dir to file/' "${READLINE_EXPE}"

    READLINE_LINE='"${TEST_TEMP_DIR}/dir '
    READLINE_EXPE='"${TEST_TEMP_DIR}/dir to file/'
    assert_bash_completions '${TEST_TEMP_DIR}/dir ' '${TEST_TEMP_DIR}/dir to file/' "${READLINE_EXPE}"

    READLINE_LINE='"${TEST_TEMP_DIR}/dir to file/another d/and another one why not"'
    READLINE_EXPE='"${TEST_TEMP_DIR}/dir to file/another dir2 folder/and another one why not"'
    assert_bash_completions '${TEST_TEMP_DIR}/dir to file/another d' \
                            '${TEST_TEMP_DIR}/dir to file/another dir2 folder/' \
                            "${READLINE_EXPE}" 38
}

# Uses __bcm__dirs
function test_executable_file_completion() {
    guard_interactive_mode || return
    local READLINE_LINE="" READLINE_EXPE=""
    clean_test_dir
    create_test_dir "dir to file"
    create_test_file "dir to file/test.sh"
    chmod +x "${TEST_TEMP_DIR}/dir to file/test.sh"
    echo '#!/usr/bin/env bash' > "${TEST_TEMP_DIR}/dir to file/test.sh"
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='${TEST_TEMP_DIR}/dir\ to\ file/'
    READLINE_EXPE='${TEST_TEMP_DIR}/dir\ to\ file/test.sh '
    assert_bash_completions '${TEST_TEMP_DIR}/dir\ to\ file/' '${TEST_TEMP_DIR}/dir to file/test.sh' "${READLINE_EXPE}"

    READLINE_LINE='"${TEST_TEMP_DIR}/dir to file/'
    READLINE_EXPE='"${TEST_TEMP_DIR}/dir to file/test.sh '
    assert_bash_completions '${TEST_TEMP_DIR}/dir to file/' '${TEST_TEMP_DIR}/dir to file/test.sh' "${READLINE_EXPE}"
}

function test_command_after_pipe() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='date | hist'
    READLINE_EXPE='date | history '
    assert_bash_completions 'hist' 'history' "${READLINE_EXPE}"

    READLINE_LINE='git status | $(cat /etc/group | le)'
    READLINE_EXPE='git status | $(cat /etc/group | less )'
    assert_bash_completions 'le' 'less' "${READLINE_EXPE}" 34
}

function test_command_substitution_bash_5.3() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='current_date=${ d'
    READLINE_EXPE='current_date=${ date '
    assert_bash_completions 'd' 'date' "${READLINE_EXPE}"

    READLINE_LINE='current_date=${ date | gre ; }'
    READLINE_EXPE='current_date=${ date | grep ; }'
    assert_bash_completions 'gre' 'grep' "${READLINE_EXPE}" 26

    READLINE_LINE='current_date=${ grep "pattern"  ; }'
    READLINE_EXPE='current_date=${ grep "pattern" test_completions.sh ; }'
    assert_bash_completions 'grep "pattern" ' 'test_completions.sh' "${READLINE_EXPE}" 31

    READLINE_LINE='current_date=${| d ; REPLY=hoy; }'
    READLINE_EXPE='current_date=${| date ; REPLY=hoy; }'
    assert_bash_completions 'd' 'date' "${READLINE_EXPE}" 18

    READLINE_LINE='current_date=${|d ; REPLY=hoy; }'
    READLINE_EXPE='current_date=${|date ; REPLY=hoy; }'
    assert_bash_completions 'd' 'date' "${READLINE_EXPE}" 17
}

function test_subshell_command() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789

    READLINE_LINE='(current_date=${ grep "pattern"  ; })'
    READLINE_EXPE='(current_date=${ grep "pattern" test_completions.sh ; })'
    assert_bash_completions 'grep "pattern" ' 'test_completions.sh' "${READLINE_EXPE}" 32
}

function test_complete_in_command_substitution() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='echo "$(git sta)" | grep commit'
    READLINE_EXPE='echo "$(git status )" | grep commit'
    assert_bash_completions 'git sta' 'status ' "${READLINE_EXPE}" 13

    READLINE_LINE='RES="$(date | grep -F "$(ec $format)'
    READLINE_EXPE='RES="$(date | grep -F "$(echo $format)'
    assert_bash_completions 'ec' 'echo' "${READLINE_EXPE}" 26

    READLINE_LINE='RES=`date | grep -F "$(ec $format)'
    READLINE_EXPE='RES=`date | grep -F "$(echo $format)'
    assert_bash_completions 'ec' 'echo' "${READLINE_EXPE}" 24

    READLINE_LINE='RES="$(date | grep -F "$(echo $format | cat < <(echo "$(git status --bran'
    READLINE_EXPE='RES="$(date | grep -F "$(echo $format | cat < <(echo "$(git status --branch '
    assert_bash_completions 'git status --bran' '--branch ' "${READLINE_EXPE}"
}

function test_arithmetic_expressions() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    local -i num1=3 numeric_val=10 MAX_VALUE=99
    READLINE_LINE='echo $(('
    READLINE_EXPE='echo $((num1 '
    assert_bash_completions '' 'num1' "${READLINE_EXPE}" 8 CTX_ARITHMETIC

    READLINE_LINE='echo $((num1+'
    READLINE_EXPE='echo $((num1+MAX_VALUE '
    assert_bash_completions '' 'MAX_VALUE' "${READLINE_EXPE}"

    READLINE_LINE='echo $((num1+((val)/num))'
    READLINE_EXPE='echo $((num1+((val)/numeric_val ))'
    assert_bash_completions 'num' 'numeric_val' "${READLINE_EXPE}" 23

    READLINE_LINE='echo "$(( num1 | ))"'
    READLINE_EXPE='echo "$(( num1 | numeric_val ))"'
    assert_bash_completions '' 'numeric_val' "${READLINE_EXPE}" 17 CTX_ARITHMETIC

    READLINE_LINE='(( num1++, ++ ))'
    READLINE_EXPE='(( num1++, ++numeric_val ))'
    assert_bash_completions '' 'numeric_val' "${READLINE_EXPE}" 13 CTX_ARITHMETIC

    READLINE_LINE='if (( num >=  ))'
    READLINE_EXPE='if (( num >= MAX_VALUE ))'
    assert_bash_completions '' 'MAX_VALUE' "${READLINE_EXPE}" 13 CTX_ARITHMETIC
}

# Note: bug or feature, I don't care is nice get autocompletion inside quoted [[ ]]
function test_condition_expressions() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    create_test_file "condition"{1..3}.txt
    local -i BASH_MIN_VERSION=5
    push_test_dir

    READLINE_LINE='[[ -d '
    READLINE_EXPE='[[ -d condition3.txt '
    assert_bash_completions '' 'condition3.txt' "${READLINE_EXPE}" '' CTX_CONDITION

    READLINE_LINE='"[[ -d  ]]"'
    READLINE_EXPE='"[[ -d condition2.txt ]]"'
    assert_bash_completions '' 'condition2.txt' "${READLINE_EXPE}" 7 CTX_CONDITION

    READLINE_LINE='"[[ $BAS -le "${BASH_VERSINFO} ]]"'
    READLINE_EXPE='"[[ $BASH_MIN_VERSION -le "${BASH_VERSINFO} ]]"'
    assert_bash_completions 'BAS' 'BASH_MIN_VERSION' "${READLINE_EXPE}" 8 CTX_VAR_TYPE2

    READLINE_LINE='"[[ $BASH_MIN_VERSION -le "${BASH_VERS" ]]"'
    READLINE_EXPE='"[[ $BASH_MIN_VERSION -le "${BASH_VERSINFO}" ]]"'
    assert_bash_completions 'BASH_VERS' 'BASH_VERSINFO' "${READLINE_EXPE}" 38 CTX_VAR_TYPE1

    READLINE_LINE='"[[ $BASH_MIN_VERSION -le "${BASH_VERSINFO}" && (-d ) ]]"'
    READLINE_EXPE='"[[ $BASH_MIN_VERSION -le "${BASH_VERSINFO}" && (-d condition1.txt ) ]]"'
    assert_bash_completions '' 'condition1.txt' "${READLINE_EXPE}" 52 CTX_CONDITION

    pop_test_dir
}

function test_complete_in_process_substitution() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='cat < <(git l origin) | sed "s/a/f/g"'
    READLINE_EXPE='cat < <(git log origin) | sed "s/a/f/g"'
    assert_bash_completions 'git l' 'log ' "${READLINE_EXPE}" 12

    READLINE_LINE='cat <(git l origin; history) | sed "s/a/f/g"'
    READLINE_EXPE='cat <(git log origin; history) | sed "s/a/f/g"'
    assert_bash_completions 'git l' 'log ' "${READLINE_EXPE}" 10

    READLINE_LINE='cat <(git l origin; hi) | sed "s/a/f/g"'
    READLINE_EXPE='cat <(git l origin; history ) | sed "s/a/f/g"'
    assert_bash_completions 'hi' 'history' "${READLINE_EXPE}" 20
}

function test_redirect_input_output_substitution() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='cat some_file > /etc/pass'
    READLINE_EXPE='cat some_file > /etc/passwd '
    assert_bash_completions 'cat some_file > /etc/pass' '/etc/passwd' "${READLINE_EXPE}"

    READLINE_LINE='cat $( echo "$some_file" ) >> /etc/pass'
    READLINE_EXPE='cat $( echo "$some_file" ) >> /etc/passwd '
    assert_bash_completions 'cat $( echo "$some_file" ) >> /etc/pass' '/etc/passwd' "${READLINE_EXPE}"

    _number=10
    READLINE_LINE='bc <<< "5 * $_numb'
    READLINE_EXPE='bc <<< "5 * $_number'
    assert_bash_completions '_numb' '_number' "${READLINE_EXPE}"

    READLINE_LINE='bc <<< "$(hist'
    READLINE_EXPE='bc <<< "$(history '
    assert_bash_completions 'hist' 'history' "${READLINE_EXPE}"
}

function test_logical_cmd_operators() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='git status || ech $error_msg'
    READLINE_EXPE='git status || echo $error_msg'
    assert_bash_completions 'ech' 'echo' "${READLINE_EXPE}" 15

    READLINE_LINE='ls .git && git st'
    READLINE_EXPE='ls .git && git status '
    assert_bash_completions 'git st' 'status ' "${READLINE_EXPE}"
}

function test_single_quotes() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE="echo 'some | git st"
    READLINE_EXPE="echo 'some | git st"
    assert_bash_completions "some | git" '' "${READLINE_EXPE}" 15

    READLINE_LINE="echo 'some | git st"
    READLINE_EXPE="echo 'some | git st"
    assert_bash_completions "some | git st" '' "${READLINE_EXPE}"

    READLINE_LINE="echo '\$(git stat"
    READLINE_EXPE="echo '\$(git stat"
    assert_bash_completions "\$(git stat" '' "${READLINE_EXPE}"
}

function test_double_quotes() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE="echo \"some | git st"
    READLINE_EXPE="echo \"some | git st"
    assert_bash_completions "some | git" '' "${READLINE_EXPE}" 15

    READLINE_LINE="echo \"some | git st"
    READLINE_EXPE="echo \"some | git st"
    assert_bash_completions "some | git st" '' "${READLINE_EXPE}"

    READLINE_LINE='echo "$(git stat'
    READLINE_EXPE='echo "$(git status '
    assert_bash_completions "git stat" 'status ' "${READLINE_EXPE}"

    READLINE_LINE='echo "hello (world) $BASH_VER'
    READLINE_EXPE='echo "hello (world) $BASH_VERSION'
    assert_bash_completions 'BASH_VER' 'BASH_VERSION' "${READLINE_EXPE}"

    READLINE_LINE='echo "hello (c'
    READLINE_EXPE='echo "hello (c'
    assert_bash_completions 'hello (c' '' "${READLINE_EXPE}"

    READLINE_LINE='echo "bash --version \"${BASH'
    READLINE_EXPE='echo "bash --version \"${BASH_VERSION}'
    assert_bash_completions 'BASH' 'BASH_VERSION' "${READLINE_EXPE}" 28

    READLINE_LINE='echo "bash --version \"'
    READLINE_EXPE='echo "bash --version \"'
    assert_bash_completions 'bash --version \"' '' "${READLINE_EXPE}" 23 CTX_REGULAR_STR

    READLINE_LINE='echo "bash --version "'
    READLINE_EXPE='echo "bash --version "'
    assert_bash_completions 'echo "bash --version "' '' "${READLINE_EXPE}" 22 CTX_COMMAND

    READLINE_LINE="echo \"'\${BASH_V"
    READLINE_EXPE="echo \"'\${BASH_VERSION}"
    assert_bash_completions "BASH_V" 'BASH_VERSION' "${READLINE_EXPE}" 15 CTX_VAR_TYPE1
}

# @brief from my perspective ansi_c_string completion should behave "similar" to regular_string
function test_ansi_c_quotes() {
    local READLINE_LINE="" READLINE_EXPE=""
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE="echo \$'it\\'s still inside"
    READLINE_EXPE="echo \$'it\\'s still inside"
    assert_bash_completions "it\\'s still inside" '' "${READLINE_EXPE}" 23 CTX_ANSI_C_STR

    READLINE_LINE="echo \$'foo\\\\'"
    READLINE_EXPE="echo \$'foo\\\\'"
    assert_bash_completions "echo \$'foo\\\\'" '' "${READLINE_EXPE}" 13 CTX_COMMAND

    READLINE_LINE="echo \$'\$BASH_VER"
    READLINE_EXPE="echo \$'\$BASH_VERSION"
    assert_bash_completions "BASH_VER" 'BASH_VERSION' "${READLINE_EXPE}" 16 CTX_VAR_TYPE2

    READLINE_LINE="echo \$'\$(git stat"
    READLINE_EXPE="echo \$'\$(git status "
    assert_bash_completions "git stat" 'status ' "${READLINE_EXPE}" 17 CTX_COMMAND
}

function test_opt_param_assignment() {
    guard_interactive_mode || return
    push_test_dir
    local READLINE_LINE="" READLINE_EXPE=""
    create_test_file "input.txt" "output.txt" "extra.txt"
    create_test_dir "spaced dir file/even deeper dir"
    create_test_file "spaced dir file/disk.txt"
    create_test_file "spaced dir file/even deeper dir/here is the file.txt"
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='dd if='
    READLINE_EXPE='dd if=input.txt '
    assert_bash_completions "dd if=" 'input.txt' "${READLINE_EXPE}"

    READLINE_LINE='dd if=input.txt of='
    READLINE_EXPE='dd if=input.txt of=output.txt '
    assert_bash_completions 'dd if=input.txt of=' 'output.txt' "${READLINE_EXPE}"

    READLINE_LINE='dd if=${TEST_T} of='
    READLINE_EXPE='dd if=${TEST_TEMP_DIR} of='
    assert_bash_completions 'TEST_T' 'TEST_TEMP_DIR' "${READLINE_EXPE}" 13

    READLINE_LINE='dd if=${TEST_TEMP_DIR}/ of='
    READLINE_EXPE='dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/ of='
    assert_bash_completions 'dd if=${TEST_TEMP_DIR}/' '${TEST_TEMP_DIR}/spaced dir file/' "${READLINE_EXPE}" 23

    READLINE_LINE='dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/ of='
    READLINE_EXPE='dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/disk.txt of='
    assert_bash_completions 'dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/' \
                            '${TEST_TEMP_DIR}/spaced dir file/disk.txt' "${READLINE_EXPE}" 41

    READLINE_LINE='dd if="${TEST_TEMP_D'
    READLINE_EXPE='dd if="${TEST_TEMP_DIR}'
    assert_bash_completions 'TEST_TEMP_D' 'TEST_TEMP_DIR' "${READLINE_EXPE}" 19

    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    # Uses __bcm__files
    READLINE_LINE='dd if="${TEST_TEMP_DIR}/ of='
    READLINE_EXPE='dd if="${TEST_TEMP_DIR}/spaced dir file/ of='
    assert_bash_completions '${TEST_TEMP_DIR}/' \
                            '${TEST_TEMP_DIR}/spaced dir file/' "${READLINE_EXPE}" 24

    READLINE_LINE='dd if="${TEST_TEMP_DIR}/spaced dir file/d" of='
    READLINE_EXPE='dd if="${TEST_TEMP_DIR}/spaced dir file/disk.txt " of='
    assert_bash_completions '${TEST_TEMP_DIR}/spaced dir file/d' \
                            '${TEST_TEMP_DIR}/spaced dir file/disk.txt' "${READLINE_EXPE}" 41

    READLINE_LINE='dd if="${TEST_TEMP_DIR}/spaced dir file/even deeper dir/" of=output.txt'
    READLINE_EXPE='dd if="${TEST_TEMP_DIR}/spaced dir file/even deeper dir/here is the file.txt " of=output.txt'
    assert_bash_completions '${TEST_TEMP_DIR}/spaced dir file/even deeper dir/' \
                            '${TEST_TEMP_DIR}/spaced dir file/even deeper dir/here is the file.txt'\
                            "${READLINE_EXPE}" 56

    READLINE_LINE='dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/even\ deeper\ dir/ of=output.txt'
    READLINE_EXPE='dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/even\ deeper\ dir/here\ is\ the\ file.txt of=output.txt'
    assert_bash_completions 'dd if=${TEST_TEMP_DIR}/spaced\ dir\ file/even\ deeper\ dir/' \
                            '${TEST_TEMP_DIR}/spaced dir file/even deeper dir/here is the file.txt' \
                            "${READLINE_EXPE}" 59

    pop_test_dir
}

#TODO: implement file/directories completions with regular linux commands (cat/cd/grep)
function test_nasty_names() {
    guard_interactive_mode || return
    push_test_dir
    clean_test_dir
    create_test_dir  'wh[e]r3? is \\the$!/<int>maín(args, name="jehú"){}'
    create_test_file 'wh[e]r3? is \\the$!/<int>maín(args, name="jehú"){}/it'\''_a_file&|;` (v2)*.7z'
    create_test_file ' is space.txt'

    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    # Uses __bcm__files
    READLINE_LINE='cat ${TEST_TEMP_DIR}/'
    READLINE_EXPE='cat ${TEST_TEMP_DIR}/\ is\ space.txt '
    assert_bash_completions 'cat ${TEST_TEMP_DIR}/' '${TEST_TEMP_DIR}/ is space.txt' "${READLINE_EXPE}"

    READLINE_LINE='./'
    READLINE_EXPE="./wh\[e\]r3\?\ is\ \\\\\\\\the\\$\!/"
    assert_bash_completions './' './wh[e]r3? is \\the$!/' "${READLINE_EXPE}"

    READLINE_LINE='./wh\[e\]r3\?\ is\ \\\\the\$\!/'
    READLINE_EXPE='./wh\[e\]r3\?\ is\ \\\\the\$\!/\<int\>maín\(args\,\ name=\"jehú\"\)\{\}/'
    assert_bash_completions './wh\[e\]r3\?\ is\ \\\\the\$\!/' \
        './wh[e]r3? is \\the$!/<int>maín(args, name="jehú"){}/' \
        "${READLINE_EXPE}"

    READLINE_LINE='cat wh\[e\]r3\?\ is\ \\\\the\$\!/\<int\>maín\(args\,\ name=\"jehú\"\)\{\}/'
    READLINE_EXPE='cat wh\[e\]r3\?\ is\ \\\\the\$\!/\<int\>maín\(args\,\ name=\"jehú\"\)\{\}/it\'"'"'_a_file\&\|\;\`\ \(v2\)\*.7z '
    assert_bash_completions 'cat wh\[e\]r3\?\ is\ \\\\the\$\!/\<int\>maín\(args\,\ name=\"jehú\"\)\{\}/' \
        'wh[e]r3? is \\the$!/<int>maín(args, name="jehú"){}/it'\''_a_file&|;` (v2)*.7z' \
        "${READLINE_EXPE}"
    pop_test_dir
}

function test_cd_completion_with_varname() {
    guard_interactive_mode || return
    clean_test_dir
    create_test_dir 'test_dir'{0..3}

    local READLINE_LINE="" READLINE_EXPE=""
    READLINE_LINE='cd $TEST_TEMP_DIR/'
    READLINE_EXPE='cd $TEST_TEMP_DIR/test_dir1/'
    assert_bash_completions 'cd $TEST_TEMP_DIR/' '$TEST_TEMP_DIR/test_dir1/' "${READLINE_EXPE}"

    READLINE_LINE='cd ${TEST_TEMP_DIR}/'
    READLINE_EXPE='cd ${TEST_TEMP_DIR}/test_dir1/'
    assert_bash_completions 'cd ${TEST_TEMP_DIR}/' '${TEST_TEMP_DIR}/test_dir1/' "${READLINE_EXPE}"
}

function test_command_share_prefix_with_completion() {
    guard_interactive_mode || return
    clean_test_dir
    create_test_file "caty.txt"
    push_test_dir

    local READLINE_LINE="" READLINE_EXPE=""
    READLINE_LINE='cat '
    READLINE_EXPE='cat caty.txt '
    assert_bash_completions 'cat ' 'caty.txt' "${READLINE_EXPE}"
    pop_test_dir
}

