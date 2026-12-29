#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
mkdir -p "$HOME" "$tmp/bin" "$tmp/remote-a" "$tmp/remote-b"

# 1. Local module check/plan/apply via omarchy-ctl
if bash "$repo/bin/omarchy-ctl" check ssh-mesh >/dev/null 2>&1; then
  fail 'expected missing ssh keypair'
fi
bash "$repo/bin/omarchy-ctl" plan ssh-mesh >/dev/null
bash "$repo/bin/omarchy-ctl" apply ssh-mesh >/dev/null
bash "$repo/bin/omarchy-ctl" check ssh-mesh >/dev/null
[[ -f "$HOME/.ssh/id_ed25519" && -f "$HOME/.ssh/id_ed25519.pub" ]] || fail 'missing generated keypair'
[[ $(stat -c '%a' "$HOME/.ssh/authorized_keys") == 600 ]] || fail 'bad authorized_keys mode'
bash "$repo/bin/omarchy-ctl" apply ssh-mesh | grep -q 'already configured' || fail 'not idempotent'

# 2. Portable bin/ssh-mesh-setup offline tests (including macOS user override & --sync-config)
bash -n "$repo/bin/ssh-mesh-setup"
bash "$repo/bin/ssh-mesh-setup" --help >/dev/null
bash "$repo/ssh2" --setup-mesh --help >/dev/null

# Keep the mock local hostname distinct from the fake remotes on any test runner.
export MOCK_LOCAL_HOST=mesh-test-local
cat > "$tmp/hosts.conf" <<EOF
local-pc   $MOCK_LOCAL_HOST   linux
imac-2019  imac-2019     linux
mac-2022   mac-2022      macos
EOF
cat > "$tmp/ssh2.config" <<'EOF'
local-pc 192.168.7.127
imac-2019 192.168.7.60
mac-2022 192.168.7.237
EOF

# Seed an existing non-fleet key on remote-a to confirm preservation.
mkdir -p -m 700 "$tmp/remote-a/.ssh"
printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExistingKeepMeKey00000000000000000000000000 herdr-mobile\n' \
  > "$tmp/remote-a/.ssh/authorized_keys"

# Mock ssh executes remote sh commands in isolated per-host HOME directories!
cat > "$tmp/bin/ssh" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
# Handle ssh -G <host>
if [[ ${1:-} == -G ]]; then
  exit 1
fi
target=""
cmd=""
while (( $# )); do
  case "$1" in
    -o|-l|-p|-i) shift 2 ;;
    -*) shift ;;
    *)
      if [[ -z $target ]]; then
        target=$1
      else
        cmd="$*"
        break
      fi
      shift
      ;;
  esac
done

case "$target" in
  *192.168.7.60|imac-2019) rhome="$MOCK_REMOTE_A"; ruser="hxmc"; rhost=imac-2019 ;;
  hugh@192.168.7.237|hugh@mac-2022|mac-2022) rhome="$MOCK_REMOTE_B"; ruser="hugh"; rhost=mac-2022 ;;
  *192.168.7.127|local-pc) rhome="$HOME"; ruser="hxmc"; rhost="$MOCK_LOCAL_HOST" ;;
  *) echo "Permission denied (publickey,password)." >&2; exit 255 ;;
esac

HOME="$rhome" MOCK_REMOTE_USER="$ruser" MOCK_REMOTE_HOST="$rhost" sh -c "$cmd"
MOCK
cat > "$tmp/bin/hostname" <<'MOCK'
#!/usr/bin/env bash
set -eu
printf '%s\n' "${MOCK_REMOTE_HOST:-$MOCK_LOCAL_HOST}"
MOCK
cat > "$tmp/bin/id" <<'MOCK'
#!/usr/bin/env bash
if [[ ${1:-} == -un && -n ${MOCK_REMOTE_USER:-} ]]; then
  printf '%s\n' "$MOCK_REMOTE_USER"
else
  /usr/bin/id "$@"
fi
MOCK
chmod +x "$tmp/bin/ssh" "$tmp/bin/hostname" "$tmp/bin/id"

export MOCK_REMOTE_A="$tmp/remote-a" MOCK_REMOTE_B="$tmp/remote-b"
export SSH_MESH_HOSTS_FILE="$tmp/hosts.conf" SSH_MESH_SSH2_CONFIG="$tmp/ssh2.config"

# Preview mode must work cleanly without mutating remote-b.
PATH="$tmp/bin:$PATH" bash "$repo/bin/ssh-mesh-setup" --preview --user mac-2022=hugh > "$tmp/preview.out"
grep -q 'Preview summary: 3 ready, 0 need 1-time bootstrap, 0 unreachable.' "$tmp/preview.out" || {
  cat "$tmp/preview.out" >&2
  fail 'unexpected preview output'
}
[[ ! -e "$tmp/remote-b/.ssh/id_ed25519" ]] || fail 'preview mutated remote-b'

# Full mesh run with --sync-config and --user mac-2022=hugh.
PATH="$tmp/bin:$PATH" bash "$repo/bin/ssh-mesh-setup" --sync-config --user mac-2022=hugh --batch > "$tmp/apply.out"
grep -q 'OK=3 FAIL=0' "$tmp/apply.out" || {
  cat "$tmp/apply.out" >&2
  fail 'mesh verify did not report OK=3 FAIL=0'
}
[[ -f "$tmp/remote-a/.ssh/id_ed25519.pub" && -f "$tmp/remote-b/.ssh/id_ed25519.pub" ]] || fail 'missing remote generated keys'
# remote-a must preserve existing herdr-mobile key + have all 3 mesh keys (4 total).
grep -q 'herdr-mobile' "$tmp/remote-a/.ssh/authorized_keys" || fail 'lost existing key on remote-a'
[[ $(grep -c '^ssh-ed25519 ' "$tmp/remote-a/.ssh/authorized_keys") == 4 ]] || fail 'expected 4 keys on remote-a'
[[ $(grep -c '^ssh-ed25519 ' "$tmp/remote-b/.ssh/authorized_keys") == 3 ]] || fail 'expected 3 keys on remote-b'
[[ $(grep -c '^ssh-ed25519 ' "$HOME/.ssh/authorized_keys") == 3 ]] || fail 'expected 3 keys on local'
grep -q 'User hugh' "$tmp/remote-a/.ssh/config" || fail 'missing User hugh override in synced config on remote-a'
grep -q 'User hxmc' "$tmp/remote-b/.ssh/config" || fail 'missing User hxmc override in synced config on remote-b'
grep -q 'HostName 192.168.7.237' "$tmp/remote-b/.ssh/config" || fail 'missing HostName in synced config'

# Idempotent rerun must not duplicate keys in authorized_keys.
PATH="$tmp/bin:$PATH" bash "$repo/bin/ssh-mesh-setup" --sync-config --user mac-2022=hugh --batch >/dev/null
[[ $(grep -c '^ssh-ed25519 ' "$tmp/remote-a/.ssh/authorized_keys") == 4 ]] || fail 'rerun duplicated keys'

echo '19-ssh-mesh module and bin/ssh-mesh-setup tests passed.'
