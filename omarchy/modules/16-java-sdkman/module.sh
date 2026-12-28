MODULE_DESC="Per-user Java and Maven via SDKMAN!"
MODULE_PRIVILEGE="user"
MODULE_TAGS="dev"

mod_check() {
  if [[ -x "$SDKMAN_DIR/candidates/java/current/bin/java" && -x "$SDKMAN_DIR/candidates/maven/current/bin/mvn" ]]; then
    local java_cur mvn_cur
    java_cur=$(basename -- "$(readlink -f -- "$SDKMAN_DIR/candidates/java/current")")
    mvn_cur=$(basename -- "$(readlink -f -- "$SDKMAN_DIR/candidates/maven/current")")
    mod_ok "SDKMAN java=$java_cur, maven=$mvn_cur" 'dev.java-maven'
  else
    mod_missing 'SDKMAN Java/Maven not configured (run omarchy-ctl apply java-sdkman)' 'dev.java-maven'
  fi
}

mod_plan() {
  printf 'Would run: bash omarchy/java/setup.sh\n'
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/java/setup.sh"
}
