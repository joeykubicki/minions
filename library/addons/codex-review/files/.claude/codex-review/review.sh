#!/usr/bin/env bash
# Independent review by Codex (minions kit, codex-review add-on).
#
#   review.sh check                              is Codex installed and signed in?
#   review.sh code <base> [<target>] [options]   review base..target (no target: the working tree, untracked files included)
#   review.sh design <doc> [options]             review a design or plan document
#   review.sh prune                              delete session logs older than 14 days (a SessionStart hook runs this)
#
# Options (paths are relative to the project root):
#   --context <path>   a file the reviewer should also read, such as the task record (repeatable)
#   --out <path>       where to write the review (default: .claude/codex-review/runs/<run>/review.md)
#   --verify <review>  a re-review of fixes: check the fixes for that earlier review's findings (code only)
#   --effort <level>   reasoning effort: medium, high or xhigh. Default: high, or medium with --verify.
#                      The kit never uses low.
#   --print-prompt     print the prompt for a reviewer working in the repo itself, and stop (no Codex needed)
#
# Environment: CODEX_REVIEW_MODEL picks the model (default: Codex's default); CODEX_REVIEW_EFFORT the
# reasoning effort when --effort isn't given.
#
# Rounds: a code review of the working tree saves what it reviewed as a local git ref,
# refs/codex-review/<run>, without touching the index, HEAD or any branch. The script prints the next
# round's command, `code <that ref> --verify <this review>`, which checks only what changed since (the
# fixes, committed or not) against this review's findings. Refs older than 30 days are deleted by prune.
#
# Exit codes: 0 review written, 1 Codex failed, 2 usage error, 3 Codex not installed, not signed in,
# or its config isn't safe to run, 4 secret tripwire (a value from a .env file was found where Codex
# could see it).
#
# What Codex can see: a snapshot in a temporary folder, never the project itself.
#   code/                 the reviewed files: tracked and untracked files, no ignored files, no .git,
#                         and no .env files (.env, .env.* and *.env are removed, .env.example too)
#   review/changes.diff   for a code review, the change as a diff (env files left out)
#   review/context/       the --context files
# Codex's commands run under a permissions profile that denies reading any .env, .env.* or *.env
# file anywhere on disk, and the project's checkout, its git data and its other worktrees. They
# inherit only a core set of environment variables. The prompt is fixed: code-review.md or
# design-review.md next to this script. Callers pass only revisions and paths, so the reviewer
# never sees the implementer's case for the change.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ROOT="$(cd "$HERE/../.." && pwd -P)"
RUNS="$ROOT/.claude/codex-review/runs"
LOG_DAYS=14
REFS=refs/codex-review
REF_DAYS=30

usage() { awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 2; }
die() { echo "review.sh: $*" >&2; exit 2; }

# Delete session logs older than LOG_DAYS days, and snapshot refs older than REF_DAYS days. Saved
# reviews are kept. Never fails.
prune() {
  if [ -d "$RUNS" ]; then
    find "$RUNS" -type f -name session.log -mtime +"$LOG_DAYS" -exec rm -f {} + 2>/dev/null || true
  fi
  local cutoff t r
  cutoff=$(( $(date +%s) - REF_DAYS * 86400 ))
  git -C "$ROOT" for-each-ref --format='%(committerdate:unix) %(refname)' "$REFS/" 2>/dev/null |
    while read -r t r; do
      if [ "$t" -lt "$cutoff" ]; then git -C "$ROOT" update-ref -d "$r" 2>/dev/null || true; fi
    done
  return 0
}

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

# Env files never reach Codex. Same names in the snapshot filter, the diff and the deny rules.
is_env_name() { case "${1##*/}" in .env|.env.*|*.env) return 0 ;; esac; return 1; }
ENV_PATHSPEC=(':(exclude,glob)**/.env' ':(exclude,glob)**/.env.*' ':(exclude,glob)**/*.env')

[ $# -ge 1 ] || usage
kind="$1"; shift
case "$kind" in
  check) check; exit $? ;;
  prune) prune; exit 0 ;;
  code|design) ;;
  -h|--help) usage ;;
  *) usage ;;
esac

positional=(); context=(); out=""; print_only=0; want_effort=""; verify=""
while [ $# -gt 0 ]; do
  case "$1" in
    --context) [ $# -ge 2 ] || die "--context needs a path"; context+=("$2"); shift 2 ;;
    --out) [ $# -ge 2 ] || die "--out needs a path"; out="$2"; shift 2 ;;
    --effort) [ $# -ge 2 ] || die "--effort needs a level"; want_effort="$2"; shift 2 ;;
    --verify) [ $# -ge 2 ] || die "--verify needs the earlier review's path"; verify="$2"; shift 2 ;;
    --print-prompt) print_only=1; shift ;;
    -h|--help) usage ;;
    -*) die "unknown option: $1" ;;
    *) positional+=("$1"); shift ;;
  esac
