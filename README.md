
# Dotfiles (Omarchy Fleet Control + Legacy Configs)

This repository has two primary goals:

1. **New Omarchy PC bootstrap:** apply the full fleet baseline in dependency order.
2. **Incremental fleet rollout:** add or update a single independent module and roll it out across all Omarchy PCs listed in [omarchy/fleet.conf](omarchy/fleet.conf).

Everything is driven through one CLI: **[bin/omarchy-ctl](bin/omarchy-ctl)** over 22 self-contained modules in `omarchy/modules/`. See [omarchy/SETUP.md](omarchy/SETUP.md) for detailed rationale, manual notes, and security guidance.

## Quick start (`bin/omarchy-ctl`)

### New PC setup

```bash
# List all 22 independent modules (user, sudo, interactive)
./bin/omarchy-ctl list

# Read-only drift audit on this PC (also wrapped by: bash omarchy/check.sh)
./bin/omarchy-ctl check
./bin/omarchy-ctl check --only-issues

# Preview and apply all safe non-sudo user modules in order
./bin/omarchy-ctl plan --user
./bin/omarchy-ctl apply --user

# Explicitly apply privileged/interactive modules (packages, plugins, mdns, ufw, docker)
./bin/omarchy-ctl plan --privileged
./bin/omarchy-ctl apply --privileged
```

### Incremental single-module rollout across the fleet

Each module can be checked, planned, tested, and applied independently by full name (`18-megasync`) or short name (`megasync`):

```bash
# Test and apply one module locally
./bin/omarchy-ctl test megasync
./bin/omarchy-ctl plan megasync
./bin/omarchy-ctl apply megasync

# Sync main across all 6 Omarchy PCs, audit one module, then roll it out in parallel
./bin/omarchy-ctl fleet sync
./bin/omarchy-ctl fleet check megasync
./bin/omarchy-ctl fleet apply megasync

# Target specific PCs, or step through sudo/interactive modules with a TTY
./bin/omarchy-ctl fleet apply theme-stellar --hosts linux-right,linux-test
./bin/omarchy-ctl fleet apply shared-apps --tty

# Re-sync passwordless SSH mesh across all 9 LAN PCs (8 Omarchy PCs + macOS mac-2022):
./bin/ssh-mesh-setup --preview                   # Check reachability & which PCs need 1-time bootstrap
./bin/ssh-mesh-setup --sync-config               # Enroll & verify 9x9 mesh (works from Linux or macOS)
./bin/ssh-mesh-setup --sync-config --user mac-2022=<mac-user>  # If macOS username differs
ssh2 --setup-mesh --preview --discover           # Also run mDNS / --scan LAN discovery
./bin/omarchy-ctl fleet apply ssh-mesh           # Same 9-PC mesh setup via omarchy-ctl
```

Per-PC opt-outs stay outside Git in `~/.config/dotfiles/omarchy-ctl.local.conf`
(for example `SKIP_MODULES=(hypr-autostart)`).

### Validation

```bash
bash omarchy/tests/run-all.sh        # Full offline suite + PTY shell tests
bash omarchy/tests/run-all.sh --fast # Skip slow PTY interactive tests
./bin/omarchy-ctl test ssh-mesh      # Run one module's colocated test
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
  projects via `./bin/omarchy-ctl apply skills`.

## Legacy platform configs

Older standalone Arch Linux and macOS configs have been moved under `legacy/`
(`legacy/arch-linux/`, `legacy/mac/`, `legacy/src/`, `legacy/arch-linux-setup.sh`,
`legacy/mac-setup.sh`). Do not run `legacy/arch-linux-setup.sh` on Omarchy.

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
