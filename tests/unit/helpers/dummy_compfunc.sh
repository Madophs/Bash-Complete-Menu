#!/usr/bin/env bash

function mytest() {
    echo "Executed: mytest ${*}"
}

function _mytest_complete() {
    local cur="${COMP_WORDS[COMP_CWORD]}"

    compopt +o bashdefault +o default +o dirnames +o filenames +o fullquote +o noquote +o nosort +o nospace +o plusdirs

    if [[ -n "${test_opts}" ]]; then
        compopt ${test_opts}
    fi

    local candidates=$'keyword_opt\ndir_normal\ndir with spaces\nfile_normal.txt\nfile with spaces.txt'
    if [[ -n "${test_candidates}" ]]
    then
        candidates=${test_candidates}
    fi

    local -
    set -f
    local IFS=$'\n'
    COMPREPLY=( $(compgen -W "${candidates}" -- "${cur}") )
}

complete -F _mytest_complete mytest
