MODULE_DESC="Zen browser and default-browser associations"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="desktop,apps"

_zen_default_browser() {
  local val=""
  if command -v omarchy >/dev/null 2>&1; then
    val=$(omarchy default browser 2>/dev/null | head -n1 || true)
  fi
  if [[ -z $val ]] && command -v xdg-settings >/dev/null 2>&1; then
    val=$(env -u BROWSER xdg-settings get default-web-browser 2>/dev/null || true)
  fi
  printf '%s\n' "$val"
}

mod_check() {
  if command -v pacman >/dev/null 2>&1; then
    if pacman -Q zen-browser-bin >/dev/null 2>&1; then
      mod_ok 'zen-browser-bin installed' 'browser.zen-pkg'
    else
      mod_missing 'zen-browser-bin not installed (omarchy install browser zen)' 'browser.zen-pkg'
    fi
  else
    mod_info 'pacman not available' 'browser.zen-pkg'
  fi

  local cur
  cur=$(_zen_default_browser)
  if [[ $cur == zen || $cur == zen.desktop ]]; then
    mod_ok "$cur" 'browser.default'
  elif [[ -n $cur ]]; then
    mod_drift "$cur (expected zen / zen.desktop)" 'browser.default'
  else
    mod_info 'unable to determine default browser' 'browser.default'
  fi
}

mod_plan() {
  if command -v pacman >/dev/null 2>&1 && ! pacman -Q zen-browser-bin >/dev/null 2>&1; then
    printf 'Would run: omarchy install browser zen\n'
  fi
  local cur
  cur=$(_zen_default_browser)
  if [[ $cur != zen && $cur != zen.desktop ]]; then
    printf 'Would run: omarchy default browser zen\n'
  fi
}

mod_apply() {
  require_non_root
  command -v omarchy >/dev/null 2>&1 || { printf 'omarchy is required.\n' >&2; return 1; }
  if command -v pacman >/dev/null 2>&1 && ! pacman -Q zen-browser-bin >/dev/null 2>&1; then
    omarchy install browser zen
  fi
  local cur
  cur=$(_zen_default_browser)
  if [[ $cur != zen && $cur != zen.desktop ]]; then
    omarchy default browser zen
  fi
}
