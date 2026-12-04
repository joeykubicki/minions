---
name: security-audit
description: Periodic security audit of everything changed since the last audit (the whole codebase the first time), run through security-engineer. Suggest it to the user after a large feature, a new integration or dependency, or a new kit add-on lands, and run it only once they agree or type /security-audit. Writes only the audit records.
argument-hint: "[since <rev> | <path> | baseline]"
---

Security audit: $ARGUMENTS (blank means everything since the last audit, or a baseline if there's none. `since <rev>` sets the start, a path limits it to one area, and `baseline` audits the whole codebase again.)

Two records, in the formats in `record-template.md` next to this file:
- `docs/ai/SECURITY.md` (committed): the threat model, approved scanners, and the audit log.
- `docs/ai/security-local/open-findings.md` (gitignored): every finding that isn't fixed, accepted risks included. Anything unfixed is a weakness someone could use, so it never goes in a committed file, not even as a count.

1. **Check it was asked for.** If the user hasn't agreed to an audit or typed `/security-audit`, don't start. Say what has landed since the last audit and ask.
2. **Check the setup.** `.claude/agents/security-engineer.md` must exist, and `git check-ignore -q docs/ai/security-local/open-findings.md` must succeed. If either fails, stop and tell the user. Never write findings to a path git would commit.
3. **Pin the scope.** Find the last audit's "Through" commit in the audit log of `docs/ai/SECURITY.md`.
   - **Baseline** (no record yet, or `baseline`): the whole codebase. Draft the threat model from `docs/project/*` and the code, and ask the user to correct it, since they know best what's worth protecting. Split the code into areas, then show the areas and the number of reviewers, and wait for an OK: a baseline reads everything.
   - **Since the last audit:** `<last>..HEAD`. If `<last>` isn't an ancestor of `HEAD` (history was rewritten), ask the user where to start. If nothing changed, say so and stop.
   - If there are uncommitted changes, ask whether to include them, and record the answer.
4. **Gather evidence.** Read-only:
   - `git log --oneline` and `git diff --stat` for the scope, with changed files grouped by area.
   - Changes to the security config: dependency manifests and lockfiles, `.claude/settings.json` (allow rules, hooks), `.claude/agents/`, `.mcp.json`, `CLAUDE.md` and `AGENTS.md`, CI workflows, Dockerfiles and infrastructure config, env example files.
   - The scanners listed in the record, and no others. Never install a tool. Report any scanner that couldn't run as **not run**. At baseline, find the scanners the project already has (config files, CI steps, `command -v`), and ask the user which to record.
5. **Review.** Delegate to `security-engineer`, one per area, up to four in parallel. Give each one the threat model, its files and commits, the scanner output for its area, and the local findings that touch its area. Add this instruction:
   > Audit the current code in these files, not only the diffs. Look for problems that come from several changes together: a new route or handler that skips an existing auth check or middleware, permissions or allow rules that widened, debug paths or flags left on, new places untrusted input reaches. For each listed open or accepted finding, check whether it's still there, fixed, or changed.
6. **Consolidate.** Remove duplicates, check each finding against the code yourself, and drop anything you can't support. Sort by severity (`docs/ai/REVIEW_PROTOCOL.md`). New findings get IDs `SEC-<YYYY-MM-DD>-<n>`.
7. **Record.**
   - Local file: new findings in full and updates to existing ones. Move fixed findings to the audit log.
   - `docs/ai/SECURITY.md`: update the threat model if the audit found new assets, actors, or entry points. Add an audit log entry, newest first.
   - Don't commit unless asked.
8. **Report** to the user: scope, findings most severe first, what wasn't covered, scanners not run, and a verdict. Don't fix anything as part of the audit. For each finding, say how to fix it:
   - P0/P1: a Tier 3 fix under `docs/ai/ROUTING.md`, through `/bug-fix` with `security-engineer` and an independent review.
   - P2: needs a decision (fix, defer, or accept).
   - Only the user accepts a risk. Record who accepted it, why, and when to revisit it, in the local file.

An audit is a reading of the code, not a penetration test. Say so if the user is relying on it for a release.
