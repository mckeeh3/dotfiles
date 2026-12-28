MODULE_DESC="MEGAsync tray-wait systemd drop-in and autostart check"
MODULE_PRIVILEGE="user"
MODULE_DEPS="06-shared-apps"
MODULE_TAGS="services,sync"

mod_check() {
  local mega_dropin="$CONFIG_HOME/systemd/user/app-megasync@autostart.service.d/wait-for-tray.conf"
  if [[ -f $mega_dropin && ! -L $mega_dropin ]] && cmp -s -- "$REPO_DIR/omarchy/megasync/wait-for-tray.conf" "$mega_dropin"; then
    mod_ok 'wait-for-tray.conf matches repo' 'megasync.dropin'
  elif [[ -e $mega_dropin || -L $mega_dropin ]]; then
    mod_drift 'wait-for-tray.conf differs from repo' 'megasync.dropin'
  else
    mod_missing 'wait-for-tray.conf not installed (run omarchy-ctl apply megasync)' 'megasync.dropin'
  fi

  if [[ -f "$CONFIG_HOME/autostart/megasync.desktop" ]]; then
    mod_ok '~/.config/autostart/megasync.desktop present' 'megasync.autostart'
  else
    mod_missing 'megasync.desktop missing (enable launch-at-startup in MEGAsync)' 'megasync.autostart'
  fi
}

mod_plan() {
  bash "$REPO_DIR/omarchy/megasync/setup.sh"
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/megasync/setup.sh" --apply
}
