#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

ctl="$repo/bin/omarchy-ctl"
export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$HOME/.local/state"
export PI_CODING_AGENT_DIR="$tmp/pi"
mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$PI_CODING_AGENT_DIR" "$tmp/bin"

# 1. Verify every module implements the required contract and parses cleanly.
count=0
for mod_dir in "$repo/omarchy/modules"/*; do
  [[ -d $mod_dir ]] || continue
  [[ -r "$mod_dir/module.sh" ]] || fail "missing module.sh in $mod_dir"
  bash -n "$mod_dir/module.sh"
  (
    source "$repo/omarchy/lib/common.sh"
    MODULE_ID=$(basename -- "$mod_dir")
    MODULE_DIR="$mod_dir"
    source "$mod_dir/module.sh"
    [[ -n ${MODULE_DESC:-} ]] || fail "missing MODULE_DESC in $MODULE_ID"
    [[ ${MODULE_PRIVILEGE:-} =~ ^(user|sudo|interactive)$ ]] || fail "bad MODULE_PRIVILEGE in $MODULE_ID"
    declare -F mod_check >/dev/null || fail "missing mod_check in $MODULE_ID"
    declare -F mod_plan >/dev/null || fail "missing mod_plan in $MODULE_ID"
    declare -F mod_apply >/dev/null || fail "missing mod_apply in $MODULE_ID"
  )
  count=$((count + 1))
done
(( count >= 20 )) || fail "expected >= 20 modules, got $count"

# 2. Verify CLI list, filtering, bare apply guard, fleet list, and tty guard.
bash "$ctl" --help >/dev/null
bash "$ctl" list > "$tmp/list.out"
grep -q '19-ssh-mesh' "$tmp/list.out" || fail 'list missing 19-ssh-mesh'
bash "$ctl" list --user > "$tmp/list-user.out"
grep -q '18-megasync' "$tmp/list-user.out" || fail 'list --user missing 18-megasync'
! grep -q '20-mdns-sshd' "$tmp/list-user.out" || fail 'list --user included sudo module'
bash "$ctl" list --privileged > "$tmp/list-priv.out"
grep -q '20-mdns-sshd' "$tmp/list-priv.out" || fail 'list --privileged missing 20-mdns-sshd'
bash "$ctl" list --tag ssh > "$tmp/list-ssh.out"
grep -q '19-ssh-mesh' "$tmp/list-ssh.out" || fail 'list --tag ssh failed'

if bash "$ctl" apply >/dev/null 2>&1; then
  fail 'bare apply without scope should be refused'
fi

bash "$ctl" fleet list > "$tmp/fleet.out"
grep -q 'linux-left' "$tmp/fleet.out" || fail 'fleet list missing linux-left'
bash "$ctl" fleet list --hosts linux-right,linux-test > "$tmp/fleet-sub.out"
grep -q 'x570s-aorus-master' "$tmp/fleet-sub.out" || fail 'fleet --hosts filter failed'
if bash "$ctl" fleet apply mdns-sshd >/dev/null 2>&1; then
  fail 'fleet apply on sudo module without --tty should be refused'
fi

# 3. Verify local SKIP_MODULES override works cleanly.
mkdir -p "$XDG_CONFIG_HOME/dotfiles"
printf 'SKIP_MODULES=(shell-idle)\n' > "$XDG_CONFIG_HOME/dotfiles/omarchy-ctl.local.conf"
bash "$ctl" check shell-idle > "$tmp/skip.out"
grep -q 'skipped via' "$tmp/skip.out" || fail 'SKIP_MODULES did not skip shell-idle'
rm -f "$XDG_CONFIG_HOME/dotfiles/omarchy-ctl.local.conf"

# 4. Verify 14-pi-packages apply with mocked pi binary.
cat > "$tmp/bin/pi" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HOME/pi-calls"
python3 - "$PI_CODING_AGENT_DIR/settings.json" "$2" <<'PY'
import json, os, sys
p, pkg = sys.argv[1], sys.argv[2]
data = json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {}
pkgs = data.setdefault("packages", [])
if pkg not in pkgs:
    pkgs.append(pkg)
with open(p, "w", encoding="utf-8") as f:
    json.dump(data, f)
PY
MOCK
chmod +x "$tmp/bin/pi"
mkdir -p "$XDG_CONFIG_HOME/omarchy/defaults"
printf 'pi\n' > "$XDG_CONFIG_HOME/omarchy/defaults/agent"
printf '{"packages":["npm:@narumitw/pi-usage"]}\n' > "$PI_CODING_AGENT_DIR/settings.json"
PATH="$tmp/bin:$PATH" bash "$ctl" apply pi-packages >/dev/null
PATH="$tmp/bin:$PATH" bash "$ctl" check pi-packages >/dev/null
[[ $(wc -l < "$HOME/pi-calls") == 3 ]] || fail 'expected 3 missing pi package installs'

printf 'omarchy-ctl core tests passed (%d modules verified).\n' "$count"
