#!/bin/sh
# Static check: crate reward rolling (scripts/skrzynki-losowanie.sk).
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
roll="$repo_dir/scripts/skrzynki-losowanie.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[ -f "$roll" ] || fail "missing scripts/skrzynki-losowanie.sk"

for needle in 'function crateRollRarity() :: number' 'function crateRarityName(r: number) :: text' \
    'function crateRarityColor(r: number) :: text' 'function crateKindName(k: number) :: text' \
    'function crateBuildReward(k: number, r: number) :: item' \
    'Podstawowe' 'Rzadkie' 'Epickie' 'Legendarne' 'Mityczne' \
    '&f' '&9' '&5' '&e' '&c' '7700000' 'szydlowski:skrzynki' \
    '"fortune:5"' '"looting:5"' '"thorns:10"' '"riptide:3"' '"frost walker:2"' '"quick charge:4"' \
    '"sharpness:5' '"smite:5' '"bane of arthropods:5' '"knockback:2' '"fire aspect:2' '"looting:3' \
    '"sweeping edge:3' '"unbreaking:3' '"mending:1' '"efficiency:5' '"fortune:3' '"silk touch:1' \
    '"power:5' '"punch:2' '"flame:1' '"infinity:1' '"quick charge:3' '"piercing:4' '"multishot:1' \
    '"impaling:5' '"loyalty:3' '"channeling:1' '"riptide:3' '"protection:4' '"fire protection:4' \
    '"blast protection:4' '"projectile protection:4' '"respiration:3' '"aqua affinity:1' '"thorns:3' \
    '"swift sneak:3' '"feather falling:4' '"depth strider:3' '"frost walker:2' '"soul speed:3' \
    'Miecz' 'Siekiera' 'Kilof' 'Łopata' 'Łuk' 'Kusza' 'Trójząb' 'Hełm' 'Napierśnik' 'Spodnie' 'Buty'; do
    grep -qF "$needle" "$roll" || fail "skrzynki-losowanie.sk is missing: $needle"
done

# Założona zbroja ze skrzynek dostaje model z iskrami z paczki zasobów.
for needle in 'using equippable components' 'set equipped model key of {_i} to "szydlowski:' \
    'function crateRarityKey(' 'on join'; do
    grep -qF "$needle" "$repo_dir/scripts/skrzynki-losowanie.sk" || fail "skrzynki-losowanie.sk is missing: $needle"
done

# Tarcza jako 12. rodzaj.
grep -qF 'return "Tarcza"' "$repo_dir/scripts/skrzynki-losowanie.sk" || fail "skrzynki-losowanie.sk is missing the shield kind"
grep -qF 'set {_mat} to "shield"' "$repo_dir/scripts/skrzynki-losowanie.sk" || fail "skrzynki-losowanie.sk does not build a shield"

shop="$repo_dir/scripts/skrzynki.sk"
[ -f "$shop" ] || fail "missing scripts/skrzynki.sk"
for needle in 'command /crates' 'aliases: skrzynki' '40000' '10000' '30000' '75000' '100000' '200000' \
    '7701000' 'crateBuildReward(' 'crateRollRarity(' 'on place' 'cancel event' 'balance' \
    'szydlowski:skrzynki' 'szydlowski.skrzynki.menu'; do
    grep -qF "$needle" "$shop" || fail "skrzynki.sk is missing: $needle"
done
grep -qF '/crates' "$repo_dir/config/scoreboards.yml" || fail "scoreboards.yml is missing /crates"
# SimpleScore shows the board named exactly "default" (lowercase) to every player.
[ "$(head -n 1 "$repo_dir/config/scoreboards.yml")" = 'default:' ] || fail "scoreboards.yml must start with 'default:' (lowercase), otherwise the sidebar is hidden"

# Lint dla wszystkich skryptów: gołe loop-value w pętli zagnieżdżonej w innej
# pętli (Skript: "multiple loops match"), nieparzysta liczba znaków % oraz
# warunki łączone przez and/or w jednej linii.
for sk in "$repo_dir"/scripts/*.sk; do
    awk -v f="$(basename "$sk")" '
        /^[ \t]*#/ || /^[ \t]*$/ { next }
        {
            match($0, /^[ \t]*/); ind = RLENGTH
            while (depth > 0 && stack[depth] >= ind) depth--
            if (depth >= 2 && $0 ~ /loop-value([^-A-Za-z0-9]|$)/) {
                printf "FAIL: %s:%d: bare loop-value in nested loop\n", f, NR > "/dev/stderr"; bad = 1
            }
            if ($0 ~ /^[ \t]*loop /) stack[++depth] = ind
            # Skript 2.17 nie parsuje warunków łączonych przez and/or w jednej
            # linii (np. "A < 1 or B > 2"); trzeba "if any:"/"if all:" albo
            # osobne if-y. Lista wartości ("x is \"a\" or \"b\"") jest dozwolona.
            c = $0; gsub(/"[^"]*"/, "S", c)
            if (c ~ /^[ \t]*(else if|if|while) / && c ~ /( is | are |<|>| contains | has | can).* (and|or) .*( is | are |<|>| contains | has | can)/) {
                printf "FAIL: %s:%d: and/or between conditions (use if any:/if all:)\n", f, NR > "/dev/stderr"; bad = 1
            }
            t = $0; gsub(/%%/, "", t)
            n = gsub(/%/, "", t)
            if (n % 2 == 1) {
                printf "FAIL: %s:%d: unbalanced %% in expression\n", f, NR > "/dev/stderr"; bad = 1
            }
        }
        END { exit bad }
    ' "$sk" || exit 1
done

printf 'skrzynki: OK\n'
