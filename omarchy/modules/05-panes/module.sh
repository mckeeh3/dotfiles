MODULE_DESC="Zsh as default pane shell for Zellij and Herdr"
MODULE_PRIVILEGE="user"
MODULE_DEPS="03-zsh"
MODULE_TAGS="core,shell"

mod_check() {
  local zellij_cfg="${ZELLIJ_CONFIG_FILE:-${ZELLIJ_CONFIG_DIR:-$CONFIG_HOME/zellij}/config.kdl}"
  if [[ -f $zellij_cfg ]] && grep -Eq '^[[:space:]]*default_shell[[:space:]]+"/usr/bin/zsh"' "$zellij_cfg"; then
    mod_ok 'default_shell "/usr/bin/zsh"' 'multiplexer.zellij'
  elif [[ -f $zellij_cfg ]]; then
    mod_drift 'default_shell is not "/usr/bin/zsh" (run omarchy-ctl apply panes)' 'multiplexer.zellij'
  else
    mod_missing "$zellij_cfg not found" 'multiplexer.zellij'
  fi

  local herdr_cfg="${HERDR_CONFIG_PATH:-$CONFIG_HOME/herdr/config.toml}"
  if command -v herdr >/dev/null 2>&1 || [[ -f $herdr_cfg ]]; then
    if [[ -f $herdr_cfg ]] && python3 - "$herdr_cfg" <<'PY'
import re, sys
in_term = False
for line in open(sys.argv[1], encoding="utf-8"):
    m = re.match(r'^\s*\[([^\]]+)\]\s*(?:#.*)?$', line)
    if m:
        in_term = (m.group(1).strip() == "terminal")
        continue
    if in_term and re.match(r'^\s*default_shell\s*=\s*"/usr/bin/zsh"\s*(?:#.*)?$', line):
        sys.exit(0)
sys.exit(1)
PY
    then
      mod_ok '[terminal] default_shell = "/usr/bin/zsh"' 'multiplexer.herdr'
    elif [[ -f $herdr_cfg ]]; then
      mod_drift '[terminal].default_shell is not "/usr/bin/zsh" (run omarchy-ctl apply panes)' 'multiplexer.herdr'
    else
      mod_missing "$herdr_cfg not found" 'multiplexer.herdr'
    fi
  else
    mod_info 'herdr not installed' 'multiplexer.herdr'
  fi
}

mod_plan() {
  bash "$REPO_DIR/omarchy/zsh/panes-setup.sh"
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/zsh/panes-setup.sh" --apply
}
