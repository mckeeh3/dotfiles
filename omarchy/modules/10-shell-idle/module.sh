MODULE_DESC="Omarchy shell idle timings (screensaver 600s, lock 660s)"
MODULE_PRIVILEGE="user"
MODULE_TAGS="desktop,shell"

mod_check() {
  local shell_json="$CONFIG_HOME/omarchy/shell.json"
  if [[ -f $shell_json ]]; then
    local idle_state
    idle_state=$(python3 - "$shell_json" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1], encoding="utf-8"))
    idle = data.get("idle", {})
    print(f"{idle.get('screensaver')} {idle.get('lock')}")
except Exception as e:
    print(f"ERROR {e}")
PY
)
    if [[ $idle_state == '600 660' ]]; then
      mod_ok 'screensaver=600, lock=660' 'shell.idle'
    else
      mod_drift "screensaver/lock is '$idle_state' (expected 600 660)" 'shell.idle'
    fi
  else
    mod_missing "$shell_json not found" 'shell.idle'
  fi
}

mod_plan() {
  printf 'Would merge idle.screensaver=600 and idle.lock=660 into %s/omarchy/shell.json\n' "$CONFIG_HOME"
}

mod_apply() {
  require_non_root
  local target="$CONFIG_HOME/omarchy/shell.json"
  refuse_symlink_or_special "$target"
  mkdir -p -- "$(dirname -- "$target")"

  local tmp
  tmp=$(mktemp "$CONFIG_HOME/omarchy/shell.json.dotfiles.XXXXXXXX")
  trap 'rm -f -- "${tmp:-}"; trap - RETURN' RETURN

  python3 - "$target" "$tmp" <<'PY'
import json, os, sys

src, dst = sys.argv[1], sys.argv[2]
data = json.load(open(src, encoding="utf-8")) if os.path.exists(src) else {"version": 1}
idle = data.setdefault("idle", {})
idle["screensaver"] = 600
idle["lock"] = 660
with open(dst, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PY

  python3 -m json.tool "$tmp" >/dev/null
  if [[ -f $target ]]; then
    backup_existing_file "$target"
    chmod --reference="$target" "$tmp" 2>/dev/null || chmod 600 "$tmp"
  else
    chmod 600 "$tmp"
  fi
  mv -fT -- "$tmp" "$target"
  printf 'Updated: %s\n' "$target"
}
