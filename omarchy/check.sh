#!/usr/bin/env bash
set -euo pipefail

# Backwards-compatible wrapper around `bin/omarchy-ctl check`.
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
exec bash "$repo/bin/omarchy-ctl" check "$@"
