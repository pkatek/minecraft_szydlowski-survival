#!/bin/sh
# Static check: hearts below the name and a PvP mark next to it.
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sk="$repo_dir/scripts/napis.sk"

fail() {
    printf 'FAIL: %s\n' "$1" >&2
    exit 1
}

[ -f "$sk" ] || fail "missing scripts/napis.sk"
for needle in 'setdisplay below_name serca' 'team add pvp_wl' 'team add pvp_wyl' 'every second' \
    'ceil(health of {_p})' '{szydlowski.pvp.off::%{_u}%}' 'seeFriendlyInvisibles false'; do
    grep -qF "$needle" "$sk" || fail "napis.sk is missing: $needle"
done
# Commands only on change: both console commands sit behind a comparison with the cached value.
grep -qF 'if {_old} is not {_hp}:' "$sk" || fail "napis.sk must update hearts only on change"
grep -qF 'if {_oldteam} is not {_team}:' "$sk" || fail "napis.sk must update the team only on change"

printf 'napis: OK\n'
