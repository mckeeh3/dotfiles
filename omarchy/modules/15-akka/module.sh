MODULE_DESC="Akka CLI binary at /usr/local/bin/akka"
MODULE_PRIVILEGE="sudo"
MODULE_TAGS="dev"

mod_check() {
  if command -v akka >/dev/null 2>&1; then
    mod_ok "$(command -v akka)" 'dev.akka'
  else
    mod_missing 'akka CLI not on PATH (run omarchy-ctl apply akka)' 'dev.akka'
  fi
}

mod_plan() {
  printf 'Would download Akka CLI from https://doc.akka.io/install-cli.sh into a private temp dir\n'
  printf 'Would install binary to /usr/local/bin/akka via sudo install -m 0755\n'
}

mod_apply() {
  require_non_root
  if command -v akka >/dev/null 2>&1; then
    printf 'Already installed: %s\n' "$(command -v akka)"
    return 0
  fi
  if [[ -e /usr/local/bin/akka || -L /usr/local/bin/akka ]]; then
    printf 'Existing /usr/local/bin/akka found; inspect it before replacing.\n' >&2
    return 1
  fi
  local tmp
  tmp=$(mktemp -d)
  trap 'rm -rf -- "${tmp:-}"; trap - RETURN' RETURN
  curl -fsSL https://doc.akka.io/install-cli.sh | bash -s -- --prefix "$tmp"
  sudo install -m 0755 -- "$tmp/akka" /usr/local/bin/akka
}
