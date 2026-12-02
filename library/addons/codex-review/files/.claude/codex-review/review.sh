#!/usr/bin/env bash
# Independent review by Codex (minions kit, codex-review add-on).
#
#   review.sh check                              is Codex installed and signed in?
#   review.sh code <base> [<target>] [options]   review base..target (no target: the working tree, untracked files included)
#   review.sh design <doc> [options]             review a design or plan document
#
# Options (paths are relative to the project root):
#   --context <path>   a file the reviewer should also read, such as the task record (repeatable)
#   --out <path>       where to write the review (default: .claude/codex-review/runs/<run>/review.md)
#   --print-prompt     print the prompt and stop, without running Codex (works without Codex, e.g. to paste elsewhere)
#
# Environment: CODEX_REVIEW_MODEL picks the model (default: Codex's default); CODEX_REVIEW_EFFORT the
# reasoning effort (default: high).
#
# Exit codes: 0 review written, 1 Codex failed, 2 usage error, 3 Codex not installed or not signed in.
#
# Codex runs in a read-only sandbox with every MCP server, plugin and app turned off, and is never
# asked for approval. The prompt is fixed:
# code-review.md or design-review.md next to this script. Callers pass only revisions and
# paths, so the reviewer never sees the implementer's case for the change.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
die() { echo "review.sh: $*" >&2; exit 2; }

check() {
  if ! command -v codex >/dev/null 2>&1; then
    echo "Codex CLI not installed. Install it (for example: brew install --cask codex), then run: codex login"
    return 3
  fi
  if ! codex login status >/dev/null 2>&1; then
    echo "Codex CLI is installed but not signed in. Run: codex login"
    return 3
  fi
  echo "Codex ready: $(codex --version 2>/dev/null | head -1)"
}

[ $# -ge 1 ] || usage
kind="$1"; shift
case "$kind" in
  check) check; exit $? ;;
  code|design) ;;
  *) usage ;;
esac

positional=(); context=(); out=""; print_only=0
while [ $# -gt 0 ]; do
  case "$1" in
    --context) [ $# -ge 2 ] || die "--context needs a path"; context+=("$2"); shift 2 ;;
    --out) [ $# -ge 2 ] || die "--out needs a path"; out="$2"; shift 2 ;;
    --print-prompt) print_only=1; shift ;;
    -h|--help) usage ;;
    -*) die "unknown option: $1" ;;
    *) positional+=("$1"); shift ;;
  esac
done

