# codex-review

Lets Claude get an independent review from Codex without you copying prompts between tools. Claude reviewing Claude's work shares its blind spots. A different model is a real second opinion. Optional: without it, the kit uses the manual handoff in `docs/ai/CODEX_HANDOFF.md`.

```bash
./install.sh ~/code/my-project --add codex-review
```

**Needs:** the [Codex CLI](https://github.com/openai/codex), signed in (`brew install --cask codex`, then `codex login`). Tested with codex-cli 0.173.0.

| Installed file | What it does |
| --- | --- |
| `.claude/skills/codex-review/SKILL.md` | `/codex-review code <base> [<target>]` or `/codex-review design <doc>`. It runs the review, shows you Codex's findings verbatim, and has Claude respond to each one. |
| `.claude/codex-review/review.sh` | Runs `codex exec` on a snapshot of the code with a fixed prompt, and writes the review to a file. `check` tells you whether Codex is ready. `prune` deletes old session logs. `--print-prompt` prints a prompt for a reviewer working in the repo itself, without running Codex, so you can paste it into another reviewer. |
| `.claude/codex-review/code-review.md`, `design-review.md` | The fixed prompts. Edit them to tune the reviewer for a project. |
| `.claude/codex-review/.gitignore` | Keeps local runs out of git. Each run gets its own folder in `runs/`, holding the review and the full session log. Session logs are deleted after 14 days; reviews are kept. |
| `allow` rule in `.claude/settings.json` | Lets Claude run `review.sh` without asking each time. |
| `SessionStart` hook in `.claude/settings.json` | Runs `review.sh prune` at the start of every session, so logs from an abandoned review are cleaned up too. It never blocks a session. |

The core skills pick it up automatically. When `/codex-review` is installed, `/review-change` and `/feature-delivery` use it for the Tier 3 independent review. Without it, they fall back to the manual handoff and mark the review pending.

## How it keeps the review independent
- **Claude can't steer the prompt.** It passes only revisions and file paths. The prompt comes from the template files, so Codex never sees Claude's case for the change.
- **Codex can't change anything.** The read-only sandbox only covers shell commands, so the script also shuts out every tool that isn't built into Codex. It ignores your Codex config (its MCP servers, plugins, hooks and rules), and turns off account apps (such as Google Drive), plugins, browser use and computer use. Codex is never asked for approval. Tested with codex-cli 0.173.0: shell writes and `apply_patch` both fail, and only built-in tools are available. System-wide or company-managed Codex config still loads, so before each review the script checks whether that adds MCP servers, and refuses to run (exit 3) if it does. Checks that need to write files are reported as not run.
- **Codex never sees your secrets.** Codex runs in a temporary snapshot, never in the project:
  - `code/` holds the reviewed files: tracked and untracked files, with no ignored files, no `.git`, and no `.env`, `.env.*` or `*.env` files (`.env.example` included).
  - `review/changes.diff` holds the change for a code review, without env files. `review/context/` holds the `--context` files.

  Codex's own sandbox enforces the rest. Its commands run under a permissions profile that denies reading any `.env`, `.env.*` or `*.env` file anywhere on disk, plus the project's checkout, its git data and its other worktrees. They also inherit only a core set of environment variables (`PATH`, `HOME` and the like), so tokens in your shell don't reach them. Tested with codex-cli 0.173.0 on planted files:
  - `cat`, `grep -r`, Python, and a symlink to an `.env` file all fail with "Operation not permitted".
  - So do the real project folder and a sibling worktree.
  - A real review found nothing from the planted files in its inputs, its session log or the review.

  What the profile can't catch: a hard link to an `.env` file under another name, made before the review (Codex can't create one). Codex's image viewer couldn't be tested against the profile, but it only opens images.
- **The secret tripwire.** The script reads the values in the project's `.env` files itself and never prints them. It skips `.env.example` and similar templates, values that ship to the browser anyway (`NEXT_PUBLIC_`, `VITE_`, `PUBLIC_`, `EXPO_PUBLIC_`, `REACT_APP_`, `NUXT_PUBLIC_`), and values shorter than 8 characters.
  - If any value appears in the snapshot, for example a key pasted into the code, nothing is sent to Codex.
  - If one appears in Codex's output, the session log and the message are deleted, and no review is written.

  Either way the script exits 4 with the names of the keys and the files they were found in (never the values), and you should rotate them.
