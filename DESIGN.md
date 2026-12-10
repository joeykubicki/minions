# Design notes

Why the kit is shaped the way it is. Read this before adding or changing agents and skills, so the kit stays small and coherent as it grows.

## Principles
1. **The human owns decisions; the lead owns execution.** The main Claude session is the only agent that talks to you, so it owns scope clarification, integration, and the final report.
2. **Process scales with consequence.** Tier 0 has no ceremony. Tier 3 gets plan approval and independent review. Most work should feel lightweight.
3. **Evidence over claims.** Every agent separates verified facts from assumptions and never reports an unrun check as passing.
4. **Small core, opt-in library.** Every installed agent and skill description costs context on every turn, and gives the lead one more thing it might delegate to unnecessarily. Only things that earn their keep in most projects go in the core.
5. **Markdown is guidance, not enforcement.** Real guardrails are tool allowlists, `settings.json` permissions, sandboxing, branch protection, and CI. The prose tells agents what to do; those settings stop them when they don't.
6. **Grow by evidence.** Change the kit when a real project shows a gap (see the feedback loop in the README), not because a role sounds nice to have.

## When a subagent is worth it
A subagent is a fresh Claude instance with its own context window, its own system prompt (the agent file body), and a restricted toolset. That's useful for exactly three things:

| Benefit | Example |
| --- | --- |
| **Fresh eyes** | `code-reviewer` hasn't seen the reasoning that led to the code, so it's less likely to share the implementer's blind spots. |
| **Context isolation** | `debugger` and `research-engineer` churn through logs and web pages, and return only the conclusion. The main session stays clean. |
| **Parallelism** | QA and review running at the same time on the same snapshot, or two implementers on disjoint files. |

It is **not** worth it for "role-playing" a job the lead could do inline. Delegating has real costs: the subagent re-reads the code from scratch, can't see the conversation, can't ask you questions, and its output must be integrated. That's why the original framework's 15 agents became 6 core + 9 library:
- **Moved to the library:** `frontend-engineer` and `backend-engineer`. The lead implements by default, so these only help for parallel work. `product-manager` was moved because scoping is mostly a conversation with you, which a subagent can't have. Domain specialists (database, devops, performance, AI, design, docs) only matter for projects that have that domain.

## How Claude Code loads these files
Verified against the Claude Code docs (Nov 2026). Re-check when something seems off: <https://code.claude.com/docs/en/sub-agents>, <https://code.claude.com/docs/en/skills>.

- **`CLAUDE.md`** loads into every session. The kit's version is two imports: `@AGENTS.md`, the shared file, so Claude and Codex read the same rules; and `@docs/ai/LEAD.md`, the lead-engineer instructions for Claude alone.
- **Imports** (`@path` on its own line) resolve relative to the importing file, go at most four hops deep, and are skipped inside code spans and fenced blocks. One that resolves outside the folder Claude started in needs a one-time approval. So when Claude starts in a subfolder of the project, both imports need approval, and headless runs (`claude -p`) skip them silently (tested in Claude Code 2.1.335).
- **Subagents also load `CLAUDE.md`** and its imports. Tested: a custom agent read markers from both imported files without opening them. Claude Code's built-in `Explore`, `Plan` and `web-fetch` agents skip `CLAUDE.md`. Two consequences:
  - Agent files don't need to say "read AGENTS.md". They already have it.
  - Lead-only instructions are read by subagents too, which is why `LEAD.md` starts with "If you are a subagent, skip this file."
- **Subagents don't get** the main conversation, auto-memory, or the ability to ask you anything. Anything they need must be in the delegation prompt.
- **Agent `description`** is always in the lead's context and is how it decides when to delegate. Write it as *what + when* ("Use after…", "Use when…"). Keep it short; put instructions in the body, which only loads when the agent runs.
- **Agent `tools`** is an allowlist. Leaving out `Agent` means the subagent can't spawn more subagents. Note that `Bash` can write files, so "read-only + Bash" is a promise kept by the prompt, not by the tool list.
- **Skill `description`** is always in context. The `SKILL.md` body loads only when the skill is invoked (by `/name` or by Claude deciding it fits). `$ARGUMENTS` is replaced with whatever follows `/name`.
- **`disable-model-invocation: true`** hides a skill from Claude entirely, so only `/name` can run it. Use it for skills with real side effects (deploy, publish). It's not used here, because hidden skills confuse the lead when `LEAD.md` mentions them.
- **YAML gotcha:** a `: ` inside an unquoted `description` breaks the frontmatter and the file silently fails to load. Use parentheses or quote the value.
- **Settings:** `.claude/settings.json` is committed and shared. `.claude/settings.local.json` is personal and gitignored. `deny` rules apply immediately; `allow` rules wait for the folder to be trusted.

