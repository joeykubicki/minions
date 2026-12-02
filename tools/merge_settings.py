#!/usr/bin/env python3
"""Merge an add-on's settings.json fragment (hooks and permission rules) into a project's
.claude/settings.json. Additive and idempotent: nothing is removed or duplicated.

    python3 tools/merge_settings.py <fragment.json> <project>/.claude/settings.json
"""
import json
import os
import sys


def merge(fragment_path, settings_path, dry_run=False):
    """Merge and return the lines describing what changed (or would change)."""
    with open(fragment_path) as f:
        fragment = json.load(f)
    settings = {}
    if os.path.exists(settings_path):
        try:
            with open(settings_path) as f:
                settings = json.load(f)
        except ValueError:
            return ["could not parse .claude/settings.json; add these settings by hand:",
                    json.dumps(fragment, indent=2)]
    out = []
    for event, groups in fragment.get("hooks", {}).items():
        current = settings.setdefault("hooks", {}).setdefault(event, [])
        have = {h.get("command") for g in current for h in g.get("hooks", [])}
        for group in groups:
            if all(h.get("command") in have for h in group.get("hooks", [])):
                continue
            current.append(group)
            out.append(f"merged: {event} hook into .claude/settings.json")
    for kind, rules in fragment.get("permissions", {}).items():
        current = settings.setdefault("permissions", {}).setdefault(kind, [])
        for rule in rules:
            if rule in current:
                continue
            current.append(rule)
            out.append(f"merged: {kind} rule {rule} into .claude/settings.json")
    if out and not dry_run:
        os.makedirs(os.path.dirname(settings_path), exist_ok=True)
        with open(settings_path, "w") as f:
            json.dump(settings, f, indent=2)
            f.write("\n")
    return out


if __name__ == "__main__":
    lines = merge(sys.argv[1], sys.argv[2])
    for line in lines or ["skip (exists): settings already in .claude/settings.json"]:
        print("  " + line)
