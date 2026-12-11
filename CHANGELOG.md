# Changelog

## 0.11.1 — 2026-12-12
From Expedition and aaf-portal: every approved deploy or database push prompted twice, once in chat and again in the CLI. `/project-setup` had suggested `permissions.ask` rules for them, and an ask rule beats any allow rule, so clicking "always allow" never stopped the second prompt.

**Changed (core)**
- **`/project-setup`:** doesn't suggest `permissions.ask` rules for actions the project's instructions already make Claude confirm in chat, and says why.

## 0.11.0 — 2026-12-10
Fix the rule, not the scenario, and re-reviews that check fixes. From a study of aaf-portal's 20 Codex reviews. About 27 of 37 later-round findings were the same rule broken on another path: Claude fixed the exact scenario Codex described, and the next round found the next path. In TASK-001, five findings came back 3–4 rounds in a row (account linking went F4 → R2-01 → R3-02 → R4 F2), and the fix commit was 1,207 lines. About 3 raised a finding the human had deferred. Only 2 of the 20 runs ended in a pass. Claude's own reviewers aren't the gap: in TASK-001 they ran first and passed, and Codex round 1 still found two real P1s, so round 1 stays at `high`.

**Changed (core)**
- **`REVIEW_PROTOCOL.md`:** one finding per broken rule, listing every path that breaks it, with a new `Rule broken` field. A new "Re-review of fixes" section: recorded decisions are final, each fixed finding is checked on every path, only P0/P1 outside the fixes, and a status for each earlier finding (RESOLVED, NOT RESOLVED, REGRESSED, DECIDED).
- **`LEAD.md` → "Responding to review findings":** fix the rule, not the scenario. Name the rule, find every path that can break it, enforce it in one place, and test the rule. Record every decision in the task record, because re-reviews treat them as final. A fix of a fix is redone at the level of the rule.
- **`code-reviewer`** uses the rule-level format and follows "Re-review of fixes" when asked to re-review.
- **`ROUTING.md`:** Tier 3 work built in slices gets its independent code review per slice, not once at the end (TASK-001 was 12,000 lines in one review). `/feature-delivery` says the same. Codex effort: re-reviews of fixes run at `medium`, or `high` for Tier 3.

**Changed (`codex-review`)**
- **`--verify <earlier review>`:** a re-review of the fixes with a new fixed prompt, `verify-review.md`. It defaults to `medium` effort. The earlier review goes to Codex as context and is left out of the diff. The "Next round" command now includes `--verify`.
- The round-1 prompt asks for one finding per broken rule, with every path that breaks it.
- `/codex-review`: decisions are recorded before the re-review, and later rounds always use `--verify`.

**Changed (`effort-guard`)**
- Shows `Codex re-review of fixes → medium` for `--verify` runs.

## 0.10.0 — 2026-12-10
Effort levels, and Codex review loops that end. From aaf-portal, TASK-001: a Codex review ran four rounds. Rounds 2–4 each reviewed `668d3b8` to the working tree, so every round re-reviewed all the uncommitted fixes so far and found new P2s. Claude accepted and fixed every one of them, some with new triggers, columns and RPCs. The user also saw Opus over-engineer small fixes at high effort.

**Added (core)**
- **`effort:` on every agent.** `high` for review, planning and diagnosis (`code-reviewer`, `security-engineer`, `system-architect`, `debugger`, and the library's `ai-engineer`, `database-engineer`, `devops-engineer`, `performance-engineer`). `medium` for building, tests, docs and research (`qa-engineer`, `research-engineer`, and the library's `backend-engineer`, `frontend-engineer`, `documentation-engineer`, `product-designer`, `product-manager`). Each overrides the session's level for that agent.
- **`ROUTING.md` → "Effort".** Effort by tier for subagents and Codex. Tier 3 raises every agent to `high`, and Codex round 1 to `xhigh`. Low is never used. `xhigh` and `max` need the human's approval every time. The lead session's own effort stays the human's choice.
- **`LEAD.md` → "Responding to review findings".** Fix with the smallest change that works. A P2 is a decision, not an order. The human decides first on a schema change, migration, new API or new dependency. A finding about your own fix means the fix was wrong: redo it from the original finding or revert it, don't patch on top. After two failed attempts at the same fix, stop and use `debugger` or ask the human.

