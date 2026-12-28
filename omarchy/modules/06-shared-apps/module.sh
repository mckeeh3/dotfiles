MODULE_DESC="Shared pacman and AUR apps (repo.txt + aur.txt)"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="apps,packages"

mod_check() {
  if ! command -v pacman >/dev/null 2>&1; then
    mod_info 'pacman not available' 'packages.shared'
    return 0
  fi
  local missing=() list line pkg
  for list in repo aur; do
    while IFS= read -r line || [[ -n $line ]]; do
      line=${line%%#*}
      read -r pkg _ <<< "$line"
      [[ -n $pkg ]] || continue
      pacman -Q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
    done < "$REPO_DIR/omarchy/packages/$list.txt"
  done
  if (( ${#missing[@]} == 0 )); then
    mod_ok 'all repo.txt and aur.txt apps installed' 'packages.shared'
  else
    mod_missing "missing: ${missing[*]} (run omarchy-ctl apply shared-apps)" 'packages.shared'
  fi
}

mod_plan() {
  bash "$REPO_DIR/omarchy/packages/setup.sh"
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/packages/setup.sh" --apply
}
