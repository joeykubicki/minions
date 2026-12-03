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
- **v0.6.0: installing into a repo that already has a `CLAUDE.md`.** Both real installs so far hit this: api-lab (64 KB `CLAUDE.md`, a Codex-only `AGENTS.md`) and Expedition (59 KB `CLAUDE.md`, no `AGENTS.md`). Today the installer skips `CLAUDE.md` and prints a warning, `--upgrade` only reports on it, and `/project-setup` ignores it, so it copies facts into `docs/project/*` that `CLAUDE.md` already has. api-lab's merge was done by hand and landed on a pattern worth making the default: the project's `CLAUDE.md` stays in charge, and a short block says how the kit fits around it.
  - **Kit instructions in their own file.** Move the "Claude Code: lead engineer" section out of `template/CLAUDE.md` into `docs/ai/LEAD.md`. A project's `CLAUDE.md` imports it with one line, `@docs/ai/LEAD.md`. New projects get the same layout (`@AGENTS.md`, `@docs/ai/LEAD.md`, then project notes), so there's one shape for both cases. `--upgrade` already updates `docs/ai/*`, so the lead instructions keep getting kit improvements, and `CLAUDE.md` stays report-only. Ruled out: a marked `<!-- minions:begin/end -->` block inside `CLAUDE.md`. `--upgrade` would have to parse and rewrite part of the project's own file.
  - **The project wins conflicts.** `LEAD.md` says: if this project's `CLAUDE.md` defines its own process (review, routing, task records), follow it and flag the overlap to the human.
  - **The installer still never edits existing files.** When `CLAUDE.md` exists and doesn't import `LEAD.md`, it prints the exact line to add. That replaces today's "paste the lead-engineer section" advice.
  - **`/project-setup` reads an existing `CLAUDE.md` first.** It treats it as evidence and as the home of the facts it already holds. It offers to add the import line (with approval), fills `AGENTS.md` and `docs/project/*` only with what's missing (linking to `CLAUDE.md` sections instead of copying them), and reports conflicts, e.g. two review processes. When there's no existing `AGENTS.md` and no Codex, it offers a choice: keep a trimmed `AGENTS.md` (operating rules and commands), or drop it and rely on `LEAD.md`.
  - **Existing-process mode, in the same release.** `install.sh` installs the whole core or nothing, and api-lab needed 13 files removed by hand. Add `--only <paths>`, or a mode that installs just the agents, `LEAD.md`, `ROUTING.md`, `REVIEW_PROTOCOL.md` and `MINIONS.md`.
  - **Upgrade path.** `--upgrade` on a v0.5 project adds `LEAD.md` and reports that `CLAUDE.md` still holds an inline lead-engineer section. The human removes it and adds the import, so the instructions don't appear twice.
  - **Checked before building (2026-12-03, Claude Code 2.1.335).** Tested with a unique marker word in each file, in a temp project.
    - From the repo root, `@docs/ai/LEAD.md` loads in the main session and in a kit-style custom subagent, whether the import is on line 1 (new-project layout) or at the end of a long existing `CLAUDE.md`. The subagent reported the markers without any tool calls.
    - The docs say imports resolve relative to the importing file, go at most four hops deep, are skipped inside code spans and fences, and prompt for approval only when they resolve outside the working directory. Claude Code's built-in `Explore`, `Plan` and `web-fetch` agents skip `CLAUDE.md` entirely; the kit's own agents don't.
    - **Gap: starting Claude in a subfolder** (e.g. `server/`). The root `CLAUDE.md` still loads, but both `@AGENTS.md` and `@docs/ai/LEAD.md` count as external and were skipped in headless mode. Interactive sessions should show the one-time approval prompt instead (per the docs; not yet tried). This already affects today's `@AGENTS.md` import, and with it the kit's operating rules. Moving the lead section into an import extends the same gap to it. Plan: go ahead with `LEAD.md`, and document "start Claude from the repo root, or approve the imports" in the README and DESIGN.md.
    - Test in `mktemp -d`. `CLAUDE.md` isn't loaded from Claude Code's own session scratchpad folders, so a test there silently reports nothing.
  - **Docs.** README (what gets installed, a section on installing into an existing repo), DESIGN.md (why a separate file instead of a block or a merge), CHANGELOG.
  - **Pilot:** Expedition. It would also be the first existing codebase to run `/project-setup` end to end (the v1 item above).
- **Overlap with Claude Code's built-ins:** check whether the lead uses the built-in `Plan` agent instead of `system-architect`, `/code-review` instead of `/review-change`, or `/security-review` instead of `security-engineer`. Cut or merge kit pieces the built-ins already cover. Decide this together with `codex-review`, since both change what "review this" does.
- ~~**`--upgrade` mode for `install.sh`:**~~ Shipped in v0.5.0 (see the README's "Upgrading a project").
- **Validation script / CI:** parse every agent and skill frontmatter (catches the silent `: ` YAML failure), check required fields, and check that `install.sh` runs cleanly into a temp dir. Run as a GitHub Action.
- **Usage tracking (`usage-tracking` add-on).** Goal: show how efficiently a project was built with AI, e.g. "built in X tokens over Y active hours", without having to check claude.ai.
  - ~~**v0.3.0: ledger + report.**~~ Shipped as the `usage-tracking` add-on ([README](library/addons/usage-tracking/README.md)). Not yet included: lines of code changed, and sessions in worktrees outside the project folder.
  - **Next: per-task attribution.** Each request is attributed in this order: (1) the task tag active at its timestamp, set and cleared automatically by `/feature-delivery` and `/bug-fix`, or manually for ad-hoc work; (2) the git branch, unless it's `main`, `master` or `HEAD`; (3) otherwise "untagged", listed by session title. The report shows the share of tokens attributed to a task, so gaps stay visible. Branch-only attribution was ruled out: about 86% of real requests across past projects ran on `main` or `HEAD`.
  - **Later: status line.** A `statusline` add-on showing 5-hour and 7-day limit usage with reset times, read from the status line's `rate_limits` input, plus context % and session cost. It's a user-level setting, so it ships with setup steps rather than through `install.sh`. A history dashboard can come later if there's a real need.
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
