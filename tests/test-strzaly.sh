#!/bin/sh
# Static check: gun hits on players take at least 1 heart (head: 2) through any armor.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sk="$repo_dir/scripts/strzaly.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[ -f "$sk" ] || fail "missing scripts/strzaly.sk"
for needle in 'on damage of player with priority highest' 'if event is cancelled:' 'qaGunDamage(attacker' \
    'min_tulow: 1' 'min_glowa: 2' 'wait 1 tick' 'set health of victim to {_new}' 'kill victim' \
    'less than 40 milliseconds'; do
    grep -qF "$needle" "$sk" || fail "strzaly.sk is missing: $needle"
done
# Loads after the generated function file (qualityarmory-... sorts before strzaly).
[ "qualityarmory-sell-prices.sk" \< "strzaly.sk" ] || fail "strzaly.sk must sort after qualityarmory-sell-prices.sk"
grep -qF 'function qaGunDamage' "$repo_dir/scripts/generate-qualityarmory-sell-table.sh" || fail "generator does not emit qaGunDamage"

printf 'strzaly: OK\n'
