---
name: omarchy-add-config
description: >-
  Use when adding or updating a module, package, setup script, shell setting,
  Starship prompt, shared agent skill, or Omarchy baseline preference in this repo.
---

# Adding Features to the Omarchy Baseline

Follow this workflow so every new feature can be installed on a fresh PC **and**
rolled out independently across the existing fleet via `bin/omarchy-ctl`.

## Where New Items Belong

| What you are adding | Location |
| --- | --- |
| New independent Omarchy feature/customization | `omarchy/modules/<nn>-<name>/module.sh` (+ colocated data files & `test.sh`) |
| Pacman or Omarchy repo app | `omarchy/packages/repo.txt` (managed by `06-shared-apps`) |
| AUR-only app | `omarchy/packages/aur.txt` (managed by `06-shared-apps`) |
| Community Omarchy plugin | `omarchy/modules/12-plugins/plugins.txt` |
| Global Pi package | `omarchy/modules/14-pi-packages/packages.txt` |
| Global user agent skill (all projects) | `omarchy/skills/<name>/SKILL.md` (managed by `13-skills`) |
| Dotfiles-repo-only agent skill | `.agents/skills/<name>/SKILL.md` + symlink in `.claude/skills/<name>` |
| Bash / Zsh shell customization | `omarchy/bash/` or `omarchy/zsh/` (keep paths stable for live loaders) |
| Starship prompt preset | `omarchy/starship-prompts/<name>.toml` |

Do not put Omarchy changes under `legacy/`.

## Module Contract (`omarchy/modules/<nn>-<name>/module.sh`)

`bin/omarchy-ctl` and `omarchy/tests/run-all.sh` auto-discover modules and their
tests—no central registry edits are needed. Every `module.sh` must define:

```bash
MODULE_DESC="Short description"
MODULE_PRIVILEGE="user"   # user | sudo | interactive
MODULE_DEPS=""            # optional space-separated prerequisite module IDs/names
MODULE_TAGS="core"        # comma-separated tags

mod_check() { ... }       # read-only: call mod_ok / mod_drift / mod_missing / mod_info
mod_plan()  { ... }       # dry-run preview (zero mutations)
mod_apply() { ... }       # idempotent apply (backups outside repo, refuse symlinks)
# Optional: mod_fleet_apply() for multi-host coordinated modules (like 19-ssh-mesh)
```

Safety requirements:
- Guard user-level applies with `require_non_root` and `refuse_symlink_or_special`.
- Back up modified existing files via `backup_existing_file`.
- Never write to `/usr/share/omarchy/`.
- Avoid trailing `cond && mod_*` as the last statement in a function under `set -e`
  (use `if ...; then ...; fi`).
- Add a colocated offline `test.sh` using a temporary `HOME` and mocks.

## Public-Repo Safety & Validation

`mckeeh3/dotfiles` is **public on GitHub**. Review `git diff` to ensure no secrets,
tokens, private keys, histories, or machine-local overrides (`*.local.*`) are staged.

Validate before committing:

```bash
./bin/omarchy-ctl test <name>       # run the new module's colocated test
bash omarchy/tests/run-all.sh       # full offline suite + auto-discovered module tests + PTY tests
./bin/omarchy-ctl check --no-fail   # verify live read-only drift output on this PC
```
