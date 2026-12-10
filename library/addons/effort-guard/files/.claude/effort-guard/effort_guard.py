#!/usr/bin/env python3
"""PreToolUse hook (minions kit, effort-guard add-on).

Shows the effort level of every subagent launch and Codex review in the terminal, and asks the
human before anything runs at xhigh or max, or at low, which the kit never uses. It never blocks
on its own: anything it doesn't recognize passes through silently. Python 3.8+, standard library only.
"""
import json
import os
import re
import sys
from pathlib import Path

NEEDS_APPROVAL = {"xhigh", "max"}
NEVER = {"low", "minimal"}


def frontmatter_effort(agent):
    """The `effort:` value in the agent's definition, project first, then user-level."""
    roots = [os.environ.get("CLAUDE_PROJECT_DIR", "."), str(Path.home())]
    for root in roots:
        path = Path(root) / ".claude" / "agents" / f"{agent}.md"
        try:
            lines = path.read_text(encoding="utf-8").splitlines()
        except OSError:
            continue
        if not lines or lines[0].strip() != "---":
            return None
        for line in lines[1:]:
            if line.strip() == "---":
                break
            if line.startswith("effort:"):
                return line.split(":", 1)[1].strip().strip("'\"") or None
        return None
    return None


def agent_effort(tool_input):
    """(level, where it comes from), following Claude Code's documented order."""
    agent = tool_input.get("subagent_type") or "general-purpose"
    if os.environ.get("CLAUDE_CODE_EFFORT_LEVEL"):
        return agent, os.environ["CLAUDE_CODE_EFFORT_LEVEL"], "CLAUDE_CODE_EFFORT_LEVEL"
    if agent == "fork":
        return agent, None, "your session's level"
    if tool_input.get("effort"):
        return agent, tool_input["effort"], "set for this task"
    level = frontmatter_effort(agent)
    if level:
        return agent, level, "its definition"
    if os.environ.get("CLAUDE_CODE_SUBAGENT_EFFORT"):
        return agent, os.environ["CLAUDE_CODE_SUBAGENT_EFFORT"], "CLAUDE_CODE_SUBAGENT_EFFORT"
    return agent, None, "your session's level"


def codex_effort(command):
    """The effort a review.sh call will use, or None if the command isn't a review."""
    m = re.search(r"codex-review/review\.sh\s+(code|design)\b", command)
    if not m:
        return None
    verify = re.search(r"--verify\b", command) is not None
    kind = "re-review of fixes" if verify else f"{m.group(1)} review"
    flag = re.search(r"--effort[= ]+['\"]?([A-Za-z]+)", command)
    env = re.search(r"\bCODEX_REVIEW_EFFORT=['\"]?([A-Za-z]+)", command)
    if flag:
        return kind, flag.group(1), "--effort"
    if env:
        return kind, env.group(1), "CODEX_REVIEW_EFFORT"
    if os.environ.get("CODEX_REVIEW_EFFORT"):
        return kind, os.environ["CODEX_REVIEW_EFFORT"], "CODEX_REVIEW_EFFORT"
    return kind, "medium" if verify else "high", "default"


def respond(message, level, what):
    out = {"systemMessage": message}
    if level in NEEDS_APPROVAL or level in NEVER:
        why = (
            "The kit needs your approval for xhigh or max."
            if level in NEEDS_APPROVAL
            else "The kit never uses low effort."
        )
        out["hookSpecificOutput"] = {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": f"{what} at {level} effort. {why}",
        }
    print(json.dumps(out))


def main():
    try:
        event = json.load(sys.stdin)
    except ValueError:
        return
    tool = event.get("tool_name")
    tool_input = event.get("tool_input") or {}
    if tool in ("Agent", "Task"):
        agent, level, source = agent_effort(tool_input)
        shown = f"{level} ({source})" if level else source
        respond(f"⚙ Effort: {agent} → {shown}", (level or "").lower(), f"Subagent {agent}")
    elif tool == "Bash":
        found = codex_effort(str(tool_input.get("command", "")))
        if found:
            kind, level, source = found
            respond(f"⚙ Effort: Codex {kind} → {level} ({source})", level.lower(), f"Codex {kind}")


if __name__ == "__main__":
    try:
        main()
    except Exception:  # a broken hook must never block work
        pass
