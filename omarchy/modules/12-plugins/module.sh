MODULE_DESC="Baseline Omarchy community plugins (plugins.txt)"
MODULE_PRIVILEGE="interactive"
MODULE_TAGS="desktop,plugins"

_plugins_manifest_ids() {
  local line pid
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    read -r pid _ <<< "$line"
    [[ -n $pid ]] || continue
    printf '%s\n' "$pid"
  done < "$MODULE_DIR/plugins.txt"
}

mod_check() {
  if ! command -v omarchy >/dev/null 2>&1; then
    mod_info 'omarchy CLI not available' 'plugins.community'
    return 0
  fi
  local plugin_json
  plugin_json=$(omarchy plugin list --json 2>/dev/null || true)
  if [[ $plugin_json != \[* ]]; then
    mod_info 'omarchy plugin list --json unavailable' 'plugins.community'
    return 0
  fi
  mapfile -t desired < <(_plugins_manifest_ids)
  local report
  report=$(python3 -c '
import json, sys
desired = sys.argv[1:]
items = json.load(sys.stdin)
by_id = {p.get("id"): p for p in items if isinstance(p, dict)}
missing = [pid for pid in desired if pid not in by_id]
disabled = [pid for pid in desired if pid in by_id and not by_id[pid].get("enabled")]
extra = sorted(
    p["id"] for p in items
    if isinstance(p, dict)
    and not p.get("firstParty", True)
    and p.get("enabled")
    and p.get("id") not in desired
    and p.get("id") != "io.voxtype.settings"
)
print("MISSING:" + ",".join(missing))
print("DISABLED:" + ",".join(disabled))
print("EXTRA:" + ",".join(extra))
' "${desired[@]}" <<<"$plugin_json")

  local p_missing p_disabled p_extra
  p_missing=$(printf '%s\n' "$report" | sed -n 's/^MISSING://p')
  p_disabled=$(printf '%s\n' "$report" | sed -n 's/^DISABLED://p')
  p_extra=$(printf '%s\n' "$report" | sed -n 's/^EXTRA://p')
  if [[ -z $p_missing && -z $p_disabled ]]; then
    mod_ok "all ${#desired[@]} baseline community plugins installed and enabled" 'plugins.community'
  else
    if [[ -n $p_missing ]]; then
      mod_missing "missing: ${p_missing//,/, }" 'plugins.community'
    fi
    if [[ -n $p_disabled ]]; then
      mod_drift "installed but disabled: ${p_disabled//,/, }" 'plugins.community'
    fi
  fi
  if [[ -n $p_extra ]]; then
    mod_info "additional enabled third-party plugins: ${p_extra//,/, }" 'plugins.extra'
  fi
}

mod_plan() {
  local plugin_json
  plugin_json=$(omarchy plugin list --json 2>/dev/null || echo '[]')
  local line pid url pos state
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    read -r pid url pos _ <<< "$line"
    [[ -n $pid ]] || continue
    state=$(python3 -c '
import json, sys
pid = sys.argv[1]
for p in json.load(sys.stdin):
    if isinstance(p, dict) and p.get("id") == pid:
        print("enabled" if p.get("enabled") else "disabled")
        sys.exit(0)
print("missing")
' "$pid" <<<"$plugin_json")
    case "$state" in
      missing) printf 'Would install: omarchy plugin add %s --enable%s\n' "$url" "${pos:+ (position $pos)}" ;;
      disabled) printf 'Would enable: omarchy plugin enable %s%s\n' "$pid" "${pos:+ $pos}" ;;
    esac
  done < "$MODULE_DIR/plugins.txt"
}

mod_apply() {
  require_non_root
  command -v omarchy >/dev/null 2>&1 || { printf 'omarchy CLI is required.\n' >&2; return 1; }
  local shell_json="$CONFIG_HOME/omarchy/shell.json"
  [[ -f $shell_json ]] && backup_existing_file "$shell_json"

  local plugin_json
  plugin_json=$(omarchy plugin list --json 2>/dev/null || echo '[]')
  local line pid url pos state
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    read -r pid url pos _ <<< "$line"
    [[ -n $pid ]] || continue
    state=$(python3 -c '
import json, sys
pid = sys.argv[1]
for p in json.load(sys.stdin):
    if isinstance(p, dict) and p.get("id") == pid:
        print("enabled" if p.get("enabled") else "disabled")
        sys.exit(0)
print("missing")
' "$pid" <<<"$plugin_json")
    case "$state" in
      missing)
        omarchy plugin add "$url" --enable
        [[ -n ${pos:-} ]] && omarchy plugin enable "$pid" "$pos"
        ;;
      disabled)
        if [[ -n ${pos:-} ]]; then
          omarchy plugin enable "$pid" "$pos"
        else
          omarchy plugin enable "$pid"
        fi
        ;;
    esac
  done < "$MODULE_DIR/plugins.txt"
}
