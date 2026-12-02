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
| `.claude/codex-review/.gitignore` | Keeps local runs and session logs (`runs/`) out of git. |
| `allow` rule in `.claude/settings.json` | Lets Claude run `review.sh` without asking each time. |

The core skills pick it up automatically. When `/codex-review` is installed, `/review-change` and `/feature-delivery` use it for the Tier 3 independent review. Without it, they fall back to the manual handoff and mark the review pending.

## How it keeps the review independent
- **Claude can't steer the prompt.** It passes only revisions and file paths. The prompt comes from the template files, so Codex never sees Claude's case for the change.
- **Codex can't change anything.** It runs with `-s read-only` and is never asked for approval. Writes fail with "Operation not permitted". Checks that need to write files are reported as not run.
- **You see the raw findings.** Codex's final message is saved verbatim with a header: scope, date, Codex version and model. Claude must quote the findings, respond to each one, and send any rejected P0/P1 to you.
- **Two rounds at most** per review. After that, remaining disagreements go to you.

## Costs and privacy
Each review uses your Codex plan's quota and sends the code Codex reads to OpenAI. That's why this is an opt-in add-on. A small diff took about 30 seconds. Larger ones take a few minutes, so Claude runs it in the background.

## Limits
- `codex exec review` (Codex's built-in review command) isn't used, because it can't combine custom instructions with `--commit` or `--base`. The kit's prompt is needed so Codex checks acceptance criteria and uses the review protocol.
- Codex also reads the project's `AGENTS.md`. If that file gives Codex a different job (say, "write your review to `collab/`"), the prompt overrides it for the output, but adapt the templates for anything bigger.
- The Codex CLI changes quickly. If a flag stops working, check `codex exec --help` and update `review.sh`.
