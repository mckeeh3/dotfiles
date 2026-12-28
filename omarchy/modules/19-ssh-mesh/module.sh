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
  printf 'For all-to-all 9-PC mesh setup (8 Omarchy PCs + mac-2022), run:\n'
  printf '  ./bin/ssh-mesh-setup --preview\n'
  printf '  ./bin/ssh-mesh-setup --sync-config\n'
  printf '  (or: ssh2 --setup-mesh --sync-config / bin/omarchy-ctl fleet apply ssh-mesh)\n'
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
# Delegates to the portable Bash 3.2+ `bin/ssh-mesh-setup` tool (covers all 9 PCs
# including imac-2019, mac-2016, and macOS mac-2022).
mod_fleet_apply() {
  local fleet_rows=("$@")
  # If user filtered hosts via --hosts/--tag, pass them through; otherwise sync all 9 mesh PCs.
  local total_fleet
  total_fleet=$(read_fleet_hosts | wc -l)
  if (( ${#fleet_rows[@]} < total_fleet )); then
    local csv="" row a h t
    for row in "${fleet_rows[@]}"; do
      IFS=$'\t' read -r a h t <<< "$row"
      csv="${csv:+${csv},}${a}"
    done
    bash "$REPO_DIR/bin/ssh-mesh-setup" --hosts "$csv" --sync-config
  else
    bash "$REPO_DIR/bin/ssh-mesh-setup" --sync-config
  fi
}
