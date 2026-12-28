MODULE_DESC="Stellar theme and dark selection contrast override"
MODULE_PRIVILEGE="user"
MODULE_TAGS="desktop,theme"

mod_check() {
  local active_theme=""
  if command -v omarchy >/dev/null 2>&1; then
    active_theme=$(omarchy theme current 2>/dev/null | head -n1 || true)
  fi
  if [[ ${active_theme,,} == stellar ]]; then
    mod_ok 'Stellar' 'theme.active'
  elif [[ -n $active_theme ]]; then
    mod_drift "$active_theme (expected Stellar)" 'theme.active'
  else
    mod_info 'unable to determine active theme' 'theme.active'
  fi

  local stellar_colors="$CONFIG_HOME/omarchy/themes/stellar/colors.toml"
  if [[ -f $stellar_colors ]]; then
    if grep -Eq '^[[:space:]]*selection[[:space:]]*=[[:space:]]*"#f0f6fc"' "$stellar_colors" &&
       grep -Eq '^[[:space:]]*selection_background[[:space:]]*=[[:space:]]*"#f0f6fc"' "$stellar_colors" &&
       grep -Eq '^[[:space:]]*selection_foreground[[:space:]]*=[[:space:]]*"#0d1117"' "$stellar_colors"; then
      mod_ok 'selection contrast colors set (#0d1117 on #f0f6fc)' 'theme.stellar-contrast'
    else
      mod_drift 'missing dark selection_foreground (run omarchy-ctl apply theme-stellar)' 'theme.stellar-contrast'
    fi
  else
    mod_missing "$stellar_colors not found" 'theme.stellar-contrast'
  fi
}

mod_plan() {
  if [[ ! -d "$CONFIG_HOME/omarchy/themes/stellar" ]]; then
    printf 'Would install Stellar: omarchy theme install https://github.com/cicorias/omarchy-stellar-theme\n'
  else
    bash "$REPO_DIR/omarchy/themes/stellar/setup.sh"
  fi
}

mod_apply() {
  require_non_root
  if [[ ! -e "$CONFIG_HOME/omarchy/themes/stellar" && ! -L "$CONFIG_HOME/omarchy/themes/stellar" ]]; then
    command -v omarchy >/dev/null 2>&1 || { printf 'omarchy CLI required to install Stellar.\n' >&2; return 1; }
    omarchy theme install https://github.com/cicorias/omarchy-stellar-theme
  fi
  bash "$REPO_DIR/omarchy/themes/stellar/setup.sh" --apply
}
