#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$HOME/.local/state"
mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$tmp/bin"
export CALLS="$tmp/calls"
: > "$CALLS"

# Mock tools for fully offline testing.
cat > "$tmp/bin/systemctl" <<'MOCK'
#!/usr/bin/env bash
printf 'systemctl %s\n' "$*" >> "$CALLS"
if [[ "$*" == "--user is-enabled --quiet syncthing.service" ]]; then
  [[ -f "$HOME/.syncthing-enabled" ]]
  exit $?
fi
if [[ "$*" == "--user is-active --quiet syncthing.service" ]]; then
  [[ -f "$HOME/.syncthing-active" ]]
  exit $?
fi
if [[ "$*" == "--user enable --now syncthing.service" ]]; then
  : > "$HOME/.syncthing-enabled"
  : > "$HOME/.syncthing-active"
  exit 0
fi
exit 0
MOCK
cat > "$tmp/bin/pacman" <<'MOCK'
#!/usr/bin/env bash
[[ "$1" == -Q && "$2" == syncthing && -f "$HOME/.syncthing-pkg" ]]
MOCK
cat > "$tmp/bin/omarchy" <<'MOCK'
#!/usr/bin/env bash
printf 'omarchy %s\n' "$*" >> "$CALLS"
if [[ "$1" == theme && "$2" == current ]]; then
  printf '%s\n' "${MOCK_THEME:-tokyo-night}"
  exit 0
fi
if [[ "$1" == theme && "$2" == set && "$3" == stellar ]]; then
  [[ "${OMARCHY_THEME_SKIP_BACKGROUND:-}" == 1 ]] || exit 1
  mkdir -p "$XDG_STATE_HOME/omarchy/current/theme"
  printf 'GUM_CONFIRM_SELECTED_FOREGROUND="#0d1117"\nGUM_CONFIRM_SELECTED_BACKGROUND="#f0f6fc"\n' \
    > "$XDG_STATE_HOME/omarchy/current/theme/gum_env.lua"
  exit 0
fi
exit 1
MOCK
cat > "$tmp/bin/zellij" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
cat > "$tmp/bin/herdr" <<'MOCK'
#!/usr/bin/env bash
printf 'herdr %s\n' "$*" >> "$CALLS"
exit 0
MOCK
cat > "$tmp/bin/fake-zsh" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"

# 1. MEGAsync drop-in setup
mega_dir="$repo/omarchy/megasync"
mega="$mega_dir/setup.sh"
mega_dest="$XDG_CONFIG_HOME/systemd/user/app-megasync@autostart.service.d/wait-for-tray.conf"
bash -n "$mega"
bash "$mega" | grep -q 'Would install:' || fail 'megasync preview'
[[ ! -e $mega_dest ]] || fail 'megasync preview mutated'
bash "$mega" --apply | grep -q 'Installed:' || fail 'megasync apply'
cmp -s "$mega_dir/wait-for-tray.conf" "$mega_dest" || fail 'megasync mismatch'
grep -q '^systemctl --user daemon-reload$' "$CALLS" || fail 'megasync missing daemon-reload'
bash "$mega" --apply | grep -q 'Already installed:' || fail 'megasync rerun not idempotent'

mega_legacy="$tmp/wait-for-tray.legacy.conf"
cat > "$mega_legacy" <<'EOF'
# MEGAsync opens a window if it starts before the desktop tray is ready.
[Service]
TimeoutStartSec=45s
ExecStartPre=/usr/bin/bash -c 'until /usr/bin/busctl --user --timeout=2s get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher IsStatusNotifierHostRegistered 2>/dev/null | /usr/bin/grep -qx "b true"; do /usr/bin/sleep 0.5; done'
EOF
cp -- "$mega_legacy" "$mega_dest"
: > "$CALLS"
bash "$mega" | grep -q 'Would back up and update:' || fail 'megasync upgrade preview'
cmp -s "$mega_legacy" "$mega_dest" || fail 'megasync upgrade preview mutated'
[[ ! -s $CALLS ]] || fail 'megasync preview called systemctl'
bash "$mega" --apply > "$tmp/mega-upgrade"
grep -q '^Backup: ' "$tmp/mega-upgrade" || fail 'megasync upgrade missing backup'
mega_backup=$(grep '^Backup: ' "$tmp/mega-upgrade")
cmp -s "$mega_legacy" "${mega_backup#Backup: }" || fail 'megasync backup mismatch'
cmp -s "$mega_dir/wait-for-tray.conf" "$mega_dest" || fail 'megasync upgrade mismatch'
grep -q '^systemctl --user daemon-reload$' "$CALLS" || fail 'megasync upgrade missing daemon-reload'

