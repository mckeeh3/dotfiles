MODULE_DESC="Hyprland gaps (2/2) and slide window animations"
MODULE_PRIVILEGE="user"
MODULE_TAGS="desktop,hyprland"

mod_check() {
  local looknfeel="$CONFIG_HOME/hypr/looknfeel.lua"
  if [[ -f $looknfeel ]]; then
    local active
    active=$(grep -v '^[[:space:]]*--' "$looknfeel" || true)
    if grep -Eq '\bgaps_in[[:space:]]*=[[:space:]]*2\b' <<<"$active" &&
       grep -Eq '\bgaps_out[[:space:]]*=[[:space:]]*2\b' <<<"$active" &&
       grep -Eq 'hl\.animation\([^)]*windowsIn[^)]*4\.1[^)]*slide' <<<"$active" &&
       grep -Eq 'hl\.animation\([^)]*windowsOut[^)]*1\.49[^)]*slide' <<<"$active"; then
      mod_ok 'gaps 2/2 and slide animations configured' 'hypr.looknfeel'
    else
      mod_drift 'gaps or window animations differ from baseline (run omarchy-ctl apply hypr-looknfeel)' 'hypr.looknfeel'
    fi
  else
    mod_missing "$looknfeel not found" 'hypr.looknfeel'
  fi
}

mod_plan() {
  printf 'Would merge marked dotfiles window appearance block (gaps 2/2, slide animations) into %s/hypr/looknfeel.lua\n' "$CONFIG_HOME"
}

mod_apply() {
  require_non_root
  local target="$CONFIG_HOME/hypr/looknfeel.lua"
  refuse_symlink_or_special "$target"
  mkdir -p -- "$(dirname -- "$target")"

  local tmp
  tmp=$(mktemp "$CONFIG_HOME/hypr/looknfeel.lua.dotfiles.XXXXXXXX")
  trap 'rm -f -- "${tmp:-}"; trap - RETURN' RETURN

  python3 - "$target" "$tmp" <<'PY'
import os, re, sys

src, dst = sys.argv[1], sys.argv[2]
block = """-- BEGIN dotfiles window appearance
hl.config({
  general = {
    gaps_in = 2,
    gaps_out = 2,
  },
})

hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "slide" })
-- END dotfiles window appearance
"""

text = open(src, encoding="utf-8").read() if os.path.exists(src) else ""
pattern = re.compile(r'-- BEGIN dotfiles window appearance.*?-- END dotfiles window appearance\r?\n?', re.S)
if pattern.search(text):
    new_text = pattern.sub(block, text, count=1)
else:
    if text and not text.endswith("\n"):
        text += "\n"
    sep = "\n" if text.strip() else ""
    new_text = text + sep + block

with open(dst, "w", encoding="utf-8") as f:
    f.write(new_text)
PY

  if command -v luac >/dev/null 2>&1; then
    luac -p "$tmp"
  fi
  [[ -f $target ]] && backup_existing_file "$target"
  mv -fT -- "$tmp" "$target"
  printf 'Updated: %s\n' "$target"
  if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload >/dev/null
    hyprctl configerrors
  fi
}
