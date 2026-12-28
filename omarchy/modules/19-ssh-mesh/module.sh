MODULE_DESC="Passwordless Ed25519 SSH keypair and fleet authorized_keys mesh"
MODULE_PRIVILEGE="user"
MODULE_TAGS="network,ssh"

mod_check() {
  local key="$HOME/.ssh/id_ed25519"
  local pub="$HOME/.ssh/id_ed25519.pub"
  local auth="$HOME/.ssh/authorized_keys"

  if [[ ! -f $key || ! -f $pub ]]; then
    mod_missing '~/.ssh/id_ed25519 keypair not found (run omarchy-ctl apply ssh-mesh)' 'ssh.keypair'
    return 0
  fi
  if command -v ssh-keygen >/dev/null 2>&1; then
    if ! ssh-keygen -y -P "" -f "$key" >/dev/null 2>&1; then
      mod_drift '~/.ssh/id_ed25519 requires a passphrase' 'ssh.keypair'
      return 0
    fi
  fi
  local pub_blob
  pub_blob=$(awk '{print $1 " " $2}' "$pub")
  if [[ -f $auth ]] && grep -Fq -- "$pub_blob" "$auth"; then
    local count
    count=$(grep -cE '^[[:space:]]*ssh-' "$auth" || true)
    mod_ok "passwordless id_ed25519 ready ($count authorized_keys entries)" 'ssh.keypair'
  else
    mod_drift '~/.ssh/id_ed25519.pub not present in ~/.ssh/authorized_keys' 'ssh.keypair'
  fi
}

mod_plan() {
  printf 'Would ensure passwordless ~/.ssh/id_ed25519 exists locally and add its public key to ~/.ssh/authorized_keys\n'
  printf 'For all-to-all fleet sync across omarchy/fleet.conf, run: bin/omarchy-ctl fleet apply ssh-mesh\n'
}

_ssh_merge_authorized_keys() {
  python3 - "$@" <<'PY'
import os, pathlib, sys

ssh_dir = pathlib.Path.home() / ".ssh"
ssh_dir.mkdir(mode=0o700, exist_ok=True)
os.chmod(ssh_dir, 0o700)
auth = ssh_dir / "authorized_keys"
existing = auth.read_text(encoding="utf-8").splitlines() if auth.exists() else []
seen = set()
for line in existing:
    parts = line.split()
    if len(parts) >= 2 and not line.lstrip().startswith("#"):
        seen.add((parts[0], parts[1]))

added = 0
out = list(existing)
for pub_line in sys.argv[1:]:
    parts = pub_line.strip().split()
    if len(parts) >= 2 and (parts[0], parts[1]) not in seen:
        out.append(pub_line.strip())
        seen.add((parts[0], parts[1]))
        added += 1

auth.write_text("\n".join(out) + ("\n" if out else ""), encoding="utf-8")
os.chmod(auth, 0o600)
print(f"added={added} total={len(out)}")
PY
}

mod_apply() {
  require_non_root
  mkdir -p -m 700 -- "$HOME/.ssh"
  chmod 700 -- "$HOME/.ssh"
  local key="$HOME/.ssh/id_ed25519"
  local pub="$HOME/.ssh/id_ed25519.pub"
  if [[ ! -f $key ]]; then
    ssh-keygen -t ed25519 -N "" -C "${USER:-$(id -un)}@$(hostname)" -f "$key" >/dev/null
    printf 'Generated: %s\n' "$key"
  fi
  local pub_line
  pub_line=$(<"$pub")
  _ssh_merge_authorized_keys "$pub_line"
}

# Coordinated fleet action: invoked by `bin/omarchy-ctl fleet apply ssh-mesh`.
# Never moves private keys across machines; generates locally and distributes public keys only.
mod_fleet_apply() {
  local fleet_rows=("$@")
  local aliases=() hosts=() pubkeys=()
  local row a h t pub

  printf '==> Step 1: Ensure passwordless id_ed25519 and collect public keys\n'
  for row in "${fleet_rows[@]}"; do
    IFS=$'\t' read -r a h t <<< "$row"
    aliases+=("$a")
    hosts+=("$h")
    pub=$(run_on_host "$a" "$h" 0 'set -e; mkdir -p -m 700 "$HOME/.ssh"; [ -f "$HOME/.ssh/id_ed25519" ] || ssh-keygen -t ed25519 -N "" -C "$(id -un)@$(hostname)" -f "$HOME/.ssh/id_ed25519" >/dev/null; cat "$HOME/.ssh/id_ed25519.pub"')
    printf '  %-14s %s\n' "$a" "$(awk '{print $1, substr($2,1,16)"...", $3}' <<<"$pub")"
    pubkeys+=("$pub")
  done

  printf '==> Step 2: Distribute %d public keys to all fleet hosts\n' "${#pubkeys[@]}"
  local payload="" k
  for k in "${pubkeys[@]}"; do
    payload+="$k"$'\n'
  done
  local i remote_merge
  remote_merge=$(cat <<'REMOTE_PY'
python3 - <<'PY'
import os, pathlib, sys
ssh_dir = pathlib.Path.home() / ".ssh"
ssh_dir.mkdir(mode=0o700, exist_ok=True)
os.chmod(ssh_dir, 0o700)
auth = ssh_dir / "authorized_keys"
existing = auth.read_text(encoding="utf-8").splitlines() if auth.exists() else []
seen = {(l.split()[0], l.split()[1]) for l in existing if len(l.split()) >= 2 and not l.lstrip().startswith("#")}
added = 0
out = list(existing)
for raw in sys.stdin.read().splitlines():
    parts = raw.strip().split()
    if len(parts) >= 2 and (parts[0], parts[1]) not in seen:
        out.append(raw.strip())
        seen.add((parts[0], parts[1]))
        added += 1
auth.write_text("\n".join(out) + ("\n" if out else ""), encoding="utf-8")
os.chmod(auth, 0o600)
print(f"added={added} total={len(out)}")
PY
REMOTE_PY
)
  for i in "${!aliases[@]}"; do
    a=${aliases[i]}
    h=${hosts[i]}
    if is_local_fleet_host "$a" "$h"; then
      out=$(printf '%s' "$payload" | bash -c "$remote_merge")
    else
      out=$(printf '%s' "$payload" | ssh -o BatchMode=yes -o ConnectTimeout=5 "$a" "$remote_merge")
    fi
    printf '  %-14s %s\n' "$a" "$out"
  done

  printf '==> Step 3: Verify %dx%d passwordless SSH mesh\n' "${#aliases[@]}" "${#aliases[@]}"
  local targets_str="${aliases[*]}" rc=0
  for i in "${!aliases[@]}"; do
    a=${aliases[i]}
    h=${hosts[i]}
    out=$(run_on_host "$a" "$h" 0 "ok=0; fail=0; for t in $targets_str; do if ssh -o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new \"\$t\" hostname >/dev/null 2>&1; then ok=\$((ok+1)); else fail=\$((fail+1)); echo \"FAIL:\$t\"; fi; done; echo \"OK=\$ok FAIL=\$fail\"")
    printf '  %-14s %s\n' "$a" "$(tr '\n' ' ' <<<"$out")"
    grep -q 'FAIL=0' <<<"$out" || rc=1
  done
  return "$rc"
}
