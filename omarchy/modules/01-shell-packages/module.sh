MODULE_DESC="Core shell, terminal, and multiplexer packages"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="core,packages"

_shell_missing_pkgs() {
  local line pkg
  while IFS= read -r line || [[ -n $line ]]; do
    line=${line%%#*}
    read -r pkg _ <<< "$line"
    [[ -n $pkg ]] || continue
    pacman -Q "$pkg" >/dev/null 2>&1 || printf '%s\n' "$pkg"
  done < "$MODULE_DIR/packages.txt"
}

mod_check() {
  if ! command -v pacman >/dev/null 2>&1; then
    mod_info 'pacman not available' 'packages.shell'
    return 0
  fi
  mapfile -t missing < <(_shell_missing_pkgs)
  if (( ${#missing[@]} == 0 )); then
    mod_ok 'all core shell/terminal packages installed' 'packages.shell'
  else
    mod_missing "missing: ${missing[*]}" 'packages.shell'
  fi
}

mod_plan() {
  mapfile -t missing < <(_shell_missing_pkgs)
  if (( ${#missing[@]} )); then
    printf 'Would run: omarchy pkg add %s\n' "${missing[*]}"
  fi
}

mod_apply() {
  require_non_root
  command -v pacman >/dev/null 2>&1 || { printf 'pacman is required.\n' >&2; return 1; }
  command -v omarchy >/dev/null 2>&1 || { printf 'omarchy is required.\n' >&2; return 1; }
  mapfile -t missing < <(_shell_missing_pkgs)
  (( ${#missing[@]} )) || return 0
  omarchy pkg add "${missing[@]}"
}
