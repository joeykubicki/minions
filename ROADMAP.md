# Roadmap

## v1.0 proof of concept: definition of done
The kit is "v1" when it's been used for real, not just written. Check these off:

- [ ] Installed into one **greenfield** project, and `/project-setup` produced usable `PRODUCT.md` / `ENGINEERING.md` from the interview.
- [ ] Installed into one **existing** codebase, and `/project-setup` filled in correct, working commands in `AGENTS.md`. *In progress:* api-lab got a partial install on 2026-12-02. It already had a full `CLAUDE.md` and a Codex workflow, so `/project-setup` wasn't needed there. A project without that setup still has to test this item.
- [ ] Each core agent used at least once on real work, with output that was actually useful. Note duds in `MINIONS.md` feedback.
- [ ] `/feature-delivery` run end to end on one Tier 2 feature.
- [ ] `/bug-fix` run on at least one real bug.
- [ ] Feedback from those projects collected and applied here.
- [x] License chosen (MIT).
- [x] Repo public on GitHub (https://github.com/joeykubicki/minions).

## Next up (small, high value)
- ~~**`codex-review` add-on (v0.4.0):**~~ Shipped ([README](library/addons/codex-review/README.md)).
  - **Pilot in api-lab:** run `code-reviewer` and `/codex-review` on the same changes for a few threads and compare findings, to decide whether Codex is worth using beyond Tier 3.
- ~~**Installing into a repo that already has a `CLAUDE.md`:**~~ Shipped in v0.6.0, along with `--only` (see the README's "Installing into a repo that already has a CLAUDE.md", and DESIGN.md's "Why the lead instructions are a separate file").
  - **Pilot: Expedition** (an iOS app with a 69 KB `CLAUDE.md`). Installed on 2026-12-06 (v0.8.1, plus `security-audit`), and `/project-setup` ran end to end. It connected `CLAUDE.md`, recorded a stricter plan-first rule in `ROUTING.md`, and left out ADRs and two `docs/project/` files that `CLAUDE.md` already covers. Its feedback shaped v0.9.0. Still open: check that the commands it recorded work (the v1 item above), and trim `CLAUDE.md`, which loads every session.
  - **aaf-portal** (Next.js, Supabase): installed on 2026-12-06 with `security-audit` and `codex-review`. Its `AGENTS.md` is the one Next.js generates, which led to the v0.9.0 installer change.
  - **Not tried yet:** the one-time approval prompt for imports in an interactive session started in a subfolder. Headless runs skip the imports silently (tested).
- **Overlap with Claude Code's built-ins:** check whether the lead uses the built-in `Plan` agent instead of `system-architect`, `/code-review` instead of `/review-change`, or `/security-review` instead of `security-engineer`. Cut or merge kit pieces the built-ins already cover. Decide this together with `codex-review`, since both change what "review this" does.
- ~~**`--upgrade` mode for `install.sh`:**~~ Shipped in v0.5.0 (see the README's "Upgrading a project").
- **Validation script / CI:** parse every agent and skill frontmatter (catches the silent `: ` YAML failure), check required fields, and check that `install.sh` runs cleanly into a temp dir. Run as a GitHub Action.
- **Usage tracking (`usage-tracking` add-on).** Goal: show how efficiently a project was built with AI, e.g. "built in X tokens over Y active hours", without having to check claude.ai.
  - ~~**v0.3.0: ledger + report.**~~ Shipped as the `usage-tracking` add-on ([README](library/addons/usage-tracking/README.md)). Not yet included: lines of code changed, and sessions in worktrees outside the project folder.
  - **Next: per-task attribution.** Each request is attributed in this order: (1) the task tag active at its timestamp, set and cleared automatically by `/feature-delivery` and `/bug-fix`, or manually for ad-hoc work; (2) the git branch, unless it's `main`, `master` or `HEAD`; (3) otherwise "untagged", listed by session title. The report shows the share of tokens attributed to a task, so gaps stay visible. Branch-only attribution was ruled out: about 86% of real requests across past projects ran on `main` or `HEAD`.
  - **Later: status line.** A `statusline` add-on showing 5-hour and 7-day limit usage with reset times, read from the status line's `rate_limits` input, plus context % and session cost. It's a user-level setting, so it ships with setup steps rather than through `install.sh`. A history dashboard can come later if there's a real need.
- **Codex reviews and secrets (v0.9.0):** shipped. Reviews run on a snapshot, under a Codex permissions profile that blocks reading env files anywhere on disk, with a secret tripwire. Next: upgrade the projects that use `codex-review` (api-lab, aaf-portal, Study Buddy's branch). Check the protections again whenever Codex updates, because permission profiles are a beta Codex feature.
- **`security-audit` add-on (v0.7.0):** shipped, not used on real work yet.
  - **Pilot in api-lab:** run a baseline, then one audit after the next large thread. Check that the threat model is right, that cross-change findings show up which `security-engineer` per change didn't report, and that nothing unfixed reaches a committed file.
- **`migration` add-on (v0.8.0):** shipped, not used on real work yet. Motivated by moving 3–4 projects from Supabase to Neon.
  - **Pilot: Card Tracker** (`ebay-tracker`): Postgres only, through its own `tracker` schema and the `postgres` driver, with no Supabase Auth, storage or functions. A low-risk run of inventory, rehearsal, runbook, cutover and verification.
  - **Then:** Study Buddy (Supabase Auth, 19 row-level security policies, 5 Edge Functions called by a second app), then Expedition (adds storage, `pg_cron` + `pg_net`, a Stripe webhook, and App Store clients; only with the user's go-ahead). AAF community is a stack decision, not a migration: its auth and storage aren't built yet.
- **Hooks:** a `PostToolUse` hook that runs the project's formatter or linter after edits. Per-stack, so it probably belongs in `/project-setup` as a suggestion.

## Later (once there's evidence it's needed)
- **Plugin packaging:** ship the generic agents and skills as a Claude Code plugin + marketplace from this GitHub repo, so improvements reach every project via `/plugin update`. The project-docs scaffold stays a copy-in template. See DESIGN.md for the tradeoff.
- **Model tiering:** try cheaper models (`model: sonnet` / `haiku`) for research and exploration agents, and keep the strongest for review and architecture. Measure before committing.
- **Agent memory:** the subagent `memory: project` field, so e.g. `code-reviewer` remembers recurring issues in a codebase.
- **Stack packs:** `library/stacks/<stack>/` with stack-specific settings, hooks, and conventions (e.g. Next.js, Python/FastAPI, iOS).
- **More skills, if real usage asks for them:** `/spike` (time-boxed research → recommendation), `/release-check` (pre-release checklist), `/pr-description`, `/retro` (end of task: what should the kit learn?).
- **Evals:** a few fixed scenarios (planted bug, insecure endpoint) to check that agents still catch what they should after edits to their prompts.

## Ideas parked on purpose
- A full PM/designer/eng "org chart" running autonomously. The lead + specialists model is easier to steer and debug; revisit only if a real project hits its limits.
