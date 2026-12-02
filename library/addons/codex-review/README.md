# codex-review

Lets Claude get an independent review from Codex without you copying prompts between tools. Claude reviewing Claude's work shares its blind spots. A different model is a real second opinion. Optional: without it, the kit uses the manual handoff in `docs/ai/CODEX_HANDOFF.md`.

```bash
./install.sh ~/code/my-project --add codex-review
```

**Needs:** the [Codex CLI](https://github.com/openai/codex), signed in (`brew install --cask codex`, then `codex login`). Tested with codex-cli 0.173.0.

| Installed file | What it does |
| --- | --- |
| `.claude/skills/codex-review/SKILL.md` | `/codex-review code <base> [<target>]` or `/codex-review design <doc>`. It runs the review, shows you Codex's findings verbatim, and has Claude respond to each one. |
| `.claude/codex-review/review.sh` | Runs `codex exec` in a read-only sandbox with a fixed prompt, and writes the review to a file. `check` tells you whether Codex is ready. `--print-prompt` prints the prompt without running Codex, so you can paste it into another reviewer. |
| `.claude/codex-review/code-review.md`, `design-review.md` | The fixed prompts. Edit them to tune the reviewer for a project. |
| `.claude/codex-review/.gitignore` | Keeps local runs out of git. Each run gets its own folder in `runs/`, holding the review and the full session log. |
| `allow` rule in `.claude/settings.json` | Lets Claude run `review.sh` without asking each time. |

The core skills pick it up automatically. When `/codex-review` is installed, `/review-change` and `/feature-delivery` use it for the Tier 3 independent review. Without it, they fall back to the manual handoff and mark the review pending.

## How it keeps the review independent
- **Claude can't steer the prompt.** It passes only revisions and file paths. The prompt comes from the template files, so Codex never sees Claude's case for the change.
- **Codex can't change anything.** The read-only sandbox only covers shell commands, so the script also shuts out every tool that isn't built into Codex. It ignores your Codex config (its MCP servers, plugins, hooks and rules), and turns off account apps (such as Google Drive), plugins, browser use and computer use. Codex is never asked for approval. Tested with codex-cli 0.173.0: shell writes and `apply_patch` both fail, and only built-in tools are available. System-wide or company-managed Codex config still loads, so before each review the script checks whether that adds MCP servers, and refuses to run (exit 3) if it does. Checks that need to write files are reported as not run.
- **You see the raw findings.** Codex's final message is saved verbatim with a header: scope, date, Codex version and model. Claude must quote the findings, respond to each one, and send any rejected P0/P1 to you.
- **It flags self-review.** If the change under review edits the reviewer's own script or prompts, or they have uncommitted edits, the review ran with those edited versions. The script can't prevent that from inside the change, so it puts a "Not fully independent" warning at the top of the review, and such a review can't meet the independent review gate. You review those files yourself.
- **Reviews are pinned and kept.** When reviewing up to a specific commit, Codex reads files as they are at that commit. The review is published to `--out` in a single step that fails if anything already exists there, so it never overwrites a saved review or writes through a symlink.
- **The verdict is strict.** It must be the last line of Codex's message, as plain text. Anything else, including a bold or quoted verdict, counts as `INCOMPLETE`, so a review that stops early can't pass as a `PASS`.
- **Two rounds at most** per review, plus a third round only to check a P0 or P1 fix that round 2 found incomplete. New, unrelated findings don't extend the review. After that, remaining disagreements go to you.

## Model and settings
Because your Codex config is ignored, the review uses Codex's default model at `high` reasoning effort, not your personal settings. The one setting it keeps is where your login is stored (`cli_auth_credentials_store`), so a login in the OS keyring still works. To change them, set `CODEX_REVIEW_MODEL` or `CODEX_REVIEW_EFFORT`. The review file's header records the model and effort that were used.

## Costs and privacy
Each review uses your Codex plan's quota and sends the code Codex reads to OpenAI. That's why this is an opt-in add-on. A small diff took about 30 seconds. Larger ones take a few minutes, so Claude runs it in the background.

## Limits
- `codex exec review` (Codex's built-in review command) isn't used, because it can't combine custom instructions with `--commit` or `--base`. The kit's prompt is needed so Codex checks acceptance criteria and uses the review protocol.
- Codex also reads the project's `AGENTS.md`. If that file gives Codex a different job (say, "write your review to `collab/`"), the prompt overrides it for the output, but adapt the templates for anything bigger.
- The Codex CLI changes quickly. If a flag stops working, check `codex exec --help` and `codex features list` and update `review.sh`. A new Codex feature that adds tools may need its own `--disable`.
