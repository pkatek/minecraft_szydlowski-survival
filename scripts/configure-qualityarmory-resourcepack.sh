#!/bin/sh
# Uruchamiany przed startem Paper. Ustawia w QualityArmory naszą paczkę
# zasobów (broń QA + iskry rzadkości + poziomy enchantów XI+), którą plugin
# wysyła graczom przy wejściu. QualityArmory wysyła paczkę tak, że kasuje
# inne paczki serwera, dlatego wszystko jest w jednej paczce.
#
# Zmienia tylko klucze top-level DefaultResourcepackOverride i
# DefaultResourcepack (razem z ewentualną sekcją wersji pod nim).
set -eu

url=${QA_RESOURCEPACK_URL:-https://github.com/pkatek/szydlowski-survival-resourcepack/releases/latest/download/szydlowski-survival.zip}
config="${SERVER_DIR:-/data}/plugins/QualityArmory/config.yml"

case "$url" in
    https://*) ;;
    *)
        printf 'QA_RESOURCEPACK_URL must be an https:// URL.\n' >&2
        exit 1
        ;;
esac

# QualityArmory tworzy config przy pierwszym starcie; ustawimy go przy następnym.
if [ ! -f "$config" ]; then
    printf '[qa-pack] %s does not exist yet; resource pack will be set on the next start.\n' "$config"
    exit 0
fi

tmp="$config.tmp-pack"
awk -v url="$url" '
    skip && /^[ \t]/ { next }        # dzieci starej sekcji DefaultResourcepack
    { skip = 0 }
    /^DefaultResourcepackOverride:/ { print "DefaultResourcepackOverride: true"; seen_o = 1; next }
    /^DefaultResourcepack:/ { print "DefaultResourcepack: \047" url "\047"; seen_p = 1; skip = 1; next }
    { print }
    END {
        if (!seen_o) print "DefaultResourcepackOverride: true"
        if (!seen_p) print "DefaultResourcepack: \047" url "\047"
    }
' "$config" > "$tmp"
cat "$tmp" > "$config"
rm -f "$tmp"
printf '[qa-pack] QualityArmory sends %s\n' "$url"
