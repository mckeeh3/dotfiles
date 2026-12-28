#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$XDG_CONFIG_HOME/hypr"
unset HYPRLAND_INSTANCE_SIGNATURE

printf '%s\n' '-- Keep existing startup' > "$XDG_CONFIG_HOME/hypr/autostart.lua"
bash "$repo/bin/omarchy-ctl" apply --no-deps hypr-autostart >/dev/null
bash "$repo/bin/omarchy-ctl" check hypr-autostart >/dev/null
grep -q 'Keep existing startup' "$XDG_CONFIG_HOME/hypr/autostart.lua"
grep -q 'zen-browser' "$XDG_CONFIG_HOME/hypr/autostart.lua"
grep -q 'zellij attach --create dotfiles' "$XDG_CONFIG_HOME/hypr/autostart.lua"
bash "$repo/bin/omarchy-ctl" apply --no-deps hypr-autostart | grep -q 'already configured'
echo '09-hypr-autostart module test passed.'