- **Not every env value is a secret.** A project ID or a user agent can sit in an env file and in the code. List such keys, one per line, in `.claude/codex-review/not-secret`, and the tripwire skips them. Only you add names there; Claude asks. Codex still can't read the env files.
- **You see the raw findings.** Codex's final message is saved verbatim with a header: scope, date, Codex version and model. Claude must quote the findings, respond to each one, and send any rejected P0/P1 to you.
- **It flags self-review.** If the change under review edits the reviewer's own script or prompts, or they have uncommitted edits, the review ran with those edited versions. The script can't prevent that from inside the change, so it puts a "Not fully independent" warning at the top of the review, and such a review can't meet the independent review gate. You review those files yourself.
- **Reviews are pinned and kept.** When reviewing up to a specific commit, the snapshot holds the files as they are at that commit. The review is published to `--out` in a single step that fails if anything already exists there, so it never overwrites a saved review or writes through a symlink.
- **The verdict is strict.** It must be the last line of Codex's message, as plain text. Anything else, including a bold or quoted verdict, counts as `INCOMPLETE`, so a review that stops early can't pass as a `PASS`.
- **Two rounds at most** per review, plus a third round only to check a P0 or P1 fix that round 2 found incomplete. New, unrelated findings don't extend the review: they're deferred and listed for you. After that, remaining disagreements go to you.
- **Later rounds see only the fixes.** A review of the working tree saves what it reviewed as a local git ref, `refs/codex-review/<run>`, using a temporary index: your index, `HEAD` and branches are untouched. The script prints the next round's command, `review.sh code <that ref> --verify <this review>`, which diffs from there, so it works for uncommitted fixes too. Before this, a later round on uncommitted fixes had to start from the original base, and each round re-reviewed every fix so far and turned up new P2s (aaf-portal, TASK-001: four rounds). The refs stay local unless you push all refs (`git push --mirror`), show up in `git log --all`, and are deleted after 30 days.
- **Later rounds check the fixes; they don't review afresh.** `--verify <earlier review>` switches to `verify-review.md`. It gives each earlier finding a status (resolved, not resolved, regressed, or decided), follows the decisions in the task record, checks that each broken rule now holds on every path, not just the one reported, and reports only P0/P1 outside the fixes. It runs at `medium` effort by default. In aaf-portal, about 27 of 37 later-round findings were the same rule broken on another path, found one path per round, and about 3 raised a deferred finding again.

## Model and settings
Because your Codex config is ignored, the review uses Codex's default model at `high` reasoning effort, not your personal settings. The one setting it keeps is where your login is stored (`cli_auth_credentials_store`), so a login in the OS keyring still works. To change the model, set `CODEX_REVIEW_MODEL`. Pass `--effort medium|high|xhigh` (or set `CODEX_REVIEW_EFFORT`) to change the effort. `low` is refused. `docs/ai/ROUTING.md` ("Effort") says when to use each level: `xhigh` only for round 1 of a Tier 3 review, with your approval. The review file's header records the model and effort that were used.

## Costs and privacy
Each review uses your Codex plan's quota and sends the code Codex reads to OpenAI. That's why this is an opt-in add-on. A small diff took about 30 seconds. Larger ones take a few minutes, so Claude runs it in the background.

## Limits
- `codex exec review` (Codex's built-in review command) isn't used, because it can't combine custom instructions with `--commit` or `--base`. The kit's prompt is needed so Codex checks acceptance criteria and uses the review protocol.
- The prompt has Codex read the project's `AGENTS.md`, `CLAUDE.md` and the review protocol from the snapshot. If those give Codex a different job (say, "write your review to `collab/`"), the prompt overrides it for the output, but adapt the templates for anything bigger.
- The snapshot has no git history, so Codex can't run `git log` or `git blame`. A review that needs older context should pass it with `--context`.
- Don't pass `--sandbox` or set `sandbox_mode` when changing `review.sh`: either one makes Codex ignore the permissions profile. Codex calls profiles a beta feature, so check the protections again after upgrading Codex (`codex sandbox` with the same `-c` settings runs a command under the profile).
- The Codex CLI changes quickly. If a flag stops working, check `codex exec --help` and `codex features list` and update `review.sh`. A new Codex feature that adds tools may need its own `--disable`.

## Trusting the reviewer you install
A branch that installs or upgrades `codex-review` is reviewed by the reviewer it brings, so its own review can't be fully independent (the script warns about this). To start from a known reviewer:
1. Install or upgrade the add-on as its own commit, with no other changes and no edits to the kit's files.
2. Check the files match the kit's copy at the version `MINIONS.md` records, e.g. with `cmp`, and confirm that commit as the trusted reviewer.
3. Later reviews use that commit or a later one as their base. A change to `.claude/codex-review/` itself gets a human review.
