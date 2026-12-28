MODULE_DESC="Per-user Syncthing systemd service"
MODULE_PRIVILEGE="user"
MODULE_DEPS="06-shared-apps"
MODULE_TAGS="services,sync"

mod_check() {
  if ! command -v systemctl >/dev/null 2>&1; then
    mod_info 'systemctl not available' 'service.syncthing'
    return 0
  fi
  if systemctl --user is-enabled --quiet syncthing.service 2>/dev/null &&
     systemctl --user is-active --quiet syncthing.service 2>/dev/null; then
    mod_ok 'user service enabled and active' 'service.syncthing'
  else
    mod_missing 'user syncthing.service not enabled+active (run omarchy-ctl apply syncthing)' 'service.syncthing'
  fi
}

mod_plan() {
  bash "$REPO_DIR/omarchy/syncthing/setup.sh"
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/syncthing/setup.sh" --apply
}
