#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

# 1. Verify root agent instruction files share AGENTS.md as a single source of truth.
[[ -f "$repo/AGENTS.md" && ! -L "$repo/AGENTS.md" ]] || fail 'AGENTS.md must be a regular file'
for alias_file in CLAUDE.md GEMINI.md; do
  [[ -L "$repo/$alias_file" ]] || fail "$alias_file must be a symlink to AGENTS.md"
  [[ $(readlink -- "$repo/$alias_file") == AGENTS.md ]] || fail "$alias_file must point directly to AGENTS.md"
done

# 2. Validate frontmatter for both project-local (.agents/skills) and global (omarchy/skills) skills.
validate_skill_md() {
  local skill_dir=$1
  local name=${skill_dir##*/}
  [[ $name =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || fail "Invalid skill directory name: $skill_dir"
  [[ -f "$skill_dir/SKILL.md" ]] || fail "Missing SKILL.md in $skill_dir"
  python3 - "$skill_dir/SKILL.md" "$name" <<'PY'
import re, sys

path, expected_name = sys.argv[1], sys.argv[2]
text = open(path, encoding="utf-8").read()
m = re.match(r'^---\r?\n(.*?)\r?\n---\r?\n', text, re.S)
if not m:
    sys.exit(f"Missing YAML frontmatter in {path}")
fm = m.group(1)
name_m = re.search(r'^name:\s*(.+?)\s*$', fm, re.M)
if not name_m or name_m.group(1).strip('"\'') != expected_name:
    sys.exit(f"Frontmatter name mismatch in {path}: expected {expected_name}")
desc_m = re.search(r'^description:\s*(.*)$', fm, re.M)
if not desc_m:
    sys.exit(f"Missing description in {path}")
# Allow either inline description or folded/literal YAML block scalar.
val = desc_m.group(1).strip()
if val in ('>-', '>', '|-', '|', ''):
    after = fm[desc_m.end():]
    body_lines = []
    for line in after.splitlines():
        if not line.strip():
            continue
        if line[0].isspace():
            body_lines.append(line.strip())
        else:
            break
    if not body_lines:
        sys.exit(f"Empty multiline description in {path}")
PY
}

shopt -s nullglob
project_skills=("$repo/.agents/skills"/*)
(( ${#project_skills[@]} > 0 )) || fail 'No project-local skills found under .agents/skills/'

for skill_dir in "${project_skills[@]}"; do
  [[ -d $skill_dir && ! -L $skill_dir ]] || fail "Expected real directory in .agents/skills/: $skill_dir"
  validate_skill_md "$skill_dir"
  name=${skill_dir##*/}
  claude_link="$repo/.claude/skills/$name"
  [[ -L $claude_link ]] || fail "Missing Claude skill symlink: $claude_link"
  [[ $(readlink -- "$claude_link") == "../../.agents/skills/$name" ]] || fail "Unexpected Claude symlink target for $name"
  [[ -f "$claude_link/SKILL.md" ]] || fail "Broken Claude skill symlink: $claude_link"
done

for claude_entry in "$repo/.claude/skills"/*; do
  name=${claude_entry##*/}
  [[ -d "$repo/.agents/skills/$name" ]] || fail "Orphan entry in .claude/skills/: $name"
done

for global_skill in "$repo/omarchy/skills"/*; do
  [[ -d $global_skill && ! -L $global_skill ]] || continue
  validate_skill_md "$global_skill"
done

printf 'Agent docs and skill tests passed (%d project skills).\n' "${#project_skills[@]}"
