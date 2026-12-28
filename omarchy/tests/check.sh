#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

export HOME="$tmp/home"
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_STATE_HOME="$HOME/.local/state"
export PI_CODING_AGENT_DIR="$tmp/pi"
export CODEX_HOME="$tmp/codex"
export SDKMAN_DIR="$tmp/sdkman"
export CHECK_ETC_DIR="$tmp/etc"
mkdir -p "$HOME/.local/bin" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$tmp/bin" "$CHECK_ETC_DIR"

# Mock system utilities so check.sh runs cleanly offline.
cat > "$tmp/bin/pacman" <<'MOCK'
#!/usr/bin/env bash
[[ "$1" == -Q ]] || exit 1
grep -Fxq -- "$2" "$HOME/.installed-pkgs" 2>/dev/null
MOCK
cat > "$tmp/bin/systemctl" <<'MOCK'
#!/usr/bin/env bash
[[ "${MOCK_SERVICES_OK:-0}" == 1 ]]
MOCK
cat > "$tmp/bin/omarchy" <<'MOCK'
#!/usr/bin/env bash
case "$*" in
  version) echo "4.6.3-1" ;;
  "default browser") echo "${MOCK_BROWSER:-zen}" ;;
  "theme current") echo "${MOCK_THEME:-Stellar}" ;;
  "plugin list --json")
    if [[ "${MOCK_PLUGINS_OK:-0}" == 1 ]]; then
      cat <<'JSON'
[
  {"id":"omaplug","enabled":true,"firstParty":false},
  {"id":"io.github.twiking.omasettings","enabled":true,"firstParty":false},
  {"id":"stappmus.activity-monitor","enabled":true,"firstParty":false},
  {"id":"tyrsolution.app-launcher","enabled":true,"firstParty":false},
  {"id":"expose.window-overview","enabled":true,"firstParty":false},
  {"id":"io.github.erikburdett.cursorforge","enabled":true,"firstParty":false},
  {"id":"io.github.twiking.omacontrol","enabled":true,"firstParty":false}
]
JSON
    else
      echo '[]'
    fi
    ;;
  *) exit 1 ;;
esac
MOCK
cat > "$tmp/bin/id" <<'MOCK'
#!/usr/bin/env bash
if [[ "$1" == -nG ]]; then
  echo "${MOCK_GROUPS:-users}"
else
  /usr/bin/id "$@"
fi
MOCK
cat > "$tmp/bin/akka" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
cat > "$tmp/bin/herdr" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"

check="$repo/omarchy/check.sh"
bash -n "$check"
bash "$check" --help >/dev/null

# Empty home should report missing items and exit non-zero by default.
if bash "$check" > "$tmp/empty.out"; then
  fail 'expected non-zero exit on empty home'
fi
grep -q '\[MISSING\]' "$tmp/empty.out" || fail 'expected MISSING entries on empty home'

# --no-fail should return 0 even with issues.
bash "$check" --only-issues --no-fail > "$tmp/issues.out"
! grep -q '\[OK     \]' "$tmp/issues.out" || fail '--only-issues printed OK lines'

# Populate full baseline state and confirm zero drift/missing.
printf 'source %q\n' "$repo/omarchy/bash/init.sh" > "$HOME/.bashrc"
printf 'source %q\n' "$repo/omarchy/zsh/zshrc" > "$HOME/.zshrc"
cp "$repo/omarchy/starship-prompts/arch-powerline.toml" "$XDG_CONFIG_HOME/starship.toml"
mkdir -p "$XDG_CONFIG_HOME/ghostty" "$XDG_CONFIG_HOME/zellij" "$XDG_CONFIG_HOME/herdr" \
  "$XDG_CONFIG_HOME/hypr" "$XDG_CONFIG_HOME/omarchy/themes/stellar" "$XDG_CONFIG_HOME/omarchy/defaults" \
  "$XDG_CONFIG_HOME/autostart" "$XDG_CONFIG_HOME/systemd/user/app-megasync@autostart.service.d" \
  "$CHECK_ETC_DIR/avahi/services" "$CHECK_ETC_DIR/ufw" \
  "$PI_CODING_AGENT_DIR" "$SDKMAN_DIR/candidates/java/25-tem/bin" "$SDKMAN_DIR/candidates/maven/3.9/bin"