**Added (`effort-guard` add-on)**
- A `PreToolUse` hook that shows each subagent's and each Codex review's effort in the terminal (`⚙ Effort: code-reviewer → high (its definition)`). It asks permission for `xhigh`, `max` or `low`. Add it with `--add effort-guard`.

**Changed (`codex-review`)**
- **Later rounds review only the fixes.** A working-tree review saves what it saw as a local ref, `refs/codex-review/<run>`, using a temporary index, so the index, `HEAD` and branches are untouched. It prints the next round's command, `code <that ref>`. The snapshot, the diff and the next round's starting point now come from that one commit. Refs are pruned after 30 days.
- **`--effort medium|high|xhigh`.** `low` is refused. `/codex-review` uses `high`, and `xhigh` only for round 1 of a Tier 3 review, with approval.
- **`/codex-review` closes the loop.** A new finding in a later round that isn't about the fixes is deferred and listed for the human. Claude can no longer "start a new review" to keep going. A finding about a fix means redo it, not patch it.

## 0.9.1 — 2026-12-06
**Changed (`codex-review`)**
- **The secret tripwire names the files.** It lists the files each value was found in, never the value, so you can tell a pasted key from a harmless ID. It used to give only the key names.
- **`.claude/codex-review/not-secret`:** env keys whose values aren't secrets (IDs, user agents, URLs), one per line. The tripwire skips them. Only the human adds names to it. Env files stay unreadable to Codex either way. From api-lab's first review on 0.9.0: the tripwire stopped it because a user agent and a GCP project ID from `.env.local` appear in committed notes.

## 0.9.0 — 2026-12-06
Codex reviews no longer have access to secrets, and one table sets review requirements. Asked for by Study Buddy (its Codex design review, MK-03 and MK-03a), and made a hard rule by the user: Codex must never be able to read `.env` files, in any project.

**Changed (`codex-review`)**
- **Codex reviews a snapshot, not the project.** `review.sh` copies the reviewed files into a temporary folder and runs Codex there:
  - `code/`: tracked and untracked files, with no ignored files, no `.git`, and no `.env`, `.env.*` or `*.env` files (`.env.example` included). This holds even for an env file committed to git.
  - `review/changes.diff`: the change, for a code review.
  - `review/context/`: the `--context` files.

  The prompts read the diff file instead of running `git diff`, and they now ask Codex to read `CLAUDE.md` as well as `AGENTS.md` (from aaf-portal, whose shared facts are in `CLAUDE.md`). Links in the review are rewritten from the snapshot to project paths.
- **Codex's sandbox blocks reading env files anywhere on disk.** `review.sh` drops `--sandbox read-only` for a Codex permissions profile that extends `:read-only` and denies `/**/.env`, `/**/.env.*`, `/**/*.env`, the project's checkout, its git data and its other worktrees. Commands also inherit only core environment variables. Before this, Codex's commands could read any file on the machine and inherited Claude Code's token. Tested with codex-cli 0.173.0:
  - `cat`, `grep -r`, Python and a symlink were blocked; `.env.example` and normal files stayed readable.
  - A real review of a synthetic project with an ignored `.env.local`, a committed `.env.production`, an ignored notes file, a secret in git history and a sibling worktree had none of them in its inputs, its log or the review.

  Known gap, in the README: a hard link to an env file under another name, made beforehand.
