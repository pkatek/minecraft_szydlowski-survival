#!/bin/sh
# Runs scripts/configure-qualityarmory-resourcepack.sh on fixture QualityArmory configs.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
script="$repo_dir/scripts/configure-qualityarmory-resourcepack.sh"
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT HUP INT TERM
export SERVER_DIR="$test_dir"
config="$SERVER_DIR/plugins/QualityArmory/config.yml"
url='https://github.com/pkatek/szydlowski-survival-resourcepack/releases/latest/download/szydlowski-survival.zip'

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

# Before the first start the config is missing: no error, nothing created.
sh "$script" >/dev/null || fail "script must not fail before QualityArmory creates its config"
[ ! -e "$config" ] || fail "script must not create the config"

mkdir -p "$(dirname "$config")"
# Default config: override off, multi-version pack section.
cat > "$config" <<'YAML'
useDefaultResourcepack: true
DefaultResourcepackOverride: false
DefaultResourcepack:
  '0': https://example.com/QualityArmory.zip
  1-21-4: https://example.com/QualityArmory-21.zip
KickPlayerIfDeniedResourcepack: false
YAML

for run in 1 2; do
    sh "$script" >/dev/null || fail "run $run failed"
    grep -qx 'DefaultResourcepackOverride: true' "$config" || fail "run $run: override not enabled"
    grep -qxF "DefaultResourcepack: '$url'" "$config" || fail "run $run: pack URL not set"
    [ "$(grep -c '^DefaultResourcepack:' "$config")" = 1 ] || fail "run $run: duplicate DefaultResourcepack"
    ! grep -q 'example.com' "$config" || fail "run $run: old pack section left behind"
    grep -qx 'KickPlayerIfDeniedResourcepack: false' "$config" || fail "run $run: other keys must stay"
    grep -qx 'useDefaultResourcepack: true' "$config" || fail "run $run: other keys must stay"
done

if QA_RESOURCEPACK_URL='http://insecure.example/x.zip' sh "$script" >/dev/null 2>&1; then
    fail "non-https URL must be rejected"
fi

grep -qF 'configure-qualityarmory-resourcepack.sh' "$repo_dir/scripts/pre-start.sh" || fail "pre-start.sh does not run the pack script"
grep -qF 'scripts/configure-qualityarmory-resourcepack.sh' "$repo_dir/Dockerfile" || fail "Dockerfile does not copy the pack script"

printf 'qualityarmory resourcepack: OK\n'
