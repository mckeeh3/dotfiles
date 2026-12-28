#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$XDG_CONFIG_HOME/hypr"
unset HYPRLAND_INSTANCE_SIGNATURE

cat > "$XDG_CONFIG_HOME/hypr/looknfeel.lua" <<'LUA'
-- Existing custom comment
hl.config({ decoration = { rounding = 8 } })
LUA

# Initially drifted
if bash "$repo/bin/omarchy-ctl" check 08-hypr-looknfeel >/dev/null 2>&1; then
  echo 'FAIL: expected drift before apply' >&2; exit 1
fi
bash "$repo/bin/omarchy-ctl" plan hypr-looknfeel >/dev/null
bash "$repo/bin/omarchy-ctl" apply hypr-looknfeel >/dev/null
bash "$repo/bin/omarchy-ctl" check hypr-looknfeel >/dev/null
grep -q 'rounding = 8' "$XDG_CONFIG_HOME/hypr/looknfeel.lua"
# Rerun is idempotent and does not duplicate block.
bash "$repo/bin/omarchy-ctl" apply hypr-looknfeel | grep -q 'already configured'
[[ $(grep -c 'BEGIN dotfiles window appearance' "$XDG_CONFIG_HOME/hypr/looknfeel.lua") == 1 ]]
echo '08-hypr-looknfeel module test passed.'
