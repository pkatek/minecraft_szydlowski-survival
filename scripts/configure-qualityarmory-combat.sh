#!/bin/sh
# Uruchamiany przed startem Paper. Osłabia broń QualityArmory:
#  * wyłącza natychmiastowe zabijanie strzałem w głowę
#    (Enable_Headshot_Instantkill: false w plugins/QualityArmory/config.yml),
#  * ustawia każdej broni mnożnik obrażeń za trafienie w głowę
#    (headshotMultiplier = QA_HEADSHOT_MULTIPLIER, domyślnie 1.3; QA ma 3.5),
#  * ustawia obrażenia broni tak, żeby nie była mocniejsza od zwykłej broni:
#      damage = min(szydlowskiBaseDamage * QA_GUN_DAMAGE_MULTIPLIER,
#                   QA_GUN_MAX_SHOT_DAMAGE / pociski_na_strzał,       (5; łuk: 6)
#                   QA_GUN_MAX_DPS / (strzały_na_sekundę * pociski),  (10; miecz diamentowy: 11)
#                   QA_GUN_MAX_HEADSHOT_DAMAGE / (mnożnik_głowy * pociski)) (10 = 5 serc)
#    Wartości w punktach zdrowia (2 = 1 serce); gracz ma 20.
#    Pistolety (weapontype: PISTOL) mają własny mnożnik QA_PISTOL_DAMAGE_MULTIPLIER (1.0).
#    strzały na sekundę: automat 2 * firerate (QA strzela co 10/firerate ticków),
#    pozostałe 1 / delayForShoot (domyślnie 0.3 s), ale najwyżej 2 — tyle
#    realnie wychodzi z klikania.
#
# Idempotentny jak ceny: pierwsze uruchomienie zapisuje obrażenia pluginu jako
# szydlowskiBaseDamage, każde kolejne liczy damage od nich. Przepisanie pliku
# odświeża mtime, więc QualityArmory nie przywraca swoich wartości.
set -eu

damage_multiplier=${QA_GUN_DAMAGE_MULTIPLIER:-0.6}
pistol_multiplier=${QA_PISTOL_DAMAGE_MULTIPLIER:-1.0}
headshot_multiplier=${QA_HEADSHOT_MULTIPLIER:-1.3}
max_shot=${QA_GUN_MAX_SHOT_DAMAGE:-5}
max_dps=${QA_GUN_MAX_DPS:-10}
max_head=${QA_GUN_MAX_HEADSHOT_DAMAGE:-10}
qa_dir="${SERVER_DIR:-/data}/plugins/QualityArmory"

for value in "$damage_multiplier" "$pistol_multiplier" "$headshot_multiplier" "$max_shot" "$max_dps" "$max_head"; do
    if ! awk -v m="$value" 'BEGIN { exit !(m ~ /^[0-9]+([.][0-9]+)?$/ && m > 0) }'; then
        printf 'QA_GUN_DAMAGE_MULTIPLIER, QA_PISTOL_DAMAGE_MULTIPLIER, QA_HEADSHOT_MULTIPLIER, QA_GUN_MAX_SHOT_DAMAGE, QA_GUN_MAX_DPS and QA_GUN_MAX_HEADSHOT_DAMAGE must be positive numbers (e.g. 0.6).\n' >&2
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
        if ! awk -v mult="$damage_multiplier" -v pmult="$pistol_multiplier" -v hs="$headshot_multiplier" -v maxshot="$max_shot" -v maxdps="$max_dps" -v maxhead="$max_head" '
            function num(line) { sub(/^[^:]*:[[:space:]]*/, "", line); gsub(/["\047[:space:]]/, "", line); return line }
            FNR == NR {
                if ($0 ~ /^damage:/) dmg = num($0)
                if ($0 ~ /^szydlowskiBaseDamage:/) base = num($0)
                if ($0 ~ /^isAutomatic:/) auto = num($0)
                if ($0 ~ /^firerate:/) rate = num($0)
                if ($0 ~ /^delayForShoot:/) delay = num($0)
                if ($0 ~ /^bullets-per-shot:/) pellets = num($0)
                if ($0 ~ /^weapontype:/) wtype = num($0)
                next
            }
            FNR == 1 {
                if (base == "") base = dmg
                if (base !~ /^[0-9]+([.][0-9]+)?$/) exit 2
                if (pellets !~ /^[0-9]+$/ || pellets < 1) pellets = 1
                if (auto == "true" && rate ~ /^[0-9]+$/ && rate > 0) sps = 2 * rate
                else if (delay ~ /^[0-9]+([.][0-9]+)?$/ && delay > 0) sps = 1 / delay
                else sps = 1 / 0.3
                if (auto != "true" && sps > 2) sps = 2
                d = base * (wtype == "PISTOL" ? pmult : mult)
                if (maxshot / pellets < d) d = maxshot / pellets
                if (maxdps / (sps * pellets) < d) d = maxdps / (sps * pellets)
                if (maxhead / (hs * pellets) < d) d = maxhead / (hs * pellets)
                # W dół do 0.01 (limity nie mogą zostać przekroczone przez
                # zaokrąglenie); +1e-9 chroni przed 2.1 -> 2.09 z arytmetyki float.
                target = sprintf("%.2f", int(d * 100 + 1e-9) / 100)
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
printf '[qa-combat] %s guns: damage = min(base x %s, shot <= %s, DPS <= %s, headshot <= %s), headshot x %s, instakill off.\n' "$count" "$damage_multiplier" "$max_shot" "$max_dps" "$max_head" "$headshot_multiplier"
