# Formats for /security-audit

## `docs/ai/SECURITY.md` (committed)
Create it on the first audit from the block below. Never put an unfixed finding here, not even as a count.

```markdown
# Security record
Kept by `/security-audit`. Holds the threat model, the scanners approved for audits, and a log of past audits. Findings that aren't fixed, accepted risks included, are kept locally in `docs/ai/security-local/open-findings.md`, which git ignores.

## Threat model
- Assets: what's worth protecting (accounts, money, personal data, secrets, compute)
- Actors: who might attack or misuse it (anonymous users, signed-in users, other tenants, admins, third-party services, AI agents reading untrusted content)
- Entry points: where untrusted input comes in (routes, forms, uploads, webhooks, queues, files, LLM output)
- Trust boundaries: where data or control passes between parts with different trust
- Sensitive data: what's stored or logged, and where

## Scanners
<!-- Commands the user approved for audits: one per line, with what each checks. -->
- none yet

## Audit log
<!-- Newest first. One entry per audit. -->
```

Each audit log entry:

```markdown
### YYYY-MM-DD: baseline | since <short commit>
- Through: <full commit>, plus uncommitted changes if they were included
- Covered: <areas>
- Not covered: <areas or checks left out, and why>
- Scanners: <run> / not run: <which, and why>
- Fixed since the last audit: SEC-<id> (P1, short title) in <commit>, or "none"
```

## `docs/ai/security-local/open-findings.md` (gitignored)
One section per finding that isn't fixed. Remove a finding's section once it moves to the audit log as fixed.

```markdown
# Open security findings
Local only: git ignores this file. Back it up if you need it on another machine.

## SEC-YYYY-MM-DD-n: P1, short title
- Status: open | deferred (<ticket or reason>) | accepted by <who> on <date>: <why>. Revisit when <condition>
- Found: <date>, in the audit through <short commit>. Last checked: <date>
- Location: `path:line`
- Scenario: who can do what, and how
- Fix: <suggested mitigation>
- Verify: <a safe way to confirm it, locally, never against live systems>
```
