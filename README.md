# minions

A living kit of Claude Code **agents, skills, and working agreements** that you drop into a new project, so every project starts with the same AI engineering team and process. Each project you use it on should make the kit a little better.

- **Lead:** Claude Code in your main session plans, implements, and integrates.
- **Specialists:** a small set of subagents for the jobs where a separate context window actually helps: review, testing, debugging, research, architecture, and security.
- **Optional second opinion:** Codex (or any other tool or human) as an independent reviewer for high-risk changes.
- **You:** own scope, tradeoffs, and anything irreversible.

> Status: **v0.6, pre-proof-of-concept.** See [ROADMAP.md](ROADMAP.md) for what "v1" means.

## Quick start

```bash
# 1. Install the core kit into a project. It never overwrites existing files.
./install.sh ~/code/my-project

# 2. Optionally, add specialists or add-ons the project needs.
./install.sh --list
./install.sh ~/code/my-project --add database-engineer product-designer
./install.sh ~/code/my-project --add usage-tracking codex-review

# 3. Open the project in Claude Code and run setup.
cd ~/code/my-project && claude
> /project-setup
```

`/project-setup` fills in `AGENTS.md` and `docs/project/*`. For an existing codebase it reads the code; for a brand-new project it interviews you. It then recommends which library agents to add.

