MODULE_DESC="UFW firewall enabled with LAN-scoped SSH, mDNS, and Syncthing rules"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="network,security"

mod_check() {
  if ! command -v systemctl >/dev/null 2>&1; then
    mod_info 'systemctl not available' 'network.ufw'
    return 0
  fi
  if systemctl is-enabled --quiet ufw.service 2>/dev/null &&
     grep -Eq '^ENABLED=yes$' "$ETC_DIR/ufw/ufw.conf" 2>/dev/null; then
    mod_ok 'ufw.service enabled and ENABLED=yes' 'network.ufw'
  else
    mod_drift 'ufw.service not enabled or /etc/ufw/ufw.conf ENABLED!=yes (run omarchy-ctl apply ufw-lan)' 'network.ufw'
  fi
}

mod_plan() {
  local lan="${UFW_LAN_CIDR:-192.168.0.0/16}"
  printf 'Would add LAN-scoped UFW rules for %s:\n' "$lan"
  printf '  ufw limit from %s to any port 22 proto tcp\n' "$lan"
  printf '  ufw allow from %s to any port 5353 proto udp\n' "$lan"
  printf '  ufw allow from %s to any port 22000\n' "$lan"
  printf '  ufw allow from %s to any port 21027 proto udp\n' "$lan"
  printf '  ufw --force enable\n'
}

mod_apply() {
  require_non_root
  command -v ufw >/dev/null 2>&1 || { printf 'ufw is required.\n' >&2; return 1; }
  local lan="${UFW_LAN_CIDR:-192.168.0.0/16}"
  if command -v ss >/dev/null 2>&1; then
    local non_lan
    non_lan=$(ss -tnH state established '( sport = :22 )' 2>/dev/null | awk '{print $5}' | grep -Ev '^(192\.168\.|127\.|\[::1\])' || true)
    if [[ -n $non_lan ]]; then
      printf 'Refusing to apply LAN-only UFW rules while non-LAN SSH session is active:\n%s\n' "$non_lan" >&2
      return 1
    fi
  fi
  sudo ufw limit from "$lan" to any port 22 proto tcp comment 'ssh (LAN, rate limited)'
  sudo ufw allow from "$lan" to any port 5353 proto udp comment 'mdns (LAN)'
  sudo ufw allow from "$lan" to any port 22000 comment 'syncthing (LAN)'
  sudo ufw allow from "$lan" to any port 21027 proto udp comment 'syncthing discovery (LAN)'
  sudo ufw --force enable
}
