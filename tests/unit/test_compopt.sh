#!/usr/bin/env bash

declare -g test_opts="" test_candidates=""

source ./helpers/dummy_compfunc.sh
source ./utils.sh
source ../../bash_complete_menu.sh

function test_nospace() {
    local READLINE_LINE="" READLINE_EXPE=""
    test_opts=""
    test_candidates=$'cand1\ncand2\ncand3'

    READLINE_LINE="mytest can"
    READLINE_EXPE="mytest cand1 "
    assert_bash_completions "mytest can" "cand1" "${READLINE_EXPE}"

    test_opts="-o nospace"
    READLINE_LINE="mytest can"
    READLINE_EXPE="mytest cand1"
    assert_bash_completions "mytest can" "cand1" "${READLINE_EXPE}"
}

function test_fullquote() {
    local READLINE_LINE="" READLINE_EXPE=""

    #FIX: insert the newest completion not the last argument in a path
    #test_candidates=$'\${tmp}/dir\[1\]'
    #READLINE_LINE="mytest "
    #READLINE_EXPE="mytest \${tmp}/dir[1] "
    #assert_bash_completions "mytest " '${tmp}/dir[1]' "${READLINE_EXPE}"

    test_candidates=$'\${path}file\[1\]'
    test_opts=""
    READLINE_LINE="mytest "
    READLINE_EXPE="mytest \${path}file\[1\] "
    assert_bash_completions "mytest " '${path}file[1]' "${READLINE_EXPE}"

    test_opts="-o fullquote"
    READLINE_LINE="mytest "
    READLINE_EXPE="mytest \\$\{path\}file\[1\] "
    assert_bash_completions "mytest " '${path}file[1]' "${READLINE_EXPE}"
}

function test_noquote() {
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir "dir with spaces"

    test_candidates=""
    test_opts="-o noquote"
    READLINE_LINE="mytest "
    READLINE_EXPE="mytest dir with spaces "
    assert_bash_completions "mytest " "dir with spaces" "${READLINE_EXPE}"
    pop_test_dir
}

function test_filenames() {
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir "dir with spaces"
    create_test_file "file with spaces.txt"

    test_opts="-o filenames"
    READLINE_LINE="mytest "
    READLINE_EXPE="mytest dir\ with\ spaces/"
    assert_bash_completions "mytest " "dir with spaces" "${READLINE_EXPE}"

    READLINE_LINE="mytest "
    READLINE_EXPE="mytest file\ with\ spaces.txt "
    assert_bash_completions "mytest " "file with spaces.txt" "${READLINE_EXPE}"
    pop_test_dir
}

function test_nosort() {
    local READLINE_LINE="" READLINE_EXPE=""
    test_candidates=$'zfile\ntfile\nafile'
    test_opts="-o nosort"
    READLINE_LINE="mytest "
    READLINE_EXPE="mytest "
    local -a expected_complist=(zfile tfile afile)
    assert_bash_completions "mytest " "" "${READLINE_EXPE}" "" "" expected_complist
}

function test_bashdefault() {
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir "xdir file"
    create_test_file "xfiles.txt"

    test_candidates=$'zfile\ntfile\nafile'
    test_opts="-o nosort"
    READLINE_LINE="mytest x"
    READLINE_EXPE="mytest x"
    local -a expected_complist=()
    assert_bash_completions "mytest x" "" "${READLINE_EXPE}" "" "" expected_complist

    test_opts="-o nosort -o bashdefault"
    READLINE_LINE="mytest x"
    READLINE_EXPE="mytest x"
    expected_complist=("xdir file/" "xfiles.txt")
    assert_bash_completions "mytest x" "" "${READLINE_EXPE}" "" "" expected_complist

    test_opts="-o nosort -o default"
    READLINE_LINE="mytest x"
    READLINE_EXPE="mytest x"
    expected_complist=("xdir file/" "xfiles.txt")
    assert_bash_completions "mytest x" "" "${READLINE_EXPE}" "" "" expected_complist
    pop_test_dir
}

function test_dirnames() {
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir "xdir file"
    create_test_file "xfiles.txt"

    test_candidates=$'zfile\ntfile\nafile'
    test_opts="-o nosort -o dirnames"
    READLINE_LINE="mytest x"
    READLINE_EXPE="mytest x"
    local -a expected_complist=("xdir file/")
    assert_bash_completions "mytest x" "" "${READLINE_EXPE}" "" "" expected_complist
    pop_test_dir
}

function test_plusdirs() {
    local READLINE_LINE="" READLINE_EXPE=""
    push_test_dir
    clean_test_dir
    create_test_dir "xdir file"
    create_test_file "xfiles.txt"

    test_candidates=$'xfile\ntfile\nafile'
    test_opts="-o nosort -o plusdirs"
    READLINE_LINE="mytest x"
    READLINE_EXPE="mytest x"
    local -a expected_complist=("xfile" "xdir file/")
    assert_bash_completions "mytest x" "" "${READLINE_EXPE}" "" "" expected_complist
    pop_test_dir
}