printf 'custom\n' > "$mega_dest"
if bash "$mega" --apply >/dev/null 2>&1; then fail 'megasync accepted differing file'; fi
grep -qx custom "$mega_dest" || fail 'megasync overwrote differing file'
mv -- "$mega_dest" "$tmp/mega-custom"
ln -s -- "$tmp/mega-custom" "$mega_dest"
if bash "$mega" --apply >/dev/null 2>&1; then fail 'megasync accepted symlink'; fi
[[ -L $mega_dest ]] && grep -qx custom "$tmp/mega-custom" || fail 'megasync overwrote symlink'

# 2. Stellar theme contrast setup
stellar="$repo/omarchy/themes/stellar/setup.sh"
bash -n "$stellar"
if bash "$stellar" >/dev/null 2>&1; then fail 'stellar accepted missing theme dir'; fi
mkdir -p "$XDG_CONFIG_HOME/omarchy/themes/stellar"
cat > "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml" <<'EOF'
accent = "#58a6ff"
selection_foreground = "#f0f6fc"
custom_key = "#123456"
EOF
bash "$stellar" | grep -q 'Would update selection contrast' || fail 'stellar preview'
grep -q 'selection_foreground = "#f0f6fc"' "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml" || fail 'stellar preview mutated'
bash "$stellar" --apply | grep -q 'Applied Stellar theme' || fail 'stellar apply'
grep -qx 'selection = "#f0f6fc"' "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml" || fail 'stellar missing selection'
grep -qx 'selection_background = "#f0f6fc"' "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml" || fail 'stellar missing selection_background'
grep -qx 'selection_foreground = "#0d1117"' "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml" || fail 'stellar missing selection_foreground'
grep -qx 'custom_key = "#123456"' "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml" || fail 'stellar lost custom key'
MOCK_THEME=Stellar bash "$stellar" --apply | grep -q 'already configured and active' || fail 'stellar rerun not idempotent'

# 3. Syncthing service setup
sync_script="$repo/omarchy/syncthing/setup.sh"
bash -n "$sync_script"
if bash "$sync_script" >/dev/null 2>&1; then fail 'syncthing accepted missing package'; fi
: > "$HOME/.syncthing-pkg"
bash "$sync_script" | grep -q 'Would enable:' || fail 'syncthing preview'
[[ ! -f "$HOME/.syncthing-enabled" ]] || fail 'syncthing preview mutated'
bash "$sync_script" --apply | grep -q 'Enabled and started' || fail 'syncthing apply'
bash "$sync_script" --apply | grep -q 'already enabled and active' || fail 'syncthing rerun not idempotent'

# 4. Zellij + Herdr panes setup
panes="$repo/omarchy/zsh/panes-setup.sh"
bash -n "$panes"
mkdir -p "$XDG_CONFIG_HOME/zellij" "$XDG_CONFIG_HOME/herdr"
printf 'theme "classic"\ndefault_shell "/usr/bin/bash"\n' > "$XDG_CONFIG_HOME/zellij/config.kdl"
cat > "$XDG_CONFIG_HOME/herdr/config.toml" <<'EOF'
onboarding = false

[terminal]
new_cwd = "follow"

[ui]
accent = "blue"
EOF
ZSH_BIN="$tmp/bin/fake-zsh" bash "$panes" > "$tmp/panes-preview"
grep -q 'Would configure Zellij' "$tmp/panes-preview" || fail 'panes preview zellij'
grep -q 'Would configure Herdr' "$tmp/panes-preview" || fail 'panes preview herdr'
ZSH_BIN="$tmp/bin/fake-zsh" bash "$panes" --apply > "$tmp/panes-apply"
grep -qx "default_shell \"$tmp/bin/fake-zsh\"" "$XDG_CONFIG_HOME/zellij/config.kdl" || fail 'zellij not updated'
grep -qx 'theme "classic"' "$XDG_CONFIG_HOME/zellij/config.kdl" || fail 'zellij lost theme'
grep -qx "default_shell = \"$tmp/bin/fake-zsh\"" "$XDG_CONFIG_HOME/herdr/config.toml" || fail 'herdr not updated'
grep -qx 'new_cwd = "follow"' "$XDG_CONFIG_HOME/herdr/config.toml" || fail 'herdr lost new_cwd'
grep -qx 'accent = "blue"' "$XDG_CONFIG_HOME/herdr/config.toml" || fail 'herdr lost ui section'
grep -q '^herdr server reload-config$' "$CALLS" || fail 'herdr did not reload'
ZSH_BIN="$tmp/bin/fake-zsh" bash "$panes" --apply > "$tmp/panes-rerun"
grep -q 'Already configured (Zellij)' "$tmp/panes-rerun" || fail 'zellij rerun not idempotent'
grep -q 'Already configured (Herdr)' "$tmp/panes-rerun" || fail 'herdr rerun not idempotent'

printf 'All repeatable setup tests passed.\n'
