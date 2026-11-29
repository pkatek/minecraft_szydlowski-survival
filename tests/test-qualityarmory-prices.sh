#!/bin/sh
# Runs scripts/configure-qualityarmory-prices.sh on fixture QualityArmory files.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
script="$repo_dir/scripts/configure-qualityarmory-prices.sh"
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT HUP INT TERM
export SERVER_DIR="$test_dir"
qa="$SERVER_DIR/plugins/QualityArmory"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

# Before the first start the plugin folder is missing: no error.
sh "$script" >/dev/null || fail "script must not fail before QualityArmory creates its files"

mkdir -p "$qa/newGuns" "$qa/ammo" "$qa/misc"
cat > "$qa/newGuns/default_kar98k.yml" <<'YAML'
name: kar98k
displayname: '&6Kar-98K'
price: 1500
damage: 18
lastModifiedByQA: 1700000000000
YAML
printf 'name: 9mm\nprice: 2.0\nnested:\n  price: 7\nlastModifiedByQA: 1700000000000\n' > "$qa/ammo/default_9mm.yml"
printf 'name: grenade\nprice: 100\n' > "$qa/misc/default_grenade.yml"
printf 'name: broken\n' > "$qa/newGuns/broken.yml"

value() { awk -v key="$2" '$0 ~ "^" key ":" { sub(/^[^:]*:[[:space:]]*/, ""); print }' "$1"; }

for run in 1 2 3; do
    sh "$script" >/dev/null || fail "run $run failed"
    [ "$(value "$qa/newGuns/default_kar98k.yml" price)" = 6000 ] || fail "run $run: gun price is not 4x"
    [ "$(value "$qa/ammo/default_9mm.yml" price)" = 600 ] || fail "run $run: ammo price is not 300x"
    [ "$(value "$qa/newGuns/default_kar98k.yml" szydlowskiBasePrice)" = 1500 ] || fail "run $run: base price not stored"
done
grep -qF '  price: 7' "$qa/ammo/default_9mm.yml" || fail "nested keys must stay unchanged"
grep -qF 'damage: 18' "$qa/newGuns/default_kar98k.yml" || fail "other keys must stay unchanged"
[ "$(value "$qa/misc/default_grenade.yml" price)" = 100 ] || fail "misc items must stay unchanged"
[ "$(cat "$qa/newGuns/broken.yml")" = 'name: broken' ] || fail "file without price must stay unchanged"

# QualityArmory resetting the price to its default does not lose the multiplier.
sed 's/^price: .*/price: 1500/' "$qa/newGuns/default_kar98k.yml" > "$test_dir/reset" && cat "$test_dir/reset" > "$qa/newGuns/default_kar98k.yml"
sh "$script" >/dev/null
[ "$(value "$qa/newGuns/default_kar98k.yml" price)" = 6000 ] || fail "price not restored after plugin reset"

# A changed multiplier applies to the stored base price.
QA_GUN_PRICE_MULTIPLIER=3 sh "$script" >/dev/null
[ "$(value "$qa/newGuns/default_kar98k.yml" price)" = 4500 ] || fail "new multiplier not applied to base price"

if QA_AMMO_PRICE_MULTIPLIER=abc sh "$script" >/dev/null 2>&1; then
    fail "invalid multiplier must be rejected"
fi

grep -qF 'configure-qualityarmory-prices.sh' "$repo_dir/scripts/pre-start.sh" || fail "pre-start.sh does not run the price script"
grep -qF 'PRE_START_SCRIPT=/opt/minecraft/pre-start.sh' "$repo_dir/Dockerfile" || fail "Dockerfile does not use pre-start.sh"

printf 'qualityarmory prices: OK\n'
