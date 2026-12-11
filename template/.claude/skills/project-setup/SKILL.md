---
name: project-setup
description: First-time setup after installing the minions kit. Fills AGENTS.md and docs/project/* from the repo (existing code) or from a short interview (new project), connects a CLAUDE.md the project already had to the kit, and recommends optional library agents. Run once per project, or again after a major change in stack.
---

Set up this project's AI-team docs. Work in this order and keep the human in the loop.

**Read `docs/ai/MINIONS.md` → "Setup decisions" first.** The human already made those decisions, possibly in another session. Apply them, and don't ask about them again. If one conflicts with what you find in the repo, show the conflict and ask; don't override it quietly. Record each new decision there as it's made. If the section is missing (the kit was installed before v0.9.0), add it above "Library additions", copying it from the kit's `template/docs/ai/MINIONS.md`.

## 1. Detect the situation
- **Existing codebase:** there is real application code. Derive facts from evidence: manifests, lockfiles, CI config, READMEs, scripts, directory layout.
- **New / greenfield:** little or no code yet. You can't infer facts, so **interview the human**. Ask a few short questions at a time: what it is and who it's for, the core use cases, explicit non-goals, the intended stack and platform, constraints (budget, deadline, hosting), and what "v1 done" looks like.
- Mixed: infer what you can, then ask about the rest.
- **The project already had its own `CLAUDE.md`:** it holds more than the kit's import lines and comment. Read all of it first. It's your best evidence, and it stays the home of the facts it already covers. Do step 2 before filling any docs.

## 2. Connect an existing `CLAUDE.md` to the kit
Skip this step if `CLAUDE.md` is the kit's own. Show each change and ask before making it.
- **Import the lead instructions.** If `CLAUDE.md` has no `@docs/ai/LEAD.md` line, offer to add one near the top, on its own line and outside code blocks. If it has its own copy of the kit's "Claude Code: lead engineer" section (from a kit older than v0.6), offer to replace that section with the import, so the instructions don't load twice.
- **Decide about `AGENTS.md`.** If the project had an `AGENTS.md` before the kit, read it and work out who it's for. If it's written for another tool alone (e.g. it gives Codex a reviewer role), don't import it into `CLAUDE.md`, and offer to copy the kit's "Operating rules" that fit into `CLAUDE.md` instead. If it's the file Next.js generates (a block between `<!-- BEGIN:nextjs-agent-rules -->` and `<!-- END:nextjs-agent-rules -->`), keep that block untouched and offer to add the kit's "Project at a glance" and "Operating rules" below it, then import it with `@AGENTS.md`. If the kit installed `AGENTS.md`, recommend importing it with `@AGENTS.md` for its operating rules, with "Project at a glance" filled in step 3. If the human would rather not have it, delete it and log that in `docs/ai/MINIONS.md`.
- **Report conflicts.** List where the project's existing rules and the kit's cover the same ground: review, routing tiers, task records, commit and push rules, testing. The project's rules win (`docs/ai/LEAD.md` says so). For each, ask whether to tailor the kit file to match. Put routing and review differences in `docs/ai/ROUTING.md` → "This project", rather than editing the tier table. Log any change under "Local customizations" in `docs/ai/MINIONS.md`.
- **Mention the subfolder caveat.** Imports load when Claude starts in the project root. Started in a subfolder, Claude asks once to approve them, and headless runs (`claude -p`) skip them silently.

- **Check the manual review fallback.** `docs/ai/ROUTING.md` → "Independent review" names `docs/ai/CODEX_HANDOFF.md` for reviews when `/codex-review` isn't installed. If that file isn't in the project, ask where manual independent reviews should go, and update that line.

## 3. Fill the docs
Fill each in place. Keep the existing headings. Replace `TBD` only with facts you verified or the human told you. Leave real unknowns as `TBD`.
- `AGENTS.md` → "Project at a glance": one-line purpose, stack, and the **exact** install, run, test, and lint commands. For an existing codebase, run each command once to confirm it works, and note any that fail rather than recording them as working.
- `docs/project/PRODUCT.md`: purpose, users, use cases, scope and non-goals, success criteria.
- `docs/project/ENGINEERING.md`: stack and versions, setup, env var **names** (never values), conventions, test approach, CI.
- `docs/project/ARCHITECTURE.md`: existing codebase only. Describe the current state; don't describe a design you'd like. For greenfield, leave it TBD until there's code.
- `docs/project/DESIGN_SYSTEM.md`: only if the project has a UI. Otherwise set its status line to "Not applicable (no UI)".

**Keep one copy of each fact.** Where the project's `CLAUDE.md` (or another doc it already has) covers a topic, link to that section, e.g. "Stack: see `CLAUDE.md` → Tech stack", instead of copying it. Fill in only what's missing. If a `docs/project/` file would end up as nothing but links, offer to delete it, and log the deletion under "Local customizations".

Keep each doc short. These are reference pages, not essays.

## 4. Recommend library agents
Read `docs/ai/MINIONS.md` to find the kit's source path. Its `library/README.md` lists optional agents and when each is worth adding. Recommend only the ones this project clearly needs, with one sentence each on why. **Ask before copying any.** Then copy the approved ones from `<source>/library/agents/` into `.claude/agents/` and list them under "Library additions" in `docs/ai/MINIONS.md`. The same README lists add-ons (e.g. `usage-tracking`). Those include hooks, so install them with `<source>/install.sh <project-dir> --add <name>` rather than copying files.

## 5. Optional safety settings
Suggest permission rules for `.claude/settings.json` that fit this stack. For example, add the project's test and lint commands to `permissions.allow` so they don't prompt every time. Don't suggest `permissions.ask` rules for actions the project's instructions already make Claude confirm in chat, such as deploys or database pushes. An ask rule beats every allow rule, even one the human adds by clicking "always allow", so the human approves twice: once in chat and again in the CLI. Show the change and ask before writing it.

## 6. Report
Summarize: what you filled in and from what evidence, how `CLAUDE.md` connects to the kit, the conflicts you found and what was decided, what's still TBD, any commands that didn't work, and suggested first tasks. Remind the human to review the docs, since the next sessions will trust them.
