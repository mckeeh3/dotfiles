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

dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$dir/../lib/common.sh"
require_non_root

src="$dir/wait-for-tray.conf"
# SHA-256 of the original repo drop-in, before the tray wait became optional.
legacy_sha256=b9ff942f66cd684cd77045e57555ec5a62d0540047fcb2abc3ead6894520160c
dropin_dir="$CONFIG_HOME/systemd/user/app-megasync@autostart.service.d"
dest="$dropin_dir/wait-for-tray.conf"
autostart="$CONFIG_HOME/autostart/megasync.desktop"

[[ -r $src ]] || { printf 'Missing source drop-in: %s\n' "$src" >&2; exit 1; }

if [[ ! -f $autostart ]]; then
  printf 'Note: %s not found yet. Open MEGAsync and enable launch-at-startup.\n' "$autostart"
fi

for parent in "$CONFIG_HOME/systemd" "$CONFIG_HOME/systemd/user" "$dropin_dir"; do
  if [[ -L $parent || ( -e $parent && ! -d $parent ) ]]; then
    printf 'Refusing symlink or non-directory: %s\n' "$parent" >&2
    exit 1
  fi
done
refuse_symlink_or_special "$dest"

upgrade=0
if [[ -f $dest ]]; then
  if cmp -s -- "$src" "$dest"; then
    printf 'Already installed: %s\n' "$dest"
    exit 0
  fi
  checksum=$(sha256sum < "$dest")
  if [[ ${checksum%% *} != "$legacy_sha256" ]]; then
    printf 'Conflict: %s differs from the repo; inspect and merge manually.\n' "$dest" >&2
    exit 1
  fi
  upgrade=1
fi

if (( ! apply )); then
  if (( upgrade )); then
    printf 'Would back up and update: %s\n' "$dest"
  else
    printf 'Would install: %s\n' "$dest"
  fi
  printf 'Would run: systemctl --user daemon-reload\n'
  printf 'Review %s, then run with --apply.\n' "$src"
  exit 0
fi

if (( upgrade )); then
  backup_existing_file "$dest"
fi
install -Dm644 -- "$src" "$dest"
if command -v systemctl >/dev/null 2>&1; then
  systemctl --user daemon-reload
fi
printf 'Installed: %s\n' "$dest"
printf 'Log out and back in, then verify with: systemctl --user show app-megasync@autostart.service -p ActiveState -p DropInPaths\n'
