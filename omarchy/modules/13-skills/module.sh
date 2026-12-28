MODULE_DESC="Global agent skills (Pi, Codex, Claude, Gemini)"
MODULE_PRIVILEGE="user"
MODULE_TAGS="agents,core"

mod_check() {
  local missing=() drift=() skill_src skill_name dest_label agent dest_dir target
  shopt -s nullglob
  for skill_src in "$REPO_DIR/omarchy/skills"/*; do
    [[ -d $skill_src && ! -L $skill_src && -f $skill_src/SKILL.md ]] || continue
    skill_name=${skill_src##*/}
    for dest_label in "pi:$PI_DIR/skills" "codex:$CODEX_DIR/skills" "claude:$HOME/.claude/skills" "gemini:$HOME/.gemini/config/skills"; do
      agent=${dest_label%%:*}
      dest_dir=${dest_label#*:}
      target="$dest_dir/$skill_name"
      if [[ -L $target && $(readlink -- "$target") == "$skill_src" ]]; then
        :
      elif [[ -e $target || -L $target ]]; then
        drift+=("$agent/$skill_name")
      else
        missing+=("$agent/$skill_name")
      fi
    done
  done
  if (( ${#missing[@]} == 0 && ${#drift[@]} == 0 )); then
    mod_ok 'all repository skills linked for Pi, Codex, Claude, Gemini' 'agents.skills'
  else
    if (( ${#missing[@]} )); then
      mod_missing "unlinked: ${missing[*]} (run omarchy-ctl apply skills)" 'agents.skills'
    fi
    if (( ${#drift[@]} )); then
      mod_drift "conflicting entries: ${drift[*]}" 'agents.skills'
    fi
  fi
}

mod_plan() {
  bash "$REPO_DIR/omarchy/skills/setup.sh"
}

mod_apply() {
  require_non_root
  bash "$REPO_DIR/omarchy/skills/setup.sh" --apply
}
