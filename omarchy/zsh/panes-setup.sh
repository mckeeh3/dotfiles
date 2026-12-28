#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: bash omarchy/zsh/panes-setup.sh [--apply]' \
    'Preview by default; --apply configures Zsh as the default pane shell for installed multiplexers (Zellij and Herdr).'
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

zsh_bin="${ZSH_BIN:-/usr/bin/zsh}"
[[ -x $zsh_bin ]] || { printf 'Zsh executable not found at %s. Install zsh first.\n' "$zsh_bin" >&2; exit 1; }

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
zellij_config="${ZELLIJ_CONFIG_FILE:-${ZELLIJ_CONFIG_DIR:-$config_home/zellij}/config.kdl}"
herdr_config="${HERDR_CONFIG_PATH:-$config_home/herdr/config.toml}"

tmp_dir=$(mktemp -d)
trap 'rm -rf -- "$tmp_dir"' EXIT

check_regular_or_missing() {
  local path=$1
  if [[ -L $path || ( -e $path && ! -f $path ) ]]; then
    printf 'Refusing to modify symlink or non-regular file: %s\n' "$path" >&2
    exit 1
  fi
}

pending=0

# --- Zellij ---
if command -v zellij >/dev/null 2>&1; then
  check_regular_or_missing "$zellij_config"
  zellij_tmp="$tmp_dir/zellij.kdl"
  python3 - "$zellij_config" "$zellij_tmp" "$zsh_bin" <<'PY'
import os, re, sys

src, dst, zsh_bin = sys.argv[1], sys.argv[2], sys.argv[3]
target_line = f'default_shell "{zsh_bin}"\n'
lines = open(src, encoding="utf-8").readlines() if os.path.exists(src) else []
pattern = re.compile(r'^(\s*)default_shell\s+.*(?:\r?\n)?$')

out = []
replaced = False
for line in lines:
    m = pattern.match(line)
    if m and not line.lstrip().startswith("//"):
        if not replaced:
            out.append(f'{m.group(1)}default_shell "{zsh_bin}"\n')
            replaced = True
        continue
    out.append(line)

if not replaced:
    if out and not out[-1].endswith("\n"):
        out[-1] += "\n"
    out.append(target_line)

with open(dst, "w", encoding="utf-8") as f:
    f.writelines(out)
PY

  if [[ -f $zellij_config ]] && cmp -s -- "$zellij_config" "$zellij_tmp"; then
    printf 'Already configured (Zellij): %s\n' "$zellij_config"
  elif (( ! apply )); then
    printf 'Would configure Zellij default_shell in: %s\n' "$zellij_config"
    pending=1
  else
    mkdir -p -- "$(dirname -- "$zellij_config")"
    if [[ -f $zellij_config ]]; then
      backup=$(mktemp -d "${zellij_config}.bak.XXXXXXXX")
      cp -a -- "$zellij_config" "$backup/config.kdl"
      printf 'Backup: %s/config.kdl\n' "$backup"
    fi
    mv -fT -- "$zellij_tmp" "$zellij_config"
    printf 'Updated (Zellij): %s\n' "$zellij_config"
  fi
else
  printf 'Skipped (Zellij not installed).\n'
fi

# --- Herdr ---
if command -v herdr >/dev/null 2>&1; then
  check_regular_or_missing "$herdr_config"
  herdr_tmp="$tmp_dir/herdr.toml"
  python3 - "$herdr_config" "$herdr_tmp" "$zsh_bin" <<'PY'
import os, re, sys

src, dst, zsh_bin = sys.argv[1], sys.argv[2], sys.argv[3]
lines = open(src, encoding="utf-8").readlines() if os.path.exists(src) else []
section_re = re.compile(r'^\s*\[([^\]]+)\]\s*(?:#.*)?$')
key_re = re.compile(r'^(\s*)default_shell\s*=.*(?:\r?\n)?$')

out = []
in_terminal = False
found_terminal = False
wrote_key = False

for line in lines:
    sec = section_re.match(line)
    if sec:
        if in_terminal and not wrote_key:
            out.append(f'default_shell = "{zsh_bin}"\n')
            wrote_key = True
        in_terminal = (sec.group(1).strip() == "terminal")
        if in_terminal:
            found_terminal = True
        out.append(line)
        continue
    if in_terminal:
        m = key_re.match(line)
        if m:
            if not wrote_key:
                out.append(f'{m.group(1)}default_shell = "{zsh_bin}"\n')
                wrote_key = True
            continue
    out.append(line)

if in_terminal and not wrote_key:
    if out and not out[-1].endswith("\n"):
        out[-1] += "\n"
    out.append(f'default_shell = "{zsh_bin}"\n')
    wrote_key = True
elif not found_terminal:
    if out:
        if not out[-1].endswith("\n"):
            out[-1] += "\n"
        out.append("\n")
    out.append("[terminal]\n")
    out.append(f'default_shell = "{zsh_bin}"\n')

with open(dst, "w", encoding="utf-8") as f:
    f.writelines(out)
PY

  if [[ -f $herdr_config ]] && cmp -s -- "$herdr_config" "$herdr_tmp"; then
    printf 'Already configured (Herdr): %s\n' "$herdr_config"
  elif (( ! apply )); then
    printf 'Would configure Herdr [terminal].default_shell in: %s\n' "$herdr_config"
    pending=1
  else
    mkdir -p -- "$(dirname -- "$herdr_config")"
    if [[ -f $herdr_config ]]; then
      backup=$(mktemp -d "${herdr_config}.bak.XXXXXXXX")
      cp -a -- "$herdr_config" "$backup/config.toml"
      printf 'Backup: %s/config.toml\n' "$backup"
    fi
    mv -fT -- "$herdr_tmp" "$herdr_config"
    printf 'Updated (Herdr): %s\n' "$herdr_config"
    if herdr server reload-config >/dev/null 2>&1; then
      printf 'Reloaded running Herdr server config.\n'
    else
      printf 'Note: Herdr server was not reloaded (none running or reload unavailable).\n'
    fi
  fi
else
  printf 'Skipped (Herdr not installed).\n'
fi

if (( ! apply && pending )); then
  printf 'Run with --apply to write these changes.\n'
fi
