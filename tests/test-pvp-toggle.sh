#!/bin/sh
# Static check: per-player PvP toggle in the Skript PvP rules.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sk="$repo_dir/scripts/full-armor-pvp.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

for needle in 'command /pvp' '{szydlowski.pvp.off::' '{szydlowski.pvp.lastcombat::' '30 seconds'; do
    grep -qF "$needle" "$sk" || fail "full-armor-pvp.sk is missing: $needle"
done

# New players start with PvP off: a first-join handler must set the flag.
awk '
    /^on first join/ { in_first = 1; next }
    /^[^[:space:]#]/ { in_first = 0 }
    in_first && /set \{szydlowski\.pvp\.off::/ { found = 1 }
    END { exit !found }
' "$sk" || fail "no 'on first join' handler sets {szydlowski.pvp.off::...}"

# The full-armor requirement was removed: only /pvp on/off decides.
if grep -qF "victim's helmet" "$sk" || grep -qF 'pełną zbroję' "$sk"; then
    fail "full-armor-pvp.sk must not require full armor any more"
fi

printf 'pvp toggle: OK\n'
