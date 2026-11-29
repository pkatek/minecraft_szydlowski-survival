#!/bin/sh
# Static check: /sell interception for QualityArmory items and crate items.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sk="$repo_dir/scripts/sprzedaz.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[ -f "$sk" ] || fail "missing scripts/sprzedaz.sk"

for needle in 'on command:' 'qaSellUnitPrice(' 'szydlowski:skrzynki' 'cancel event' 'balance' \
    '"sell"' '"quicksell"' '"shop"' '"es"' '"economyshop"'; do
    grep -qF "$needle" "$sk" || fail "sprzedaz.sk is missing: $needle"
done

grep -qF 'floor({_n}) is not {_n}' "$sk" || fail "sprzedaz.sk must reject non-integer amounts"

grep -qF 'if loop-value is not "":' "$sk" || fail "sprzedaz.sk must drop empty argument tokens"
grep -qF 'is set and {_args::%{_pos}%} is not ""' "$sk" || fail "sprzedaz.sk must treat an empty amount as the whole stack"

printf 'sprzedaz: OK\n'
