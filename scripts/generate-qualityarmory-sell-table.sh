#!/bin/sh
# Uruchamiany przed startem Paper. Generuje funkcję Skript qaSellUnitPrice(i: item),
# która zwraca cenę odsprzedaży jednej sztuki przedmiotu QualityArmory albo -1.
#
# Cena odsprzedaży = price / max(craftingReturnAmount, 1) / 2, gdzie price jest
# już przemnożone przez configure-qualityarmory-prices.sh (musi działać po nim).
# Przedmiot rozpoznaje się po materiale i custom model data (pole id).
#
# Generuje też qaGunDamage(i: item) :: number — obrażenia broni (newGuns, pole
# damage już po configure-qualityarmory-combat.sh) albo -1; używa jej strzaly.sk.
set -eu

qa_dir="${SERVER_DIR:-/data}/plugins/QualityArmory"
out_dir="${SERVER_DIR:-/data}/plugins/Skript/scripts"
out="$out_dir/qualityarmory-sell-prices.sk"
tmp="$out.tmp-sell"
items="$out.items-sell"
guns="$out.guns-sell"

mkdir -p "$out_dir"
trap 'rm -f "$tmp" "$items" "$guns"' EXIT HUP INT TERM
: > "$items"
: > "$guns"

# Wyciąga z jednego pliku yml linię "material id cena"; pomija pliki nieodpowiednie.
# Liczą się tylko klucze top-level (bez wcięcia).
extract_item() {
    awk '
        function val(line) { sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/["\047[:space:]]/, "", line); return line }
        /^material:/ { material = val($0) }
        /^id:/ { id = val($0) }
        /^price:/ { price = val($0) }
        /^craftingReturnAmount:/ { ret = val($0) }
        /^variant:/ { variant = val($0) }
        /^allowInShop:/ { shop = tolower(val($0)) }
        /^invalid:/ { invalid = tolower(val($0)) }
        END {
            sub(/\.0+$/, "", id); sub(/\.0+$/, "", variant)
            if (material == "" || id !~ /^[0-9]+$/ || price !~ /^[0-9]+([.][0-9]+)?$/) exit
            if (price + 0 <= 0 || shop == "false" || invalid == "true") exit
            if (variant != "" && variant !~ /^0+$/) exit
            if (ret !~ /^[0-9]+([.][0-9]+)?$/ || ret + 0 < 1) ret = 1
            print material, id, price / ret / 2
        }
    ' "$1"
}

# Broń: linia "material id obrażenia" (tylko wariant 0).
extract_gun() {
    awk '
        function val(line) { sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/["\047[:space:]]/, "", line); return line }
        /^material:/ { material = val($0) }
        /^id:/ { id = val($0) }
        /^damage:/ { damage = val($0) }
        /^variant:/ { variant = val($0) }
        /^invalid:/ { invalid = tolower(val($0)) }
        END {
            sub(/\.0+$/, "", id); sub(/\.0+$/, "", variant)
            if (material == "" || id !~ /^[0-9]+$/ || damage !~ /^[0-9]+([.][0-9]+)?$/) exit
            if (damage + 0 <= 0 || invalid == "true") exit
            if (variant != "" && variant !~ /^0+$/) exit
            print material, id, damage
        }
    ' "$1"
}

if [ -d "$qa_dir/newGuns" ]; then
    for file in "$qa_dir"/newGuns/*.yml; do
        [ -f "$file" ] || continue
        extract_gun "$file" >> "$guns"
    done
fi

for folder in newGuns ammo misc armor attachments; do
    [ -d "$qa_dir/$folder" ] || continue
    for file in "$qa_dir/$folder"/*.yml; do
        [ -f "$file" ] || continue
        extract_item "$file" >> "$items"
    done
done

{
    printf '# Wygenerowane przez generate-qualityarmory-sell-table.sh — nie edytuj.\n'
    printf 'function qaSellUnitPrice(i: item) :: number:\n'
    printf '    set {_cmd} to custom model data of {_i}\n'
    # Grupowanie po id w kolejności pierwszego wystąpienia; duplikat material+id pomijany.
    awk '
        {
            key = $1 SUBSEP $2
            if (key in seen) {
                printf "[qa-sell] Duplikat %s id %s pominięty.\n", $1, $2 > "/dev/stderr"
                next
            }
            seen[key] = 1
            price = sprintf("%.2f", $3)
            if (price ~ /[.]/) { sub(/0+$/, "", price); sub(/[.]$/, "", price) }
            if (price == "0") next
            alias = tolower($1); gsub(/_/, " ", alias)
            if (!($2 in lines)) order[++n] = $2
            lines[$2] = lines[$2] "        if {_i} is " alias ":\n            return " price "\n"
        }
        END {
            for (k = 1; k <= n; k++) printf "    if {_cmd} is %s:\n%s", order[k], lines[order[k]]
        }
    ' "$items"
    printf '    return -1\n'
    printf '\n'
    printf 'function qaGunDamage(i: item) :: number:\n'
    printf '    set {_cmd} to custom model data of {_i}\n'
    awk '
        {
            key = $1 SUBSEP $2
            if (key in seen) next
            seen[key] = 1
            alias = tolower($1); gsub(/_/, " ", alias)
            if (!($2 in lines)) order[++n] = $2
            lines[$2] = lines[$2] "        if {_i} is " alias ":\n            return " $3 "\n"
        }
        END {
            for (k = 1; k <= n; k++) printf "    if {_cmd} is %s:\n%s", order[k], lines[order[k]]
        }
    ' "$guns"
    printf '    return -1\n'
} > "$tmp"

mv "$tmp" "$out"
count=$(grep -c '^        if {_i} is ' "$out" || true)
printf '[qa-sell] %s przedmiotów w tabeli: %s\n' "$count" "$out"
