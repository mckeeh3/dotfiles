MODULE_DESC="Incoming SSH (sshd) and Avahi mDNS _ssh._tcp advertising"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="network,ssh"

mod_check() {
  if ! command -v systemctl >/dev/null 2>&1; then
    mod_info 'systemctl not available' 'service.sshd'
    return 0
  fi
  local svc
  for svc in sshd.service avahi-daemon.service; do
    if systemctl is-enabled --quiet "$svc" 2>/dev/null && systemctl is-active --quiet "$svc" 2>/dev/null; then
      mod_ok 'enabled and active' "service.${svc%.service}"
    else
      mod_missing 'not enabled+active (run omarchy-ctl apply mdns-sshd)' "service.${svc%.service}"
    fi
  done

  local avahi_ssh_file="" svc_file
  shopt -s nullglob
  for svc_file in "$ETC_DIR/avahi/services"/*.service; do
    if [[ -r $svc_file ]] && grep -q '_ssh\._tcp' "$svc_file"; then
      avahi_ssh_file=$svc_file
      break
    fi
  done
  if [[ -n $avahi_ssh_file ]]; then
    mod_ok "$avahi_ssh_file advertises _ssh._tcp" 'network.avahi-ssh'
  else
    mod_missing "no _ssh._tcp service file in $ETC_DIR/avahi/services (run omarchy-ctl apply mdns-sshd)" 'network.avahi-ssh'
  fi
}

mod_plan() {
  printf 'Would run: bash omarchy/mdns/setup.sh --apply\n'
  printf '(Installs missing avahi/openssh, writes /etc/avahi/services/ssh2.service, enables sshd + avahi-daemon)\n'
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/mdns/setup.sh" --apply
}
