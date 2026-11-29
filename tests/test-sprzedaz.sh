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
# Brak argumentu ilości (puste człony są pomijane) = sprzedaż całego stosu.
grep -qF 'if {_args::%{_pos}%} is set:' "$sk" || fail "sprzedaz.sk must treat a missing amount as the whole stack"
# "arguments split at" nie parsuje się w Skript 2.17; argumenty z pełnej komendy.
grep -qF 'split full command at " "' "$sk" || fail "sprzedaz.sk must read arguments from the full command"

# Nagrody ze skrzynek (7700001-7700005): połowa ceny skrzynki ich rzadkości.
grep -qF 'set {_unit} to cratePrice({_r}) / 2' "$sk" || fail "sprzedaz.sk must sell crate rewards for half the crate price"
grep -qF '(custom model data of {_tool}) - 7700000' "$sk" || fail "sprzedaz.sk must read the reward rarity from custom model data"

printf 'sprzedaz: OK\n'