cd "$ROOT"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a git repository: $ROOT"
npos=${#positional[@]}
if [ "$kind" = code ]; then
  [ "$npos" -ge 1 ] && [ "$npos" -le 2 ] || die "usage: review.sh code <base> [<target>]"
  base="$(git rev-parse --verify --quiet "${positional[0]}^{commit}")" || die "not a revision: ${positional[0]}"
  if [ "$npos" -eq 2 ]; then
    target="$(git rev-parse --verify --quiet "${positional[1]}^{commit}")" || die "not a revision: ${positional[1]}"
    scope="the changes from commit $base to commit $target. Run \`git diff $base $target\` to see them. Read the code around them as it is at the target, with \`git show $target:<path>\`, not from disk, which may differ."
    label="\`$base..$target\`"
  else
    scope="the changes from commit $base to the current working tree, untracked files included. Run \`git diff $base\` and \`git status --short\`, read untracked files directly, and read the code around the changes."
    label="\`$base\` to the working tree (uncommitted changes included)"
  fi
else
  [ "$npos" -eq 1 ] || die "usage: review.sh design <doc>"
  doc="${positional[0]}"
  [ -f "$doc" ] || die "file not found: $doc"
  if head="$(git rev-parse --verify --quiet HEAD)"; then
    scope="the design in \`$doc\`, against the code at commit $head plus any uncommitted changes."
    label="\`$doc\` at \`$head\`"
  else
    scope="the design in \`$doc\`. The repository has no commits yet, so review it against the files in the working tree."
    label="\`$doc\` (no commits yet)"
  fi
fi

ctx=""; ctx_list=""
for c in ${context[@]+"${context[@]}"}; do
  [ -e "$c" ] || die "context file not found: $c"
  ctx="${ctx}Also read \`$c\` from disk, as it is now, for this task's context, such as its acceptance criteria."$'\n'
  ctx_list="${ctx_list:+$ctx_list, }\`$c\`"
done

prompt=""
while IFS= read -r line || [ -n "$line" ]; do
  if [ "$line" = "{{CONTEXT}}" ]; then prompt="$prompt$ctx"; continue; fi
  line="${line//"{{SCOPE}}"/$scope}"
  prompt="$prompt$line"$'\n'
done < "$HERE/$kind-review.md"

if [ "$print_only" -eq 1 ]; then printf '%s' "$prompt"; exit 0; fi

if [ -n "$out" ] && { [ -e "$out" ] || [ -L "$out" ]; }; then
  die "won't overwrite $out: choose a new --out path (e.g. the next round's file)"
fi

# A change that edits this script or its prompts would be reviewed by its own edited reviewer.
# That can't be fixed from inside the change, so say so loudly in the review itself.
self_review=""
reviewer_files=".claude/codex-review"
if [ -n "$(git status --porcelain -- "$reviewer_files")" ]; then
  self_review="the reviewer's files ($reviewer_files) have uncommitted edits"
elif [ "$kind" = code ] && [ -n "$(git diff --name-only "$base" ${target:+"$target"} -- "$reviewer_files")" ]; then
  self_review="the change under review edits the reviewer's own files ($reviewer_files)"
fi
check >/dev/null || { check; exit 3; }

# --ignore-user-config doesn't skip system or managed Codex config. If those add MCP servers,
# the sandbox can't contain them, so refuse rather than run a review that isn't read-only.
empty_home="$(mktemp -d "${TMPDIR:-/tmp}/codex-review-home.XXXXXX")"
servers="$(CODEX_HOME="$empty_home" codex mcp list --json 2>/dev/null || echo unknown)"
rm -rf -- "${empty_home:?}"
if [ "$(printf '%s' "$servers" | tr -d '[:space:]')" != "[]" ]; then
  echo "review.sh: system or managed Codex config adds MCP servers (or they couldn't be listed)." >&2
  echo "The read-only sandbox doesn't cover MCP tools, so this review won't run. Found: $servers" >&2
  exit 3
fi

# One directory per run, so reviews started at the same moment never share files.
mkdir -p .claude/codex-review/runs
run="$(mktemp -d ".claude/codex-review/runs/$(date +%Y%m%d-%H%M%S)-$kind.XXXX")"
report="$run/review.md"
log="$run/session.log"
[ -z "$out" ] || mkdir -p "$(dirname "$out")"
msg="$(mktemp "${TMPDIR:-/tmp}/codex-review.XXXXXX")"
trap 'rm -f "$msg"' EXIT

echo "Running a Codex $kind review of $label (read-only). This usually takes 1-10 minutes." >&2
# The sandbox covers shell commands only, so also shut out every tool that isn't built in:
# no user config (its MCP servers, plugins, hooks and rules), and no account apps, plugins,
# browser or computer use. Verified with codex-cli 0.173.0 (see the add-on's README).
args=(exec -C "$ROOT" -s read-only -c 'approval_policy="never"'
  --ignore-user-config --ignore-rules
  --disable apps --disable plugins --disable remote_plugin --disable computer_use
  --disable browser_use --disable browser_use_external --disable hooks
  --disable image_generation --disable skill_mcp_dependency_install
  -c "model_reasoning_effort=\"${CODEX_REVIEW_EFFORT:-high}\""
  --ephemeral --color never -o "$msg")
[ -z "${CODEX_REVIEW_MODEL:-}" ] || args+=(-m "$CODEX_REVIEW_MODEL")

# Ignoring the user config would also drop where the login is stored (e.g. the OS keyring), so keep that one setting.
store="$(sed -n 's/^[[:space:]]*cli_auth_credentials_store[[:space:]]*=[[:space:]]*"\([a-z_]*\)".*/\1/p' \
  "${CODEX_HOME:-$HOME/.codex}/config.toml" 2>/dev/null | head -1 || true)"
[ -z "$store" ] || args+=(-c "cli_auth_credentials_store=\"$store\"")

status=0
printf '%s' "$prompt" | codex "${args[@]}" - >"$log" 2>&1 || status=$?

if [ "$status" -ne 0 ] || [ ! -s "$msg" ]; then
  echo "Codex failed (exit $status). Last lines of $log:" >&2
  tail -15 "$log" >&2
  exit 1
fi

model="$(sed -n 's/^model: //p' "$log" | head -1)"
effort="$(sed -n 's/^reasoning effort: //p' "$log" | head -1)"
{
  echo "# Codex $kind review"
  echo
  [ -z "$self_review" ] || echo "- **Not fully independent:** $self_review, so this review ran with those edited versions. It can't meet an independent review gate: a human must review those files."
  echo "- Scope: $label"
  [ -z "$ctx_list" ] || echo "- Context: $ctx_list"
  echo "- Date: $(date '+%Y-%m-%d %H:%M')"
  echo "- Reviewer: $(codex --version 2>/dev/null | head -1)${model:+, model $model}${effort:+ ($effort effort)}, read-only, no integrations"
  echo "- Full session log (local only): \`$log\`"
  echo
  echo "Codex's final message, verbatim:"
  echo
  echo "---"
  echo
  cat "$msg"
  echo
} >"$report"

# Publish create-only: ln fails if anything (a file or a symlink) already exists at --out.
if [ -n "$out" ]; then
  ln "$report" "$out" 2>/dev/null || { echo "review.sh: $out already exists; the review is at $report" >&2; exit 1; }
else
  out="$report"
fi

# The verdict must be the message's last non-empty line, exactly (only trailing whitespace is
# ignored). Anything else, formatted or quoted lines included, counts as INCOMPLETE.
last="$(awk 'NF { line = $0 } END { print line }' "$msg" | tr -d '\r' | sed 's/[[:space:]]*$//')"
case "$last" in
  "Verdict: PASS"|"Verdict: PASS WITH FOLLOW-UPS"|"Verdict: CHANGES REQUIRED"|"Verdict: INCOMPLETE") verdict="$last" ;;
  *) verdict="" ;;
esac
echo "Review written to $out"
[ -z "$self_review" ] || echo "WARNING: not fully independent: $self_review. This review can't meet the independent review gate; a human must review those files."
echo "${verdict:-Verdict: none on the last line (treat the review as INCOMPLETE)}"
