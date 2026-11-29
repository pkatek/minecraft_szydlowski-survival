#!/bin/sh
# Static check: death keeps the inventory except 6 random backpack stacks and 1 armor piece.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sk="$repo_dir/scripts/smierc.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[ -f "$sk" ] || fail "missing scripts/smierc.sk"
for needle in 'on death of player with priority highest' 'keep the inventory' 'clear drops' 'utrata_plecak: 6' 'utrata_zbroja: 1' \
    'loop integers from 0 to 35' 'slot 40 of {_inv}' 'loop integers from 36 to 39' 'add {_item} to drops' \
    'random element out of'; do
    grep -qF "$needle" "$sk" || fail "smierc.sk is missing: $needle"
done
# Dropped items are copied to a variable before the slot is cleared.
awk '/set \{_item\} to slot \{_pick\}/ { s = NR } /set slot \{_pick\} of \{_inv\} to air/ { if (!s || NR < s) bad = 1 } END { exit bad }' "$sk" ||
    fail "smierc.sk must copy the item before clearing its slot"
grep -qF '6 losowych' "$repo_dir/README.md" || fail "README does not describe the death rule"

printf 'smierc: OK\n'
