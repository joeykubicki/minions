---
name: migration
description: Plan and run a database migration (a schema change on live data, a data backfill, or a move to another database provider) in phases, with a rehearsal and a runbook the human carries out. Use when a migration touches tables that hold production data, or when moving data or a backend between providers.
argument-hint: "[what is migrating, e.g. 'move from Supabase to Neon']"
---

Migration: $ARGUMENTS

Claude never runs anything against production. The human carries out each production step from the runbook. The migration record's format is in `record-template.md` next to this file. Provider moves have a playbook in `playbooks/`, for example `playbooks/supabase-to-neon.md`.

1. **Classify.** Decide which kind this is: a schema change, a data backfill, or a provider move. If it's an additive change on a small table, say so, handle it as normal Tier 1 work, and stop. Otherwise create the record in `docs/work/` (or wherever this project keeps task records) from `record-template.md`. Provider moves, and anything destructive, are Tier 3 under `docs/ai/ROUTING.md`.
2. **Inventory.** Fill the record's inventory section.
   - **Code:** every place that uses the database or provider (client SDK calls, SQL, functions, jobs, environment variables), across every app that talks to it.
   - **Database:** schemas, extensions, roles and grants, row-level security policies, functions and triggers, scheduled jobs.
   - **Settings outside the code.** Walk through the provider's dashboard with the human: auth providers, storage buckets, cron jobs, webhooks, secrets, network rules. Code search misses these.
   - **From the human:** data sizes, acceptable downtime, and old client versions that will keep running.
   - **Playbook.** For a provider move, work through the matching playbook's checklist. Its facts about providers change, so have `research-engineer` check any facts the plan depends on against current docs.
3. **Plan.** Delegate to `database-engineer`, giving it the inventory. Add `security-engineer` if auth, access rules, or personal data are involved, and `system-architect` if the change crosses modules. Put the phases and the point of no return in the record. **Get the human's approval of the plan** before any code. For Tier 3, also get an independent review (`/codex-review design <record>` if installed, otherwise `docs/ai/CODEX_HANDOFF.md`).
4. **Rehearse.** Run each phase forward, verify it, and roll it back. Use a local database or a non-production branch, with synthetic data at realistic volume, never production data. Time each phase. Record results and surprises, and revise the plan if needed.
5. **Build each phase as its own change**, through the project's normal process (`/feature-delivery` or `/bug-fix` at the record's tier), so each one is reviewed and can ship on its own.
6. **Write the runbook** in the record, one section per phase:
   - Preflight: a backup taken and its restore tested, the fallback still running, and the right versions deployed.
   - The exact commands.
   - Verification queries with expected results.
   - A go/no-go check.
   - Rollback steps.
   - Who does each step.
   Show the human, and wait for their go-ahead before each production phase.
7. **Support the run.** The human runs the phase. Read the output they paste back, compare it with the expected results, and log what happened in the record. If something doesn't match, stop and decide with the human before going further.
8. **Close out.**
   - Remove the old structure, or shut down the old provider, only after the human-set fallback period, and after a final backup.
   - Update `docs/project/*` and record an ADR for a provider move.
   - Report what moved, the verification results, and what's still pending.