## Why the lead instructions are a separate file
Until v0.6.0 the lead-engineer section lived in `CLAUDE.md`. That broke down in projects that already had a `CLAUDE.md`, which so far is every existing codebase the kit has gone into (api-lab and Expedition, each about 60 KB of hand-written instructions). The installer won't overwrite a project's `CLAUDE.md`, so the section had to be pasted in by hand. After that, `--upgrade` could only report on it, because it never merges `CLAUDE.md`.

With the section in `docs/ai/LEAD.md`, a project's own `CLAUDE.md` needs one line, `@docs/ai/LEAD.md`. The kit owns `LEAD.md`, so `--upgrade` updates or merges it like any other kit file. New projects get the same layout, so there's one shape to upgrade.

Ruled out:
- **A marked block inside `CLAUDE.md`** (`<!-- minions:begin -->…<!-- minions:end -->`). `--upgrade` would have to parse and rewrite part of a file the project owns.
- **Merging automatically.** A project's `CLAUDE.md` is its main contract with Claude, and whether its rules or the kit's should win is the human's call. `LEAD.md` makes the project's rules win by default, and `/project-setup` asks about each conflict.

The cost: the lead instructions now depend on an import, so a session started in a subfolder needs a one-time approval before it sees them. `@AGENTS.md`, and with it the kit's operating rules, already had that limit.

## Why Codex (or anything else) as the independent reviewer
Claude reviewing Claude's work catches a lot, but it's the same model with correlated blind spots. A different model, or a human, is a genuinely independent check. It's reserved for Tier 3 because it costs time and a second subscription. The core keeps a copy-paste handoff, which works with any reviewer, including a human. The optional `codex-review` add-on automates it for Codex users. It follows three rules so automation doesn't erode independence: the implementer passes only revisions and paths, never its own framing; the reviewer runs read-only; and the raw findings reach the human verbatim, with any rejected P0/P1 escalated to them.

## Why copy-into-project (for now) instead of a plugin
Claude Code plugins can package agents and skills, install them from a GitHub repo, and update centrally. That's the natural long-term home for the generic agents and skills. For v1, plain copying wins because:
- Each project can tweak its agents without forking anything.
- Project docs (`docs/project/*`, `AGENTS.md`) must be per-project files anyway.
- There's nothing to learn or debug beyond "files in `.claude/`."

Per-project tweaks are expected, not a failure. The project's `docs/ai/LEAD.md` lets Claude propose changes to its agents and skills when something about the project calls for it, with a reason and your approval. Each change is logged under "Local customizations" in `docs/ai/MINIONS.md`, and lessons that apply to any project go under "Feedback for the kit." Any future plugin version has to keep this ability, e.g. a plugin provides the defaults and the project's `.claude/agents/` overrides them, since project agents take precedence over plugin agents.

The cost is drift: projects don't get kit improvements automatically. `install.sh --upgrade` reduces it. It tells a project's edits apart from old kit versions using the kit's git history, so it can update untouched files and three-way merge edited ones, with no record of what was installed. `docs/ai/MINIONS.md` records the installed version, and its "Local customizations" section tells the upgrade which kit files were removed on purpose. Revisit once the agents stabilize (see ROADMAP).

## Style guide for agents and skills
Agent files (`template/.claude/agents/`, `library/agents/`):
```markdown
---
name: kebab-case-name
description: <What it does>. Use when <trigger>. <Read-only | May edit X only>.
tools: <minimal allowlist>
model: inherit
effort: <high for review, planning, diagnosis | medium for building, tests, docs, research>
color: <optional: red|blue|green|yellow|purple|orange|pink|cyan>
---
# Title
One line: who you are and what you hand back.
## Contract   – scope, what you may/may not change, how to label evidence
## Method     – numbered steps; concrete, not aspirational
## Output     – the exact sections the lead should get back
```
- Give the narrowest toolset that works. Advisory roles get `Read, Grep, Glob`.
- Make method steps concrete enough that a different model would do the same thing.
- Every agent should have a clear "done" condition and an explicit way to say "I found nothing" or "I'm blocked."

Skills (`template/.claude/skills/<name>/SKILL.md`):
- Keep the frontmatter `description` to *what + when*. Keep the body to numbered steps, under ~60 lines; move long reference material into a sibling file the skill links to.
- Reference docs by path rather than copying them in, so there's one source of truth.
