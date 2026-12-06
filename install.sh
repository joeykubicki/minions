#!/usr/bin/env bash
# minions installer: copies the kit's template into a project without overwriting anything.
#
#   ./install.sh <project-dir>                  install the core kit
#   ./install.sh <project-dir> --only <path>... install only these template files or folders
#   ./install.sh <project-dir> --add <name>...  add optional agents or add-ons from library/
#   ./install.sh <project-dir> --upgrade        update the project's kit files to this version
#                              [--dry-run]      (keeps your edits; see tools/upgrade.py)
#   ./install.sh --list                         list optional agents and add-ons
set -euo pipefail

KIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(tr -d '[:space:]' < "$KIT_DIR/VERSION")"

usage() {
  sed -n '2,9p' "$KIT_DIR/install.sh" | sed 's/^# \{0,1\}//'
  exit 1
}

list_library() {
  echo "Optional library agents (see library/README.md for when to use each):"
  for f in "$KIT_DIR"/library/agents/*.md; do
    echo "  - $(basename "$f" .md)"
  done
  echo
  echo "Optional add-ons (each has a README in library/addons/<name>/):"
  for d in "$KIT_DIR"/library/addons/*/; do
    echo "  - $(basename "$d")"
  done
}

# Copy an add-on's files/ tree into the project (never overwriting), then merge
# its settings.json hooks and permission rules into the project's .claude/settings.json.
add_addon() {
  local name="$1" src="$KIT_DIR/library/addons/$1" rel dest
  while IFS= read -r rel; do
    rel="${rel#./}"
    dest="$TARGET/$rel"
    if [ -e "$dest" ]; then echo "  skip (exists): $rel"; continue; fi
    mkdir -p "$(dirname "$dest")"
    cp "$src/files/$rel" "$dest"
    echo "  added: $rel"
  done < <(cd "$src/files" && find . -type f ! -name '.DS_Store' | sort)

  [ -f "$src/settings.json" ] || return 0
  if ! command -v python3 >/dev/null 2>&1; then
    echo "  python3 not found: merge $src/settings.json into .claude/settings.json by hand"
    return 0
  fi
  python3 "$KIT_DIR/tools/merge_settings.py" "$src/settings.json" "$TARGET/.claude/settings.json"
  echo "  next: read library/addons/$name/README.md in the kit"
}

[ $# -ge 1 ] || usage
if [ "$1" = "--list" ]; then list_library; exit 0; fi
case "$1" in -*) usage ;; esac

TARGET="$1"; shift
[ -d "$TARGET" ] || { echo "error: directory not found: $TARGET" >&2; exit 1; }
TARGET="$(cd "$TARGET" && pwd)"
[ "$TARGET" != "$KIT_DIR" ] || { echo "error: target is the kit itself" >&2; exit 1; }

