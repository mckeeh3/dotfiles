#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$HOME"

if bash "$repo/bin/omarchy-ctl" check ssh-mesh >/dev/null 2>&1; then
  echo 'FAIL: expected missing ssh keypair' >&2; exit 1
fi
bash "$repo/bin/omarchy-ctl" plan ssh-mesh >/dev/null
bash "$repo/bin/omarchy-ctl" apply ssh-mesh >/dev/null
bash "$repo/bin/omarchy-ctl" check ssh-mesh >/dev/null
[[ -f "$HOME/.ssh/id_ed25519" && -f "$HOME/.ssh/id_ed25519.pub" ]]
[[ $(stat -c '%a' "$HOME/.ssh/authorized_keys") == 600 ]]
bash "$repo/bin/omarchy-ctl" apply ssh-mesh | grep -q 'already configured'
echo '19-ssh-mesh module test passed.'
