#!/bin/sh
# Static check: scripts/jablka.sk (jabłka dające serca).
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sk="$repo_dir/scripts/jablka.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[ -f "$sk" ] || fail "missing scripts/jablka.sk"

for needle in 'function appleBuild(t: number) :: item' 'function applePrice(t: number) :: number' \
    'function appleBuy(p: player, t: number)' 'function heartsApply(p: player)' \
    'function appleDecode(i: item) :: number' \
    'cena_legendarne: 100000' 'cena_szczescia: 20000' 'max_dodatkowe: 20' \
    '7702001' '7702002' 'szydlowski:skrzynki' \
    '{szydlowski.serca.stale::' '{szydlowski.serca.smierc::' \
    'on consume' 'on death' 'on respawn' 'on join' 'max health' 'cancel event'; do
    grep -qF -- "$needle" "$sk" || fail "jablka.sk is missing: $needle"
done

printf 'jablka: OK\n'