# --- upgrade an installed project ----------------------------------------------
if [ "${1:-}" = "--upgrade" ]; then
  shift
  dry=""
  case "${1:-}" in --dry-run) dry="--dry-run"; shift ;; "") ;; *) usage ;; esac
  [ $# -eq 0 ] || usage
  command -v python3 >/dev/null 2>&1 || { echo "error: --upgrade needs python3" >&2; exit 1; }
  git -C "$KIT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { echo "error: --upgrade needs the kit as a git clone (it reads the kit's history)" >&2; exit 1; }
  [ -f "$TARGET/docs/ai/MINIONS.md" ] \
    || { echo "error: $TARGET has no docs/ai/MINIONS.md; install the kit first" >&2; exit 1; }
  exec python3 "$KIT_DIR/tools/upgrade.py" "$KIT_DIR" "$TARGET" $dry
fi

# --- add library agents and add-ons ---------------------------------------------
if [ "${1:-}" = "--add" ]; then
  shift
  [ $# -ge 1 ] || { list_library; exit 1; }
  for name in "$@"; do
    if [ -d "$KIT_DIR/library/addons/$name" ]; then
      add_addon "$name"
      continue
    fi
    src="$KIT_DIR/library/agents/$name.md"
    dest="$TARGET/.claude/agents/$name.md"
    if [ ! -f "$src" ]; then echo "  unknown agent or add-on: $name (see --list)"; continue; fi
    if [ -e "$dest" ]; then echo "  skip (exists): .claude/agents/$name.md"; continue; fi
    mkdir -p "$TARGET/.claude/agents"
    cp "$src" "$dest"
    echo "  added: .claude/agents/$name.md"
  done
  echo
  echo "Record these under 'Library additions' in docs/ai/MINIONS.md."
  exit 0
fi
# --- install core kit (all of it, or --only some paths) -------------------------
cd "$KIT_DIR/template"
template_files="$(find . -type f ! -name '.DS_Store' | sed 's|^\./||' | sort)"
only=()
if [ "${1:-}" = "--only" ]; then
  shift
  [ $# -ge 1 ] || usage
  for p in "$@"; do
    p="${p#./}"; p="${p%/}"
    if ! printf '%s\n' "$template_files" | awk -v p="$p" '$0 == p || index($0, p "/") == 1 { f = 1 } END { exit !f }'; then
      echo "error: not a file or folder in the kit's template/: $p" >&2; exit 1
    fi
    only+=("$p")
  done
  set --
fi
[ $# -eq 0 ] || usage

# True if $1 is selected by --only, or there's no --only. MINIONS.md is always installed: it's the record.
selected() {
  [ ${#only[@]} -eq 0 ] && return 0
  [ "$1" = "docs/ai/MINIONS.md" ] && return 0
  local p
  for p in "${only[@]}"; do
    case "$1" in "$p" | "$p"/*) return 0 ;; esac
  done
  return 1
}

echo "Installing minions v$VERSION into $TARGET"
echo
copied=0; skipped=0; left_out=()
agents_md_existed=0; [ -e "$TARGET/AGENTS.md" ] && agents_md_existed=1
claude_md_existed=0; [ -e "$TARGET/CLAUDE.md" ] && claude_md_existed=1
minions_md_existed=0; [ -e "$TARGET/docs/ai/MINIONS.md" ] && minions_md_existed=1
while IFS= read -r rel; do
  dest="$TARGET/$rel"
  if ! selected "$rel"; then
    [ -e "$dest" ] || left_out+=("$rel")  # a file the project already has isn't "left out"
    continue
  fi
  if [ -e "$dest" ]; then
    echo "  skip (exists): $rel"
    skipped=$((skipped + 1))
    continue
  fi
  mkdir -p "$(dirname "$dest")"
  if [ "$rel" = "docs/ai/MINIONS.md" ]; then
    sed -e "s|{{VERSION}}|$VERSION|" \
        -e "s|{{DATE}}|$(date +%Y-%m-%d)|" \
        -e "s|{{SOURCE}}|$KIT_DIR|" "$rel" > "$dest"
  else
    cp "$rel" "$dest"
  fi
  echo "  copied: $rel"
  copied=$((copied + 1))
done <<< "$template_files"

echo
if [ ${#only[@]} -gt 0 ]; then
  echo "Done: $copied copied, $skipped skipped, ${#left_out[@]} left out (--only)."
else
  echo "Done: $copied copied, $skipped skipped."
fi
if [ ${#left_out[@]} -gt 0 ] && [ "$minions_md_existed" -eq 0 ]; then
  # Log what was left out, so --upgrade counts those files as removed on purpose.
  line="- $(date +%Y-%m-%d) install.sh --only: left out ${left_out[*]} — (add why)"
  tmp="$(mktemp)"
  awk -v line="$line" '
    /^## Local customizations/ { in_section = 1 }
    in_section && !done && /^- none yet$/ { print line; done = 1; next }
    { print }
  ' "$TARGET/docs/ai/MINIONS.md" > "$tmp" && cat "$tmp" > "$TARGET/docs/ai/MINIONS.md"
  rm -f "$tmp"
  echo "Logged the left-out files under 'Local customizations' in docs/ai/MINIONS.md. Add why there."
fi
if [ "$skipped" -gt 0 ]; then
  echo
  echo "Skipped files already existed and were left untouched. To merge, compare:"
  echo "  diff -ru \"$KIT_DIR/template\" \"$TARGET\" | less"
  echo "or ask Claude to merge the kit's version of a specific file into yours."
fi

# A CLAUDE.md the project already had was kept, so it doesn't load the kit until it imports it.
if [ "$claude_md_existed" -eq 1 ]; then
  need_lead=0; need_agents=0
  if [ -f "$TARGET/docs/ai/LEAD.md" ] && ! grep -qE '^[[:space:]]*@docs/ai/LEAD\.md' "$TARGET/CLAUDE.md"; then need_lead=1; fi
  if [ -f "$TARGET/AGENTS.md" ] && ! grep -qE '^[[:space:]]*@AGENTS\.md' "$TARGET/CLAUDE.md"; then need_agents=1; fi
  if [ $need_lead -eq 1 ] || [ $need_agents -eq 1 ]; then
    echo
    echo "IMPORTANT: your existing CLAUDE.md was kept, and it doesn't import the kit yet. /project-setup"
    echo "can connect it, or add these lines to it yourself, each on its own line and outside code blocks:"
    if [ $need_lead -eq 1 ]; then echo "  @docs/ai/LEAD.md    the kit's lead-engineer instructions"; fi
    if [ $need_agents -eq 1 ] && [ "$agents_md_existed" -eq 1 ]; then
      echo "  @AGENTS.md          only if your existing AGENTS.md is written for Claude too. If it's for another"
      echo "                      tool alone (e.g. it gives Codex a reviewer role), copy the 'Operating rules'"
      echo "                      you want from the kit's template/AGENTS.md into CLAUDE.md instead."
    elif [ $need_agents -eq 1 ]; then
      echo "  @AGENTS.md          the kit's operating rules and this project's commands"
    fi
  fi
  if grep -q '^# Claude Code: lead engineer' "$TARGET/CLAUDE.md"; then
    echo
    echo "Your CLAUDE.md has its own copy of the kit's lead-engineer section (from a kit older than v0.6)."
    echo "Replace that section with the @docs/ai/LEAD.md import, so the instructions don't load twice."
  fi
elif [ "$agents_md_existed" -eq 1 ]; then
  echo
  echo "NOTE: your existing AGENTS.md was kept, and CLAUDE.md imports it, so Claude and every"
  echo "subagent will follow it. Check that it's written for Claude too, not for another tool alone."
fi
if [ "$agents_md_existed" -eq 1 ]; then
  echo
  echo "Your AGENTS.md was kept, so it doesn't have the kit's 'Project at a glance' and 'Operating rules'"
  echo "yet. /project-setup offers to add them."
  if grep -q 'BEGIN:nextjs-agent-rules' "$TARGET/AGENTS.md"; then
    echo "It holds the block Next.js generates. Keep that block as it is: the kit's sections go below it."
  fi
  setup_step="Run /project-setup to add the kit's sections to AGENTS.md, fill in docs/project/, and connect your own CLAUDE.md if you had one."
else
  setup_step="Run /project-setup to fill in AGENTS.md and docs/project/, and to connect your own CLAUDE.md if you had one."
fi
cat <<EOF

Next steps:
  1. cd "$TARGET" && claude
  2. $setup_step
  3. Ask Claude "Which subagents can you use?" to check the core agents loaded.
EOF
