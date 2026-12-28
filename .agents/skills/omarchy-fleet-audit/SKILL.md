---
name: omarchy-fleet-audit
description: >-
  Use when syncing main, auditing configuration drift, comparing Omarchy versions
  or plugins, or rolling out a single incremental module across the Omarchy PC fleet.
---

# Omarchy Fleet Audit and Incremental Rollout

Keep all Omarchy PCs listed in `omarchy/fleet.conf` synced to `main` and roll
out individual modules cleanly across the fleet via `bin/omarchy-ctl fleet`.

## Fleet Inventory

- Primary Omarchy fleet list: `omarchy/fleet.conf` (`alias hostname tags`).
- T3 Code linked environments (`t3_environment_links`) also map to these PCs when
  interactive agent orchestration is needed.
- General SSH menu (including non-Omarchy Macs and Wi-Fi IPs): `ssh2.config`.

## Standard Fleet Sync and Drift Audit (Read-Only)

1. Push local `main` to `origin/main` first if rolling out a newly added module or check.
2. Sync `main` across all fleet PCs (fast-forward only; never discards local edits):
   ```bash
   ./bin/omarchy-ctl fleet sync
   ```
3. Run read-only drift checks across the entire fleet (or for a single module):
   ```bash
   ./bin/omarchy-ctl fleet check --only-issues --no-fail
   ./bin/omarchy-ctl fleet check 18-megasync
   ```
4. Present a fleet matrix separating:
   - **Fleet-wide gaps** (items missing on most/all PCs after a new baseline addition)
   - **Machine-specific drift** (conflicting files, missing theme palettes, extra
     hardware/display plugins, or older Omarchy versions)

## Rolling Out One Incremental Feature Across the Fleet

1. Test and verify the module locally first:
   ```bash
   ./bin/omarchy-ctl test <module>
   ./bin/omarchy-ctl plan <module>
   ./bin/omarchy-ctl apply <module>
   ```
2. Commit, push `main`, and sync the fleet (`./bin/omarchy-ctl fleet sync`).
3. Preview across all PCs:
   ```bash
   ./bin/omarchy-ctl fleet plan <module>
   ```
4. Apply across all PCs (or a subset via `--hosts h1,h2` or `--tag desktop`):
   - **Non-sudo `user` modules** run in parallel over passwordless SSH:
     ```bash
     ./bin/omarchy-ctl fleet apply <module>
     ```
   - **Multi-host modules** like `19-ssh-mesh` run their coordinated `mod_fleet_apply`
     hook automatically (`./bin/omarchy-ctl fleet apply ssh-mesh`).
   - **Privileged / interactive modules** (`sudo` / `interactive`) require explicit
     consent and `--tty` (runs serially with `ssh -t` for password/trust prompts):
     ```bash
     ./bin/omarchy-ctl fleet apply <module> --tty
     ```
5. Re-run `./bin/omarchy-ctl fleet check <module> --no-fail` to confirm `0 drift`.

## Safe Fleet Rules

- Never remove extra third-party plugins (`[INFO   ] plugins.extra`) or
  hardware-specific monitor scaling unless explicitly asked.
- When resolving a conflicting file or directory (such as a duplicate skill folder),
  move the backup **outside** any directory that tools auto-scan (for example,
  back up `~/.pi/agent/skills/unslop` to `~/.pi/agent/unslop.bak.<id>/`).
