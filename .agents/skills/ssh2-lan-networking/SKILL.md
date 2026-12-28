---
name: ssh2-lan-networking
description: >-
  Use when adding or updating LAN hosts in ssh2.config, syncing ~/.ssh/config
  aliases, setting up Avahi mDNS SSH advertising, or troubleshooting ssh2 and
  LAN firewall rules on Omarchy PCs.
---

# LAN SSH (`ssh2`), mDNS, and Firewall Workflow

Manage the home-LAN SSH target inventory (`ssh2.config`), `~/.ssh/config` host
aliases, and opt-in Avahi `_ssh._tcp` discovery across Omarchy PCs.

## Key Files

- `ssh2`: interactive target picker (`--no-mdns`, `--scan [CIDR]`, `--sync-ssh-config`, `--setup-mesh`)
- `bin/ssh-mesh-setup`: portable Linux/macOS (Bash 3.2+) all-to-all passwordless SSH mesh bootstrap and verifier
- `omarchy/modules/19-ssh-mesh/hosts.conf`: full 9-PC SSH mesh list (8 Omarchy PCs including `imac-2019` and `mac-2016`, plus macOS `mac-2022`)
- `ssh2.config`: manual `label ip-address` host list for the home LAN
- `lib/ssh2-mdns.sh`: bounded IPv4 mDNS discovery (Avahi on Linux, Bonjour on macOS)
- `lib/ssh2-config.sh`: manages the `# BEGIN ssh2 managed hosts` block in `~/.ssh/config`
- `omarchy/mdns/setup.sh` and `omarchy/mdns/ssh.service.in`: opt-in Omarchy installer
  for `sshd`, `avahi-daemon`, and `/etc/avahi/services/ssh2.service`
- `omarchy/mdns/README.md`: full security notes, limits, and macOS Bonjour instructions

## All-to-All Passwordless SSH Mesh (9 PCs: 8 Omarchy + macOS `mac-2022`)

Run from **any** of the 9 PCs (Linux or macOS):

```bash
# 1. Preview reachability, live mDNS/nmap discovery, and which hosts need 1-time password bootstrap:
./bin/ssh-mesh-setup --preview --discover
# Or scan the subnet:
./bin/ssh-mesh-setup --preview --scan 192.168.7.0/24

# 2. Bootstrap unconfigured hosts (prompts once per unbootstrapped PC), collect all 9 public keys,
#    distribute to ~/.ssh/authorized_keys, sync ~/.ssh/config aliases, and verify the 9x9 mesh:
./bin/ssh-mesh-setup --sync-config
# If mac-2022 uses a different macOS username:
./bin/ssh-mesh-setup --sync-config --user mac-2022=<mac-user>
# Also available as:
ssh2 --setup-mesh --sync-config
./bin/omarchy-ctl fleet apply ssh-mesh
```

Private keys never leave their host; each PC generates its own Ed25519 key locally and only public keys are merged (deduplicated, preserving existing entries like `herdr-mobile`).

## Updating `ssh2.config` and `~/.ssh/config`

1. `mckeeh3/dotfiles` is a **public** repository. Put only `label` and private
   RFC1918 LAN IP (or local DNS name) in `ssh2.config`—never usernames, keys,
   tokens, or public endpoints.
2. Keep labels unique (case-insensitive) and valid SSH host tokens.
3. To sync manual labels into `~/.ssh/config` on a machine:
   ```bash
   ssh2 --sync-ssh-config
   ```
   This updates only the marked `# BEGIN ssh2 managed hosts` block with mode `0600`,
   refuses symlinked `~/.ssh/config`, and refuses aliases already defined outside
   its block.

## Enabling Incoming SSH + mDNS Advertising on an Omarchy PC

Always confirm explicit user consent first: this enables incoming SSH access on
the machine.

1. Run in a visible terminal (uses `omarchy pkg add` and `sudo` for `sshd -T`,
   Avahi service install, and systemd):
   ```bash
   bash omarchy/mdns/setup.sh --apply
   ```
   The script validates standard `/usr/bin/sshd -D`, single port, wildcard IPv4
   listening, and existing `/etc/avahi/services/*.service` files before enabling
   `avahi-daemon.service` and `sshd.service`. It never changes SSH auth or UFW rules.
2. Verify from another LAN PC:
   ```bash
   avahi-browse --resolve --terminate _ssh._tcp
   ssh2
   ```

## UFW LAN Rules Check

`omarchy/mdns/setup.sh` intentionally does not alter UFW. When UFW is enabled
(`ENABLED=yes` in `/etc/ufw/ufw.conf`), check `sudo ufw status verbose` and check
for active non-LAN SSH sessions (`ss -tn state established '( sport = :22 )'`)
before applying the LAN rules from `omarchy/SETUP.md` section 17:

```bash
lan=192.168.0.0/16
sudo ufw limit from "$lan" to any port 22 proto tcp comment 'ssh (LAN, rate limited)'
sudo ufw allow from "$lan" to any port 5353 proto udp comment 'mdns (LAN)'
sudo ufw allow from "$lan" to any port 22000 comment 'syncthing (LAN)'
sudo ufw allow from "$lan" to any port 21027 proto udp comment 'syncthing discovery (LAN)'
```

## Offline Validation

Run after any edit to `ssh2`, `ssh2.config`, `lib/ssh2-*.sh`, or `omarchy/mdns/`:

```bash
bash -n ssh2 lib/ssh2-mdns.sh lib/ssh2-config.sh omarchy/mdns/setup.sh
python3 -m unittest discover -s tests -p 'test_ssh2*.py'
```
