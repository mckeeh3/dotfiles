#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: bash omarchy/themes/stellar/setup.sh [--apply]' \
    'Preview by default; --apply merges Stellar selection contrast colors into ~/.config/omarchy/themes/stellar/colors.toml' \
    'and reapplies Stellar without changing the wallpaper.'
}

case "${1:-}" in
  '') apply=0 ;;
  --apply) apply=1 ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 1 ;;
esac
(( $# <= 1 )) || { usage >&2; exit 1; }

if (( EUID == 0 )); then
  printf 'Run as your normal user, not root.\n' >&2
  exit 1
fi

dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
src="$dir/colors.toml"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
theme_dir="$config_home/omarchy/themes/stellar"
target="$theme_dir/colors.toml"

[[ -r $src ]] || { printf 'Missing tracked palette: %s\n' "$src" >&2; exit 1; }

if [[ ! -d $theme_dir ]]; then
  printf 'Stellar theme is not installed at %s.\n' "$theme_dir" >&2
  printf 'Install it first: omarchy theme install https://github.com/cicorias/omarchy-stellar-theme\n' >&2
  exit 1
fi

if [[ -L $target || ( -e $target && ! -f $target ) ]]; then
  printf 'Refusing to modify symlink or non-regular file: %s\n' "$target" >&2
  exit 1
fi

tmp=$(mktemp)
trap 'rm -f -- "$tmp"' EXIT

# Merge only the three selection keys into an existing palette so custom colors survive.
if [[ -f $target ]]; then
  python3 - "$target" "$tmp" <<'PY'
import re, sys

src_path, out_path = sys.argv[1], sys.argv[2]
desired = {
    "selection": '"#f0f6fc"',
    "selection_background": '"#f0f6fc"',
    "selection_foreground": '"#0d1117"',
}
text = open(src_path, encoding="utf-8").read()
lines = text.splitlines(keepends=True)
seen = set()
out = []
key_re = re.compile(r'^(\s*)(selection(?:_background|_foreground)?)\s*=.*?(?:\r?\n)?$')

for line in lines:
    m = key_re.match(line)
    if m:
        indent, key = m.group(1), m.group(2)
        if key not in seen:
            out.append(f"{indent}{key} = {desired[key]}\n")
            seen.add(key)
        continue
    out.append(line)

missing = [k for k in ("selection", "selection_background", "selection_foreground") if k not in seen]
if missing:
    if out and not out[-1].endswith("\n"):
        out[-1] += "\n"
    for k in missing:
        out.append(f"{k} = {desired[k]}\n")

with open(out_path, "w", encoding="utf-8") as f:
    f.writelines(out)
PY
else
  cp -- "$src" "$tmp"
fi

palette_current=0
if [[ -f $target ]] && cmp -s -- "$target" "$tmp"; then
  palette_current=1
fi

active_theme=
if command -v omarchy >/dev/null 2>&1; then
  active_theme=$(OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}" omarchy theme current 2>/dev/null || true)
fi

gum_env="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme/gum_env.lua"
gum_current=1
if [[ -r $gum_env ]]; then
  if ! grep -q 'GUM_CONFIRM_SELECTED_FOREGROUND.*#0d1117' "$gum_env" ||
     ! grep -q 'GUM_CONFIRM_SELECTED_BACKGROUND.*#f0f6fc' "$gum_env"; then
    gum_current=0
  fi
fi

need_reapply=0
if (( ! palette_current || ! gum_current )) || [[ ${active_theme,,} != stellar ]]; then
  need_reapply=1
fi

if (( palette_current && ! need_reapply )); then
  printf 'Stellar selection contrast is already configured and active.\n'
  exit 0
fi

if (( ! apply )); then
  if (( ! palette_current )); then
    printf 'Would update selection contrast keys in: %s\n' "$target"
  else
    printf 'Palette already matches: %s\n' "$target"
  fi
  if (( need_reapply )); then
    printf 'Would run: OMARCHY_THEME_SKIP_BACKGROUND=1 omarchy theme set stellar\n'
  fi
  printf 'Run with --apply to make these changes.\n'
  exit 0
fi

if (( ! palette_current )); then
  if [[ -f $target ]]; then
    backup=$(mktemp -d "$config_home/omarchy/themes/stellar-colors.bak.XXXXXXXX")
    cp -a -- "$target" "$backup/colors.toml"
    printf 'Palette backup: %s/colors.toml\n' "$backup"
  fi
  install -m 644 -- "$tmp" "$target"
  printf 'Updated: %s\n' "$target"
fi

if (( need_reapply )); then
  command -v omarchy >/dev/null 2>&1 || { printf 'omarchy CLI is required to apply the theme.\n' >&2; exit 1; }
  OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}" OMARCHY_THEME_SKIP_BACKGROUND=1 omarchy theme set stellar
  printf 'Applied Stellar theme (wallpaper preserved).\n'
fi
