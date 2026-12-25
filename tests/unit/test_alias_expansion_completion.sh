#!/usr/bin/env bash

source ../../bash_complete_menu.sh
source ./utils.sh

function test_complete_simple_alias() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -A BASH_ALIASES=([g]='git ' [s]='status ')
    READLINE_LINE='g '
    READLINE_EXPE='g status '
    assert_bash_completions 'g ' 'status ' "${READLINE_EXPE}"

    READLINE_LINE='g s --'
    READLINE_EXPE='g s --branch '
    assert_bash_completions 'g s --' '--branch ' "${READLINE_EXPE}"
}

function test_complete_complex_alias() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([c]='cat ' [c2]='cat "$(' [c3]='cat " ')
    BASH_ALIASES+=([gs]='git status|')
    clean_test_dir
    push_test_dir
    create_test_file 'some file.txt'
    READLINE_LINE='c '
    READLINE_EXPE='c some\ file.txt '
    assert_bash_completions 'c ' 'some file.txt' "${READLINE_EXPE}"

    READLINE_LINE='c "s'
    READLINE_EXPE='c "some file.txt '
    assert_bash_completions 's' 'some file.txt' "${READLINE_EXPE}"

    READLINE_LINE='c2 dat'
    READLINE_EXPE='c2 date '
    assert_bash_completions 'dat' 'date' "${READLINE_EXPE}" "" CTX_COMMAND

    READLINE_LINE='c3 dat'
    READLINE_EXPE='c3 dat'
    assert_bash_completions 'dat' '' "${READLINE_EXPE}" "" CTX_REGULAR_STR

    READLINE_LINE='gs gr'
    READLINE_EXPE='gs grep '
    assert_bash_completions 'gr' 'grep' "${READLINE_EXPE}" "" CTX_COMMAND
    pop_test_dir
}

function test_complete_shrunk_expanded_readline() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([averylonggitalias]='git ')

    READLINE_LINE='averylonggitalias '
    READLINE_EXPE='averylonggitalias status '
    assert_bash_completions 'averylonggitalias ' 'status ' "${READLINE_EXPE}"

    READLINE_LINE='averylonggitalias status --'
    READLINE_EXPE='averylonggitalias status --branch '
    assert_bash_completions 'averylonggitalias status --' '--branch ' "${READLINE_EXPE}"
    #                        1         2         3
    #              0123456789_123456789_123456789_
    READLINE_LINE='echo foo | averylonggitalias --he --short'
    READLINE_EXPE='echo foo | averylonggitalias --help --short'
    assert_bash_completions 'averylonggitalias --he' '--help ' "${READLINE_EXPE}" 33
}

function test_recursive_alias_complete() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([sudo]='sudo ' [gs]='g s ' [g]='gi' [gi]='git ' [s]='st' [st]='sta' [sta]='stat' [stat]='status')
    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='sudo gs --br --short'
    READLINE_EXPE='sudo gs --branch --short'
    assert_bash_completions 'sudo gs --br' '--branch ' "${READLINE_EXPE}" 12
}
