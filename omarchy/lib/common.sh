# Shared helper library sourced by bin/omarchy-ctl and omarchy/modules/*/module.sh.
# Always keep helper functions idempotent and safe for temp-HOME offline tests.

if [[ -z ${OMARCHY_CTL_COMMON_LOADED:-} ]]; then
  OMARCHY_CTL_COMMON_LOADED=1

  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
  REPO_DIR="${REPO_DIR:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)}"
  MODULES_DIR="${MODULES_DIR:-$REPO_DIR/omarchy/modules}"
  FLEET_CONF="${FLEET_CONF:-$REPO_DIR/omarchy/fleet.conf}"
  CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
  STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
  CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
  PI_DIR="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
  CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
  SDKMAN_DIR="${SDKMAN_DIR:-$HOME/.sdkman}"
  ETC_DIR="${CHECK_ETC_DIR:-/etc}"

  CTL_OK_COUNT=0
  CTL_DRIFT_COUNT=0
  CTL_MISSING_COUNT=0
  CTL_INFO_COUNT=0
  CTL_ONLY_ISSUES="${CTL_ONLY_ISSUES:-0}"
  CTL_SILENT="${CTL_SILENT:-0}"
  CTL_LAST_STATUS="OK"

  # Machine-local overrides (outside Git): e.g. SKIP_MODULES=(09-hypr-autostart)
  SKIP_MODULES=()
  if [[ -r "$CONFIG_HOME/dotfiles/omarchy-ctl.local.conf" ]]; then
    # shellcheck disable=SC1091
    source "$CONFIG_HOME/dotfiles/omarchy-ctl.local.conf"
  fi
fi

ctl_reset_module_status() {
  CTL_LAST_STATUS="OK"
}

ctl_report() {
  local status=$1 area=$2 detail=$3
  case "$status" in
    OK)
      CTL_OK_COUNT=$((CTL_OK_COUNT + 1))
      ;;
    DRIFT)
      CTL_DRIFT_COUNT=$((CTL_DRIFT_COUNT + 1))
      CTL_LAST_STATUS="DRIFT"
      ;;
    MISSING)
      CTL_MISSING_COUNT=$((CTL_MISSING_COUNT + 1))
      [[ $CTL_LAST_STATUS == DRIFT ]] || CTL_LAST_STATUS="MISSING"
      ;;
    INFO)
      CTL_INFO_COUNT=$((CTL_INFO_COUNT + 1))
      ;;
    *)
      printf 'Internal error: unknown status %s\n' "$status" >&2
      return 1
      ;;
  esac
  if (( CTL_SILENT )); then
    return 0
  fi
  if (( CTL_ONLY_ISSUES )) && [[ $status == OK || $status == INFO ]]; then
    return 0
  fi
  printf '[%-7s] %-26s %s\n' "$status" "$area" "$detail"
}

mod_ok()      { ctl_report OK      "${2:-$MODULE_ID}" "$1"; }
mod_drift()   { ctl_report DRIFT   "${2:-$MODULE_ID}" "$1"; }
mod_missing() { ctl_report MISSING "${2:-$MODULE_ID}" "$1"; }
mod_info()    { ctl_report INFO    "${2:-$MODULE_ID}" "$1"; }

require_non_root() {
  if (( EUID == 0 )); then
    printf 'Run as your normal user, not root.\n' >&2
    return 1
  fi
}

refuse_symlink_or_special() {
  local path=$1
  if [[ -L $path || ( -e $path && ! -f $path ) ]]; then
    printf 'Refusing to modify symlink or non-regular file: %s\n' "$path" >&2
    return 1
  fi
}

backup_existing_file() {
  local target=$1
  local prefix=${2:-$target}
  if [[ -e $target || -L $target ]]; then
    local backup_dir
    backup_dir=$(mktemp -d "${prefix}.bak.XXXXXXXX")
    cp -a -- "$target" "$backup_dir/$(basename -- "$target")"
    printf 'Backup: %s/%s\n' "$backup_dir" "$(basename -- "$target")"
  fi
}

is_module_skipped() {
  local mod_id=$1
  local short_name=${mod_id#[0-9][0-9]-}
  local skip
  for skip in "${SKIP_MODULES[@]+"${SKIP_MODULES[@]}"}"; do
    if [[ $skip == "$mod_id" || $skip == "$short_name" ]]; then
      return 0
    fi
  done
  return 1
}

module_has_tag() {
  local want=$1
  local tags=${MODULE_TAGS:-}
  [[ ,$tags, == *",$want,"* ]]
}

# Print "alias<TAB>hostname<TAB>tags" for each entry in fleet.conf.
read_fleet_hosts() {
  local file=${1:-$FLEET_CONF}
  [[ -r $file ]] || { printf 'Fleet config not found: %s\n' "$file" >&2; return 1; }
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    read -r alias_name host_name tags _ <<< "$line"
    [[ -n ${alias_name:-} ]] || continue
    printf '%s\t%s\t%s\n' "$alias_name" "${host_name:-$alias_name}" "${tags:-}"
  done < "$file"
}

is_local_fleet_host() {
  local alias_name=$1 host_name=$2
  local local_host
  local_host=$(hostname 2>/dev/null || uname -n)
  [[ $local_host == "$host_name" || $local_host == "$alias_name" ]]
}
