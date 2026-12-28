# Repository Guidelines

`AGENTS.md` is the canonical agent instruction file for this repository.
`CLAUDE.md` and `GEMINI.md` are symlinks to `AGENTS.md` so Codex, Pi, Claude
Code, Gemini CLI, and Antigravity (Gemini Neon) share one source of truth.

## Project Structure & Module Organization
This repository's primary focus is configuring new Omarchy Linux PCs and
rolling out incremental features consistently across the home-LAN Omarchy fleet.

- `bin/omarchy-ctl`: single unified CLI for module listing, drift checking (`check`), previews (`plan`), idempotent local applies (`apply`), tests (`test`), and parallel fleet sync/check/apply (`fleet`)
- `bin/ssh-mesh-setup`: portable Bash 3.2+ / POSIX script (also invoked via `ssh2 --setup-mesh` and `omarchy-ctl fleet apply ssh-mesh`) for all-to-all passwordless SSH across all 9 LAN PCs (8 Omarchy PCs + macOS `mac-2022`)
- `omarchy/fleet.conf`: active Omarchy PC fleet inventory (`linux-left`, `linux-center`, `linux-right`, `linux-test`, `linux-tv`, `mac-2019`, `imac-2019`, `mac-2016`)
- `omarchy/modules/19-ssh-mesh/hosts.conf`: full 9-PC SSH mesh inventory (8 Omarchy PCs + macOS `mac-2022`)
- `omarchy/lib/common.sh`: shared helpers for modules (status reporting, backups, symlink refusal, local skip overrides)
- `omarchy/modules/<nn>-<name>/`: 22 self-contained, independently runnable modules (`module.sh`, optional data files like `plugins.txt`/`packages.txt`, and colocated `test.sh`)
- `omarchy/`: Omarchy runbook (`SETUP.md`), backwards-compatible drift wrapper (`check.sh`), live-sourced shell profiles (`bash/`, `zsh/`, `ghostty-zsh.conf`, `starship-prompts/`), shared packages (`packages/`), global user skills (`skills/`), Java/SDKMAN, mDNS, MEGAsync, Syncthing, Stellar theme contrast, and automated tests (`tests/run-all.sh`)
- `omarchy-setup.sh` and `omarchy-zsh-setup.sh`: top-level Omarchy shell installers (used directly or via modules `02-bash`/`03-zsh`/`04-ghostty`)
- `ssh2`, `ssh2.config`, `lib/ssh2-*.sh`, `tests/test_ssh2*.py`: LAN SSH target picker, mDNS discovery, and SSH config sync
- `.agents/skills/` (symlinked into `.claude/skills/`): project-local agent skills for operating and maintaining this repository
- `legacy/`: older standalone Arch Linux and macOS configs (`legacy/arch-linux/`, `legacy/mac/`, `legacy/src/`)

Prefer `omarchy/modules/` (invoked through `bin/omarchy-ctl`) for all new Omarchy features. Keep live-sourced paths (`omarchy/bash/`, `omarchy/zsh/`, `omarchy/ghostty-zsh.conf`, `omarchy/skills/`, `ssh2`) stable so `git pull` never breaks existing PCs.

## Project-Local Skills
Use these repo skills when working in this repository (discovered automatically from `.agents/skills/` by Codex, Pi, and Antigravity/Gemini, and from `.claude/skills/` by Claude Code):

- `omarchy-setup-pc`: onboard a new Omarchy PC or align one machine with `bin/omarchy-ctl` and `omarchy/SETUP.md`
- `omarchy-fleet-audit`: sync `main`, audit drift, or roll out one module across the Omarchy fleet
- `omarchy-add-config`: add a new self-contained module, package, skill, or config to the baseline cleanly
- `ssh2-lan-networking`: manage `ssh2.config`, `~/.ssh/config` aliases, mDNS advertising, and LAN SSH/UFW checks

Note the distinction: `.agents/skills/` holds skills specific to **this dotfiles repository**, while `omarchy/skills/` holds **global user skills** (such as `unslop`) installed across all projects via `bin/omarchy-ctl apply skills`.

