#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: bash omarchy/megasync/setup.sh [--apply]' \
    'Preview by default; --apply installs the MEGAsync tray-wait systemd user drop-in and reloads systemd.'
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
src="$dir/wait-for-tray.conf"
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
dest="$config_home/systemd/user/app-megasync@autostart.service.d/wait-for-tray.conf"
autostart="$config_home/autostart/megasync.desktop"

[[ -r $src ]] || { printf 'Missing source drop-in: %s\n' "$src" >&2; exit 1; }

if [[ ! -f $autostart ]]; then
  printf 'Note: %s not found yet. Open MEGAsync and enable launch-at-startup.\n' "$autostart"
fi

if [[ -L $dest || -e $dest ]]; then
  if [[ ! -L $dest && -f $dest ]] && cmp -s -- "$src" "$dest"; then
    printf 'Already installed: %s\n' "$dest"
    exit 0
  fi
  printf 'Conflict: %s exists and differs (or is a symlink); inspect and merge manually.\n' "$dest" >&2
  exit 1
fi

if (( ! apply )); then
  printf 'Would install: %s\n' "$dest"
  printf 'Would run: systemctl --user daemon-reload\n'
  printf 'Review %s, then run with --apply.\n' "$src"
  exit 0
fi

install -Dm644 -- "$src" "$dest"
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload
fi
printf 'Installed: %s\n' "$dest"
printf 'Log out and back in, then verify with: systemctl --user show app-megasync@autostart.service -p ActiveState -p DropInPaths\n'
