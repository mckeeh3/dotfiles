MODULE_DESC="Omarchy Bash profile, Starship prompt, and ssh2 link"
MODULE_PRIVILEGE="user"
MODULE_TAGS="core,shell"

mod_check() {
  local bash_loader
  bash_loader=$(printf 'source %q' "$REPO_DIR/omarchy/bash/init.sh")
  if [[ -f $HOME/.bashrc ]] && grep -Fq -- "$bash_loader" "$HOME/.bashrc"; then
    mod_ok 'points to repo omarchy/bash/init.sh' 'shell.bashrc'
  elif [[ -e $HOME/.bashrc || -L $HOME/.bashrc ]]; then
    mod_drift 'does not point to repo omarchy/bash/init.sh (run omarchy-ctl apply bash)' 'shell.bashrc'
  else
    mod_missing '~/.bashrc not found' 'shell.bashrc'
  fi

  local starship_target="$CONFIG_HOME/starship.toml"
  if [[ -f $starship_target ]]; then
    local preset matched=""
    for preset in "$REPO_DIR/omarchy/starship-prompts"/*.toml; do
      [[ -e $preset ]] || continue
      if cmp -s -- "$preset" "$starship_target"; then
        matched=$(basename -- "$preset" .toml)
        break
      fi
    done
    if [[ -n $matched ]]; then
      mod_ok "matches tracked preset: $matched" 'shell.starship'
    else
      mod_drift 'custom/outdated starship.toml (run omarchy-ctl apply bash or starship-prompt)' 'shell.starship'
    fi
  else
    mod_missing "$starship_target not found" 'shell.starship'
  fi

  local ssh2_link="$HOME/.local/bin/ssh2"
  if [[ -L $ssh2_link && $(readlink -- "$ssh2_link") == "$REPO_DIR/ssh2" ]]; then
    mod_ok '~/.local/bin/ssh2 linked to repo' 'network.ssh2'
  elif [[ -e $ssh2_link || -L $ssh2_link ]]; then
    mod_drift "~/.local/bin/ssh2 points elsewhere ($(readlink -- "$ssh2_link" 2>/dev/null || echo regular file))" 'network.ssh2'
  else
    mod_missing '~/.local/bin/ssh2 not linked' 'network.ssh2'
  fi
}

mod_plan() {
  printf 'Would run: bash omarchy-setup.sh --replace-bashrc --replace-starship\n'
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy-setup.sh" --replace-bashrc --replace-starship
}