## Safety & Public Repository Rules
- **Never edit `/usr/share/omarchy/`.** Read defaults there, put user overrides in `~/.config/`.
- **This repository is public on GitHub (`mckeeh3/dotfiles`).** Never commit secrets, tokens, private keys, histories, browser profiles, or machine-local overrides (`~/.config/dotfiles/*.local.*`). `ssh2.config` intentionally tracks private RFC1918 LAN IPs only (no usernames or credentials).
- **Preview before mutating.** Run `bin/omarchy-ctl plan` (or module setup scripts without `--apply`) first, back up modified existing files outside the repo, refuse to overwrite symlinks blindly, and obtain user consent before privileged or security-sensitive modules (`MODULE_PRIVILEGE=sudo|interactive`, such as `mdns-sshd`, `ufw-lan`, `docker-sudoless`, AUR apps, or third-party plugins).

## Build, Test, and Development Commands
There is no build step; validate changes with `bin/omarchy-ctl` and the unified offline test runner.

- `bin/omarchy-ctl list`: list all 22 modules with privilege level, tags, and description
- `bin/omarchy-ctl check [--only-issues] [--no-fail] [module...]`: read-only drift audit (also wrapped by `bash omarchy/check.sh`)
- `bin/omarchy-ctl plan [module...]` / `bin/omarchy-ctl apply <module...|--user|--privileged>`: preview or apply modules independently or in groups
- `bin/omarchy-ctl fleet <list|sync|check|plan|apply> [module...]`: manage all PCs in `omarchy/fleet.conf`
- `bash omarchy/tests/run-all.sh`: run all syntax checks, agent-config/skill checks, Starship prompt checks, `omarchy-ctl` + auto-discovered module tests, `ssh2`/mDNS unit tests, and PTY interactive shell tests
- `bash omarchy/tests/run-all.sh --fast`: same suite without the slower PTY interactive tests
- Legacy checks (only when touching files under `legacy/`):
  - `bash -n legacy/src/neovim/scripts/*.sh`
  - `lua -e "dofile('legacy/src/lvim/config.lua')"`
  - `tmux -f legacy/src/tmux/tmux.conf.local -L dotfiles-test new -d && tmux -L dotfiles-test kill-server`
- `git status` and `git diff`: review exact config changes before commit

## Coding Style & Naming Conventions
- Shell scripts: Bash with 2-space indentation; keep scripts idempotent, preview-by-default (`plan` before `apply`), and guard destructive moves/symlinks with checks.
- Every new Omarchy feature belongs in `omarchy/modules/<nn>-<name>/` with `module.sh` (`MODULE_DESC`, `MODULE_PRIVILEGE`, `MODULE_TAGS`, `mod_check`, `mod_plan`, `mod_apply`) and a colocated offline `test.sh` (auto-discovered by `omarchy/tests/run-all.sh` and `bin/omarchy-ctl`).
- Lua (`legacy/src/lvim/config.lua`): concise option blocks; group plugin declarations in `lvim.plugins`.
- Config filenames should match target tools exactly (`zshrc`, `vimrc`, `alacritty.toml`).

## Testing Guidelines
Run `bash omarchy/tests/run-all.sh` (or `--fast` during iteration, then full before commit) whenever changing `bin/`, `omarchy/`, `omarchy-*.sh`, `ssh2`, `lib/ssh2-*.sh`, or `.agents/skills/`. All tests use temporary `HOME` directories and mocks so they never alter live configs or install packages.

- For shell changes, also smoke-test in a fresh shell (`exec bash` / `exec zsh`).
- For editor/terminal configs, start the tool with the updated config and confirm startup has no errors.

## Commit & Pull Request Guidelines
Recent history uses short, imperative commit subjects (examples: `add helix config`, `housekeeping`).

- Keep subject lines brief, lowercase, and action-focused.
- Group related dotfile updates in one commit; avoid mixing unrelated platforms/tools.
- PRs should include:
  - what changed and why
  - affected paths (example: `omarchy/check.sh`)
  - manual validation steps run
  - screenshots only when UI-facing terminal/editor appearance changes
