# Repository Guidelines

`AGENTS.md` is the canonical agent instruction file for this repository.
`CLAUDE.md` and `GEMINI.md` are symlinks to `AGENTS.md` so Codex, Pi, Claude
Code, Gemini CLI, and Antigravity (Gemini Neon) share one source of truth.

## Project Structure & Module Organization
This repository's primary focus is configuring and keeping Omarchy Linux PCs
consistent across a home LAN, while retaining legacy Arch Linux and macOS configs.

- `omarchy/`: Omarchy runbook (`SETUP.md`), drift checker (`check.sh`), Bash/Zsh profiles, Ghostty shell config, Starship presets, shared packages, global user skills (`omarchy/skills/`), Java/SDKMAN, mDNS, MEGAsync, Syncthing, Stellar theme contrast, and automated tests
- `omarchy-setup.sh` and `omarchy-zsh-setup.sh`: top-level Omarchy shell installers
- `ssh2`, `ssh2.config`, `lib/ssh2-*.sh`, `tests/test_ssh2*.py`: LAN SSH target picker, mDNS discovery, and SSH config sync
- `.agents/skills/` (symlinked into `.claude/skills/`): project-local agent skills for operating and maintaining this repository
- `arch-linux/` and `mac/`: legacy standalone platform app configs
- `src/`: legacy configs (`src/arch-linux/`, `src/mac/`, `src/tmux/`, `src/lvim/`, `src/neovim/scripts/`)

Prefer `omarchy/` for all Omarchy changes and `arch-linux/` or `mac/` only if touching legacy platform configs. Keep unrelated legacy files in place unless explicitly migrating them; apply machine-specific overrides only where needed.

## Project-Local Skills
Use these repo skills when working in this repository (discovered automatically from `.agents/skills/` by Codex, Pi, and Antigravity/Gemini, and from `.claude/skills/` by Claude Code):

- `omarchy-setup-pc`: onboard a new Omarchy PC or align one machine with `omarchy/SETUP.md`
- `omarchy-fleet-audit`: sync `main` and audit/remediate drift across linked Omarchy PCs
- `omarchy-add-config`: add a new package, setup script, skill, or config to the baseline cleanly
- `ssh2-lan-networking`: manage `ssh2.config`, `~/.ssh/config` aliases, mDNS advertising, and LAN SSH/UFW checks

Note the distinction: `.agents/skills/` holds skills specific to **this dotfiles repository**, while `omarchy/skills/` holds **global user skills** (such as `unslop`) installed across all projects via `bash omarchy/skills/setup.sh --apply`.

## Safety & Public Repository Rules
- **Never edit `/usr/share/omarchy/`.** Read defaults there, put user overrides in `~/.config/`.
- **This repository is public on GitHub (`mckeeh3/dotfiles`).** Never commit secrets, tokens, private keys, histories, browser profiles, or machine-local overrides (`~/.config/dotfiles/*.local.*`). `ssh2.config` intentionally tracks private RFC1918 LAN IPs only (no usernames or credentials).
- **Preview before mutating.** Run setup scripts without `--apply` first, back up modified existing files outside the repo, refuse to overwrite symlinks blindly, and obtain user consent before privileged or security-sensitive changes (`mdns`, `ufw`, `sudoless-docker`, AUR packages, or third-party plugins).

## Build, Test, and Development Commands
There is no build step; validate changes with the unified offline test runner and drift checker.

- `bash omarchy/tests/run-all.sh`: run all syntax checks, agent-config/skill checks, Starship prompt checks, Omarchy setup/drift tests, `ssh2`/mDNS unit tests, and PTY interactive shell tests
- `bash omarchy/tests/run-all.sh --fast`: same suite without the slower PTY interactive tests
- `bash omarchy/check.sh`: read-only drift audit comparing the current Omarchy PC against the repository baseline (supports `--only-issues` and `--no-fail`)
- Legacy checks (only when touching legacy files):
  - `bash -n src/neovim/scripts/*.sh`
  - `lua -e "dofile('src/lvim/config.lua')"`
  - `tmux -f src/tmux/tmux.conf.local -L dotfiles-test new -d && tmux -L dotfiles-test kill-server`
- `git status` and `git diff`: review exact config changes before commit

## Coding Style & Naming Conventions
- Shell scripts: Bash with 2-space indentation; keep scripts idempotent, preview-by-default (`--apply` or `--replace-*` to mutate), and guard destructive moves/symlinks with checks.
- Lua (`src/lvim/config.lua`): concise option blocks; group plugin declarations in `lvim.plugins`.
- Config filenames should match target tools exactly (`zshrc`, `vimrc`, `alacritty.toml`).
- New Omarchy setup scripts should follow `omarchy/<area>/setup.sh` with an offline test under `omarchy/tests/`, a drift check in `omarchy/check.sh`, and registration in `omarchy/tests/run-all.sh`.

## Testing Guidelines
Run `bash omarchy/tests/run-all.sh` (or `--fast` during iteration, then full before commit) whenever changing `omarchy/`, `omarchy-*.sh`, `ssh2`, `lib/ssh2-*.sh`, or `.agents/skills/`. All tests use temporary `HOME` directories and mocks so they never alter live configs or install packages.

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
