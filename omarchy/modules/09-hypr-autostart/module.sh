MODULE_DESC="Hyprland login apps (Zen ws 1, Ghostty/Zellij dotfiles ws 4)"
MODULE_PRIVILEGE="user"
MODULE_DEPS="04-ghostty 07-browser-zen"
MODULE_TAGS="desktop,hyprland"

mod_check() {
  local autostart="$CONFIG_HOME/hypr/autostart.lua"
  if [[ -f $autostart ]]; then
    if grep -Fq 'zen-browser' "$autostart" && grep -Fq 'zellij attach --create dotfiles' "$autostart"; then
      mod_ok 'Zen (ws 1) and Ghostty/Zellij dotfiles (ws 4) configured' 'hypr.autostart'
    else
      mod_drift 'missing dotfiles login apps block (run omarchy-ctl apply hypr-autostart)' 'hypr.autostart'
    fi
  else
    mod_missing "$autostart not found" 'hypr.autostart'
  fi
}

mod_plan() {
  printf 'Would merge marked dotfiles login apps block into %s/hypr/autostart.lua\n' "$CONFIG_HOME"
}

mod_apply() {
  require_non_root
  local target="$CONFIG_HOME/hypr/autostart.lua"
  refuse_symlink_or_special "$target"
  mkdir -p -- "$(dirname -- "$target")"

  local tmp
  tmp=$(mktemp "$CONFIG_HOME/hypr/autostart.lua.dotfiles.XXXXXXXX")
  trap 'rm -f -- "${tmp:-}"; trap - RETURN' RETURN

  python3 - "$target" "$tmp" <<'PY'
import os, re, sys

src, dst = sys.argv[1], sys.argv[2]
block = """-- BEGIN dotfiles login apps
hl.on("hyprland.start", function()
  -- Direct launches let Hyprland track PIDs for these startup-only rules.
  hl.exec_cmd("zen-browser", { workspace = "1 silent" })
  hl.exec_cmd("ghostty --gtk-single-instance=false -e zellij attach --create dotfiles", { workspace = "4 silent" })
end)
-- END dotfiles login apps
"""

text = open(src, encoding="utf-8").read() if os.path.exists(src) else ""
pattern = re.compile(r'-- BEGIN dotfiles login apps.*?-- END dotfiles login apps\r?\n?', re.S)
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
