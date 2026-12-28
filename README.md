
# Dotfiles (Omarchy PC Setup + Legacy Arch/macOS Configs)

The primary focus of this repository is setting up new **Omarchy** PCs on this
home LAN and keeping their configuration consistent. See the full runbook in
[omarchy/SETUP.md](omarchy/SETUP.md).

## Omarchy quick start & drift check

Check what is missing or drifted on any Omarchy PC (read-only):

```bash
bash omarchy/check.sh
bash omarchy/check.sh --only-issues
```

Core repeatable installers (preview by default unless `--apply` / `--replace-*` is passed):

| Area | Command | Guide |
| --- | --- | --- |
| Bash fallback, Starship prompt & `ssh2` | `bash omarchy-setup.sh --replace-bashrc --replace-starship` | [omarchy/README.md](omarchy/README.md) |
| Zsh in Ghostty | `bash omarchy-zsh-setup.sh --replace-zshrc --ghostty` | [omarchy/zsh/README.md](omarchy/zsh/README.md) |
| Zellij & Herdr Zsh pane shells | `bash omarchy/zsh/panes-setup.sh --apply` | [omarchy/SETUP.md](omarchy/SETUP.md#7-zellij-with-zsh-as-the-default-pane-shell) |
| Shared repo & AUR apps | `bash omarchy/packages/setup.sh --apply` | [omarchy/packages/README.md](omarchy/packages/README.md) |
| Shared agent skills (Pi, Codex, Claude, Gemini) | `bash omarchy/skills/setup.sh --apply` | [omarchy/skills/README.md](omarchy/skills/README.md) |
| Stellar theme selection contrast | `bash omarchy/themes/stellar/setup.sh --apply` | [omarchy/themes/stellar/README.md](omarchy/themes/stellar/README.md) |
| MEGAsync tray-wait drop-in | `bash omarchy/megasync/setup.sh --apply` | [omarchy/SETUP.md](omarchy/SETUP.md#16a-megasync) |
| Syncthing user service | `bash omarchy/syncthing/setup.sh --apply` | [omarchy/SETUP.md](omarchy/SETUP.md#16-syncthing) |
| LAN SSH + Avahi mDNS advertising | `bash omarchy/mdns/setup.sh --apply` | [omarchy/mdns/README.md](omarchy/mdns/README.md) |
| Java & Maven via SDKMAN! | `bash omarchy/java/setup.sh` | [omarchy/java/README.md](omarchy/java/README.md) |

Run all offline syntax, installer, drift-check, `ssh2`, and PTY shell tests:

```bash
bash omarchy/tests/run-all.sh
# Skip slow PTY interactive tests:
bash omarchy/tests/run-all.sh --fast
```

## AI agent instructions and project skills

This repository is configured for Codex, Pi, Claude Code, and Gemini Neon /
Antigravity from a single source of truth:

- `AGENTS.md` (canonical instructions), with `CLAUDE.md` and `GEMINI.md`
  symlinked to it.
- `.agents/skills/` (with per-skill symlinks in `.claude/skills/`): project-local
  skills (`omarchy-setup-pc`, `omarchy-fleet-audit`, `omarchy-add-config`,
  `ssh2-lan-networking`) for operating and maintaining this dotfiles repo.
- `omarchy/skills/`: global user skills (such as `unslop`) installed across all
  projects via `bash omarchy/skills/setup.sh --apply`.

Do not use `arch-linux-setup.sh` on Omarchy; it deploys the legacy Arch Zsh and
application configs. Local overrides and installer backups stay outside Git.

## Legacy platform configs

Older standalone configs remain in `arch-linux/`, `mac/`, and `src/` for
non-Omarchy machines and reference (`arch-linux-setup.sh`, `mac-setup.sh`,
`src/tmux/`, `src/lvim/`, `src/neovim/scripts/`).

## SSH target picker

`ssh2` merges targets from `ssh2.config` (format: `label address`) with automatic
mDNS SSH discovery (Avahi on Linux, Bonjour on macOS). Manual targets remain
supported for PCs without mDNS. Press Enter to connect, or `q` to cancel.

```bash
ssh2                          # Configured targets + mDNS (bounded discovery)
ssh2 --no-mdns                # Configured targets only
ssh2 --scan                   # Discover targets on 192.168.7.0/24
ssh2 --scan 192.168.8.0/24     # Discover targets on another IPv4 subnet
ssh2 --sync-ssh-config         # Add manual labels as SSH aliases
```

For Omarchy, `bash omarchy-setup.sh --setup-mdns` (or
`bash omarchy-zsh-setup.sh --setup-mdns`) installs missing Avahi/OpenSSH packages,
enables **incoming SSH access**, and advertises the configured SSH port. Existing
SSH settings and firewall rules are not changed. See [mDNS setup](omarchy/mdns/README.md)
for standalone setup, macOS advertising, manual config, and security limitations.
Automatic discovery is IPv4-only; manual IPv6/SSH aliases still work. Missing or
failing discovery tools fall back to configured targets. Discovered targets
prompt for a username and honor advertised ports; manual entries keep existing
SSH config behavior. Discoveries are never saved to the config.
`--sync-ssh-config` updates only a marked block in `~/.ssh/config` from manual
`ssh2.config` entries. It refuses an alias already defined outside that block;
review SSH `Include` files and wildcard `Host` rules yourself before syncing.
Use IPs or resolvable DNS names as addresses: SSH does not expand `HostName`
through another SSH alias.

Scanning requires Nmap (`sudo pacman -S nmap` on Arch, `brew install nmap`
on macOS), but does not require sudo. Only scan networks you own or have
permission to scan. Hosts that ignore ping are included; large subnets or
filtered ports can take a while.

Scan results reuse configured labels, otherwise use reverse-DNS hostnames when
available, falling back to IPs. Scan mode works without a config file and asks
for an SSH username (Enter uses your local username). Discoveries are never
written to the config. An open TCP port 22 does not guarantee an SSH service
or valid login credentials; SSH on other ports is not discovered.

Validation: `bash -n ssh2 lib/ssh2-mdns.sh lib/ssh2-config.sh`, and
`python3 -m unittest discover -s tests -p 'test_ssh2*.py'`
(the tests mock discovery, Nmap, SSH, and privileged setup; no live network or system changes).

## tmux

Use [Awesome Tmux](https://github.com/rothgar/awesome-tmux).

Copy or link to `~/.tmux.conf.local` for custom config settings.

On Arch Linux, install `xclip`.
