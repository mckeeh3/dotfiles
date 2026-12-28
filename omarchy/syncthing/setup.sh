#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: bash omarchy/syncthing/setup.sh [--apply]' \
    'Preview by default; --apply enables and starts the per-user syncthing.service.'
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

command -v pacman >/dev/null 2>&1 || { printf 'pacman is required.\n' >&2; exit 1; }
command -v systemctl >/dev/null 2>&1 || { printf 'systemctl is required.\n' >&2; exit 1; }

if ! pacman -Q syncthing >/dev/null 2>&1; then
  printf 'Package syncthing is not installed. Run: bash omarchy/packages/setup.sh --apply\n' >&2
  exit 1
fi

enabled=0
active=0
systemctl --user is-enabled --quiet syncthing.service 2>/dev/null && enabled=1
systemctl --user is-active --quiet syncthing.service 2>/dev/null && active=1

if (( enabled && active )); then
  printf 'syncthing.service is already enabled and active.\n'
  exit 0
fi

if (( ! apply )); then
  (( enabled )) || printf 'Would enable: systemctl --user enable syncthing.service\n'
  (( active )) || printf 'Would start: systemctl --user start syncthing.service\n'
  printf 'Run with --apply to enable and start syncthing.service.\n'
  exit 0
fi

systemctl --user enable --now syncthing.service
printf 'Enabled and started user syncthing.service.\n'
printf 'Web UI (loopback): http://127.0.0.1:8384\n'
