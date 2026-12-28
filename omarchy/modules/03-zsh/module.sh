MODULE_DESC="Omarchy interactive Zsh profile"
MODULE_PRIVILEGE="user"
MODULE_DEPS="01-shell-packages"
MODULE_TAGS="core,shell"

mod_check() {
  local zsh_loader
  zsh_loader=$(printf 'source %q' "$REPO_DIR/omarchy/zsh/zshrc")
  if [[ -f $HOME/.zshrc ]] && grep -Fq -- "$zsh_loader" "$HOME/.zshrc"; then
    mod_ok 'points to repo omarchy/zsh/zshrc' 'shell.zshrc'
  elif [[ -e $HOME/.zshrc || -L $HOME/.zshrc ]]; then
    mod_drift 'does not point to repo omarchy/zsh/zshrc (run omarchy-ctl apply zsh)' 'shell.zshrc'
  else
    mod_missing '~/.zshrc not found' 'shell.zshrc'
  fi
}

mod_plan() {
  printf 'Would run: bash omarchy-zsh-setup.sh --replace-zshrc\n'
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy-zsh-setup.sh" --replace-zshrc
}