Does the project already have its own `CLAUDE.md`? See [Installing into a repo that already has a CLAUDE.md](#installing-into-a-repo-that-already-has-a-claudemd).

Check that it worked: ask Claude "Which subagents can you use?" It should name the core agents. Typing `/` should show the skills. (Recent Claude Code versions removed the `/agents` wizard.)

## What gets installed

```
your-project/
├── AGENTS.md                 # shared rules + project commands (Claude and Codex both read this)
├── CLAUDE.md                 # imports AGENTS.md and docs/ai/LEAD.md, plus your Claude-only notes
├── .claude/
│   ├── settings.json         # blocks reading .env secrets in any folder (not .env.example), asks before git push
│   ├── agents/               # 6 core subagents
│   │   ├── code-reviewer.md      fresh-context review after changes
│   │   ├── qa-engineer.md        independent tests (edits test files only)
│   │   ├── debugger.md           root-cause investigation (no edits)
│   │   ├── research-engineer.md  docs/web research (no edits)
│   │   ├── system-architect.md   design before cross-module work (no edits)
│   │   └── security-engineer.md  security review for risky changes (no edits)
│   └── skills/
│       ├── project-setup/    /project-setup     first-time setup
│       ├── feature-delivery/ /feature-delivery  plan → build → verify → review
│       ├── bug-fix/          /bug-fix           reproduce → test → fix → verify
│       └── review-change/    /review-change     review a diff or branch
└── docs/
    ├── ai/                   # how the AI team works (routing tiers, review protocol, Codex handoff)
    │   ├── LEAD.md           # lead-engineer instructions for Claude's main session
    │   └── MINIONS.md        # installed kit version, plus feedback to bring back to the kit
    ├── project/              # facts about THIS project (product, engineering, architecture, design)
    ├── decisions/            # ADRs
    ├── templates/            # TASK.md, ADR.md
    └── work/                 # task records for in-flight Tier 2+ work
```

## How the process scales

Work is sorted into tiers by **consequence**, not size (`docs/ai/ROUTING.md`):

| Tier | Example | What happens |
| --- | --- | --- |
| 0 | typo, config tweak | Claude just does it |
| 1 | small bug, small component | implement → test → `code-reviewer` |
| 2 | new feature or flow | `/feature-delivery`: task record, design pass, QA + review |
| 3 | auth, payments, data migrations | Tier 2 + your plan approval, security review, independent review |

Most day-to-day work should be Tier 0–1. The heavier process exists for when a mistake would be expensive.

## Codex as the independent reviewer (optional)
If you have Codex, the `codex-review` add-on lets Claude run the independent review itself instead of you copying prompts between tools. `/codex-review` runs Codex in a read-only sandbox with a fixed prompt, so Claude can't steer the reviewer. You see Codex's findings verbatim, and Claude has to respond to each one. Later rounds check the fixes against the earlier findings instead of reviewing afresh, so the loop ends. Without the add-on, the kit uses the manual handoff in `docs/ai/CODEX_HANDOFF.md`. See [its README](library/addons/codex-review/README.md).

## Effort levels (optional)
Each agent has a default effort: high for reviews, planning and diagnosis, medium for building, tests, docs and research. `docs/ai/ROUTING.md` says when to raise it. Low is never used, and `xhigh` or `max` needs your approval. The `effort-guard` add-on shows every subagent's and Codex review's effort in your terminal, and turns the approval rule into a permission prompt. See [its README](library/addons/effort-guard/README.md).

## Measuring AI usage (optional)
The `usage-tracking` add-on records how many tokens and how much active time went into building a project, so you can show how efficiently it was built. `/usage-report` writes a committed summary to `docs/ai/USAGE.md`: tokens, active time, an API-equivalent cost estimate, and breakdowns by model, agent, day, and session. The detailed ledger stays local. It works entirely from Claude Code's local transcripts. See [its README](library/addons/usage-tracking/README.md).

## Periodic security audits (optional)
`security-engineer` reviews each risky change on its own. The `security-audit` add-on adds an audit at milestones: after a big feature, a new integration, or a new add-on, the lead suggests `/security-audit` and runs it once you agree. It reviews everything since the last audit together, so it catches problems that no single diff shows, and it keeps a committed threat model and audit log. Findings that aren't fixed stay in a gitignored local file, so a public repo never lists its open vulnerabilities. See [its README](library/addons/security-audit/README.md).

## Database migrations (optional)
The `migration` add-on is for migrations that could hurt production: schema changes on live data, big backfills, and moves to another provider. `/migration` takes stock of everything that uses the database, including settings that only exist in the provider's dashboard. `database-engineer` then plans phases that can each ship and roll back on their own, and marks the point of no return. Every phase is rehearsed on synthetic data, and Claude writes a runbook that you run, since Claude never touches production. It comes with a Supabase → Neon playbook. See [its README](library/addons/migration/README.md).

## This repo

| Path | What it is |
| --- | --- |
| `template/` | Exactly what `install.sh` copies into a project |
| `library/agents/` | Optional specialists, added per project with `--add` ([index](library/README.md)) |
| `library/addons/` | Optional add-ons with their own files and hooks, also added with `--add` |
| `install.sh` | No-overwrite installer, plus `--upgrade` |
| `tools/` | The upgrade logic and the shared settings merge, in Python |
| [DESIGN.md](DESIGN.md) | Why it's built this way, how Claude Code loads these files, and a style guide for writing agents and skills |
| [ROADMAP.md](ROADMAP.md) | v1 criteria and the improvement backlog |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each version |

## Making it better over time

1. While working in a project, when an agent or skill gets something wrong or misses something, Claude (or you) adds a line to that project's `docs/ai/MINIONS.md` under **Feedback for the kit**.
2. Every so often, collect those notes and apply the good ones here. Opening Claude Code in this repo works well for that.
3. Bump `VERSION` and add a `CHANGELOG.md` entry.
4. Upgrade each project: `./install.sh ~/code/my-project --upgrade`. Add `--dry-run` first to preview.

## Installing into a repo that already has a CLAUDE.md
The installer never overwrites files, so a project's own `CLAUDE.md` is kept, and the kit stays unused until `CLAUDE.md` imports it. The kit's instructions for Claude are in a separate file, `docs/ai/LEAD.md`, so connecting them takes one line, and `--upgrade` keeps that file up to date without ever merging your `CLAUDE.md`.

1. **Install.** `./install.sh ~/code/my-project`. If the project already has its own process for some of what the kit does (reviews, task records, ADRs), install only the parts you want:
   ```bash
   ./install.sh ~/code/my-project --only .claude/agents docs/ai/LEAD.md docs/ai/ROUTING.md docs/ai/REVIEW_PROTOCOL.md
   ```
   `docs/ai/MINIONS.md` is always installed. The files left out are logged in its "Local customizations", so `--upgrade` treats them as removed on purpose. Add why.
2. **Connect `CLAUDE.md`.** Run `/project-setup`. It reads your `CLAUDE.md` first and offers to add the imports, each on its own line outside code blocks:
   ```
   @docs/ai/LEAD.md
   @AGENTS.md
   ```
   Import `AGENTS.md` only if it's written for Claude too. A project's own `AGENTS.md` may be for another tool alone, e.g. one that gives Codex a reviewer role.
3. **Your rules win.** `LEAD.md` tells Claude to follow the project's own process where it overlaps with the kit's, and to point out the overlap. `/project-setup` lists the conflicts it finds and asks whether to tailor the kit files.
4. **One copy of each fact.** Where your `CLAUDE.md` already covers something, `/project-setup` links to it from `AGENTS.md` and `docs/project/*` instead of copying it.

**Start Claude from the project root.** Imports load when Claude starts in the folder that holds `CLAUDE.md`. Started in a subfolder, Claude asks once to approve them, and headless runs (`claude -p`) skip them silently. This applies to `@AGENTS.md` as well.

## Upgrading a project
`--upgrade` brings a project's kit files up to the kit's current version without losing your edits. It reads the kit's git history, so the kit must be a git clone. For each kit file in the project:

| The project's copy… | What happens |
| --- | --- |
| matches the kit's current version | nothing |
| matches an older kit version (never edited) | replaced with the current version |
| was edited, and the kit changed other lines | merged: your edits are kept, and the kit's change is added |
| was edited, and the kit changed the same lines | left alone and listed, with the command that shows the kit's change |

- **Never merged automatically:** `CLAUDE.md`, `AGENTS.md` and `.claude/settings.json`. They're only reported. `docs/project/*` is never touched, and `docs/ai/MINIONS.md` only gets its version line updated.
- **Missing kit files aren't added back.** If the project's "Local customizations" in `MINIONS.md` mentions a missing file, it counts as removed on purpose. Otherwise it's listed as new in the kit, for you to copy if you want it. Two exceptions, because something depends on them: new files of an add-on the project already uses, and `docs/ai/LEAD.md`, which the kit's `CLAUDE.md` imports.
- **Upgrading from v0.5 or older:** the lead-engineer section moved out of `CLAUDE.md` into `docs/ai/LEAD.md`. An untouched `CLAUDE.md` is replaced with the new two-import version. An edited one is listed under "Needs you": replace its lead-engineer section with `@docs/ai/LEAD.md`.
- Review the result with `git diff` and run the project's checks before committing.

## Requirements
- [Claude Code](https://code.claude.com/docs). Agents and skills use its native `.claude/agents` and `.claude/skills` formats.
- Optional: [Codex](https://learn.chatgpt.com/docs/agent-configuration/agents-md) for independent review. It reads `AGENTS.md` natively.
- macOS or Linux shell for `install.sh`.

## License
[MIT](LICENSE). Use it, fork it, adapt it.
