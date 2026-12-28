---
name: omarchy-setup-pc
description: >-
  Use when onboarding a new Omarchy PC or bringing a single Omarchy machine into
  alignment with this dotfiles repository's baseline in omarchy/SETUP.md.
---

# Omarchy PC Setup

Apply this repository's Omarchy baseline safely and idempotently on a single PC.

## Rules

1. Run the read-only drift checker first so you only repair missing or drifted items:
   ```bash
   bash omarchy/check.sh
   ```
2. Read the relevant sections of `omarchy/SETUP.md` before changing any desktop,
   browser, plugin, firewall, or security setting.
3. Never edit anything under `/usr/share/omarchy/`. Put all user overrides under `~/.config/`.
4. Preview every script before passing `--apply` or `--replace-*`.
5. Ask for explicit user confirmation before privileged or security-sensitive changes:
   - AUR packages (`omarchy/packages/aur.txt`)
   - Third-party Omarchy plugins (`omarchy plugin add`)
   - Incoming SSH + Avahi mDNS (`omarchy/mdns/setup.sh --apply`)
   - UFW firewall rules (`omarchy/SETUP.md` section 17)
   - Sudoless Docker (`omarchy-setup-security-sudoless-docker`, root-equivalent)
6. Back up existing files outside the repository (and outside scanned skill folders
   like `~/.pi/agent/skills/`) before replacing them. Never write through symlinks.

## Order of Execution

Run only the steps flagged as `MISSING` or `DRIFT` by `omarchy/check.sh`.

### 1. Core packages and shells
- Install missing shell/terminal packages via `omarchy pkg add` (see `omarchy/SETUP.md` section 1).
- Apply shell loaders and Ghostty Zsh config after reviewing existing files:
  ```bash
  bash omarchy-setup.sh --replace-bashrc --replace-starship
  bash omarchy-zsh-setup.sh --replace-zshrc --ghostty
  bash omarchy/zsh/panes-setup.sh --apply
  ```
- Confirm `~/.config/xdg-terminals.list` starts with `com.mitchellh.ghostty.desktop`.

### 2. Shared apps, services, and theme
```bash
bash omarchy/packages/setup.sh && bash omarchy/packages/setup.sh --apply
bash omarchy/syncthing/setup.sh && bash omarchy/syncthing/setup.sh --apply
bash omarchy/megasync/setup.sh && bash omarchy/megasync/setup.sh --apply
bash omarchy/skills/setup.sh && bash omarchy/skills/setup.sh --apply
bash omarchy/themes/stellar/setup.sh && bash omarchy/themes/stellar/setup.sh --apply
```
- If Stellar is not yet installed, install it first with
  `omarchy theme install https://github.com/cicorias/omarchy-stellar-theme`, then
  run `omarchy/themes/stellar/setup.sh --apply` (which preserves the wallpaper via
  `OMARCHY_THEME_SKIP_BACKGROUND=1`).

### 3. Desktop, browser, plugins, and dev tools (see `omarchy/SETUP.md`)
- **Hyprland appearance & login apps** (sections 2 & 7a): merge gaps/slide animations
  into `~/.config/hypr/looknfeel.lua` and the marked login-apps block into
  `~/.config/hypr/autostart.lua`. Validate with `hyprctl reload && hyprctl configerrors`.
- **Idle timings** (section 3): merge `idle.screensaver = 600` and `idle.lock = 660`
  into `~/.config/omarchy/shell.json`; validate JSON with `python3 -m json.tool`.
- **Zen browser** (section 6): `omarchy install browser zen`, then `omarchy default browser zen`.
- **Community plugins** (sections 8–15): inspect `OMARCHY_PATH=/usr/share/omarchy omarchy plugin list --json`;
  install/enable missing baseline plugins without `--yes`. Do not bind `SUPER + A`
  unless requested (App Launcher uses the bar icon; Exposé uses its hot corner).
- **Java/Maven & Akka CLI** (sections 1 & 14): run `bash omarchy/java/setup.sh`;
  install Akka CLI to `/usr/local/bin/akka` if missing.
- **Pi global packages** (section 5): install missing packages from
  `@narumitw/pi-usage`, `pi-intercom`, `pi-subagents`, `pi-web-access` via `pi install npm:<pkg>`.
- **Networking & Docker** (sections 17 & 18): after explicit consent, run
  `bash omarchy/mdns/setup.sh --apply`, apply LAN-scoped UFW rules, and run
  `omarchy-setup-security-sudoless-docker`.

## Verification

```bash
bash omarchy/check.sh --no-fail
ghostty +validate-config
hyprctl configerrors
```

Report applied changes, backup paths, skipped items, and anything requiring a
logout/reboot (such as MEGAsync autostart or Docker group membership).
