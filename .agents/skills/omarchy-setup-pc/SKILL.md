---
name: omarchy-setup-pc
description: >-
  Use when onboarding a new Omarchy PC or bringing a single Omarchy machine into
  alignment with this dotfiles repository's baseline using bin/omarchy-ctl and omarchy/SETUP.md.
---

# Omarchy PC Setup

Apply this repository's 22-module Omarchy baseline safely and idempotently on a single PC via `bin/omarchy-ctl`.

## Rules

1. Run the read-only drift audit first so you only repair missing or drifted modules:
   ```bash
   ./bin/omarchy-ctl check
   ```
2. Read the relevant sections of `omarchy/SETUP.md` before changing desktop,
   browser, plugin, firewall, or security settings.
3. Never edit anything under `/usr/share/omarchy/`. Put user overrides under `~/.config/`.
4. Always run `./bin/omarchy-ctl plan` before `apply`.
5. Ask for explicit user confirmation before privileged or interactive modules
   (`MODULE_PRIVILEGE=sudo|interactive`):
   - `01-shell-packages`, `06-shared-apps` (AUR), `07-browser-zen`
   - `12-plugins` (third-party plugins; never pass `--yes`)
   - `15-akka`, `20-mdns-sshd`, `21-ufw-lan`, `22-docker-sudoless`
6. Back up existing files outside the repository (and outside scanned skill folders
   like `~/.pi/agent/skills/`) before replacing them. Never write through symlinks.
7. For a PC that should permanently opt out of specific modules, put
   `SKIP_MODULES=(...)` in `~/.config/dotfiles/omarchy-ctl.local.conf` (outside Git).

## Order of Execution

### 1. Inspect available modules and current drift
```bash
./bin/omarchy-ctl list
./bin/omarchy-ctl check --only-issues --no-fail
```

### 2. Preview and apply safe non-sudo user modules
```bash
./bin/omarchy-ctl plan --user
./bin/omarchy-ctl apply --user
```
Or target any single module independently by full or short name (e.g., `./bin/omarchy-ctl apply megasync`).

### 3. Preview and apply privileged/interactive modules (after user consent)
```bash
./bin/omarchy-ctl plan --privileged
./bin/omarchy-ctl apply 01-shell-packages 06-shared-apps 07-browser-zen
./bin/omarchy-ctl apply 12-plugins 15-akka 20-mdns-sshd 21-ufw-lan 22-docker-sudoless
```

### 4. Join the PC to the passwordless SSH mesh (if part of the fleet)
Add the PC to `omarchy/fleet.conf` (and `ssh2.config`), then run:
```bash
./bin/omarchy-ctl fleet apply ssh-mesh
```

## Verification

```bash
./bin/omarchy-ctl check --no-fail
ghostty +validate-config
hyprctl configerrors
```

Report applied modules, backup paths, skipped items, and anything requiring a
logout/reboot (such as MEGAsync autostart or Docker group membership).
