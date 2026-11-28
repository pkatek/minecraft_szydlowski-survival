#!/bin/sh
# Integration test: requires the real mc-image-helper from the server image.
set -eu

command -v mc-image-helper >/dev/null 2>&1 || {
    printf 'Run this test in the built server image; mc-image-helper is required.\n' >&2
    exit 1
}
repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT HUP INT TERM
cp "$repo_dir/scripts/configure-claims.sh" "$test_dir/configure-claims.sh"
cp "$repo_dir/config/griefprevention-economy.json" "$test_dir/griefprevention-economy.json"
export SERVER_DIR="$test_dir/existing"
export CFG_CLAIM_BLOCK_PRICE=10.0

# Independent regression fixture: this is DataStore.configFilePath in GP 16.18.7.
config="$SERVER_DIR/plugins/GriefPreventionData/config.yml"
legacy="$SERVER_DIR/plugins/GriefPrevention/config.yml"
mkdir -p "$(dirname "$config")/ClaimData" "$(dirname "$config")/PlayerData" "$(dirname "$legacy")"
cat > "$config" <<'YAML'
GriefPrevention:
  Economy:
    ClaimBlocksPurchaseCost: 0.0
    ClaimBlocksSellValue: 0.5
  Claims:
    InitialBlocks: 1234
YAML
printf 'GriefPrevention:\n  Economy:\n    ClaimBlocksPurchaseCost: 10.0\n' > "$legacy"
printf 'claim data must remain unchanged\n' > "$(dirname "$config")/ClaimData/example"
printf 'player data must remain unchanged\n' > "$(dirname "$config")/PlayerData/example"
cp "$config" "$test_dir/original.yml"
cp "$legacy" "$test_dir/legacy.yml"
cp "$(dirname "$config")/ClaimData/example" "$test_dir/claim"
cp "$(dirname "$config")/PlayerData/example" "$test_dir/player"

assert_number() {
    actual=$(mc-image-helper yaml-path --file="$config" "$1")
    awk -v actual="$actual" -v expected="$2" 'BEGIN {
        exit !(actual ~ /^[0-9]+([.][0-9]+)?$/ && actual + 0 == expected + 0)
    }'
}

sh "$test_dir/configure-claims.sh"
assert_number '$.GriefPrevention.Economy.ClaimBlocksPurchaseCost' 10
assert_number '$.GriefPrevention.Economy.ClaimBlocksSellValue' 0.5
assert_number '$.GriefPrevention.Claims.InitialBlocks' 1234
cmp "$config.before-claim-shop" "$test_dir/original.yml"
cmp "$legacy" "$test_dir/legacy.yml"
cmp "$(dirname "$config")/ClaimData/example" "$test_dir/claim"
cmp "$(dirname "$config")/PlayerData/example" "$test_dir/player"
printf 'PASS: correct plugin path, preserved settings, data and backup\n'

export CFG_CLAIM_BLOCK_PRICE=2.5
sh "$test_dir/configure-claims.sh"
sh "$test_dir/configure-claims.sh"
assert_number '$.GriefPrevention.Economy.ClaimBlocksPurchaseCost' 2.5
cmp "$config.before-claim-shop" "$test_dir/original.yml"
printf 'PASS: repeated startup and price change\n'

cp "$config" "$test_dir/before-invalid.yml"
for price in 0 -1 abc NaN Infinity '1,5'; do
    if CFG_CLAIM_BLOCK_PRICE="$price" sh "$test_dir/configure-claims.sh"; then
        printf 'FAIL: accepted invalid price %s\n' "$price" >&2
        exit 1
    fi
    cmp "$config" "$test_dir/before-invalid.yml"
done
printf 'PASS: invalid input leaves configuration unchanged\n'

export SERVER_DIR="$test_dir/fresh"
unset CFG_CLAIM_BLOCK_PRICE
sh "$test_dir/configure-claims.sh"
config="$SERVER_DIR/plugins/GriefPreventionData/config.yml"
assert_number '$.GriefPrevention.Economy.ClaimBlocksPurchaseCost' 10
test ! -e "$SERVER_DIR/plugins/GriefPrevention"
printf 'PASS: fresh volume uses the plugin data directory\n'
