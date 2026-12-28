# Omarchy Zsh in Ghostty

Use Zsh for Ghostty terminals while retaining Bash as the account/login shell
and keeping the existing [Bash profile](../README.md) as a fallback. This is a
standalone Zsh configuration inspired by `arch-linux/zshrc`, not a copy of that
workstation's SDKs, secrets, Powerlevel10k, Powerline, or Oh My Zsh installation.
It never sources Omarchy's Bash rc or changes `/usr/share/omarchy/`.

## Install

From a visible terminal, install the packaged dependencies if needed:

```bash
omarchy pkg add ghostty zsh zsh-autosuggestions zsh-syntax-highlighting zsh-history-substring-search
# Normally already installed on Omarchy:
omarchy pkg add fzf starship zoxide mise
```

For the Akka CLI, follow the [installation step](../SETUP.md#akka-cli).
The shell installer does not install it; the profile enables its completion when
`akka` is available.

From the repository root:

```bash
bash omarchy-zsh-setup.sh --ghostty
# Only if you have reviewed an existing, different ~/.zshrc:
bash omarchy-zsh-setup.sh --replace-zshrc --ghostty
omarchy restart terminal
```

The installer:

- Creates `~/.zshrc` as a loader pointing at this repository.
- With `--ghostty`, appends an include of `omarchy/ghostty-zsh.conf` to
  `${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/config`. This sets
  `command = /usr/bin/zsh`, `background = #000000`, and `background-opacity = 1`
  without replacing your font, other theme colors, or keybindings. Keep this
  include after the Omarchy theme include so the background stays solid black.
- Backs up changed existing files in private `*.bak.XXXXXXXX` directories next
  to the files. Identical reruns do not add backups or duplicate includes.
- Leaves `.bashrc`, the login shell, the selected Starship config, existing
  history, and the desktop's default terminal application unchanged.
- Installs no packages by default and refuses custom `ZDOTDIR` or symlinked
  Ghostty config setups; those need manual configuration.
- With `--setup-mdns`, links `~/.local/bin/ssh2` without overwriting an existing
  different command/link, installs missing Avahi/OpenSSH packages, and enables
  **incoming SSH access** and LAN advertising. Existing authentication/firewall
  settings are untouched. See [mDNS setup](../mdns/README.md). Manual
  `ssh2.config` entries remain supported for PCs without mDNS.

Keep this repository in place. If you move it, update the loader and Ghostty
include (remove the old include before rerunning). An existing `initial-command`
in Ghostty, or an explicit `ghostty -e ...`, can override the first shell.

**Open a new Ghostty window** to use Zsh. Existing shells are not replaced by a
config reload. Interactive SSH sessions also switch to Zsh automatically via
`omarchy/bash/init.sh` once `~/.zshrc` is installed (set `DOTFILES_KEEP_BASH=1`
to remain in Bash over SSH). To also make Zellij and Herdr open Zsh in new panes,
run `bash omarchy/zsh/panes-setup.sh --apply`. `echo $ZSH_VERSION` identifies a
running Zsh; `$SHELL` may still say Bash because it describes the account's login
shell.

## Behavior

- Type `list`, then Up/Down to recall matching history commands one at a time.
  Matches can occur anywhere in a command. Both terminal arrow encodings work.
- Esc enters Vi normal mode without clearing the command, including after
  Up/Down history navigation; `i` returns to insert mode. Ctrl+C abandons the
  current command line.
- Press Esc twice quickly to prepend `sudo` to the current command, or recall
  the last command with `sudo` at an empty prompt. Existing `sudo` prefixes are
  left alone. Review the command and press Enter to execute it.
- Ctrl+R opens fzf history search. Enter selects a command for editing, not
  immediate execution; Esc dismisses the picker.
- Suggestions come from history only. Right-arrow accepts an inline suggestion
  at the end of the command. Tab explicitly requests completion.
- If `akka` is installed, startup caches its Zsh completion in
  `${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions/_akka` before `compinit`,
  regenerating it only when missing or when the `akka` binary is newer.
- Sources Omarchy's `env-bootstrap` when not already bootstrapped, sets
  `LANG` from `/etc/locale.conf` if unset, and inherits `WAYLAND_DISPLAY` inside
  Herdr panes started over SSH.
- Syntax highlighting, Vi editing, Oh My Zsh-style Git aliases, `autocd`, and
  directory-stack shortcuts (`d`, `1`–`5`) are enabled.
- mise, zoxide (`z`), fzf, and Starship use their native Zsh integrations.
  `starship-prompt list/current/<name>` uses the existing tracked prompt presets.
- Zsh stores timestamp-delimited history in `~/.zsh_history` and shares it across
  Zsh sessions. It deliberately does not import or share `~/.bash_history`:
  Bash and Zsh have different multiline history formats. Initial Zsh history is
  empty; it builds as you run commands. Existing Bash history is retained.

No prompt framework or plugin manager is needed. Plugins come from Arch
packages and are updated by the package manager. Missing optional tools are
skipped; missing plugins produce a startup warning.

## Local overrides

Put machine-specific settings and secrets outside the repository:

```text
${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/zsh.local.zsh
```

This loads after tool integrations and keybindings, but before syntax
highlighting. Repeatedly sourcing `.zshrc` does not reinitialize the profile;
open a new shell or run `exec zsh` to apply edits.

## Validation

```bash
bash -n omarchy-zsh-setup.sh
zsh -n omarchy/zsh/zshrc
zsh -n omarchy/zsh/aliases.zsh
bash omarchy/tests/zsh-setup.sh
python3 omarchy/tests/zsh-interactive.py
ghostty +validate-config
```

Tests use temporary homes, synthetic history, and a PTY. They check installer
consent/backups/reruns, path quoting, preservation of Bash and Starship config,
substring arrows and Esc preserving recalled commands for Vi editing without executing
recalled commands or touching live history.

## Roll back

Remove the dotfiles `config-file` include from Ghostty's config (or restore its
printed backup), reload terminal configuration, and open a new Ghostty window.
It will again use your login shell, Bash. If needed, restore `.zshrc` from its
backup; if there was none, remove only the generated loader. Keep history files
and the existing Bash setup. No `chsh` is necessary in either direction.
