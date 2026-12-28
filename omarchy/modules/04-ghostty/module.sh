MODULE_DESC="Ghostty Zsh include and default desktop terminal"
MODULE_PRIVILEGE="user"
MODULE_DEPS="03-zsh"
MODULE_TAGS="core,desktop,terminal"

mod_check() {
  local ghostty_cfg="$CONFIG_HOME/ghostty/config"
  local ghostty_line="config-file = \"$REPO_DIR/omarchy/ghostty-zsh.conf\""
  if [[ -f $ghostty_cfg ]] && grep -Fxq -- "$ghostty_line" "$ghostty_cfg"; then
    mod_ok 'includes repo omarchy/ghostty-zsh.conf' 'terminal.ghostty-zsh'
  elif [[ -f $ghostty_cfg ]]; then
    mod_drift 'missing repo ghostty-zsh.conf include (run omarchy-ctl apply ghostty)' 'terminal.ghostty-zsh'
  else
    mod_missing "$ghostty_cfg not found" 'terminal.ghostty-zsh'
  fi

  local xdg_terms="$CONFIG_HOME/xdg-terminals.list"
  if [[ -f $xdg_terms ]]; then
    local first_term
    first_term=$(awk 'NF && $1 !~ /^#/ { print $1; exit }' "$xdg_terms")
    if [[ $first_term == com.mitchellh.ghostty.desktop ]]; then
      mod_ok 'com.mitchellh.ghostty.desktop' 'terminal.default'
    else
      mod_drift "first entry is ${first_term:-empty} (expected com.mitchellh.ghostty.desktop)" 'terminal.default'
    fi
  else
    mod_missing "$xdg_terms not found" 'terminal.default'
  fi
}

mod_plan() {
  printf 'Would run: bash omarchy-zsh-setup.sh --ghostty\n'
  printf 'Would set com.mitchellh.ghostty.desktop first in %s/xdg-terminals.list\n' "$CONFIG_HOME"
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy-zsh-setup.sh" --ghostty

  local xdg_terms="$CONFIG_HOME/xdg-terminals.list"
  refuse_symlink_or_special "$xdg_terms"
  local first_term=""
  [[ -f $xdg_terms ]] && first_term=$(awk 'NF && $1 !~ /^#/ { print $1; exit }' "$xdg_terms")
  if [[ $first_term != com.mitchellh.ghostty.desktop ]]; then
    mkdir -p -- "$CONFIG_HOME"
    local tmp
    tmp=$(mktemp "$CONFIG_HOME/xdg-terminals.list.dotfiles.XXXXXXXX")
    trap 'rm -f -- "${tmp:-}"; trap - RETURN' RETURN
    {
      printf 'com.mitchellh.ghostty.desktop\n'
      if [[ -f $xdg_terms ]]; then
        grep -Fxv 'com.mitchellh.ghostty.desktop' "$xdg_terms" || true
      fi
    } > "$tmp"
    [[ -f $xdg_terms ]] && backup_existing_file "$xdg_terms"
    mv -fT -- "$tmp" "$xdg_terms"
    printf 'Updated: %s\n' "$xdg_terms"
  fi
}
