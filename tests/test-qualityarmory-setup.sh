#!/bin/sh
# Static check: QualityArmory is installed and players get access to guns and the shop.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
plugin_url='https://cdn.modrinth.com/data/flkUwsSr/versions/Nyr2U0mp/QualityArmory.jar'
perm_script="$repo_dir/scripts/qualityarmory-permissions.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

grep -qF "$plugin_url" "$repo_dir/compose.yaml" || fail "compose.yaml does not list QualityArmory 2.2.1 in PLUGINS"
[ -f "$perm_script" ] || fail "missing scripts/qualityarmory-permissions.sk"
grep -qF 'lp group default permission set qualityarmory.default true' "$perm_script" ||
    fail "qualityarmory-permissions.sk does not grant qualityarmory.default to the default group"
first_code_line=$(grep -v '^[[:space:]]*#' "$perm_script" | grep -v '^[[:space:]]*$' | head -n 1)
[ "$first_code_line" = 'on load:' ] || fail "qualityarmory-permissions.sk must start with 'on load:'"

printf 'qualityarmory setup: OK\n'
