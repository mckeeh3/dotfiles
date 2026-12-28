#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$XDG_CONFIG_HOME/omarchy"

printf '{"bar":{"position":"top"},"idle":{"screensaver":150,"lock":300},"version":1}\n' \
  > "$XDG_CONFIG_HOME/omarchy/shell.json"

bash "$repo/bin/omarchy-ctl" apply shell-idle >/dev/null
bash "$repo/bin/omarchy-ctl" check shell-idle >/dev/null
grep -q '"position": "top"' "$XDG_CONFIG_HOME/omarchy/shell.json"
bash "$repo/bin/omarchy-ctl" apply shell-idle | grep -q 'already configured'
echo '10-shell-idle module test passed.'
