#!/bin/sh
# Runs before Paper starts. Multiplies QualityArmory shop prices:
# guns (newGuns/*.yml) by QA_GUN_PRICE_MULTIPLIER, ammo (ammo/*.yml) by
# QA_AMMO_PRICE_MULTIPLIER.
#
# Idempotent: the first run stores the plugin's price as szydlowskiBasePrice
# and every run sets price = szydlowskiBasePrice * multiplier, so restarts do
# not multiply again. Rewriting the file also makes its mtime newer than
# lastModifiedByQA, which tells QualityArmory not to reset the price.
set -eu

gun_multiplier=${QA_GUN_PRICE_MULTIPLIER:-4}
ammo_multiplier=${QA_AMMO_PRICE_MULTIPLIER:-300}
qa_dir="${SERVER_DIR:-/data}/plugins/QualityArmory"

for value in "$gun_multiplier" "$ammo_multiplier"; do
    if ! awk -v m="$value" 'BEGIN { exit !(m ~ /^[0-9]+([.][0-9]+)?$/ && m > 0) }'; then
        printf 'QA_GUN_PRICE_MULTIPLIER and QA_AMMO_PRICE_MULTIPLIER must be positive numbers (e.g. 2).\n' >&2
        exit 1
    fi
done

# QualityArmory creates its files on the first start; prices apply from the next one.
if [ ! -d "$qa_dir" ]; then
    printf '[qa-prices] %s does not exist yet; prices will be set on the next start.\n' "$qa_dir"
    exit 0
fi

patch_dir() {
    dir=$1
    multiplier=$2
    count=0
    [ -d "$dir" ] || return 0
    for file in "$dir"/*.yml; do
        [ -f "$file" ] || continue
        tmp="$file.tmp-prices"
        # Only top-level keys (no indentation) are touched.
        if ! awk -v mult="$multiplier" '
            function num(line) { sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/["\047[:space:]]/, "", line); return line }
            FNR == NR {
                if ($0 ~ /^price:/) price = num($0)
                if ($0 ~ /^szydlowskiBasePrice:/) base = num($0)
                next
            }
            FNR == 1 {
                if (base == "") base = price
                if (base !~ /^[0-9]+([.][0-9]+)?$/) exit 2
                target = sprintf("%d", base * mult + 0.5)
            }
            /^price:/ { print "price: " target; next }
            /^szydlowskiBasePrice:/ { next }
            { print }
            END { if (base != "" && target != "") print "szydlowskiBasePrice: " base }
        ' "$file" "$file" > "$tmp"; then
            rm -f "$tmp"
            printf '[qa-prices] Skipped %s: no numeric price.\n' "$file"
            continue
        fi
        cat "$tmp" > "$file"
        rm -f "$tmp"
        count=$((count + 1))
    done
    printf '[qa-prices] %s: %s files, price = base x %s.\n' "$dir" "$count" "$multiplier"
}

patch_dir "$qa_dir/newGuns" "$gun_multiplier"
patch_dir "$qa_dir/ammo" "$ammo_multiplier"
