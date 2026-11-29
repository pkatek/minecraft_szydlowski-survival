#!/bin/sh
# Uruchamiany przed startem Paper. Osłabia broń QualityArmory:
#  * wyłącza natychmiastowe zabijanie strzałem w głowę
#    (Enable_Headshot_Instantkill: false w plugins/QualityArmory/config.yml),
#  * ustawia każdej broni mnożnik obrażeń za trafienie w głowę
#    (headshotMultiplier = QA_HEADSHOT_MULTIPLIER, domyślnie 1.5; QA ma 3.5),
#  * mnoży obrażenia broni (damage = szydlowskiBaseDamage * QA_GUN_DAMAGE_MULTIPLIER).
#
# Idempotentny jak ceny: pierwsze uruchomienie zapisuje obrażenia pluginu jako
# szydlowskiBaseDamage, każde kolejne liczy damage od nich. Przepisanie pliku
# odświeża mtime, więc QualityArmory nie przywraca swoich wartości.
set -eu

damage_multiplier=${QA_GUN_DAMAGE_MULTIPLIER:-0.7}
headshot_multiplier=${QA_HEADSHOT_MULTIPLIER:-1.5}
qa_dir="${SERVER_DIR:-/data}/plugins/QualityArmory"

for value in "$damage_multiplier" "$headshot_multiplier"; do
    if ! awk -v m="$value" 'BEGIN { exit !(m ~ /^[0-9]+([.][0-9]+)?$/ && m > 0) }'; then
        printf 'QA_GUN_DAMAGE_MULTIPLIER and QA_HEADSHOT_MULTIPLIER must be positive numbers (e.g. 0.7).\n' >&2
        exit 1
    fi
done

if [ ! -d "$qa_dir" ]; then
    printf '[qa-combat] %s does not exist yet; settings will be applied on the next start.\n' "$qa_dir"
    exit 0
fi

config="$qa_dir/config.yml"
if [ -f "$config" ]; then
    awk '
        /^Enable_Headshot_Instantkill:/ { print "Enable_Headshot_Instantkill: false"; seen = 1; next }
        { print }
        END { if (!seen) print "Enable_Headshot_Instantkill: false" }
    ' "$config" > "$config.tmp-combat"
    cat "$config.tmp-combat" > "$config"
    rm -f "$config.tmp-combat"
fi

count=0
if [ -d "$qa_dir/newGuns" ]; then
    for file in "$qa_dir"/newGuns/*.yml; do
        [ -f "$file" ] || continue
        tmp="$file.tmp-combat"
        # Tylko klucze top-level (bez wcięcia).
        if ! awk -v mult="$damage_multiplier" -v hs="$headshot_multiplier" '
            function num(line) { sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/["\047[:space:]]/, "", line); return line }
            FNR == NR {
                if ($0 ~ /^damage:/) dmg = num($0)
                if ($0 ~ /^szydlowskiBaseDamage:/) base = num($0)
                next
            }
            FNR == 1 {
                if (base == "") base = dmg
                if (base !~ /^[0-9]+([.][0-9]+)?$/) exit 2
                target = sprintf("%.2f", base * mult)
                sub(/0+$/, "", target); sub(/[.]$/, "", target)
            }
            /^damage:/ { print "damage: " target; next }
            /^szydlowskiBaseDamage:/ { next }
            /^headshotMultiplier:/ { next }
            { print }
            END {
                if (target != "") {
                    print "szydlowskiBaseDamage: " base
                    print "headshotMultiplier: " hs
                }
            }
        ' "$file" "$file" > "$tmp"; then
            rm -f "$tmp"
            printf '[qa-combat] Skipped %s: no numeric damage.\n' "$file"
            continue
        fi
        cat "$tmp" > "$file"
        rm -f "$tmp"
        count=$((count + 1))
    done
fi
printf '[qa-combat] %s guns: damage = base x %s, headshot x %s, headshot instakill off.\n' "$count" "$damage_multiplier" "$headshot_multiplier"
