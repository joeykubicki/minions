# Library

## Agents

Optional specialists. Add only the ones a project actually needs:

```bash
./install.sh <project-dir> --add <name> [<name>...]
```

`/project-setup` will recommend some based on the project. Once added, list them in the project's `docs/ai/MINIONS.md`.

| Agent | Add when the project… | Mode |
| --- | --- | --- |
| `database-engineer` | has a relational DB with migrations, or data integrity matters; needed by the `migration` add-on | read-only, plans migrations in phases |
| `product-designer` | has a meaningful UI and no designer | read-only, returns a spec |
| `ai-engineer` | calls LLMs (prompts, RAG, agents, evals) | read-only |
| `devops-engineer` | has CI/CD, infrastructure config, or real deployments | read-only, never deploys |
| `performance-engineer` | has latency, cost, or scale concerns you can measure | measures, no edits |
| `documentation-engineer` | has external users of its API or docs | edits docs only |
| `product-manager` | is large or ambiguous enough to need written scope and milestones | read-only (lead relays questions to you) |
| `frontend-engineer` | needs parallel UI implementation on disjoint files | edits assigned paths |
| `backend-engineer` | needs parallel backend implementation on disjoint files | edits assigned paths |

Most of these follow the older, more compact body format from v0.1 (Responsibilities / Output). `database-engineer` was rewritten in v0.8.0 for the `migration` add-on. When one gets real use and feedback, rewrite it in the core agents' Contract / Method / Output format (see DESIGN.md's style guide). If a library agent turns out to be useful in most projects, promote it to `template/.claude/agents/`.

## Add-ons
Add-ons are more than one file: scripts, skills, and hooks. `install.sh --add <name>` copies `library/addons/<name>/files/` into the project without overwriting anything, then merges the add-on's hooks and permission rules into `.claude/settings.json`. List them under "Library additions" in the project's `docs/ai/MINIONS.md` as well.

| Add-on | Add when you want… | Adds |
| --- | --- | --- |
| [`usage-tracking`](addons/usage-tracking/README.md) | to show how many tokens and how much active time a project took to build | `/usage-report`, a local usage ledger, a `SessionEnd` hook, and a committed `docs/ai/USAGE.md` |
| [`codex-review`](addons/codex-review/README.md) | Codex as the independent reviewer, run from Claude's session instead of copy-paste | `/codex-review`, a read-only review script with fixed prompts, and an `allow` rule for it |
| [`security-audit`](addons/security-audit/README.md) | a security audit after big features, new integrations, or new add-ons, covering everything since the last audit | `/security-audit`, a committed threat model and audit log, and a gitignored file for open findings |
| [`migration`](addons/migration/README.md) | a safe process for migrations that touch production data, or for moving to another database provider | `/migration`, a migration record with phases and a runbook, and a Supabase → Neon playbook |

Add-ons need whatever their README says (`usage-tracking` needs `python3`; `codex-review` needs the Codex CLI, signed in; `security-audit` needs the core `security-engineer` agent; `migration` needs the library's `database-engineer`). Like everything in `template/`, they must stay project-agnostic.
