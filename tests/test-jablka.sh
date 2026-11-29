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

skrz="$repo_dir/scripts/skrzynki.sk"
for needle in 'appleBuild(1)' 'appleBuild(2)' 'appleBuy(player, 1)' 'appleBuy(player, 2)'; do
    grep -qF -- "$needle" "$skrz" || fail "skrzynki.sk is missing: $needle"
done
# Hardening: double-click, display apples, offhand, clamp, respawn heal, limit message.
grep -qF -- 'double click' "$skrz" || fail "skrzynki.sk does not ignore double click"
for needle in '7702101' '7702102'; do
    grep -qF -- "$needle" "$skrz" || fail "skrzynki.sk is missing: $needle"
done
awk '/^function heartsApply/{f=1;next} /^function /{f=0} f' "$sk" | grep -qF -- '{@max_dodatkowe}' \
    || fail "heartsApply does not clamp to max_dodatkowe"
awk '/^on respawn/{f=1;next} /^on /{f=0} f' "$sk" | grep -qF -- 'heal player' \
    || fail "on respawn does not heal player"
grep -qF -- 'else if appleDecode(player'"'"'s offhand tool) is {_t}:' "$sk" || fail "offhand branch is unchecked"
if grep -qF -- 'maksymalnie 30 serc' "$sk"; then fail "limit message hard-codes 30"; fi
for needle in 'Legendarne jabłko' 'Jabłko szczęścia' '100 000$' '20 000$' '30 serc'; do
    grep -qF -- "$needle" "$repo_dir/README.md" || fail "README.md is missing: $needle"
done

printf 'jablka: OK\n'
