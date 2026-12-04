# MIGRATION-[name]: [one-line summary]

- Status: inventory / planned / rehearsed / in progress (phase N of M) / fallback period / done
- Kind: schema change / data backfill / provider move ([from] → [to])
- Risk tier:
- Human approvals: plan [date], each production phase [dates]

## Why
The reason for the migration, and what "done" means.

## Inventory
| Area | What exists (with evidence: `path:line`, dashboard, or "human said") | Plan for it |
| --- | --- | --- |
| Data (schemas, tables, sizes) | | |
| Extensions | | |
| Roles, grants, row-level security | | |
| Functions, triggers, scheduled jobs | | |
| Auth | | |
| File storage | | |
| Server functions and webhooks | | |
| Client code and every app that connects | | |
| Settings outside code (dashboard, secrets, network rules) | | |
| Old client versions still running | | |

Downtime the human accepts:
Unknowns:

## Phases
| # | Change | Ships with | Works with | Rollback | Expected duration and locks |
| --- | --- | --- | --- | --- | --- |

**Point of no return:** phase N, because ... Before passing it: ...

## Rehearsal
Where it ran, the data volume, timings per phase, whether the rollback worked, and surprises.

## Runbook
### Phase N: [name]
- Preflight: backup taken at ... and restore tested; fallback still running; versions deployed ...
- Steps (who runs each one):
  1. `command`
- Verify: `query` → expected result
- Go / no-go:
- Rollback:

## Log
Date: what was run, by whom, the results against what was expected, and decisions taken.

## Close-out
Fallback period ends: [date]. Final backup: [where]. Old structure or provider removed: [date]. ADR: [link].