- **Secret tripwire.** The script compares the snapshot, and then Codex's output, against the values in the project's env files, without printing them. Public browser values and short values are skipped. On a match it sends nothing to Codex, or deletes the log and writes no review, and exits 4 with the key names. `/codex-review` stops and tells the human to rotate them.
- **Session logs are deleted after 14 days**, by `review.sh` on every run and by a new `SessionStart` hook (`review.sh prune`). Reviews are kept.
- **`--print-prompt`** prints a prompt for a reviewer working in the repo itself, as before. A prompt customized before this version, without the new `{{LAYOUT}}` line, gets the snapshot description added at the top.
- README: how the protection works and was tested, and how to trust the reviewer you install (Study Buddy's MK-01 procedure).

**Changed (core)**
- **`ROUTING.md` is the only place that sets review requirements.** Its tier table has a new "Reviews required" column. Tier 1 needs `code-reviewer`. Tier 2 adds `qa-engineer`. Tier 3 adds `security-engineer` and an independent review. `/feature-delivery`, `/bug-fix`, `/review-change`, `LEAD.md` and `/codex-review` point to that table instead of keeping their own lists. Before this, they disagreed: `/bug-fix` skipped Tier 2. From Study Buddy (MK-04).
- **One line names the manual fallback.** It's in `ROUTING.md`'s new "Independent review" section. Projects without `CODEX_HANDOFF.md` change that line, and nothing else points to the file. `/project-setup` checks that the file it names exists. From Study Buddy (MK-04).
- **`ROUTING.md` has a "This project" section** for routing rules that differ from the kit's, e.g. a stricter plan-first rule. From Expedition, where `/project-setup` had to invent one.
- **`MINIONS.md` has a "Setup decisions" section, and `/project-setup` reads it first.** Decisions made in another session, for example from the kit's own repo before the install, are applied instead of being decided again. Expedition's setup undid two decisions made that way (ADRs and task records), because the session that ran `/project-setup` couldn't see them. For projects installed earlier, `/project-setup` adds the section.
- **A project's own `AGENTS.md`:** the installer no longer says "fill in AGENTS.md" when it kept the project's file. It says the kit's sections still need adding, and `/project-setup` offers to add them. For the file Next.js generates, they go below its marked block, which `next dev` rewrites. From aaf-portal.

**Upgrade notes**
- `--upgrade` brings the new files and merges the hook. If you edited `review.sh` or the prompts, check the merge, and make sure the prompts still have the `{{LAYOUT}}` line.
- After upgrading, run one small review and check that it says "read-only on a snapshot" in its header.
- `ROUTING.md`: if you added your own routing section, the merge leaves it next to the new, empty "This project" section. Move your rules into "This project". If you edited a skill's review step, `--upgrade` lists it under "Needs you": keep your rule, and point the rest at `ROUTING.md`.
- `MINIONS.md` keeps its content on upgrade, so run `/project-setup` or copy the "Setup decisions" section from `template/docs/ai/MINIONS.md` by hand.

## 0.8.1 — 2026-12-06
**Fixed**
- **`.claude/settings.json` now blocks `.env` files in subfolders too**, e.g. `server/supabase/.env`. The rules were `Read(./.env)` and so on, which only covered the project root. They're now `Read(**/.env)` etc., with the same list of file names, so `.env.example` can still be read. A broader `Read(**/.env.*)` was tried and dropped: it also blocks `.env.example`, and an allow rule can't override a deny. Tested headlessly on a project with root and nested `.env`, `.env.local`, `.env.production` and `.env.example`. Found in a throwaway install of Expedition, whose secrets are in `server/supabase/.env`.
- Already installed projects: `--upgrade` replaces an untouched `settings.json`. One you edited, or one with add-on settings merged in, is listed under "Needs you": put `**/` in front of each `.env` rule by hand.

## 0.8.0 — 2026-12-04
**Added**
- **`migration` add-on** (`./install.sh <project> --add migration database-engineer`). A process for migrations that could hurt production: schema changes on live data, backfills, and moves to another database provider. Motivated by planned Supabase → Neon moves for Card Tracker, Study Buddy, Expedition and AAF community. A read-only inventory of those four found the risk was outside the database: Supabase Auth with row-level security tied to `auth.uid()`, Edge Functions called by a second app, storage, `pg_cron` + `pg_net`, a Stripe webhook, and App Store clients.
  - `/migration` works through 8 steps:
    1. Classify the change.
    2. Take stock of code, the database, and dashboard-only settings, walked through with the human.
    3. Plan phases with `database-engineer`, with human approval, and an independent review for Tier 3.
    4. Rehearse every phase forward and back on synthetic data.
    5. Build each phase as its own reviewed change.
    6. Write a runbook the human runs.
    7. Check the output the human pastes back.
    8. Close out after a fallback period.

    Claude never runs anything against production.
  - `record-template.md`: the migration record (inventory, phases, point of no return, rehearsal, runbook, log).
  - `playbooks/supabase-to-neon.md`: one checklist section per thing Supabase provides (database, data move, auth, row-level security, client code, Edge Functions, storage, cron, `pg_net`, Realtime, and cutover). Facts were checked against Neon's docs on 2026-12-04, with links, and the skill has `research-engineer` re-check the ones a plan relies on. Notable findings: password users can't be moved to Neon's auth, `pg_net` isn't available, and logical replication doesn't copy sequence values.

**Changed**
- **`database-engineer`** is rewritten in the Contract / Method / Output format. It plans migrations as expand/contract phases that can each ship and roll back on their own, marks the point of no return, lists every consumer including app versions already shipped, and writes verification queries. It still can't edit anything, and it asks for the facts it can't see (data sizes, acceptable downtime) instead of guessing.

## 0.7.0 — 2026-12-04
**Added**
- **`security-audit` add-on** (`./install.sh <project> --add security-audit`). A security audit at milestones (after a big feature, a new integration or dependency, or a new add-on), alongside `security-engineer`'s review of each risky change.
  - `/security-audit` covers everything since the last audit, so it catches problems that come from several changes together. `since <rev>`, a path, or `baseline` change the scope. The first run is a baseline of the whole codebase, which starts from a threat model the user corrects.
  - It also checks the config that changes when integrations and add-ons arrive: dependencies, `.mcp.json`, `.claude/settings.json` hooks and allow rules, agent files, and CI workflows.
  - The lead suggests an audit and waits for the user to agree. It never starts one on its own.
  - It reuses the core `security-engineer`, one per area and up to four in parallel. No new agent, and the agent stays without a shell: the lead runs `git` and the project's own scanners, and passes the output on. The audit never installs a scanner.
  - Two records: `docs/ai/SECURITY.md` (committed: threat model, approved scanners, audit log) and `docs/ai/security-local/open-findings.md` (gitignored: everything not fixed, accepted risks included). A committed list of open findings would tell anyone reading a public repo where the holes are. The skill checks that the local file is ignored before writing to it.
  - The skill creates `SECURITY.md` on the first run instead of installing it, so `--upgrade` never tries to merge kit changes into a project's own record.

## 0.6.0 — 2026-12-03
Installing into a repo that already has its own `CLAUDE.md`. Both existing codebases so far needed this: api-lab, which was merged by hand, and Expedition (an iOS app), which is next.

**Changed**
- **The lead-engineer instructions moved from `CLAUDE.md` to `docs/ai/LEAD.md`.** The kit's `CLAUDE.md` is now two imports, `@AGENTS.md` and `@docs/ai/LEAD.md`, plus room for your own notes. A project with its own `CLAUDE.md` connects the kit with one line instead of a pasted section, and `--upgrade` keeps `LEAD.md` current, since it never merges `CLAUDE.md`. Tested before the change: both imports load in the main session and in custom subagents, whether the import is on line 1 or at the end of a long `CLAUDE.md`.
- **`LEAD.md` says the project's own process wins** where it overlaps with the kit's (review, routing, task records, commits), and Claude points out the overlap. This is the rule api-lab worked out by hand.
- **`/project-setup` reads an existing `CLAUDE.md` first.** It offers to add the imports, replaces a pasted copy of the old lead section, works out who an existing `AGENTS.md` is for, and lists conflicts between the project's rules and the kit's. It fills `AGENTS.md` and `docs/project/*` only with what's missing and links to `CLAUDE.md` for the rest, so each fact has one copy.
- **The installer's message for an existing `CLAUDE.md`** gives the exact import lines to add, instead of asking you to merge a section by hand.

**Added**
- **`install.sh <project> --only <path>...`** installs only the template files or folders you name, e.g. `.claude/agents docs/ai/LEAD.md docs/ai/ROUTING.md docs/ai/REVIEW_PROTOCOL.md` for a project with its own process. `docs/ai/MINIONS.md` is always installed, and the files left out are logged in its "Local customizations", so `--upgrade` counts them as removed on purpose. api-lab needed 13 files removed by hand.
- **`--upgrade` from v0.5 or older** adds `docs/ai/LEAD.md`. An untouched `CLAUDE.md` is replaced with the new version. An edited one is listed under "Needs you", with what to change: replace its own copy of the lead section with the import, or add the import if it's missing. Tested by upgrading four projects installed from v0.5.0: an untouched `CLAUDE.md`, an edited copy of the kit's, a project's own, and one whose `MINIONS.md` says it doesn't use `LEAD.md`. Each was handled correctly, and a second `--upgrade` changed nothing.

**Docs**
- README: "Installing into a repo that already has a CLAUDE.md", including that imports need approval when Claude starts in a subfolder of the project. DESIGN.md: how imports load, and why the lead instructions are a separate file.

## 0.5.0 — 2026-12-02
**Added**
- **`install.sh <project> --upgrade [--dry-run]`** brings a project's kit files up to the current kit version without losing local edits. It reads the kit's git history, so it needs no record of what was installed and works on projects installed before this version. Per file:
  - already current: nothing changes
  - an untouched older version: replaced
  - edited here: three-way merged with the kit's change since the version it started from, or listed for a manual merge if the changes overlap
  - `CLAUDE.md`, `AGENTS.md` and `.claude/settings.json` are never merged automatically, and `docs/project/*` is never touched
  - missing kit files aren't added back. They count as removed on purpose if `MINIONS.md`'s "Local customizations" mentions them; otherwise they're listed as new in the kit
  - add-ons in use get their new files and settings
  - `MINIONS.md` records the new version and the date of the upgrade
  Tested on a project installed from v0.3.1 and customized, on an add-on upgrade, and as a dry run on api-lab, where it recognized all 9 files that project removed on purpose. Asked for after two manual upgrades of api-lab.

**Changed**
- The settings merge that `install.sh --add` ran inline moved to `tools/merge_settings.py`, shared with `--upgrade`.
- The template `CLAUDE.md` explains what the "Local customizations" log is now for: it explains your edits, and it tells the upgrade which kit files you removed on purpose.

## 0.4.0 — 2026-12-02
**Added**
- **`codex-review` add-on** (`./install.sh <project> --add codex-review`). It runs Codex as the independent reviewer from Claude's session, replacing the copy-paste handoff for people who have Codex. Motivated by api-lab, where Codex requested changes on 16 of 34 first-round code reviews, each of them a manual round-trip.
  - `/codex-review code <base> [<target>]` and `/codex-review design <doc>`. Claude shows Codex's findings verbatim, responds to each one, sends any rejected P0/P1 to the human, and stops after two rounds.
  - `.claude/codex-review/review.sh` runs `codex exec` with a fixed prompt. Claude passes only revisions and paths. `--print-prompt` gives the prompt for use with any other reviewer.
  - Codex reviewed the add-on itself before release, and its three findings were fixed. (1) The read-only sandbox only covers shell commands, so MCP servers, plugins and account apps could still write. The script now ignores the user's Codex config and turns those off; tested that shell writes and `apply_patch` fail and only built-in tools remain. (2) A verdict quoted mid-sentence could be read as a pass, so the verdict must now be the exact last line. (3) Two runs started in the same second shared files, so each run now gets its own folder. A second round found three more, also fixed: system-wide or company-managed Codex config can still add MCP servers, so the script now refuses to run when it does; the verdict line must be plain text, so a quoted or bold verdict no longer counts; and a login stored in the OS keyring is kept. The round-2 fixes were tested but not re-reviewed by Codex, because the add-on allows two rounds at most.
  - The first real use, in api-lab, found four more, all fixed. (1) A change that edits the reviewer's own files is reviewed by the edited versions, so the review now carries a "Not fully independent" warning. (2) Without a `~/.codex/config.toml`, the script exited silently before running Codex. (3) Reviewing an older commit read surrounding code from disk, so Codex is now told to read the target commit's files. (4) A repeated `--out` path overwrote the earlier review, so existing files and symlinks are now refused. Its second round tightened three of those fixes: a "not fully independent" review can't meet the gate, pinned reviews always read the target's files, and the review is published create-only.
- `install.sh` merges an add-on's permission rules (`allow`, `ask`, `deny`) into `.claude/settings.json`, as well as its hooks, without duplicating them.

**Changed**
- Independent reviews still stop after two rounds, but a P0 or P1 fix that round 2 found incomplete now gets a third round, limited to that fix (`/codex-review` and `CODEX_HANDOFF.md`). Evidence: in api-lab, 4 of 16 second-round code reviews still asked for changes. One was a Blocker, and under the old cap its final fix shipped without another review.
- `/review-change`, `/feature-delivery`, `CLAUDE.md` and `CODEX_HANDOFF.md` use `/codex-review` for the Tier 3 independent review when it's installed. Otherwise they fall back to the manual handoff, as before.

## 0.3.1 — 2026-12-02
Fixes found while planning the install into an existing project (api-lab) that already has its own Claude and Codex workflow.

**Fixed**
- `.claude/settings.json` no longer blocks reading `.env.example`. The old `Read(./.env.*)` rule also matched it, though it holds variable names only, is usually committed, and is where `/project-setup` finds env var names. The deny list now names the files that hold secrets: `.env`, `.env.local`, `.env.*.local`, `.env.development`, `.env.test`, `.env.staging`, `.env.production`. Add any other env file a project uses.
- `install.sh` no longer tells you to import an existing `AGENTS.md` into `CLAUDE.md` without checking it first. Some projects write `AGENTS.md` for Codex alone. In api-lab it tells Codex it is "a reviewer here, not an author", which Claude would then follow too. The installer now asks you to check, and if `AGENTS.md` was kept and is already imported, it says so.
- The README and installer no longer tell you to check `/agents`. Recent Claude Code versions removed that wizard, so they say to ask Claude which subagents it can use instead.

**Changed**
- `CLAUDE.md` tells the lead to send reviews to `code-reviewer` or `security-engineer`, never to Claude Code's built-in `fork` or general-purpose agents. A fork starts with the lead's conversation, so it isn't fresh eyes, and general-purpose agents can edit files.

## 0.3.0 — 2026-11-18
**Added**
- **`usage-tracking` add-on** (`./install.sh <project> --add usage-tracking`). It measures the Claude Code work that went into a project: tokens first, then active time and an API-equivalent cost estimate.
  - `.claude/usage/usage.py` (Python 3, standard library only) reads the project's local transcripts, subagents included. It counts each API request once and appends the usage to a gitignored ledger, so numbers survive Claude Code's 30-day transcript cleanup.
  - A `SessionEnd` hook keeps the ledger current.
  - `/usage-report` writes a committed `docs/ai/USAGE.md` with totals and breakdowns by model, agent, day, and session.
  - Tested against real project histories: the cost estimate came within 0.3% of Claude Code's own per-session cost records.
- **Add-ons in the library** (`library/addons/<name>/`): a `files/` tree plus an optional `settings.json` hooks fragment. `install.sh --add` and `--list` handle add-ons as well as agents, and merge an add-on's hooks into the project's `.claude/settings.json` without duplicating them on a re-run.

**Changed**
- `docs/ai/MINIONS.md`: "Library agents added" is now "Library additions", covering both agents and add-ons. `/project-setup` mentions add-ons when it recommends library agents.

## 0.2.0 — 2026-11-17
First structured revision of the initial framework.

**Fixed**
- Agents and skills now install to `.claude/` (the extracted copy had `claude/` with no dot, so Claude Code found none of them).
- Subagents load `CLAUDE.md`, so they were reading the "you are the lead" instructions. That section now tells subagents to skip it.
- Removed the "Read AGENTS.md" boilerplate from every agent, since subagents already load it.

**Changed**
- Split the 15 agents into 6 **core** (installed by default: code-reviewer, qa-engineer, debugger, research-engineer, system-architect, security-engineer) and 9 **library** agents (opt-in via `install.sh --add`).
- Rewrote agent descriptions as "what + when" triggers, and the bodies as Contract / Method / Output.
- Rewrote skills as numbered steps with `$ARGUMENTS` and argument hints.
- `AGENTS.md` now has a "Project at a glance" block for commands, the most-used facts in any session.
- The Codex handoff is explicitly optional and tool-agnostic. The review protocol has a concrete finding template.

**Added**
- `/project-setup` skill: fills project docs from code (existing repo) or an interview (greenfield), and recommends library agents.
- `install.sh`: a no-overwrite installer that records the kit version.
- `.claude/settings.json`: deny reading `.env` files, ask before `git push`.
- `docs/ai/MINIONS.md` per project: kit version, added agents, local customizations, and a feedback log.
- Per-project tailoring rule in `CLAUDE.md`: Claude may propose project-specific changes to kit agents and skills, with a stated reason and your approval, and logs them in `MINIONS.md`.
- MIT `LICENSE`.
- Repo docs: README, DESIGN (rationale, loading behavior, style guide), ROADMAP (v1 criteria), this changelog.

## 0.1.0 — 2026-11-17
Initial framework generated with ChatGPT (`ai-coding-team-starter.zip`): 15 agents, 3 skills, routing tiers, review protocol, Codex handoff, project doc templates.
