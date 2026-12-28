#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf '%s\n' \
    'Usage: bash omarchy/check.sh [--only-issues] [--no-fail]' \
    'Read-only drift check comparing this Omarchy PC against the repository baseline.' \
    '  --only-issues  Print only DRIFT and MISSING items (plus header and summary).' \
    '  --no-fail      Exit 0 even when drift or missing items are found.'
}

only_issues=0
no_fail=0
while (( $# )); do
  case "$1" in
    --only-issues) only_issues=1 ;;
    --no-fail) no_fail=1 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$1" >&2; usage >&2; exit 1 ;;
  esac
  shift
done

export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
pi_dir="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
codex_dir="${CODEX_HOME:-$HOME/.codex}"
sdkman_dir="${SDKMAN_DIR:-$HOME/.sdkman}"
etc_dir="${CHECK_ETC_DIR:-/etc}"

ok_count=0
drift_count=0
missing_count=0
info_count=0

report() {
  local status=$1 area=$2 detail=$3
  case "$status" in
    OK) ok_count=$((ok_count + 1)) ;;
    DRIFT) drift_count=$((drift_count + 1)) ;;
    MISSING) missing_count=$((missing_count + 1)) ;;
    INFO) info_count=$((info_count + 1)) ;;
  esac
  if (( only_issues )) && [[ $status == OK || $status == INFO ]]; then
    return 0
  fi
  printf '[%-7s] %-26s %s\n' "$status" "$area" "$detail"
}

host=$(hostname 2>/dev/null || uname -n)
omarchy_ver=unknown
if command -v omarchy >/dev/null 2>&1; then
  omarchy_ver=$(omarchy version 2>/dev/null | head -n1 || echo unknown)
fi
printf 'Omarchy drift check: %s (Omarchy %s, repo %s)\n' "$host" "$omarchy_ver" "$repo"

# --- 1. Shells & prompt ---
bash_loader=$(printf 'source %q' "$repo/omarchy/bash/init.sh")
if [[ -f $HOME/.bashrc ]] && grep -Fq -- "$bash_loader" "$HOME/.bashrc"; then
  report OK 'shell.bashrc' 'points to repo omarchy/bash/init.sh'
elif [[ -e $HOME/.bashrc || -L $HOME/.bashrc ]]; then
  report DRIFT 'shell.bashrc' 'does not point to repo omarchy/bash/init.sh (run bash omarchy-setup.sh --replace-bashrc)'
else
  report MISSING 'shell.bashrc' '~/.bashrc not found'
fi

zsh_loader=$(printf 'source %q' "$repo/omarchy/zsh/zshrc")
if [[ -f $HOME/.zshrc ]] && grep -Fq -- "$zsh_loader" "$HOME/.zshrc"; then
  report OK 'shell.zshrc' 'points to repo omarchy/zsh/zshrc'
elif [[ -e $HOME/.zshrc || -L $HOME/.zshrc ]]; then
  report DRIFT 'shell.zshrc' 'does not point to repo omarchy/zsh/zshrc (run bash omarchy-zsh-setup.sh --replace-zshrc)'
else
  report MISSING 'shell.zshrc' '~/.zshrc not found'
fi

