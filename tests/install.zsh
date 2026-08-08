#!/usr/bin/env zsh

emulate -LR zsh
setopt pipefail

readonly repo_dir=${0:A:h:h}
readonly test_dir=$(mktemp -d)
readonly install_dir="${test_dir}/zrep install"

cleanup() {
    [[ "$test_dir" == /tmp/* ]] && rm -r -- "$test_dir"
}
trap cleanup EXIT INT TERM

fail() {
    print -u2 -r -- "FAIL: $*"
    return 1
}

source <(head -n -1 "$repo_dir/zpi")
config=(
    [main_zrep_install_dir]="$install_dir"
    [global_repo_url]='https://example.invalid'
    [global_theme]='classic'
    [global_downloader]='curl'
)
mkdir -p "$install_dir/tmp"
print -r -- '{}' > "$install_dir/installed.json"
print -r -- 'typeset -a addons=()' > "$install_dir/.addons"

make_package_archive() {
    local archive_file="$1"
    local contents="$2"
    local build_dir="${test_dir}/build-${RANDOM}"

    mkdir -p "$build_dir/a/author/pkg"
    print -r -- "$contents" > "$build_dir/a/author/pkg/pkg"
    print -r -- 'usage' > "$build_dir/a/author/pkg/USAGE"
    (cd "$build_dir" && zip -qr "$archive_file" a)
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -- "$1" | awk '{print $1}'
    else
        shasum -a 256 -- "$1" | awk '{print $1}'
    fi
}

readonly first_archive="${test_dir}/first.zip"
readonly second_archive="${test_dir}/second.zip"
make_package_archive "$first_archive" 'first version'
make_package_archive "$second_archive" 'second version'
readonly first_sha256=$(sha256_of "$first_archive")
readonly second_sha256=$(sha256_of "$second_archive")

zrep_validate_archive "$first_archive" a/author/pkg || \
    fail 'valid package archive was rejected' || exit 1

wrong_prefix_dir="${test_dir}/wrong-prefix"
mkdir -p "$wrong_prefix_dir/b/author/pkg"
print -r -- 'wrong prefix' > "$wrong_prefix_dir/b/author/pkg/pkg"
(cd "$wrong_prefix_dir" && zip -qr "${test_dir}/wrong-prefix.zip" b)
if zrep_validate_archive "${test_dir}/wrong-prefix.zip" a/author/pkg >/dev/null 2>&1; then
    fail 'archive outside the expected prefix was accepted' || exit 1
fi

traversal_dir="${test_dir}/traversal/root"
mkdir -p "$traversal_dir"
print -r -- 'unsafe' > "${traversal_dir:h}/evil"
(cd "$traversal_dir" && zip -q "${test_dir}/traversal.zip" ../evil)
if zrep_validate_archive "${test_dir}/traversal.zip" a/author/pkg >/dev/null 2>&1; then
    fail 'archive containing .. was accepted' || exit 1
fi

symlink_dir="${test_dir}/symlink"
mkdir -p "$symlink_dir/a/author/pkg"
print -r -- 'function' > "$symlink_dir/a/author/pkg/pkg"
ln -s pkg "$symlink_dir/a/author/pkg/link"
(cd "$symlink_dir" && zip -qry "${test_dir}/symlink.zip" a)
if zrep_validate_archive "${test_dir}/symlink.zip" a/author/pkg >/dev/null 2>&1; then
    fail 'archive containing a symlink was accepted' || exit 1
fi

typeset -g fixture_archive="$first_archive"
zrep_download_package() {
    cp -- "$fixture_archive" "$1"
}

zrep_install_package u author/pkg 1.0.0 "$first_sha256" >/dev/null || \
    fail 'staged installation failed' || exit 1
[[ "$(<"$install_dir/a/author/pkg/pkg")" == 'first version' ]] || \
    fail 'installed package contents are incorrect' || exit 1
jq -e '.author[0].version == "1.0.0"' "$install_dir/installed.json" >/dev/null || \
    fail 'installed package state is incorrect' || exit 1

fixture_archive="$second_archive"
if zrep_install_package u author/pkg 2.0.0 \
    '0000000000000000000000000000000000000000000000000000000000000000' >/dev/null 2>&1; then
    fail 'package with an incorrect checksum was installed' || exit 1
fi
[[ "$(<"$install_dir/a/author/pkg/pkg")" == 'first version' ]] || \
    fail 'checksum failure changed the installed package' || exit 1

zrep_install_package u author/pkg 2.0.0 "$second_sha256" >/dev/null || \
    fail 'staged update failed' || exit 1
[[ "$(<"$install_dir/a/author/pkg/pkg")" == 'second version' ]] || \
    fail 'updated package contents are incorrect' || exit 1
jq -e '.author[0].version == "2.0.0"' "$install_dir/installed.json" >/dev/null || \
    fail 'updated package state is incorrect' || exit 1

# Force the state commit to fail after replacement and verify directory rollback.
fixture_archive="$first_archive"
zrep_update_installed_json() { return 1 }
if zrep_install_package u author/pkg 3.0.0 "$first_sha256" >/dev/null 2>&1; then
    fail 'installation unexpectedly succeeded after a state failure' || exit 1
fi
[[ "$(<"$install_dir/a/author/pkg/pkg")" == 'second version' ]] || \
    fail 'package directory was not rolled back' || exit 1
jq -e '.author[0].version == "2.0.0"' "$install_dir/installed.json" >/dev/null || \
    fail 'package state changed during rollback' || exit 1

# A failed removal state change must restore the staged package directory.
zrep_remove_from_installed_json() { return 1 }
if zrep_remove_package author/pkg <<< 'y' >/dev/null 2>&1; then
    fail 'removal unexpectedly succeeded after a state failure' || exit 1
fi
[[ "$(<"$install_dir/a/author/pkg/pkg")" == 'second version' ]] || \
    fail 'failed removal did not restore the package directory' || exit 1
jq -e '.author[0].version == "2.0.0"' "$install_dir/installed.json" >/dev/null || \
    fail 'failed removal changed package state' || exit 1

# Dotted versions must compare numerically rather than lexically.
print -r -- '{"author":[{"script":"pkg","version":"1.9"}]}' > "$install_dir/installed.json"
zrep_global_downloader() {
    print -r -- '{"authors":[{"name":"author","scripts":[{"name":"pkg","version":"1.10","sha256":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}]}]}'
}
zrep_check_for_updates >/dev/null || fail 'update check failed' || exit 1
[[ "${updatesAvailable[author/pkg]}" == '1.10|aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa' ]] || \
    fail 'dotted version comparison did not detect 1.10 after 1.9' || exit 1

metadata=$(zrep_parse_remote 'https://example.invalid/getver.php?p=author/pkg' author/pkg) || \
    fail 'complete checksum metadata was rejected' || exit 1
jq -e '.version == "1.10" and (.sha256 | length == 64)' <<< "$metadata" >/dev/null || \
    fail 'checksum metadata was not preserved' || exit 1

zrep_global_downloader() {
    print -r -- '{"authors":[{"name":"author","scripts":[{"name":"pkg","version":"1.10"}]}]}'
}
if zrep_parse_remote 'https://example.invalid/getver.php?p=author/pkg' author/pkg >/dev/null 2>&1; then
    fail 'metadata without a checksum was accepted' || exit 1
fi

mkdir "$install_dir/.zpi.lock"
print -r -- '999999' > "$install_dir/.zpi.lock/pid"
zrep_acquire_transaction_lock || fail 'stale transaction lock was not recovered' || exit 1
[[ "$(<"$install_dir/.zpi.lock/pid")" == "$$" ]] || \
    fail 'transaction lock owner was not recorded' || exit 1
zrep_release_transaction_lock || fail 'transaction lock was not released' || exit 1
[[ ! -e "$install_dir/.zpi.lock" ]] || fail 'transaction lock directory remains' || exit 1

leftovers=(
    "$install_dir"/**/*.incoming.*(N)
    "$install_dir"/**/*.backup.*(N)
    "$install_dir"/**/zpi-install.*(N)
    "$install_dir"/**/*.part.*(N)
)
(( ${#leftovers} == 0 )) || fail 'transaction artifacts were left behind' || exit 1

print -r -- 'install tests: OK'
