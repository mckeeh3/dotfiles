#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: bash omarchy/tests/run-all.sh [--fast]' \
    'Run syntax checks, Starship prompt validation, and all offline Omarchy + ssh2 test suites.' \
    '  --fast  Skip slow PTY interactive shell tests (history-interactive.py, zsh-interactive.py).'
}

fast=0
case "${1:-}" in
  '') ;;
  --fast) fast=1 ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 1 ;;
esac
(( $# <= 1 )) || { usage >&2; exit 1; }

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$repo"

echo '==> Syntax checks (bash)'
bash_scripts=(
  bin/omarchy-ctl
  bin/ssh-mesh-setup
  omarchy-setup.sh
  omarchy-zsh-setup.sh
  omarchy/check.sh
  omarchy/lib/common.sh
  omarchy/bash/init.sh
  omarchy/bash/after.sh
  omarchy/packages/setup.sh
  omarchy/java/setup.sh
  omarchy/mdns/setup.sh
  omarchy/megasync/setup.sh
  omarchy/syncthing/setup.sh
  omarchy/skills/setup.sh
  omarchy/themes/stellar/setup.sh
  omarchy/zsh/panes-setup.sh
  omarchy/tests/run-all.sh
  omarchy/tests/test.sh
  omarchy/tests/zsh-setup.sh
  omarchy/tests/packages.sh
  omarchy/tests/java-setup.sh
  omarchy/tests/skills-setup.sh
  omarchy/tests/repeatable-setup.sh
  omarchy/tests/check.sh
  omarchy/tests/omarchy-ctl.sh
  omarchy/tests/agent-docs.sh
  ssh2
  lib/ssh2-config.sh
  lib/ssh2-mdns.sh
)
shopt -s nullglob
for mod_script in omarchy/modules/*/module.sh omarchy/modules/*/test.sh; do
  bash_scripts+=("$mod_script")
done
for script in "${bash_scripts[@]}"; do
  bash -n "$script"
done

if command -v zsh >/dev/null 2>&1; then
  echo '==> Syntax checks (zsh)'
  zsh -n omarchy/zsh/zshrc
  zsh -n omarchy/zsh/aliases.zsh
fi

if command -v starship >/dev/null 2>&1; then
  echo '==> Starship prompt validation'
  STARSHIP_CONFIG=omarchy/starship.toml TERM=xterm-256color starship prompt >/dev/null
  for prompt in omarchy/starship-prompts/*.toml; do
    STARSHIP_CONFIG="$prompt" TERM=xterm-256color starship prompt >/dev/null
  done
fi

echo '==> Omarchy shell, package, Java, skills, repeatable setup, ctl, and drift-check tests'
bash omarchy/tests/test.sh
bash omarchy/tests/zsh-setup.sh
bash omarchy/tests/packages.sh
bash omarchy/tests/java-setup.sh
bash omarchy/tests/skills-setup.sh
bash omarchy/tests/repeatable-setup.sh
bash omarchy/tests/omarchy-ctl.sh
bash omarchy/tests/check.sh
bash omarchy/tests/agent-docs.sh

echo '==> Auto-discovered module tests'
for mod_test in omarchy/modules/*/test.sh; do
  bash "$mod_test"
done

echo '==> ssh2 and mDNS unit tests'
python3 -m unittest discover -s tests -p 'test_ssh2*.py'

if (( ! fast )); then
  echo '==> PTY interactive shell tests'
  python3 omarchy/tests/history-interactive.py
  python3 omarchy/tests/zsh-interactive.py
fi

echo 'All repository test suites passed.'