done

if [ -z "$want_effort" ]; then
  if [ -n "${CODEX_REVIEW_EFFORT:-}" ]; then want_effort="$CODEX_REVIEW_EFFORT"
  elif [ -n "$verify" ]; then want_effort=medium
  else want_effort=high
  fi
fi
case "$want_effort" in
  medium|high|xhigh) ;;
  *) die "effort must be medium, high or xhigh (the kit never uses low): $want_effort" ;;
esac

cd "$ROOT"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a git repository: $ROOT"

# Record the working tree (tracked and untracked files, no ignored ones, no env files) as a commit,
# using a temporary index: the real index, HEAD and branches are untouched. Prints the commit id.
snapshot_commit() {
  local idx tree parent=()
  idx="$(mktemp "${TMPDIR:-/tmp}/codex-review-index.XXXXXX")"
  rm -f -- "$idx"
  if git rev-parse --verify --quiet HEAD >/dev/null; then
    GIT_INDEX_FILE="$idx" git read-tree HEAD
    parent=(-p HEAD)
  fi
  GIT_INDEX_FILE="$idx" git add -A -- . "${ENV_PATHSPEC[@]}"
  GIT_INDEX_FILE="$idx" git rm -r -q --cached --ignore-unmatch -- \
    ':(glob)**/.env' ':(glob)**/.env.*' ':(glob)**/*.env' >/dev/null
  tree="$(GIT_INDEX_FILE="$idx" git write-tree)"
  rm -f -- "$idx"
  GIT_AUTHOR_NAME=codex-review GIT_AUTHOR_EMAIL=codex-review@localhost \
  GIT_COMMITTER_NAME=codex-review GIT_COMMITTER_EMAIL=codex-review@localhost \
    git commit-tree "$tree" ${parent[@]+"${parent[@]}"} -m "codex-review: snapshot of the working tree"
}

