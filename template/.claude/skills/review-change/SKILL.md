---
name: review-change
description: Evidence-based review of the current diff, a branch, or a specific revision, with no edits. Use when the user asks to review changes, a PR, or a branch before merging.
argument-hint: "[base..target, branch, or blank for working tree]"
---

Review: $ARGUMENTS (blank means the current working tree vs. HEAD, including relevant untracked files)

1. **Pin the scope.** Resolve the exact base and target revisions and list the files in scope. State them in the report so the verdict is tied to a specific snapshot.
2. **Classify risk** with `docs/ai/ROUTING.md` from what the diff actually touches.
3. **Delegate** the reviews the tier requires (the "Reviews required" column in `docs/ai/ROUTING.md`), with the scope. Run them in parallel.
4. **Make no edits** during review. That includes "quick fixes."
5. **Consolidate.** Deduplicate findings, sort by severity per `docs/ai/REVIEW_PROTOCOL.md`, and drop anything you can't support with evidence.
6. **Independent review.** If the tier requires one, get it on the same scope as `docs/ai/ROUTING.md` ("Independent review") describes, with the real revisions filled in. Mark the independent gate **pending** until findings arrive.
7. **Report:** scope, findings, checks run and not run, verdict, and gate status.
