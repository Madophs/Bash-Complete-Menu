#!/usr/bin/bash

[[ -v __bcm__utils_header ]] && return

declare -gri __bcm__utils_header=1
declare -gi BCM_AUTOSPACE=1

TEST_TEMP_DIR="/tmp/test_menu_complete"

declare -gri __bcm__in_bash_complete_menu=1

mkdir -p "${TEST_TEMP_DIR}"

function clean_test_dir() {
    rm -rf "${TEST_TEMP_DIR:?}"/*
}

function push_test_dir() {
    pushd "${TEST_TEMP_DIR}" &> /dev/null
}

function pop_test_dir() {
    popd &> /dev/null
}

function create_test_file() {
    while (( $# > 0 ))
    do
        touch "${TEST_TEMP_DIR}/${1}"
        shift
    done
}

function create_test_dir() {
    while (( $# > 0 ))
    do
        mkdir -p "${TEST_TEMP_DIR}/${1}"
        shift
    done
}

function get_array_item_index() {
    local -n arr_ptr=${1}
    local -n arr_index_ptr=${2}
    local item_value="${3}"
    local -i i=0

    for (( ; i<${#arr_ptr[@]}; i+=1 ))
    do
        [[ "${item_value}" == "${arr_ptr[${i}]}" ]] && break
    done

    (( i >= ${#arr_ptr[@]} )) && arr_index_ptr=0 || arr_index_ptr=i
}

function assert_bash_completions() {
    local expected_command_at_cursor="${1}"
    local expected_value_in_completions="${2}"
    local expected_readline_completion="${3}"
    local -i READLINE_POINT=${4:-${#READLINE_LINE}}
    local expected_command_context="${5}"
    local expected_completions="${6}" # array reference
    local command_at_cursor="" command_context=""
    local -i comp_bashdefault=0 comp_default=0 comp_dirnames=0 comp_filenames=0
    local -i comp_fullquote=0 comp_noquote=0 comp_nosort=0 comp_nospace=0 comp_plusdirs=0
    local -i command_at_cursor_start=0 command_parent_pos=0
    local -a complist=()
    local -i complist_index=0

    __get_command_at_cursor "${READLINE_LINE}" ${READLINE_POINT}
    __get_completions "${command_at_cursor}"
    if [[ -n "${expected_completions}" ]]
    then
        fwktest_assert_array_same complist "${expected_completions}"
    fi
    fwktest_assert_string_equals "${command_at_cursor}" "${expected_command_at_cursor}"
    if [[ "${expected_value_in_completions}" != '' ]]
    then
        fwktest_assert_array_contains complist "${expected_value_in_completions}"
        get_array_item_index complist complist_index "${expected_value_in_completions}"
    fi
    if [[ "${expected_command_context}" != "" ]]
    then
        fwktest_assert_string_equals "${command_context}" "${expected_command_context}"
    fi
    if [[ "${expected_value_in_completions}" != '' ]]
    then
        __insert_completion_into_readline
    fi
    fwktest_assert_string_equals "${READLINE_LINE}" "${expected_readline_completion}"
}

function guard_interactive_mode() {
    case $- in
        *i*) ;;
        *)
            echo -e "${__BLUE}[${__YELLOW}WARNING${__BLK}${__BLUE}]${__CYAN} ${FUNCNAME[1]}${__BLK}:skipping interactive test cases! Please run: bash -i ./run_tests.sh"
            return 1
            ;;
    esac
}