# A path the caller passes must stay inside the project and must not be an env file.
check_path() {
  case "$1" in /*|../*|*/../*|..) die "$2 must be a path inside the project: $1" ;; esac
  ! is_env_name "$1" || die "$2 is an env file, which the reviewer never sees: $1"
  [ -e "$1" ] || die "$2 not found: $1"
}

npos=${#positional[@]}
target=""
if [ "$kind" = code ]; then
  [ "$npos" -ge 1 ] && [ "$npos" -le 2 ] || die "usage: review.sh code <base> [<target>]"
  base="$(git rev-parse --verify --quiet "${positional[0]}^{commit}")" || die "not a revision: ${positional[0]}"
  if [ "$npos" -eq 2 ]; then
    target="$(git rev-parse --verify --quiet "${positional[1]}^{commit}")" || die "not a revision: ${positional[1]}"
    scope="the changes from commit $base to commit $target. The diff is in \`review/changes.diff\`. \`code/\` holds the project's files as they are at commit $target."
    repo_scope="the changes from commit $base to commit $target. Run \`git diff $base $target\` to see them. Read the code around them as it is at the target, with \`git show $target:<path>\`, not from disk, which may differ."
    label="\`$base..$target\`"
  else
    scope="the changes from commit $base to the working tree, uncommitted and untracked files included. The diff is in \`review/changes.diff\`. \`code/\` holds the project's files as they are in the working tree."
    repo_scope="the changes from commit $base to the current working tree, untracked files included. Run \`git diff $base\` and \`git status --short\`, read untracked files directly, and read the code around the changes."
    label="\`$base\` to the working tree (uncommitted changes included)"
  fi
else
  [ "$npos" -eq 1 ] || die "usage: review.sh design <doc>"
  doc="${positional[0]}"
  check_path "$doc" "the design document"
  [ -f "$doc" ] || die "not a file: $doc"
  if head="$(git rev-parse --verify --quiet HEAD)"; then
    scope="the design in \`code/$doc\`, against the code in \`code/\` (commit $head plus any uncommitted changes)."
    repo_scope="the design in \`$doc\`, against the code at commit $head plus any uncommitted changes."
    label="\`$doc\` at \`$head\`"
  else
    scope="the design in \`code/$doc\`. The repository has no commits yet, so review it against the files in \`code/\`."
    repo_scope="the design in \`$doc\`. The repository has no commits yet, so review it against the files in the working tree."
    label="\`$doc\` (no commits yet)"
  fi
fi

prompt_file="$kind-review.md"; previous=""; repo_previous=""
if [ -n "$verify" ]; then
  [ "$kind" = code ] || die "--verify is for code reviews only"
  check_path "$verify" "the earlier review"
  [ -f "$verify" ] || die "the earlier review is not a file: $verify"
  prompt_file="verify-review.md"
  previous="\`review/context/$verify\`"
  repo_previous="\`$verify\` (read it from disk)"
  label="$label, checking the fixes for \`$verify\`"
fi

ctx=""; repo_ctx=""; ctx_list=""
for c in ${context[@]+"${context[@]}"}; do
  check_path "$c" "the context file"
  [ -f "$c" ] || die "the context file is not a file: $c"
  ctx="${ctx}Also read \`review/context/$c\` for this task's context, such as its acceptance criteria."$'\n'
  repo_ctx="${repo_ctx}Also read \`$c\` from disk, as it is now, for this task's context, such as its acceptance criteria."$'\n'
  ctx_list="${ctx_list:+$ctx_list, }\`$c\`"
done

layout="You are working in a snapshot of the project, not the project itself. \`code/\` holds the project's files, without git history and without ignored files. Env files (\`.env\` and the like) were removed on purpose and can't be read anywhere: don't look for them, and don't report their absence as a finding. When the project's instructions name a path such as \`AGENTS.md\`, look for it under \`code/\`."
repo_layout="You are working in the project's repository."

render() { # render <layout> <scope> <context> <previous review>
  local p="" line used=0
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$line" = "{{CONTEXT}}" ]; then p="$p$3"; continue; fi
    if [ "$line" = "{{LAYOUT}}" ]; then p="$p$1"$'\n'; used=1; continue; fi
    line="${line//"{{SCOPE}}"/$2}"
    line="${line//"{{PREVIOUS}}"/$4}"
    p="$p$line"$'\n'
  done < "$HERE/$prompt_file"
  # A prompt customized before {{LAYOUT}} existed still gets it, first.
  [ "$used" -eq 1 ] || p="$1"$'\n\n'"$p"
  printf '%s' "$p"
}

if [ "$print_only" -eq 1 ]; then render "$repo_layout" "$repo_scope" "$repo_ctx" "$repo_previous"; exit 0; fi
prompt="$(render "$layout" "$scope" "$ctx" "$previous")"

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

prune

# ---- The snapshot: the only folder Codex works in. ----
snap="$(mktemp -d "${TMPDIR:-/tmp}/codex-review-snapshot.XXXXXX")"
snap="$(cd "$snap" && pwd -P)"
values=""
msg=""
cleanup() { rm -rf -- "${snap:?}"; [ -z "$values" ] || rm -f -- "$values"; [ -z "$msg" ] || rm -f -- "$msg"; }
trap cleanup EXIT
case "$snap/" in "$ROOT/"*) die "the temporary folder is inside the project ($snap); set TMPDIR elsewhere" ;; esac
mkdir -p "$snap/code" "$snap/review/context"

# Without a target, the working tree is recorded as a commit first, so the files, the diff and the
# next round's starting point all match exactly.
snapshot=""
if [ -n "$target" ]; then
  git archive --format=tar "$target" | tar -xf - -C "$snap/code"
else
  snapshot="$(snapshot_commit)"
  git archive --format=tar "$snapshot" | tar -xf - -C "$snap/code"
fi
find "$snap/code" \( -name .env -o -name '.env.*' -o -name '*.env' \) -exec rm -rf {} + 2>/dev/null || true

if [ "$kind" = code ]; then
  diff_file="$snap/review/changes.diff"
  # The earlier review is context, not part of the change, even when it was saved inside the project.
  git diff --no-color --no-ext-diff "$base" "${target:-$snapshot}" -- . "${ENV_PATHSPEC[@]}" \
    ${verify:+":(exclude,literal)$verify"} >"$diff_file"
fi
for c in ${context[@]+"${context[@]}"} ${verify:+"$verify"}; do
  mkdir -p "$snap/review/context/$(dirname "$c")"
  if [ -n "$target" ] && git cat-file -e "$target:$c" 2>/dev/null; then
    git show "$target:$c" >"$snap/review/context/$c"
  else
    cp -- "$c" "$snap/review/context/$c"
  fi
done
if [ "$kind" = design ] && [ ! -e "$snap/code/$doc" ]; then
  mkdir -p "$snap/code/$(dirname "$doc")"; cp -- "$doc" "$snap/code/$doc"
fi

# ---- Secret tripwire. ----
# .claude/codex-review/not-secret lists env keys, one per line, whose values aren't secrets (IDs,
# user agents, URLs). Only the human adds names to it. The tripwire skips those keys. Env files stay
# unreadable to Codex either way.
not_secret="$HERE/not-secret"
is_not_secret() { [ -f "$not_secret" ] && grep -qx -- "$1" <(sed 's/#.*//; s/[[:space:]]//g' "$not_secret"); }
# Collect the values in the project's env files (not .env.example and the like), one per line, in a
# private temporary file. Values that ship to the browser anyway (NEXT_PUBLIC_, VITE_ and similar)
# and values shorter than 8 characters are skipped. This script reads the values; it never prints them.
values="$(mktemp "${TMPDIR:-/tmp}/codex-review-values.XXXXXX")"
chmod 600 "$values"
while IFS= read -r -d '' envf; do
  case "${envf##*/}" in *.example|*.sample|*.template|*.dist) continue ;; esac
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line#"${line%%[![:space:]]*}"}"; line="${line#export }"
    case "$line" in [A-Za-z_]*=*) ;; *) continue ;; esac
    key="${line%%=*}"; val="${line#*=}"
    case "$key" in *[!A-Za-z0-9_]*) continue ;; esac
    case "$key" in NEXT_PUBLIC_*|VITE_*|PUBLIC_*|EXPO_PUBLIC_*|REACT_APP_*|NUXT_PUBLIC_*) continue ;; esac
    is_not_secret "$key" && continue
    val="${val%"${val##*[![:space:]]}"}"
    case "$val" in \"*\") val="${val#\"}"; val="${val%\"}" ;; \'*\') val="${val#\'}"; val="${val%\'}" ;; esac
    [ "${#val}" -ge 8 ] || continue
    printf '%s\t%s\n' "$key (${envf#./})" "$val" >>"$values"
  done <"$envf"
done < <(find . \( -name node_modules -o -name .git \) -prune -o -type f \( -name .env -o -name '.env.*' -o -name '*.env' \) -print0)

# tripwire <what> <path>...: print the names of keys whose values appear in the paths, and the
# files they appear in (never the values).
tripwire() {
  local what="$1" key val files hits=""; shift
  [ -s "$values" ] || return 0
  while IFS=$'\t' read -r key val; do
    files="$(grep -rlF -- "$val" "$@" 2>/dev/null | sed "s#^$snap/code/##; s#^$snap/##" | sort -u | paste -sd, - | sed 's/,/, /g')" || true
    if [ -n "$files" ]; then hits="${hits}  $key, found in: $files"$'\n'; fi
  done <"$values"
  [ -z "$hits" ] && return 0
  echo "review.sh: secret tripwire: $what contains the value of:" >&2
  printf '%s' "$hits" >&2
  return 4
}
if ! tripwire "the snapshot Codex would see" "$snap"; then
  echo "Nothing was sent to Codex. Remove the secret from the code or the change (move it into an env file)," >&2
  echo "and rotate it if it was ever committed or pushed. If a key isn't a secret (an ID, a user agent), the" >&2
  echo "human can add its name to .claude/codex-review/not-secret, and the tripwire will skip it." >&2
  exit 4
fi

# ---- The permissions profile: read-only, plus denied reads. ----
toml_str() { local s="${1//\\/\\\\}"; s="${s//\"/\\\"}"; printf '"%s"' "$s"; }
deny=("/**/.env" "/**/.env.*" "/**/*.env" "$ROOT")
common="$(git rev-parse --git-common-dir)"; deny+=("$(cd "$common" && pwd -P)")
while IFS= read -r wt; do
  if [ -d "$wt" ]; then deny+=("$(cd "$wt" && pwd -P)"); fi
done < <(git worktree list --porcelain | sed -n 's/^worktree //p')
fs=""; seen=$'\n'
for d in "${deny[@]}"; do # a repeated key would make the TOML invalid
  case "$seen" in *$'\n'"$d"$'\n'*) continue ;; esac
  seen="$seen$d"$'\n'
  fs="${fs:+$fs,}$(toml_str "$d")=\"deny\""
done

# One directory per run, so reviews started at the same moment never share files.
mkdir -p "$RUNS"
run="$(mktemp -d "$RUNS/$(date +%Y%m%d-%H%M%S)-$kind.XXXX")"
report="$run/review.md"
log="$run/session.log"
[ -z "$out" ] || mkdir -p "$(dirname "$out")"
msg="$(mktemp "${TMPDIR:-/tmp}/codex-review.XXXXXX")"

echo "Running a Codex ${verify:+re-review of fixes, }$kind review of $label at $want_effort effort (read-only, on a snapshot). This usually takes 1-10 minutes." >&2
# Codex's commands run under the profile above. It doesn't cover tools outside Codex, so also shut
# out every tool that isn't built in: no user config (its MCP servers, plugins, hooks and rules),
# and no account apps, plugins, browser or computer use. Verified with codex-cli 0.173.0 (see the
# add-on's README). Don't add --sandbox or sandbox_mode: either one makes Codex ignore the profile.
args=(exec -C "$snap" --skip-git-repo-check
  -c 'default_permissions="codex-review"'
  -c 'permissions.codex-review.extends=":read-only"'
  -c "permissions.codex-review.filesystem={$fs}"
  -c 'shell_environment_policy.inherit="core"'
  -c 'approval_policy="never"'
  --ignore-user-config --ignore-rules
  --disable apps --disable plugins --disable remote_plugin --disable computer_use
  --disable browser_use --disable browser_use_external --disable hooks
  --disable image_generation --disable skill_mcp_dependency_install
  -c "model_reasoning_effort=\"$want_effort\""
  --ephemeral --color never -o "$msg")
[ -z "${CODEX_REVIEW_MODEL:-}" ] || args+=(-m "$CODEX_REVIEW_MODEL")

# Ignoring the user config would also drop where the login is stored (e.g. the OS keyring), so keep that one setting.
store="$(sed -n 's/^[[:space:]]*cli_auth_credentials_store[[:space:]]*=[[:space:]]*"\([a-z_]*\)".*/\1/p' \
  "${CODEX_HOME:-$HOME/.codex}/config.toml" 2>/dev/null | head -1 || true)"
[ -z "$store" ] || args+=(-c "cli_auth_credentials_store=\"$store\"")

status=0
printf '%s' "$prompt" | (cd "$snap" && codex "${args[@]}" -) >"$log" 2>&1 || status=$?

# Check Codex's output before anything is published. On a match, delete it and stop.
if ! tripwire "Codex's output" "$log" "$msg"; then
  rm -f -- "$log" "$msg"; rmdir "$run" 2>/dev/null || true
  echo "The session log and Codex's message were deleted, and no review was written." >&2
  echo "Rotate the keys listed above: treat them as exposed." >&2
  exit 4
fi

if [ "$status" -ne 0 ] || [ ! -s "$msg" ]; then
  echo "Codex failed (exit $status). Last lines of $log:" >&2
  tail -15 "$log" >&2
  exit 1
fi

# The next round starts where this one ended: the target, or the saved working-tree snapshot.
next=""
if [ "$kind" = code ]; then
  if [ -n "$snapshot" ]; then
    next="$REFS/$(basename "$run")"
    git update-ref "$next" "$snapshot"
  else
    next="$target"
  fi
  next="bash .claude/codex-review/review.sh code $next --verify ${out:-${report#"$ROOT/"}}"
fi

model="$(sed -n 's/^model: //p' "$log" | head -1)"
effort="$(sed -n 's/^reasoning effort: //p' "$log" | head -1)"
{
  echo "# Codex $kind review${verify:+ (re-review of fixes)}"
  echo
  [ -z "$self_review" ] || echo "- **Not fully independent:** $self_review, so this review ran with those edited versions. It can't meet an independent review gate: a human must review those files."
  echo "- Scope: $label"
  [ -z "$ctx_list" ] || echo "- Context: $ctx_list"
  echo "- Date: $(date '+%Y-%m-%d %H:%M')"
  echo "- Reviewer: $(codex --version 2>/dev/null | head -1)${model:+, model $model}${effort:+ ($effort effort)}, read-only on a snapshot, no env files, no integrations"
  echo "- Full session log (local only, deleted after $LOG_DAYS days): \`$log\`"
  [ -z "$next" ] || echo "- Next round, a re-review of the fixes: \`$next\`${snapshot:+ (the ref holds the working tree this round saw, commit \`$snapshot\`)}"
  echo
  echo "Codex's final message, verbatim:"
  echo
  echo "---"
  echo
  # Paths into the snapshot, which is deleted after the run, become project paths.
  awk -v a="$snap/code/" -v b="$snap/" '{
    while ((i = index($0, a)) > 0) $0 = substr($0, 1, i - 1) substr($0, i + length(a))
    while ((i = index($0, b)) > 0) $0 = substr($0, 1, i - 1) substr($0, i + length(b))
    print }' "$msg"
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
[ -z "$next" ] || echo "Next round, a re-review of the fixes: $next"
[ -z "$self_review" ] || echo "WARNING: not fully independent: $self_review. This review can't meet the independent review gate; a human must review those files."
echo "${verdict:-Verdict: none on the last line (treat the review as INCOMPLETE)}"
