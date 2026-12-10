# effort-guard

Shows the effort level of every subagent launch and Codex review in your terminal, and asks you before anything runs at `xhigh` or `max`. The kit's effort rules are in `docs/ai/ROUTING.md` ("Effort"). This add-on makes them visible and enforces the approval step.

```bash
./install.sh ~/code/my-project --add effort-guard
```

| Installed file | What it does |
| --- | --- |
| `.claude/effort-guard/effort_guard.py` | A `PreToolUse` hook. Python 3.8+, standard library only. |
| `PreToolUse` hook in `.claude/settings.json` | Runs it before every `Agent` call and every `Bash` command. It ignores any Bash command that isn't a Codex review. |

The installer merges the hook into your existing `.claude/settings.json` and leaves everything else in that file alone.

## What you see
- `⚙ Effort: code-reviewer → high (its definition)`: the level, and where it came from. That's the agent's `effort:` frontmatter, an override for this task, an environment variable, or your session's level.
- `⚙ Effort: Codex code review → high (default)`: from `review.sh`'s `--effort`, `CODEX_REVIEW_EFFORT`, or the default.
- **A permission prompt** for `xhigh` or `max`, and for `low`, which the kit never uses. If you decline, Claude should run it again at `high`.

## Limits
- **Your own session's effort isn't covered.** You set it with `/effort`, and no hook sees it. A subagent with no `effort:` of its own runs at your session's level, and the hook says so.
- It reads effort from the agent's definition in `.claude/agents/` or `~/.claude/agents/`. A plugin's agents show as running at your session's level, even if they set their own.
- Without `python3` the hook can't run. Claude Code reports a hook error and carries on, with no messages and no approval prompts.
- Claude Code's own checks still come first. If they deny a call, no prompt appears.