printf 'config-file = "%s/omarchy/ghostty-zsh.conf"\n' "$repo" > "$XDG_CONFIG_HOME/ghostty/config"
printf 'com.mitchellh.ghostty.desktop\n' > "$XDG_CONFIG_HOME/xdg-terminals.list"
printf 'default_shell "/usr/bin/zsh"\n' > "$XDG_CONFIG_HOME/zellij/config.kdl"
printf '[terminal]\ndefault_shell = "/usr/bin/zsh"\n' > "$XDG_CONFIG_HOME/herdr/config.toml"
cat > "$XDG_CONFIG_HOME/hypr/looknfeel.lua" <<'LUA'
hl.config({ general = { gaps_in = 2, gaps_out = 2 } })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 4.1, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.49, bezier = "linear", style = "slide" })
LUA
cat > "$XDG_CONFIG_HOME/hypr/autostart.lua" <<'LUA'
hl.exec_cmd("zen-browser", { workspace = "1 silent" })
hl.exec_cmd("ghostty --gtk-single-instance=false -e zellij attach --create dotfiles", { workspace = "4 silent" })
LUA
printf '{"idle":{"screensaver":600,"lock":660}}\n' > "$XDG_CONFIG_HOME/omarchy/shell.json"
cp "$repo/omarchy/themes/stellar/colors.toml" "$XDG_CONFIG_HOME/omarchy/themes/stellar/colors.toml"
ln -s "$repo/ssh2" "$HOME/.local/bin/ssh2"
printf '<type>_ssh._tcp</type>\n' > "$CHECK_ETC_DIR/avahi/services/ssh2.service"
printf 'ENABLED=yes\n' > "$CHECK_ETC_DIR/ufw/ufw.conf"
cp "$repo/omarchy/megasync/wait-for-tray.conf" \
  "$XDG_CONFIG_HOME/systemd/user/app-megasync@autostart.service.d/wait-for-tray.conf"
: > "$XDG_CONFIG_HOME/autostart/megasync.desktop"
bash "$repo/omarchy/skills/setup.sh" --apply >/dev/null
printf 'pi\n' > "$XDG_CONFIG_HOME/omarchy/defaults/agent"
printf '{"packages":["npm:@narumitw/pi-usage","npm:pi-intercom","npm:pi-subagents","npm:pi-web-access"]}\n' \
  > "$PI_CODING_AGENT_DIR/settings.json"
ln -s 25-tem "$SDKMAN_DIR/candidates/java/current"
ln -s 3.9 "$SDKMAN_DIR/candidates/maven/current"
printf '#!/bin/sh\n' > "$SDKMAN_DIR/candidates/java/25-tem/bin/java"
printf '#!/bin/sh\n' > "$SDKMAN_DIR/candidates/maven/3.9/bin/mvn"
chmod +x "$SDKMAN_DIR/candidates/java/25-tem/bin/java" "$SDKMAN_DIR/candidates/maven/3.9/bin/mvn"
printf '%s\n' ghostty zsh zsh-autosuggestions zsh-syntax-highlighting zsh-history-substring-search \
  fzf zoxide starship eza bat ripgrep zellij localsend keepass syncthing flea megasync-bin zen-browser-bin \
  > "$HOME/.installed-pkgs"

mkdir -p "$HOME/.ssh"
ssh-keygen -q -t ed25519 -N "" -C "test@mock" -f "$HOME/.ssh/id_ed25519"
cp "$HOME/.ssh/id_ed25519.pub" "$HOME/.ssh/authorized_keys"
chmod 700 "$HOME/.ssh"
chmod 600 "$HOME/.ssh/authorized_keys"

if ! MOCK_SERVICES_OK=1 MOCK_PLUGINS_OK=1 MOCK_GROUPS="users docker" bash "$check" > "$tmp/clean.out"; then
  cat "$tmp/clean.out" >&2
  fail 'expected zero exit on clean baseline'
fi
grep -q 'Summary: .* 0 drift, 0 missing,' "$tmp/clean.out" || {
  cat "$tmp/clean.out" >&2
  fail 'expected clean summary with 0 drift and 0 missing'
}
printf 'Drift check tests passed.\n'
