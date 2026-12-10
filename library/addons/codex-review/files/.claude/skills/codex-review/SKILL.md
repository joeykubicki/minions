---
name: codex-review
description: Independent review of a change or a design by Codex (OpenAI's CLI), run from this session in a read-only sandbox. Use for the independent review gate on Tier 3 work, when a Tier 2 change would benefit from a second model, or when the user asks for a Codex review.
argument-hint: "[code <base> [<target>] [--verify <review>] | design <doc>] [--effort medium|high|xhigh]"
---

Run an independent Codex review: $ARGUMENTS

1. **Check Codex is available:** `bash .claude/codex-review/review.sh check`. If it exits 3, tell the human what it printed. Then fall back to the manual independent review that `docs/ai/ROUTING.md` names, mark the independent review **pending**, and stop.
2. **Pin the scope.**
   - Code: the base revision, and the target revision. Leave the target out to review the working tree, untracked files included.
   - Design: the plan or design doc's path.
   - Pass the task record (`--context`) if there is one, so Codex checks the acceptance criteria.
   - Pass only revisions and paths. The prompt is fixed on purpose. Don't add a summary or your case for the change.
   - Tier 3 work built in slices: review each slice when it's committed (`code <slice base> <slice commit>`), not the whole feature at the end. Small slices can be grouped.
   - Effort: follow `docs/ai/ROUTING.md` ("Effort"). Round 1 defaults to `high`, and a re-review of fixes (`--verify`) to `medium`. Only round 1 of a Tier 3 review uses `--effort xhigh`, and only after the human approves it. Never go below `medium`.
3. **Choose where the review is kept.** If there's a task record, pass `--out` to save the review next to it, e.g. `--out docs/work/TASK-012-codex-code-r1.md`. Otherwise use the default local path. Use a new file for each round. The script won't overwrite one.
4. **Run it in the background.** It takes 1–10 minutes. Example: `bash .claude/codex-review/review.sh code <base> --context docs/work/TASK-012.md`. If it exits 3, it refused to run: show the human why, then fall back as in step 1. If it exits 4, the secret tripwire fired: a value from one of the project's `.env` files was in the code under review, or in Codex's output. Show the human the key names and files it printed, and stop. If a key looks like it isn't a secret (an ID, a user agent), say so, but only the human adds it to `.claude/codex-review/not-secret`. Don't retry, and don't send that code to any reviewer until the human has removed the secret from the code and rotated the key. The script never prints the values, and you must not look them up.
5. **Show the human the result.** Give the verdict line and the review file's path. If the script printed a "not fully independent" warning, repeat it and say which reviewer files changed. Quote Codex's findings as written. Don't drop, merge, or soften them.
6. **Respond to every finding:** accept, reject with evidence, or defer, and record each decision in the task record. The re-review treats them as final, so record them before it runs. **A rejected P0 or P1 goes to the human.** Don't settle it yourself. Fix as `docs/ai/LEAD.md` ("Responding to review findings") says: fix the rule, not the scenario, and the human decides first on any schema change, migration, new API or new dependency. Without a task record, write the decisions to a short file and pass it with `--context`.
7. **Fix and re-review.** Fix accepted findings and re-run the checks. Then run a **re-review of the fixes** with the "Next round" command the script printed (`code <ref> --verify <review>`), plus `--context <task record>`. It checks only what changed since the last round, against that round's findings, and follows recorded decisions. Never re-run a later round from the original base, or as a fresh review: a bigger diff gets new findings every time.
   - **Two rounds at most.** One exception: if round 2 says a P0 or P1 fix still doesn't work, fix it and run a third round on that fix alone.
   - **A finding about one of your fixes** means the fix was wrong. Redo it from the original finding at the level of the rule, or revert it. Don't patch on top of it.
   - **A new finding that isn't about the fixes** doesn't extend the review. Record it in the task record as deferred, and list it for the human. Only the human starts a new review.
   - After that, any remaining disagreement goes to the human.
8. **Report** the review file(s), the verdict, and how each finding was handled. The independent gate is met only by `PASS` or `PASS WITH FOLLOW-UPS` on the final revision, with every P0/P1 resolved. `INCOMPLETE` or a missing verdict doesn't count. Neither does a review marked "not fully independent": the human must review the reviewer's changed files, and the gate stays **pending** until they have.
