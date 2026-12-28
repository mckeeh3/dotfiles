---
name: omarchy-fleet-audit
description: >-
  Use when syncing main, auditing configuration drift, comparing Omarchy versions
  or plugins, or applying repeatable fixes across multiple linked Omarchy PCs.
---

# Omarchy Fleet Audit and Sync

Keep all Omarchy PCs on the home LAN synced to `main` and consistent with the
repository baseline.

## Discovering the Fleet

- In T3 Code, call `t3_environment_links` to list linked remote machines and check
  reachability, and `t3_project_list` (per `environmentId`) to confirm each
  machine's local `dotfiles` project ID (`/home/hxmc/dotfiles`).
- The static LAN host inventory also lives in `ssh2.config` at the repo root.

## Standard Fleet Sync and Drift Audit (Read-Only)

1. Verify local `main` is clean and pushed to `origin/main` first if you want
   remotes to run the latest `omarchy/check.sh`.
2. Run locally:
   ```bash
   git fetch --prune origin && git status -sb
   bash omarchy/check.sh --no-fail
   ```
3. In parallel across all reachable linked environments (using `delegate_task`
   with `isolation: "shared"` targeting each environment's `dotfiles` project):
   - Fast-forward `main` safely: `git fetch --prune origin && git pull --ff-only origin main`.
     Never discard, reset, or force-overwrite uncommitted local work. If `main`
     cannot fast-forward, leave it untouched and report why.
   - Run `bash omarchy/check.sh --no-fail` (strictly read-only; no installs or config edits).
   - Return: HEAD short SHA, `omarchy/check.sh` header (hostname + Omarchy version),
     all `[DRIFT  ]`, `[MISSING]`, and `[INFO   ]` lines, and the `Summary:` line.
4. Present a fleet matrix comparing every PC side by side, clearly separating:
   - **Fleet-wide gaps** (items missing on most/all PCs after a new baseline addition)
   - **Machine-specific drift** (conflicting files, missing theme palettes, extra
     hardware/display plugins, or older Omarchy versions)

## Safe Fleet Remediation Rules

- Never remove extra third-party plugins (reported as `[INFO   ] plugins.extra`,
  for example display helpers on multi-monitor PCs) or hardware-specific monitor
  scaling unless explicitly asked.
- Separate **user-level non-sudo fixes** (`skills/setup.sh`, `megasync/setup.sh`,
  `themes/stellar/setup.sh`, `zsh/panes-setup.sh`, `syncthing/setup.sh`,
  `pi install`) from **privileged/interactive fixes** (`packages/setup.sh`,
  `mdns/setup.sh`, `ufw`, `omarchy-setup-security-sudoless-docker`).
- When resolving a conflicting file or directory (such as a duplicate skill folder),
  move the backup **outside** any directory that tools auto-scan (for example,
  back up `~/.pi/agent/skills/unslop` to `~/.pi/agent/unslop.bak.<id>/`).
- Always re-run `bash omarchy/check.sh --only-issues --no-fail` on each touched
  machine to confirm `0 drift` and report exact before/after counts.
