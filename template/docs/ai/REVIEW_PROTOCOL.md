# Review protocol

Shared by `code-reviewer`, `security-engineer`, `/review-change`, and any external reviewer.

## Ground rules
- Review an **exact** scope: base and target revision, or a specified diff. A verdict applies only to that snapshot. Later changes need re-review.
- Review independently. Don't accept the implementer's conclusions or reported test results without checking.
- Read-only. If a check needs to write files, run it in an isolated checkout or report it as not run. Never touch production.
- Don't invent findings. A clean review that says "nothing found" is a valid result.

## Design review: look for
Missing states and edge cases, unclear contracts, security and data-lifecycle gaps, compatibility breaks, operational cost, failure and recovery, testability, and a **simpler alternative** that would do the job.

## Code review: look for
Defects **introduced or exposed** by this change. Trace execution paths, compare against acceptance criteria, check error paths, and check whether tests would actually fail if the change were wrong. List pre-existing issues and optional improvements separately, briefly.

Write **one finding per broken rule, not one per scenario.** Name the rule that should always hold ("a member who has ever submitted can't be removed"), then list every path you found that breaks it: other callers and entry points, sibling flows, concurrent requests, retries, error paths. A fix aimed at one scenario leaves the others for the next round.

## Re-review of fixes
A re-review checks the fixes for an earlier review's findings. It isn't a fresh review.
- **Decisions are final.** Read each earlier finding's decision in the task record. Don't raise a finding again if the human deferred or accepted it, or the lead rejected it. If you think a decision is wrong, say so in one line under "Disagreements", and the human decides.
- **Check the rule, not the scenario.** For each fixed finding, check that its rule now holds on every path that can break it, not only the one reported. Report every remaining gap now, not one per round.
- Check that the fixes didn't break anything else.
- Outside the fixes, report only P0 and P1.
- Give each earlier finding a status: **RESOLVED**, **NOT RESOLVED**, **REGRESSED** (the fix broke something), or **DECIDED** (not re-checked).
- **PASS** means every fixed finding is RESOLVED, and the fixes caused no new P0–P2.

## Finding format
```
[ID] P1 — Short title
Rule broken: what should always hold, and every path found that breaks it
Location: path/to/file.ts:42
Evidence / failure scenario: what input or state leads to what wrong outcome
Impact: who or what is affected
Fix: specific remediation
Verify: how to confirm the fix
Confidence: high | medium | low
```

## Severity
- **P0:** security compromise, severe data loss, or outage. Blocks release.
- **P1:** substantial correctness, reliability, security, or compatibility defect. Blocks release.
- **P2:** bounded defect or important gap. Needs an explicit decision (fix now, defer with a ticket, or accept) before merge.
- **P3:** minor issue or optional refinement. Label optional items as optional.

## Verdict
**PASS** / **PASS WITH FOLLOW-UPS** / **CHANGES REQUIRED** / **INCOMPLETE** (couldn't finish, so the gate isn't met).
A missing reviewer is never a pass. The human resolves disagreements about scope or risk.

Record in the task record: reviewer (and model or tool), revisions reviewed, checks run, findings, and how each was resolved.
