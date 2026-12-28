MODULE_DESC="Default Pi agent preference and global Pi packages"
MODULE_PRIVILEGE="user"
MODULE_TAGS="agents,dev"

_pi_desired_packages() {
  local line pkg
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    read -r pkg _ <<< "$line"
    [[ -n $pkg ]] || continue
    printf '%s\n' "$pkg"
  done < "$MODULE_DIR/packages.txt"
}

_pi_missing_packages() {
  local pi_settings="$PI_DIR/settings.json"
  mapfile -t desired < <(_pi_desired_packages)
  if [[ ! -f $pi_settings ]]; then
    printf '%s\n' "${desired[@]}"
    return 0
  fi
  python3 - "$pi_settings" "${desired[@]}" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
installed = set()
for entry in data.get("packages", []):
    src = entry.get("source", "") if isinstance(entry, dict) else str(entry)
    if src.startswith("npm:"):
        src = src[4:]
    if src.startswith("@"):
        idx = src.find("@", 1)
        if idx != -1:
            src = src[:idx]
    else:
        src = src.split("@", 1)[0]
    installed.add(src)
for p in sys.argv[2:]:
    if p not in installed:
        print(p)
PY
}

mod_check() {
  local default_agent_file="$CONFIG_HOME/omarchy/defaults/agent"
  if [[ -f $default_agent_file ]] && [[ $(tr -d '[:space:]' < "$default_agent_file") == pi ]]; then
    mod_ok 'pi' 'agents.default'
  elif [[ -f $default_agent_file ]]; then
    mod_drift "$(tr -d '[:space:]' < "$default_agent_file") (expected pi)" 'agents.default'
  else
    mod_missing "$default_agent_file not found" 'agents.default'
  fi

  local pi_settings="$PI_DIR/settings.json"
  if [[ ! -f $pi_settings ]]; then
    mod_missing "$pi_settings not found" 'agents.pi-packages'
    return 0
  fi
  mapfile -t missing < <(_pi_missing_packages)
  if (( ${#missing[@]} == 0 )); then
    mod_ok 'all 4 global Pi packages configured' 'agents.pi-packages'
  else
    mod_missing "missing global Pi packages: ${missing[*]}" 'agents.pi-packages'
  fi
}

mod_plan() {
  mapfile -t missing < <(_pi_missing_packages)
  local pkg
  for pkg in "${missing[@]+"${missing[@]}"}"; do
    [[ -n $pkg ]] || continue
    printf 'Would run: pi install npm:%s\n' "$pkg"
  done
}

mod_apply() {
  require_non_root
  command -v pi >/dev/null 2>&1 || { printf 'pi CLI is required.\n' >&2; return 1; }
  local pi_settings="$PI_DIR/settings.json"
  [[ -f $pi_settings ]] && backup_existing_file "$pi_settings"
  mapfile -t missing < <(_pi_missing_packages)
  local pkg
  for pkg in "${missing[@]+"${missing[@]}"}"; do
    [[ -n $pkg ]] || continue
    pi install "npm:$pkg"
  done
}
