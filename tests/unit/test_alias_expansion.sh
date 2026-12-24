#!/usr/bin/env bash

source ../../bash_complete_menu.sh

function test_simple_alias() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=([g]='git')
    READLINE_LINE='g '
    READLINE_EXPE='git '
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_ignore_non_commands() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=([g]='git')
    READLINE_LINE=' " " g | g '
    READLINE_EXPE=' " " g | git '
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_do_not_expand_alias_touching_the_cursor() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([g]='git' [sh]='show ')
    READLINE_LINE='g'
    READLINE_EXPE='g'
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"

    BASH_ALIASES+=([g]='git ' [sh]='show ')
    READLINE_LINE='g sh'
    READLINE_EXPE='git  sh'
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_do_not_expand_alias_ending_with_non_command_separator() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([g]='git' [sh]='show ')
    READLINE_LINE='g sh'
    READLINE_EXPE='git sh'
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_non_nested_aliases() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([g]='git ' [sh]='show ' [m]='main' [op]='--pretty=' [st]='status')
    BASH_ALIASES+=([gp]='git |' [ge]='grep ' [e]='echo "' [p]='-- "h"')

    #                        1         2         3         4         5         6         7         8         9
    #              0123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789_123456789
    READLINE_LINE='g sh m op | g st '
    READLINE_EXPE='git  show  main op | git  status '
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"

    READLINE_LINE='g sh m op | gp ge '
    READLINE_EXPE='git  show  main op | git | grep  '
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"

    READLINE_LINE='e hello" | ge p '
    READLINE_EXPE='echo " hello" | grep  -- "h" '
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_nested_aliases() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([Git]='g s m p ge' [g]='gi' [gi]='git ' [s]='sh'  [sh]='show ' [m]='main ' [p]='|'  [ge]='grep')
    READLINE_LINE='Git '
    READLINE_EXPE="git  show  main  | grep "
    __bcm__expand_readline_aliases READLINE_LINE alias_range "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_nested_trailing_space_propagation() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([my_sudo]='sudo ' [root_do]='my_sudo' [up]='apt update')
    READLINE_LINE='root_do up '
    READLINE_EXPE='sudo  apt update '
    __bcm__expand_readline_aliases READLINE_LINE alias_range "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_alias_passed_quote() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([a]='echo "' [g]='git ' [st]='status')
    READLINE_LINE='a | g st '
    READLINE_EXPE='echo " | git  status '
    __bcm__expand_readline_aliases READLINE_LINE alias_range "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_nested_command_substitution_and_subshell() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([wrap]='echo $(g' [g]='git ' [st]='status' [sub]='(g st)')
    READLINE_LINE='wrap st) && sub '
    READLINE_EXPE='echo $(git  status) && (git  status) '
    __bcm__expand_readline_aliases READLINE_LINE alias_range "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_escaped_and_special_char_aliases() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([..]='cd ..' [+x]='chmod +x' [g]='git')
    READLINE_LINE='.. && +x script.sh && \g status && "g" status'
    READLINE_EXPE='cd .. && chmod +x script.sh && \g status && "g" status'
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}

function test_infinite_loop() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([ls]='ls -la' [a]='b' [b]='a')
    READLINE_LINE='ls && a'
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE##* }" "a"
}

function test_empty_alias() {
    local READLINE_LINE="" READLINE_EXPE=""
    local -a alias_ranges=()
    local -A BASH_ALIASES=()
    BASH_ALIASES+=([ls]='' [a]='')
    READLINE_LINE='ls && a '
    READLINE_EXPE=' &&  '
    __bcm__expand_readline_aliases READLINE_LINE alias_ranges "${READLINE_LINE}"
    fwktest_assert_string_equals "${READLINE_LINE}" "${READLINE_EXPE}"
}
