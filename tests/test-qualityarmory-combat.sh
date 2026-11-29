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
printf 'name: kar98k\ndamage: 10\ndelayForShoot: 0.7\nheadshotMultiplier: 3.5\nprice: 10000\nnested:\n  damage: 99\n' > "$qa/newGuns/default_kar98k.yml"
printf 'name: ak47\ndamage: 3\nisAutomatic: true\nfirerate: 2\nprice: 20000\n' > "$qa/newGuns/default_ak47.yml"
printf 'name: minigun\ndamage: 2\nisAutomatic: true\nfirerate: 5\n' > "$qa/newGuns/default_minigun.yml"
printf 'name: remington\ndamage: 3\nbullets-per-shot: 20\ndelayForShoot: 1\n' > "$qa/newGuns/default_remington.yml"
printf 'name: rpg\ndamage: 100\ndelayForShoot: 1\n' > "$qa/newGuns/default_rpg.yml"
printf 'name: glock\nweapontype: PISTOL\ndamage: 3\n' > "$qa/newGuns/default_glock.yml"
printf 'name: deagle\nweapontype: PISTOL\ndamage: 8\n' > "$qa/newGuns/default_deagle.yml"
printf 'name: grenade\ndamage: 100\n' > "$qa/misc/default_grenade.yml"

value() { awk -v key="$2" '$0 ~ "^" key ":" { sub(/^[^:]*:[[:space:]]*/, ""); print }' "$1"; }

for run in 1 2 3; do
    sh "$script" >/dev/null || fail "run $run failed"
    # Kar98k: 10 x 0.6 = 6, ale jeden strzał najwyżej 5; w głowę 5 x 1.3 = 6.5 <= 10.
    [ "$(value "$qa/newGuns/default_kar98k.yml" damage)" = 5 ] || fail "run $run: kar98k not capped at 5 per shot"
    # AK-47: 3 x 0.6 = 1.8; 4 strzały/s -> 7.2 DPS < 10.
    [ "$(value "$qa/newGuns/default_ak47.yml" damage)" = 1.8 ] || fail "run $run: ak47 damage is not 3 x 0.6"
    # Minigun: 10 strzałów/s -> najwyżej 10/10 = 1.
    [ "$(value "$qa/newGuns/default_minigun.yml" damage)" = 1 ] || fail "run $run: minigun not capped by DPS"
    # Strzelba: 20 śrucin -> 5/20 = 0.25 na śrucinę (cały strzał 5).
    [ "$(value "$qa/newGuns/default_remington.yml" damage)" = 0.25 ] || fail "run $run: shotgun not capped per shot"
    [ "$(value "$qa/newGuns/default_rpg.yml" damage)" = 5 ] || fail "run $run: rpg not capped at 5"
    # Pistolety: mnożnik 1.0, półautomat najwyżej 2 strzały/s (DPS 10 -> 5 na strzał).
    [ "$(value "$qa/newGuns/default_glock.yml" damage)" = 3 ] || fail "run $run: glock is not 3"
    [ "$(value "$qa/newGuns/default_deagle.yml" damage)" = 5 ] || fail "run $run: deagle is not capped at 5"
    [ "$(value "$qa/newGuns/default_kar98k.yml" headshotMultiplier)" = 1.3 ] || fail "run $run: headshot multiplier not 1.3"
    [ "$(value "$qa/newGuns/default_ak47.yml" headshotMultiplier)" = 1.3 ] || fail "run $run: missing headshot multiplier not added"
    [ "$(grep -c '^headshotMultiplier:' "$qa/newGuns/default_kar98k.yml")" = 1 ] || fail "run $run: duplicate headshotMultiplier"
    [ "$(value "$qa/newGuns/default_kar98k.yml" szydlowskiBaseDamage)" = 10 ] || fail "run $run: base damage not stored"
    grep -qx 'Enable_Headshot_Instantkill: false' "$qa/config.yml" || fail "run $run: headshot instakill not disabled"
done
grep -qx 'FriendlyFireEnabled: false' "$qa/config.yml" || fail "other config keys must stay"
grep -qF '  damage: 99' "$qa/newGuns/default_kar98k.yml" || fail "nested keys must stay unchanged"
grep -qF 'price: 10000' "$qa/newGuns/default_kar98k.yml" || fail "price must stay unchanged"
[ "$(value "$qa/misc/default_grenade.yml" damage)" = 100 ] || fail "misc items must stay unchanged"

# Limit strzału w głowę: przy dużych innych limitach Kar98k = 10 / 1.3 = 7.69.
QA_GUN_DAMAGE_MULTIPLIER=1 QA_GUN_MAX_SHOT_DAMAGE=100 QA_GUN_MAX_DPS=100 sh "$script" >/dev/null
[ "$(value "$qa/newGuns/default_kar98k.yml" damage)" = 7.69 ] || fail "headshot cap (10 per shot) not applied"
QA_GUN_DAMAGE_MULTIPLIER=1 QA_GUN_MAX_SHOT_DAMAGE=100 QA_GUN_MAX_DPS=100 QA_GUN_MAX_HEADSHOT_DAMAGE=100 sh "$script" >/dev/null
[ "$(value "$qa/newGuns/default_kar98k.yml" damage)" = 10 ] || fail "changed limits not applied to base damage"

if QA_HEADSHOT_MULTIPLIER=abc sh "$script" >/dev/null 2>&1; then
    fail "invalid multiplier must be rejected"
fi

grep -qF 'configure-qualityarmory-combat.sh' "$repo_dir/scripts/pre-start.sh" || fail "pre-start.sh does not run the combat script"
grep -qF 'scripts/configure-qualityarmory-combat.sh' "$repo_dir/Dockerfile" || fail "Dockerfile does not copy the combat script"

printf 'qualityarmory combat: OK\n'
