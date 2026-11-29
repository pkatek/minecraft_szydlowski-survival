#!/bin/sh
# Runs scripts/configure-qualityarmory-combat.sh on fixture QualityArmory files.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
script="$repo_dir/scripts/configure-qualityarmory-combat.sh"
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT HUP INT TERM
export SERVER_DIR="$test_dir"
qa="$SERVER_DIR/plugins/QualityArmory"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

sh "$script" >/dev/null || fail "script must not fail before QualityArmory creates its files"

mkdir -p "$qa/newGuns" "$qa/misc"
printf 'Enable_Headshot_Instantkill: true\nFriendlyFireEnabled: false\n' > "$qa/config.yml"
printf 'name: kar98k\ndamage: 10\nheadshotMultiplier: 3.5\nprice: 10000\nnested:\n  damage: 99\n' > "$qa/newGuns/default_kar98k.yml"
printf 'name: ak47\ndamage: 3\nprice: 20000\n' > "$qa/newGuns/default_ak47.yml"
printf 'name: grenade\ndamage: 100\n' > "$qa/misc/default_grenade.yml"

value() { awk -v key="$2" '$0 ~ "^" key ":" { sub(/^[^:]*:[[:space:]]*/, ""); print }' "$1"; }

for run in 1 2 3; do
    sh "$script" >/dev/null || fail "run $run failed"
    [ "$(value "$qa/newGuns/default_kar98k.yml" damage)" = 7 ] || fail "run $run: kar98k damage is not 10 x 0.7"
    [ "$(value "$qa/newGuns/default_ak47.yml" damage)" = 2.1 ] || fail "run $run: ak47 damage is not 3 x 0.7"
    [ "$(value "$qa/newGuns/default_kar98k.yml" headshotMultiplier)" = 1.5 ] || fail "run $run: headshot multiplier not 1.5"
    [ "$(value "$qa/newGuns/default_ak47.yml" headshotMultiplier)" = 1.5 ] || fail "run $run: missing headshot multiplier not added"
    [ "$(grep -c '^headshotMultiplier:' "$qa/newGuns/default_kar98k.yml")" = 1 ] || fail "run $run: duplicate headshotMultiplier"
    [ "$(value "$qa/newGuns/default_kar98k.yml" szydlowskiBaseDamage)" = 10 ] || fail "run $run: base damage not stored"
    grep -qx 'Enable_Headshot_Instantkill: false' "$qa/config.yml" || fail "run $run: headshot instakill not disabled"
done
grep -qx 'FriendlyFireEnabled: false' "$qa/config.yml" || fail "other config keys must stay"
grep -qF '  damage: 99' "$qa/newGuns/default_kar98k.yml" || fail "nested keys must stay unchanged"
grep -qF 'price: 10000' "$qa/newGuns/default_kar98k.yml" || fail "price must stay unchanged"
[ "$(value "$qa/misc/default_grenade.yml" damage)" = 100 ] || fail "misc items must stay unchanged"

QA_GUN_DAMAGE_MULTIPLIER=1 sh "$script" >/dev/null
[ "$(value "$qa/newGuns/default_kar98k.yml" damage)" = 10 ] || fail "changed multiplier not applied to base damage"

if QA_HEADSHOT_MULTIPLIER=abc sh "$script" >/dev/null 2>&1; then
    fail "invalid multiplier must be rejected"
fi

grep -qF 'configure-qualityarmory-combat.sh' "$repo_dir/scripts/pre-start.sh" || fail "pre-start.sh does not run the combat script"
grep -qF 'scripts/configure-qualityarmory-combat.sh' "$repo_dir/Dockerfile" || fail "Dockerfile does not copy the combat script"

printf 'qualityarmory combat: OK\n'
