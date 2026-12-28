MODULE_DESC="Sudoless Docker CLI (docker group membership — root-equivalent)"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="dev,security"

mod_check() {
  if id -nG 2>/dev/null | grep -qw docker; then
    mod_ok 'user is in docker group' 'docker.sudoless'
  else
    mod_missing 'user not in docker group (run omarchy-ctl apply docker-sudoless)' 'docker.sudoless'
  fi
}

mod_plan() {
  printf 'WARNING: docker group membership is root-equivalent.\n'
  printf 'Would run: omarchy-setup-security-sudoless-docker (requires reboot afterward)\n'
}

mod_apply() {
  require_non_root
  command -v omarchy-setup-security-sudoless-docker >/dev/null 2>&1 || {
    printf 'omarchy-setup-security-sudoless-docker not found.\n' >&2
    return 1
  }
  omarchy-setup-security-sudoless-docker
}
