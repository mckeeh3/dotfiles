---
name: omarchy-add-config
description: >-
  Use when adding or updating a package, setup script, shell setting, Starship
  prompt, shared agent skill, or Omarchy baseline preference in this dotfiles repo.
---

# Adding Configs to the Omarchy Baseline

Follow this workflow whenever extending this repository so new settings propagate
cleanly across all Omarchy PCs without breaking idempotency or tests.

## Where New Items Belong

| What you are adding | Location |
| --- | --- |
| Pacman or Omarchy repo app | `omarchy/packages/repo.txt` |
| AUR-only app | `omarchy/packages/aur.txt` |
| Global user agent skill (all projects) | `omarchy/skills/<name>/SKILL.md` |
| Dotfiles-repo-only agent skill | `.agents/skills/<name>/SKILL.md` + symlink in `.claude/skills/<name>` |
| Bash shell customization | `omarchy/bash/init.sh` or `omarchy/bash/after.sh` |
| Zsh shell customization | `omarchy/zsh/zshrc` or `omarchy/zsh/aliases.zsh` |
| Starship prompt preset | `omarchy/starship-prompts/<name>.toml` (`omarchy/starship.toml` symlinks to `arch-powerline.toml`) |
| New repeatable area installer | `omarchy/<area>/setup.sh` (+ `README.md` if non-trivial) |
| Manual/desktop/security procedure | `omarchy/SETUP.md` |

Do not put Omarchy changes under legacy `arch-linux/`, `mac/`, or `src/`.

## Conventions for New `setup.sh` Scripts

Every new `omarchy/<area>/setup.sh` must:
1. Start with `#!/usr/bin/env bash` and `set -euo pipefail`, using 2-space indentation.
2. **Preview by default** (zero mutations without `--apply` or `--replace-*`).
3. Refuse to run as root (`EUID == 0`) for user-level configs.
4. Refuse to overwrite symlinks or unexpected file types; back up modified existing
   files to unique `*.bak.XXXXXXXX` directories outside the repository.
5. Be idempotent: rerunning `--apply` when already configured makes no writes and
   creates no extra backups.
6. Never write to `/usr/share/omarchy/`.

## Keep Tests, Drift Checks, and Docs in Sync

Whenever you add a baseline item:
1. **Offline test**: add or update a test in `omarchy/tests/` using a temporary
   `HOME` and mocked binaries (never touch live configs or install packages), and
   wire it into `omarchy/tests/run-all.sh`.
2. **Drift check**: add a read-only check in `omarchy/check.sh` and cover it in
   `omarchy/tests/check.sh` so every PC can audit the new requirement.
3. **Docs**: update `omarchy/SETUP.md` (and `README.md` if adding a new top-level
   setup command). Keep `CLAUDE.md` and `GEMINI.md` symlinked to `AGENTS.md`.
4. **Public-repo safety check**: `mckeeh3/dotfiles` is public on GitHub. Inspect
   `git diff` before committing to ensure no secrets, tokens, histories, private
   paths, or machine-local overrides (`*.local.*`) are staged.

## Validation

Run before committing:

```bash
bash omarchy/tests/run-all.sh --fast   # quick iteration
bash omarchy/tests/run-all.sh          # full suite including PTY tests
bash omarchy/check.sh --no-fail        # verify drift check output on this PC
```
