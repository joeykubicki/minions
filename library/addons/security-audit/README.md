# security-audit

A periodic security audit, run at milestones rather than on every change. The core `security-engineer` already reviews each risky change on its own. This add-on looks at everything since the last audit together, which catches problems no single diff shows: a new route that skips the auth middleware, allow rules that widened over several PRs, a debug flag that was never turned off. It also checks the config that changes when you add integrations and kit add-ons: dependencies, MCP servers, `.claude/settings.json` hooks and permissions, and CI workflows.

```bash
./install.sh ~/code/my-project --add security-audit
```

**Needs:** the core `security-engineer` agent in `.claude/agents/`. Scanners are optional. The audit uses ones the project already has and never installs any.

| Installed file | What it does |
| --- | --- |
| `.claude/skills/security-audit/SKILL.md` | `/security-audit`, `/security-audit since <rev>`, `/security-audit <path>`, `/security-audit baseline` |
| `.claude/skills/security-audit/record-template.md` | The formats of the two records below |
| `docs/ai/security-local/.gitignore` | Keeps everything in that folder out of git |

The first run creates the records:
- **`docs/ai/SECURITY.md`** (committed): the threat model, the scanners you approved, and a log of audits. Each log entry records the commit the audit went up to, so the next audit starts there.
- **`docs/ai/security-local/open-findings.md`** (gitignored): every finding that isn't fixed, accepted risks included. In a public repo, a committed list of open findings is a list of ways in, so the committed record never mentions them, not even as a count. Findings move to the committed log once they're fixed.

## How it runs
- **When:** after a large feature, a new integration or dependency, or a new add-on. The lead suggests an audit at those points and waits for you to agree. It never starts one on its own. You can also type `/security-audit` at any time.
- **First run (baseline):** Claude drafts a threat model for you to correct, records which scanners to use, splits the codebase into areas, and asks before starting, since a baseline reads everything. `security-engineer` reviews each area, up to four at a time.
- **Later runs:** only the commits since the last audit, plus a re-check of every open or accepted finding.
- **Output:** findings in the review protocol's format, what wasn't covered, which scanners didn't run, and a verdict. The audit doesn't fix anything. P0/P1 fixes go through `/bug-fix` as Tier 3 work.

## Limits
- It's an AI reading the code, with the same model as the code's author. It isn't a penetration test, and it doesn't replace dependency alerts or secret scanning in CI. For a release that matters, add `/codex-review` or a human reviewer.
- The local findings file lives on one machine. Back it up, or share it privately, if more than one person fixes findings. In a private repo you can choose to keep findings in the committed record instead. Log that under "Local customizations" in `docs/ai/MINIONS.md`.
- `security-engineer` has no shell, so the lead runs `git` and the scanners and passes the output to it. Expect permission prompts for scanner commands unless you allow them.
