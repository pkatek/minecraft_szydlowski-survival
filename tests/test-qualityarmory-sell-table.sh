#!/bin/sh
# Runs scripts/generate-qualityarmory-sell-table.sh on fixture QualityArmory files.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
script="$repo_dir/scripts/generate-qualityarmory-sell-table.sh"
test_dir=$(mktemp -d)
trap 'rm -rf "$test_dir"' EXIT HUP INT TERM
export SERVER_DIR="$test_dir"
qa="$SERVER_DIR/plugins/QualityArmory"
out="$SERVER_DIR/plugins/Skript/scripts/qualityarmory-sell-prices.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

# Ostatnia linia kodu: ostatnia niepusta linia, która nie jest komentarzem.
last_code_line() { grep -v '^[[:space:]]*\(#.*\)\{0,1\}$' "$1" | tail -n 1; }

# Zawiera podane linie (cale, dokladnie) w tej kolejnosci.
has_in_order() {
    file=$1
    shift
    awk -v n="$#" '
        BEGIN { for (i = 1; i < ARGC; i++) want[i] = ARGV[i]; argc = ARGC; for (i = 1; i < ARGC; i++) ARGV[i] = ""; k = 1 }
        k < argc && $0 == want[k] { k++ }
        END { exit !(k == argc) }
    ' "$@" < "$file"
}

# Brak katalogu QualityArmory: kod 0 i funkcja z samym "return -1".
sh "$script" >/dev/null || fail "script must not fail without QualityArmory directory"
grep -qxF 'function qaSellUnitPrice(i: item) :: number:' "$out" || fail "empty table: missing function header"
[ "$(last_code_line "$out")" = '    return -1' ] || fail "empty table: last code line is not return -1"
grep -q ' is [0-9]*:' "$out" && fail "empty table must have no entries"

mkdir -p "$qa/newGuns" "$qa/ammo" "$qa/misc"
printf 'name: ak47\nmaterial: CROSSBOW\nid: 4\nvariant: 0\ndamage: 1.8\nprice: 20000.0\nnested:\n  price: 1\n' > "$qa/newGuns/default_ak47.yml"
printf 'material: PHANTOM_MEMBRANE\nid: 1\nprice: 60\ncraftingReturnAmount: 50\n' > "$qa/ammo/default_9mm.yml"
printf 'material: CROSSBOW\nid: 90\nprice: 500\nallowInShop: false\n' > "$qa/newGuns/hidden.yml"
printf 'material: CROSSBOW\nid: 91\nvariant: 1\nprice: 500\n' > "$qa/newGuns/variant.yml"
printf 'material: QUARTZ\nid: 92\nprice: 0\n' > "$qa/misc/free.yml"
printf 'material: PHANTOM_MEMBRANE\nid: 93\nprice: 10\ninvalid: true\n' > "$qa/ammo/bad.yml"

sh "$script" >/dev/null || fail "script failed"
grep -qxF 'function qaSellUnitPrice(i: item) :: number:' "$out" || fail "missing function header"
[ "$(last_code_line "$out")" = '    return -1' ] || fail "last code line is not return -1"
has_in_order "$out" '    if {_cmd} is 4:' '        if {_i} is crossbow:' '            return 10000' || fail "gun entry missing"
has_in_order "$out" '    if {_cmd} is 1:' '        if {_i} is phantom membrane:' '            return 0.6' || fail "ammo entry missing"
for id in 90 91 92 93; do
    grep -qF "is $id:" "$out" && fail "item $id must be skipped"
done

cp "$out" "$test_dir/first"
sh "$script" >/dev/null
cmp -s "$test_dir/first" "$out" || fail "second run changed the file"

grep -n 'configure-qualityarmory-prices.sh' "$repo_dir/scripts/pre-start.sh" | head -n 1 | cut -d: -f1 > "$test_dir/l1"
grep -n 'generate-qualityarmory-sell-table.sh' "$repo_dir/scripts/pre-start.sh" | head -n 1 | cut -d: -f1 > "$test_dir/l2"
[ -s "$test_dir/l1" ] && [ -s "$test_dir/l2" ] || fail "pre-start.sh does not run both scripts"
[ "$(cat "$test_dir/l1")" -lt "$(cat "$test_dir/l2")" ] || fail "prices script must run before the sell table script"
grep -qF 'scripts/generate-qualityarmory-sell-table.sh' "$repo_dir/Dockerfile" || fail "Dockerfile does not copy the sell table script"

# qaGunDamage: obrażenia broni (tylko newGuns) do rozpoznawania trafień w strzaly.sk.
grep -qF 'function qaGunDamage(i: item) :: number:' "$out" || fail "qaGunDamage function missing"
awk '/^function qaGunDamage/ { f = 1 } f' "$out" > "$test_dir/gundmg"
has_in_order "$test_dir/gundmg" '    if {_cmd} is 4:' '        if {_i} is crossbow:' '            return 1.8' || fail "gun damage entry missing"
! grep -qF 'phantom membrane' "$test_dir/gundmg" || fail "ammo must not be in qaGunDamage"

printf 'qualityarmory sell table: OK\n'
