# migration

A process for database migrations that could hurt production: schema changes on live data, large backfills, and moves to another database provider. Claude takes stock of what's in use, plans the work in phases, rehearses it, and writes a runbook. You run each production step yourself. Claude never runs anything against production.

```bash
./install.sh ~/code/my-project --add migration database-engineer
```

**Needs:** the library's `database-engineer` agent (added by the command above). It also uses the core `research-engineer`, `security-engineer`, and `system-architect` when they're installed.

| Installed file | What it does |
| --- | --- |
| `.claude/skills/migration/SKILL.md` | `/migration <what is migrating>`: classify, take stock, plan, rehearse, build, write the runbook, support the run, close out |
| `.claude/skills/migration/record-template.md` | The migration record, created in `docs/work/`: inventory, phases, point of no return, rehearsal results, runbook, log |
| `.claude/skills/migration/playbooks/supabase-to-neon.md` | A checklist for moving from Supabase to Neon: database, auth, row-level security, client code, Edge Functions, storage, cron, and cutover |

## How it works
- **Small changes skip it.** An additive change on a small table is handled as normal Tier 1 work.
- **Inventory first.** The skill takes stock of:
  - the code, in every app that connects
  - the database itself
  - settings that exist only in the provider's dashboard, which you walk through together
  - what only you know: data sizes, how much downtime is acceptable, and old app versions still in use
- **Phases.** `database-engineer` splits the work into phases that each ship and roll back on their own, and marks the point of no return. You approve the plan before any code. Provider moves are Tier 3, so they also get an independent review.
- **Rehearsal.** Every phase runs forward and back on synthetic data at realistic volume, never production data, and is timed.
- **Runbook.** Each phase lists preflight checks (a backup with a tested restore), exact commands, verification queries with expected results, a go/no-go check, and a rollback. You run it. Claude checks the output you paste back.
- **Fallback.** The old structure or provider is removed only after a fallback period you set, and after a final backup.

## Playbooks
A playbook holds what's specific to one provider move. It's dated, because providers change quickly, and the skill has `research-engineer` check the facts the plan relies on. To add one, copy the shape of `supabase-to-neon.md`: one section per thing the old provider did, each a checklist ending in a decision.

## Limits
- It can't see production or the provider's dashboard. The plan is only as good as the inventory, so answer the questions it asks.
- Rehearsal timings on synthetic data are estimates. Locks and durations on real data can differ, so the runbook's go/no-go check is there to catch that.