starship_target="$config_home/starship.toml"
if [[ -f $starship_target ]]; then
  matched_preset=
  for preset in "$repo/omarchy/starship-prompts"/*.toml; do
    [[ -e $preset ]] || continue
    if cmp -s -- "$preset" "$starship_target"; then
      matched_preset=$(basename -- "$preset" .toml)
      break
    fi
  done
  if [[ -n $matched_preset ]]; then
    report OK 'shell.starship' "matches tracked preset: $matched_preset"
  else
    report DRIFT 'shell.starship' 'custom/outdated starship.toml (run bash omarchy-setup.sh --replace-starship or starship-prompt)'
  fi
else
  report MISSING 'shell.starship' "$starship_target not found"
fi

ghostty_cfg="$config_home/ghostty/config"
ghostty_line="config-file = \"$repo/omarchy/ghostty-zsh.conf\""
if [[ -f $ghostty_cfg ]] && grep -Fxq -- "$ghostty_line" "$ghostty_cfg"; then
  report OK 'terminal.ghostty-zsh' 'includes repo omarchy/ghostty-zsh.conf'
elif [[ -f $ghostty_cfg ]]; then
  report DRIFT 'terminal.ghostty-zsh' 'missing repo ghostty-zsh.conf include (run bash omarchy-zsh-setup.sh --ghostty)'
else
  report MISSING 'terminal.ghostty-zsh' "$ghostty_cfg not found"
fi

xdg_terms="$config_home/xdg-terminals.list"
if [[ -f $xdg_terms ]]; then
  first_term=$(awk 'NF && $1 !~ /^#/ { print $1; exit }' "$xdg_terms")
  if [[ $first_term == com.mitchellh.ghostty.desktop ]]; then
    report OK 'terminal.default' 'com.mitchellh.ghostty.desktop'
  else
    report DRIFT 'terminal.default' "first entry is ${first_term:-empty} (expected com.mitchellh.ghostty.desktop)"
  fi
else
  report MISSING 'terminal.default' "$xdg_terms not found"
fi

# --- 2. Core & shared packages ---
if command -v pacman >/dev/null 2>&1; then
  missing_core=()
  for pkg in ghostty zsh zsh-autosuggestions zsh-syntax-highlighting zsh-history-substring-search fzf zoxide starship eza bat ripgrep zellij; do
    pacman -Q "$pkg" >/dev/null 2>&1 || missing_core+=("$pkg")
  done
  if (( ${#missing_core[@]} == 0 )); then
    report OK 'packages.shell' 'all core shell/terminal packages installed'
  else
    report MISSING 'packages.shell' "missing: ${missing_core[*]}"
  fi

  missing_shared=()
  for list in repo aur; do
    while IFS= read -r line || [[ -n $line ]]; do
      line=${line%%#*}
      read -r pkg _ <<< "$line"
      [[ -n $pkg ]] || continue
      pacman -Q "$pkg" >/dev/null 2>&1 || missing_shared+=("$pkg")
    done < "$repo/omarchy/packages/$list.txt"
  done
  if (( ${#missing_shared[@]} == 0 )); then
    report OK 'packages.shared' 'all repo.txt and aur.txt apps installed'
  else
    report MISSING 'packages.shared' "missing: ${missing_shared[*]} (run bash omarchy/packages/setup.sh --apply)"
  fi

  if pacman -Q zen-browser-bin >/dev/null 2>&1; then
    report OK 'browser.zen-pkg' 'zen-browser-bin installed'
  else
    report MISSING 'browser.zen-pkg' 'zen-browser-bin not installed (omarchy install browser zen)'
  fi
else
  report INFO 'packages' 'pacman not available'
fi

browser_default=
if command -v omarchy >/dev/null 2>&1; then
  browser_default=$(omarchy default browser 2>/dev/null | head -n1 || true)
fi
if [[ -z $browser_default ]] && command -v xdg-settings >/dev/null 2>&1; then
  browser_default=$(env -u BROWSER xdg-settings get default-web-browser 2>/dev/null || true)
fi
if [[ $browser_default == zen || $browser_default == zen.desktop ]]; then
  report OK 'browser.default' "$browser_default"
elif [[ -n $browser_default ]]; then
  report DRIFT 'browser.default' "$browser_default (expected zen / zen.desktop)"
else
  report INFO 'browser.default' 'unable to determine default browser'
fi

# --- 3. Multiplexers (Zellij & Herdr) ---
zellij_cfg="${ZELLIJ_CONFIG_FILE:-${ZELLIJ_CONFIG_DIR:-$config_home/zellij}/config.kdl}"
if [[ -f $zellij_cfg ]] && grep -Eq '^[[:space:]]*default_shell[[:space:]]+"/usr/bin/zsh"' "$zellij_cfg"; then
  report OK 'multiplexer.zellij' 'default_shell "/usr/bin/zsh"'
elif [[ -f $zellij_cfg ]]; then
  report DRIFT 'multiplexer.zellij' 'default_shell is not "/usr/bin/zsh" (run bash omarchy/zsh/panes-setup.sh --apply)'
else
  report MISSING 'multiplexer.zellij' "$zellij_cfg not found"
fi

herdr_cfg="${HERDR_CONFIG_PATH:-$config_home/herdr/config.toml}"
if command -v herdr >/dev/null 2>&1 || [[ -f $herdr_cfg ]]; then
  if [[ -f $herdr_cfg ]] && python3 - "$herdr_cfg" <<'PY'
import re, sys
in_term = False
for line in open(sys.argv[1], encoding="utf-8"):
    m = re.match(r'^\s*\[([^\]]+)\]\s*(?:#.*)?$', line)
    if m:
        in_term = (m.group(1).strip() == "terminal")
        continue
    if in_term and re.match(r'^\s*default_shell\s*=\s*"/usr/bin/zsh"\s*(?:#.*)?$', line):
        sys.exit(0)
sys.exit(1)
PY
  then
    report OK 'multiplexer.herdr' '[terminal] default_shell = "/usr/bin/zsh"'
  elif [[ -f $herdr_cfg ]]; then
    report DRIFT 'multiplexer.herdr' '[terminal].default_shell is not "/usr/bin/zsh" (run bash omarchy/zsh/panes-setup.sh --apply)'
  else
    report MISSING 'multiplexer.herdr' "$herdr_cfg not found"
  fi
else
  report INFO 'multiplexer.herdr' 'herdr not installed'
fi

# --- 4. Hyprland looknfeel, autostart, shell.json idle, and Stellar theme ---
looknfeel="$config_home/hypr/looknfeel.lua"
if [[ -f $looknfeel ]]; then
  looknfeel_active=$(grep -v '^[[:space:]]*--' "$looknfeel" || true)
  if grep -Eq '\bgaps_in[[:space:]]*=[[:space:]]*2\b' <<<"$looknfeel_active" &&
     grep -Eq '\bgaps_out[[:space:]]*=[[:space:]]*2\b' <<<"$looknfeel_active" &&
     grep -Eq 'hl\.animation\([^)]*windowsIn[^)]*4\.1[^)]*slide' <<<"$looknfeel_active" &&
     grep -Eq 'hl\.animation\([^)]*windowsOut[^)]*1\.49[^)]*slide' <<<"$looknfeel_active"; then
    report OK 'hypr.looknfeel' 'gaps 2/2 and slide animations configured'
  else
    report DRIFT 'hypr.looknfeel' 'gaps or window animations differ from SETUP.md section 2'
  fi
else
  report MISSING 'hypr.looknfeel' "$looknfeel not found"
fi

autostart="$config_home/hypr/autostart.lua"
if [[ -f $autostart ]]; then
  if grep -Fq 'zen-browser' "$autostart" && grep -Fq 'zellij attach --create dotfiles' "$autostart"; then
    report OK 'hypr.autostart' 'Zen (ws 1) and Ghostty/Zellij dotfiles (ws 4) configured'
  else
    report DRIFT 'hypr.autostart' 'missing dotfiles login apps block (SETUP.md section 7a)'
  fi
else
  report MISSING 'hypr.autostart' "$autostart not found"
fi

shell_json="$config_home/omarchy/shell.json"
if [[ -f $shell_json ]]; then
  idle_state=$(python3 - "$shell_json" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1], encoding="utf-8"))
    idle = data.get("idle", {})
    print(f"{idle.get('screensaver')} {idle.get('lock')}")
except Exception as e:
    print(f"ERROR {e}")
PY
)
  if [[ $idle_state == '600 660' ]]; then
    report OK 'shell.idle' 'screensaver=600, lock=660'
  else
    report DRIFT 'shell.idle' "screensaver/lock is '$idle_state' (expected 600 660)"
  fi
else
  report MISSING 'shell.idle' "$shell_json not found"
fi

active_theme=
if command -v omarchy >/dev/null 2>&1; then
  active_theme=$(omarchy theme current 2>/dev/null | head -n1 || true)
fi
if [[ ${active_theme,,} == stellar ]]; then
  report OK 'theme.active' 'Stellar'
elif [[ -n $active_theme ]]; then
  report DRIFT 'theme.active' "$active_theme (expected Stellar)"
else
  report INFO 'theme.active' 'unable to determine active theme'
fi

stellar_colors="$config_home/omarchy/themes/stellar/colors.toml"
if [[ -f $stellar_colors ]]; then
  if grep -Eq '^[[:space:]]*selection[[:space:]]*=[[:space:]]*"#f0f6fc"' "$stellar_colors" &&
     grep -Eq '^[[:space:]]*selection_background[[:space:]]*=[[:space:]]*"#f0f6fc"' "$stellar_colors" &&
     grep -Eq '^[[:space:]]*selection_foreground[[:space:]]*=[[:space:]]*"#0d1117"' "$stellar_colors"; then
    report OK 'theme.stellar-contrast' 'selection contrast colors set (#0d1117 on #f0f6fc)'
  else
    report DRIFT 'theme.stellar-contrast' 'missing dark selection_foreground (run bash omarchy/themes/stellar/setup.sh --apply)'
  fi
else
  report MISSING 'theme.stellar-contrast' "$stellar_colors not found"
fi

# --- 5. Omarchy community plugins ---
desired_plugins=(
  omaplug
  io.github.twiking.omasettings
  stappmus.activity-monitor
  tyrsolution.app-launcher
  expose.window-overview
  io.github.erikburdett.cursorforge
  io.github.twiking.omacontrol
)
if command -v omarchy >/dev/null 2>&1; then
  plugin_json=$(omarchy plugin list --json 2>/dev/null || true)
  if [[ $plugin_json == \[* ]]; then
    plugin_report=$(python3 -c '
import json, sys
desired = sys.argv[1:]
items = json.load(sys.stdin)
by_id = {p.get("id"): p for p in items if isinstance(p, dict)}
missing = [pid for pid in desired if pid not in by_id]
disabled = [pid for pid in desired if pid in by_id and not by_id[pid].get("enabled")]
extra = sorted(
    p["id"] for p in items
    if isinstance(p, dict)
    and not p.get("firstParty", True)
    and p.get("enabled")
    and p.get("id") not in desired
    and p.get("id") != "io.voxtype.settings"
)
print("MISSING:" + ",".join(missing))
print("DISABLED:" + ",".join(disabled))
print("EXTRA:" + ",".join(extra))
' "${desired_plugins[@]}" <<<"$plugin_json")
    p_missing=$(printf '%s\n' "$plugin_report" | sed -n 's/^MISSING://p')
    p_disabled=$(printf '%s\n' "$plugin_report" | sed -n 's/^DISABLED://p')
    p_extra=$(printf '%s\n' "$plugin_report" | sed -n 's/^EXTRA://p')
    if [[ -z $p_missing && -z $p_disabled ]]; then
      report OK 'plugins.community' 'all 7 baseline community plugins installed and enabled'
    else
      [[ -n $p_missing ]] && report MISSING 'plugins.community' "missing: ${p_missing//,/, }"
      [[ -n $p_disabled ]] && report DRIFT 'plugins.community' "installed but disabled: ${p_disabled//,/, }"
    fi
    [[ -n $p_extra ]] && report INFO 'plugins.extra' "additional enabled third-party plugins: ${p_extra//,/, }"
  else
    report INFO 'plugins.community' 'omarchy plugin list --json unavailable'
  fi
fi

# --- 6. Networking, services & startup ---
ssh2_link="$HOME/.local/bin/ssh2"
if [[ -L $ssh2_link && $(readlink -- "$ssh2_link") == "$repo/ssh2" ]]; then
  report OK 'network.ssh2' '~/.local/bin/ssh2 linked to repo'
elif [[ -e $ssh2_link || -L $ssh2_link ]]; then
  report DRIFT 'network.ssh2' "~/.local/bin/ssh2 points elsewhere ($(readlink -- "$ssh2_link" 2>/dev/null || echo regular file))"
else
  report MISSING 'network.ssh2' '~/.local/bin/ssh2 not linked'
fi

if command -v systemctl >/dev/null 2>&1; then
  for svc in sshd.service avahi-daemon.service; do
    if systemctl is-enabled --quiet "$svc" 2>/dev/null && systemctl is-active --quiet "$svc" 2>/dev/null; then
      report OK "service.${svc%.service}" 'enabled and active'
    else
      report MISSING "service.${svc%.service}" 'not enabled+active (run bash omarchy/mdns/setup.sh --apply)'
    fi
  done

  avahi_ssh_file=
  shopt -s nullglob
  for svc_file in "$etc_dir/avahi/services"/*.service; do
    if [[ -r $svc_file ]] && grep -q '_ssh\._tcp' "$svc_file"; then
      avahi_ssh_file=$svc_file
      break
    fi
  done
  if [[ -n $avahi_ssh_file ]]; then
    report OK 'network.avahi-ssh' "$avahi_ssh_file advertises _ssh._tcp"
  else
    report MISSING 'network.avahi-ssh' "no _ssh._tcp service file in $etc_dir/avahi/services (run bash omarchy/mdns/setup.sh --apply)"
  fi

  if systemctl is-enabled --quiet ufw.service 2>/dev/null && grep -Eq '^ENABLED=yes$' "$etc_dir/ufw/ufw.conf" 2>/dev/null; then
    report OK 'network.ufw' 'ufw.service enabled and ENABLED=yes'
  else
    report DRIFT 'network.ufw' 'ufw.service not enabled or /etc/ufw/ufw.conf ENABLED!=yes (see SETUP.md section 17)'
  fi

  if systemctl --user is-enabled --quiet syncthing.service 2>/dev/null &&
     systemctl --user is-active --quiet syncthing.service 2>/dev/null; then
    report OK 'service.syncthing' 'user service enabled and active'
  else
    report MISSING 'service.syncthing' 'user syncthing.service not enabled+active (run bash omarchy/syncthing/setup.sh --apply)'
  fi
fi

mega_dropin="$config_home/systemd/user/app-megasync@autostart.service.d/wait-for-tray.conf"
if [[ -f $mega_dropin && ! -L $mega_dropin ]] && cmp -s -- "$repo/omarchy/megasync/wait-for-tray.conf" "$mega_dropin"; then
  report OK 'megasync.dropin' 'wait-for-tray.conf matches repo'
elif [[ -e $mega_dropin || -L $mega_dropin ]]; then
  report DRIFT 'megasync.dropin' 'wait-for-tray.conf differs from repo'
else
  report MISSING 'megasync.dropin' 'wait-for-tray.conf not installed (run bash omarchy/megasync/setup.sh --apply)'
fi

if [[ -f "$config_home/autostart/megasync.desktop" ]]; then
  report OK 'megasync.autostart' '~/.config/autostart/megasync.desktop present'
else
  report MISSING 'megasync.autostart' 'megasync.desktop missing (enable launch-at-startup in MEGAsync)'
fi

# --- 7. Skills, agents, dev tools, Docker ---
missing_skills=()
drift_skills=()
shopt -s nullglob
for skill_src in "$repo/omarchy/skills"/*; do
  [[ -d $skill_src && ! -L $skill_src && -f $skill_src/SKILL.md ]] || continue
  skill_name=${skill_src##*/}
  for dest_label in "pi:$pi_dir/skills" "codex:$codex_dir/skills" "claude:$HOME/.claude/skills" "gemini:$HOME/.gemini/config/skills"; do
    agent=${dest_label%%:*}
    dest_dir=${dest_label#*:}
    target="$dest_dir/$skill_name"
    if [[ -L $target && $(readlink -- "$target") == "$skill_src" ]]; then
      :
    elif [[ -e $target || -L $target ]]; then
      drift_skills+=("$agent/$skill_name")
    else
      missing_skills+=("$agent/$skill_name")
    fi
  done
done
if (( ${#missing_skills[@]} == 0 && ${#drift_skills[@]} == 0 )); then
  report OK 'agents.skills' 'all repository skills linked for Pi, Codex, Claude, Gemini'
else
  (( ${#missing_skills[@]} )) && report MISSING 'agents.skills' "unlinked: ${missing_skills[*]} (run bash omarchy/skills/setup.sh --apply)"
  (( ${#drift_skills[@]} )) && report DRIFT 'agents.skills' "conflicting entries: ${drift_skills[*]}"
fi

default_agent_file="$config_home/omarchy/defaults/agent"
if [[ -f $default_agent_file ]] && [[ $(tr -d '[:space:]' < "$default_agent_file") == pi ]]; then
  report OK 'agents.default' 'pi'
elif [[ -f $default_agent_file ]]; then
  report DRIFT 'agents.default' "$(tr -d '[:space:]' < "$default_agent_file") (expected pi)"
else
  report MISSING 'agents.default' "$default_agent_file not found"
fi

pi_settings="$pi_dir/settings.json"
desired_pi_pkgs=('@narumitw/pi-usage' 'pi-intercom' 'pi-subagents' 'pi-web-access')
if [[ -f $pi_settings ]]; then
  missing_pi=$(python3 - "$pi_settings" "${desired_pi_pkgs[@]}" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
installed = set()
for entry in data.get("packages", []):
    src = entry.get("source", "") if isinstance(entry, dict) else str(entry)
    if src.startswith("npm:"):
        src = src[4:]
    # Strip optional @version suffix while keeping @scope/pkg intact.
    if src.startswith("@"):
        idx = src.find("@", 1)
        if idx != -1:
            src = src[:idx]
    else:
        src = src.split("@", 1)[0]
    installed.add(src)
missing = [p for p in sys.argv[2:] if p not in installed]
print(" ".join(missing))
PY
)
  if [[ -z $missing_pi ]]; then
    report OK 'agents.pi-packages' 'all 4 global Pi packages configured'
  else
    report MISSING 'agents.pi-packages' "missing global Pi packages: $missing_pi"
  fi
else
  report MISSING 'agents.pi-packages' "$pi_settings not found"
fi

if command -v akka >/dev/null 2>&1; then
  report OK 'dev.akka' "$(command -v akka)"
else
  report MISSING 'dev.akka' 'akka CLI not on PATH (see SETUP.md section 1)'
fi

if [[ -x "$sdkman_dir/candidates/java/current/bin/java" && -x "$sdkman_dir/candidates/maven/current/bin/mvn" ]]; then
  java_cur=$(basename -- "$(readlink -f -- "$sdkman_dir/candidates/java/current")")
  mvn_cur=$(basename -- "$(readlink -f -- "$sdkman_dir/candidates/maven/current")")
  report OK 'dev.java-maven' "SDKMAN java=$java_cur, maven=$mvn_cur"
else
  report MISSING 'dev.java-maven' 'SDKMAN Java/Maven not configured (run bash omarchy/java/setup.sh)'
fi

if id -nG 2>/dev/null | grep -qw docker; then
  report OK 'docker.sudoless' 'user is in docker group'
else
  report MISSING 'docker.sudoless' 'user not in docker group (omarchy-setup-security-sudoless-docker)'
fi

printf '\nSummary: %d ok, %d drift, %d missing, %d info\n' \
  "$ok_count" "$drift_count" "$missing_count" "$info_count"

if (( ! no_fail && (drift_count > 0 || missing_count > 0) )); then
  exit 1
fi
