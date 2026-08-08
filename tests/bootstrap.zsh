#!/usr/bin/env zsh

emulate -LR zsh
setopt pipefail

readonly repo_dir=${0:A:h:h}
readonly test_dir=$(mktemp -d)
readonly test_home="${test_dir}/home"
readonly install_dir="${test_home}/custom install"

cleanup() {
    [[ "$test_dir" == /tmp/* ]] && rm -r -- "$test_dir"
}
trap cleanup EXIT INT TERM

fail() {
    print -u2 -r -- "FAIL: $*"
    return 1
}

mkdir -p "$test_home" || exit 1

version_output=$(HOME="$test_home" "$repo_dir/zpi" --version 2>&1) || \
    fail 'version failed before initialization' || exit 1
[[ "$version_output" == *'0.1.0'* ]] || fail 'version output omitted 0.1.0' || exit 1

help_output=$(HOME="$test_home" "$repo_dir/zpi" help 2>&1) || \
    fail 'help failed before initialization' || exit 1
[[ "$help_output" == *'init: Initialize zpi'* ]] || \
    fail 'pre-initialization help omitted init' || exit 1

print -r -- "$install_dir" | HOME="$test_home" "$repo_dir/zpi" init >/dev/null || \
    fail 'clean initialization failed' || exit 1

[[ -f "$test_home/.zreprc" ]] || fail '.zreprc was not created' || exit 1
[[ -f "$test_home/.zrep_addons" ]] || fail '.zrep_addons was not created' || exit 1
[[ -f "$install_dir/installed.json" ]] || fail 'installed.json was not created' || exit 1
[[ -f "$install_dir/themes/classic" ]] || fail 'classic theme was not installed' || exit 1
[[ -L "$test_home/bin/zpi" ]] || fail 'zpi symlink was not created' || exit 1

HOME="$test_home" "$repo_dir/zpi" list >/dev/null || \
    fail 'list failed after initialization' || exit 1
HOME="$test_home" zsh -fc 'source "$HOME/.zrep_addons"' || \
    fail 'generated addon loader is invalid' || exit 1

# Load function definitions without executing main for focused unit checks.
source <(head -n -1 "$repo_dir/zpi")
ZREP_CONFIG="$test_home/.zreprc"
zrep_read_config "$ZREP_CONFIG" || fail 'generated configuration could not be read' || exit 1
[[ "${config[main_zrep_install_dir]}" == "$install_dir" ]] || \
    fail 'installation path containing spaces was changed' || exit 1
[[ "$(zrep_search_url_encode 'blåbær')" == 'bl%C3%A5b%C3%A6r' ]] || \
    fail 'UTF-8 URL encoding is incorrect' || exit 1

print -r -- 'bootstrap tests: OK'
