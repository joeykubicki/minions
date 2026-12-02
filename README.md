# minions

A living kit of Claude Code **agents, skills, and working agreements** that you drop into a new project, so every project starts with the same AI engineering team and process. Each project you use it on should make the kit a little better.

- **Lead:** Claude Code in your main session plans, implements, and integrates.
- **Specialists:** a small set of subagents for the jobs where a separate context window actually helps: review, testing, debugging, research, architecture, and security.
- **Optional second opinion:** Codex (or any other tool or human) as an independent reviewer for high-risk changes.
- **You:** own scope, tradeoffs, and anything irreversible.

> Status: **v0.3, pre-proof-of-concept.** See [ROADMAP.md](ROADMAP.md) for what "v1" means.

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

Check that it worked: ask Claude "Which subagents can you use?" It should name the core agents. Typing `/` should show the skills. (Recent Claude Code versions removed the `/agents` wizard.)

## What gets installed

```
your-project/
├── AGENTS.md                 # shared rules + project commands (Claude and Codex both read this)
├── CLAUDE.md                 # imports AGENTS.md, plus lead-engineer behavior for Claude
├── .claude/
│   ├── settings.json         # blocks reading .env secrets (not .env.example), asks before git push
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
If you have Codex, the `codex-review` add-on lets Claude run the independent review itself instead of you copying prompts between tools. `/codex-review` runs Codex in a read-only sandbox with a fixed prompt, so Claude can't steer the reviewer. You see Codex's findings verbatim, and Claude has to respond to each one. Without the add-on, the kit uses the manual handoff in `docs/ai/CODEX_HANDOFF.md`. See [its README](library/addons/codex-review/README.md).

## Measuring AI usage (optional)
The `usage-tracking` add-on records how many tokens and how much active time went into building a project, so you can show how efficiently it was built. `/usage-report` writes a committed summary to `docs/ai/USAGE.md`: tokens, active time, an API-equivalent cost estimate, and breakdowns by model, agent, day, and session. The detailed ledger stays local. It works entirely from Claude Code's local transcripts. See [its README](library/addons/usage-tracking/README.md).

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

## Upgrading a project
`--upgrade` brings a project's kit files up to the kit's current version without losing your edits. It reads the kit's git history, so the kit must be a git clone. For each kit file in the project:

| The project's copy… | What happens |
| --- | --- |
| matches the kit's current version | nothing |
| matches an older kit version (never edited) | replaced with the current version |
| was edited, and the kit changed other lines | merged: your edits are kept, and the kit's change is added |
| was edited, and the kit changed the same lines | left alone and listed, with the command that shows the kit's change |

- **Never merged automatically:** `CLAUDE.md`, `AGENTS.md` and `.claude/settings.json`. They're only reported. `docs/project/*` is never touched, and `docs/ai/MINIONS.md` only gets its version line updated.
- **Missing kit files aren't added back.** If the project's "Local customizations" in `MINIONS.md` mentions a missing file, it counts as removed on purpose. Otherwise it's listed as new in the kit, for you to copy if you want it. New files of an add-on the project already uses are added, since the add-on may need them.
- Review the result with `git diff` and run the project's checks before committing.

## Requirements
- [Claude Code](https://code.claude.com/docs). Agents and skills use its native `.claude/agents` and `.claude/skills` formats.
- Optional: [Codex](https://learn.chatgpt.com/docs/agent-configuration/agents-md) for independent review. It reads `AGENTS.md` natively.
- macOS or Linux shell for `install.sh`.

## License
[MIT](LICENSE). Use it, fork it, adapt it.
