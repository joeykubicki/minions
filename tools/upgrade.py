#!/usr/bin/env python3
"""Upgrade a project's minions kit files to the kit's current version (install.sh --upgrade).

Every version of every kit file is in the kit's git history, so each kit file in the
project can be classified without any record of what was installed:

  matches the kit's current version   up to date
  matches an older kit version         never edited here: replaced with the current version
  matches no kit version               customized here: three-way merged with the kit's change
                                       since the version it started from, if the changes don't
                                       overlap; otherwise left alone and reported

CLAUDE.md, AGENTS.md and .claude/settings.json are replaced only if they exactly match an older
kit version; once edited, they're reported, never merged automatically.
docs/project/* and docs/ai/MINIONS.md are the project's own (only MINIONS.md's version
line is updated). Kit files the project doesn't have are never added back, except new
files of an add-on the project already uses, and the files in ADD_IF_MISSING.

docs/ai/LEAD.md holds the lead-engineer instructions that were inline in CLAUDE.md before
v0.6.0. It's added to projects that lack it, and a CLAUDE.md that doesn't import it, or still
has its own copy of the old section, is reported.
"""
import argparse
import datetime
import difflib
import hashlib
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import merge_settings  # noqa: E402

SKIP = {"docs/ai/MINIONS.md"}
SKIP_PREFIXES = ("docs/project/",)
REPORT_ONLY = {"CLAUDE.md", "AGENTS.md", ".claude/settings.json"}
# Core files added when missing, unless MINIONS.md logs them as removed on purpose: the
# kit's CLAUDE.md imports them, so a replaced CLAUDE.md would otherwise point at nothing.
ADD_IF_MISSING = {"docs/ai/LEAD.md"}
LEAD = "docs/ai/LEAD.md"
OLD_LEAD_HEADING = re.compile(r"^# Claude Code: lead engineer\s*$", re.M)
LEAD_IMPORT = re.compile(r"^[ \t]*@docs/ai/LEAD\.md[ \t]*$", re.M)
SIMILAR = 0.5  # below this similarity to every kit version, a file is the project's own


def git(kit, *args):
    r = subprocess.run(["git", "-C", str(kit), *args], capture_output=True)
    if r.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)}: {r.stderr.decode().strip()}")
    return r.stdout


def blob_id(data):
    return hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest()


def similarity(a, b):
    return difflib.SequenceMatcher(None, a.decode("utf-8", "replace").splitlines(),
                                   b.decode("utf-8", "replace").splitlines(),
                                   autojunk=False).ratio()


class Kit:
    def __init__(self, path):
        self.path = path
        self.head = git(path, "rev-parse", "HEAD").decode().strip()
        self.version = git(path, "show", "HEAD:VERSION").decode().strip()
        self._history = {}

    def files(self):
        out = git(self.path, "ls-tree", "-r", "--name-only", "HEAD", "--", "template", "library")
        return out.decode().splitlines()

    def mode(self, kit_path):
        return git(self.path, "ls-tree", "HEAD", "--", kit_path).decode().split()[0]

    def history(self, kit_path):
        """[(commit, blob, content)], newest first, one entry per distinct content."""
        if kit_path not in self._history:
            seen, versions = set(), []
            for commit in git(self.path, "log", "--format=%H", "HEAD", "--", kit_path).decode().split():
                try:
                    data = git(self.path, "show", f"{commit}:{kit_path}")
                except RuntimeError:
                    continue  # deleted in that commit
                b = blob_id(data)
                if b not in seen:
                    seen.add(b)
                    versions.append((commit, b, data))
            self._history[kit_path] = versions
        return self._history[kit_path]

    def first_commit_of_version(self, version):
        """Oldest commit whose VERSION file says `version`, or None."""
        for commit in reversed(git(self.path, "log", "--format=%H", "HEAD", "--", "VERSION").decode().split()):
            if git(self.path, "show", f"{commit}:VERSION").decode().strip() == version:
                return commit
        return None


def project_path(kit_path):
    """(project-relative path, add-on name or None), or None if the file isn't installed."""
    parts = kit_path.split("/")
    if parts[0] == "template":
        rel = "/".join(parts[1:])
        if rel in SKIP or rel.startswith(SKIP_PREFIXES):
            return None
        return rel, None
    if parts[:2] == ["library", "agents"] and kit_path.endswith(".md"):
        return ".claude/agents/" + parts[2], None
    if parts[:2] == ["library", "addons"] and len(parts) > 4 and parts[3] == "files":
        return "/".join(parts[4:]), parts[2]
    return None


def removed_on_purpose(rel, removals):
    """True if MINIONS.md's "Local customizations" text mentions this kit file."""
    stem = Path(rel).stem if Path(rel).name != "SKILL.md" else Path(rel).parent.name
    return bool(rel in removals or str(Path(rel).parent) + "/" in removals or re.search(
        r"(?<![\w-])" + re.escape(stem) + r"(?![\w-])", removals))


def lead_hint(text):
    """Why a project's own CLAUDE.md doesn't load docs/ai/LEAD.md properly, or None."""
    if OLD_LEAD_HEADING.search(text):
        return ("has its own copy of the kit's lead-engineer section, which moved to docs/ai/LEAD.md "
                "in v0.6.0. Replace that section with a line @docs/ai/LEAD.md, so it isn't loaded twice")
    if not LEAD_IMPORT.search(text):
        return ("doesn't import docs/ai/LEAD.md, the kit's lead-engineer instructions. Add a line "
                "@docs/ai/LEAD.md, or log under 'Local customizations' that you don't use it")
    return None


def merge3(ours, base, theirs):
    """Three-way merge. Returns the merged bytes, or None if the changes overlap."""
    with tempfile.TemporaryDirectory() as d:
        paths = []
        for name, data in (("ours", ours), ("base", base), ("theirs", theirs)):
            p = os.path.join(d, name)
            with open(p, "wb") as f:
                f.write(data)
            paths.append(p)
        r = subprocess.run(["git", "merge-file", "-p", *paths], capture_output=True)
        return r.stdout if r.returncode == 0 else None


def write(path, data, executable):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    if executable:
        path.chmod(path.stat().st_mode | 0o111)


def main():
    ap = argparse.ArgumentParser(description="Upgrade a project's minions kit files.")
    ap.add_argument("kit", type=Path)
    ap.add_argument("project", type=Path)
    ap.add_argument("--dry-run", action="store_true", help="show what would change, write nothing")
    args = ap.parse_args()
    kit, project, dry = Kit(args.kit.resolve()), args.project.resolve(), args.dry_run

    minions_md = project / "docs/ai/MINIONS.md"
    record = minions_md.read_text() if minions_md.exists() else ""
    # Removals count as deliberate only if "Local customizations" mentions them (comments aside).
    section = re.search(r"^## Local customizations\n(.*?)(?=^## |\Z)", record, re.M | re.S)
    removals = re.sub(r"<!--.*?-->", "", section.group(1), flags=re.S) if section else ""
    m = re.search(r"^- Kit version: *(\S+)", record, re.M)
    installed = m.group(1) if m else None
    since = kit.first_commit_of_version(installed) if installed else None

    print(f"Upgrading {project} from minions {installed or '(unknown version)'} to {kit.version}"
          + (" (dry run: nothing is written)" if dry else ""))
    if git(kit.path, "status", "--porcelain", "--", "template", "library", "VERSION").strip():
        print("  note: the kit has uncommitted changes; the upgrade uses its last commit only")

    kit_files = kit.files()
    addons_in_use = set()
    for kp in kit_files:
        mapped = project_path(kp)
        if mapped and mapped[1] and (project / mapped[0]).exists():
            addons_in_use.add(mapped[1])

    groups = {k: [] for k in ("replaced", "merged", "added", "manual", "new", "settings")}
    counts = {"current": 0, "customized": 0, "own": 0, "removed": 0}

    for kp in kit_files:
        mapped = project_path(kp)
        if not mapped:
            continue
        rel, addon = mapped
        dest = project / rel
        versions = kit.history(kp)
        cur_commit, cur_blob, cur_data = versions[0]
        executable = kit.mode(kp) == "100755"

        if not dest.exists():
            if addon in addons_in_use:
                groups["added"].append(rel)
                if not dry:
                    write(dest, cur_data, executable)
            elif addon is None and kp.startswith("template/"):
                if removed_on_purpose(rel, removals):
                    counts["removed"] += 1
                elif rel in ADD_IF_MISSING:
                    groups["added"].append(rel)
                    if not dry:
                        write(dest, cur_data, executable)
                else:
                    groups["new"].append(rel)
            continue

        data = dest.read_bytes()
        b = blob_id(data)
        if b == cur_blob:
            counts["current"] += 1
            continue
        if b in {v[1] for v in versions}:
            groups["replaced"].append(rel)
            if not dry:
                write(dest, cur_data, executable)
            continue

        base_commit, base_blob, base_data = max(versions, key=lambda v: similarity(data, v[2]))
        if similarity(data, base_data) < SIMILAR:
            # The project's own file, not an edited kit file. Mention it only if the kit's
            # copy changed since the installed version.
            counts["own"] += 1
            if rel in REPORT_ONLY and since:
                try:
                    old = blob_id(git(kit.path, "show", f"{since}:{kp}"))
                except RuntimeError:
                    old = None
                if old and old != cur_blob:
                    groups["manual"].append((rel, f"yours, and the kit's copy changed since {installed}: "
                                                  f"git -C {kit.path} diff {since[:7]} HEAD -- {kp}"))
            continue
        if base_blob == cur_blob:
            counts["customized"] += 1
            continue
        kit_diff = f"git -C {kit.path} diff {base_commit[:7]} HEAD -- {kp}"
        if rel in REPORT_ONLY:
            groups["manual"].append((rel, f"customized here; the kit's change: {kit_diff}"))
            continue
        merged = merge3(data, base_data, cur_data)
        if merged is None:
            groups["manual"].append((rel, f"customized here, and the kit changed the same lines: {kit_diff}"))
        else:
            groups["merged"].append(rel)
            if not dry:
                write(dest, merged, executable)

    # CLAUDE.md is the project's to edit, so its connection to LEAD.md is only reported.
    claude_md = project / "CLAUDE.md"
    lead_wanted = (project / LEAD).exists() or LEAD in groups["added"]
    if (claude_md.exists() and lead_wanted and "CLAUDE.md" not in groups["replaced"]
            and not removed_on_purpose(LEAD, removals)):
        hint = lead_hint(claude_md.read_text(errors="replace"))
        if hint:
            for i, (rel, why) in enumerate(groups["manual"]):
                if rel == "CLAUDE.md":
                    groups["manual"][i] = (rel, f"{why}. Also, it {hint}")
                    break
            else:
                groups["manual"].append(("CLAUDE.md", f"it {hint}"))

    for addon in sorted(addons_in_use):
        fragment = kit.path / "library/addons" / addon / "settings.json"
        if fragment.exists():
            for line in merge_settings.merge(str(fragment), str(project / ".claude/settings.json"), dry):
                groups["settings"].append(f"{addon}: {line}")

    if not dry and minions_md.exists() and installed != kit.version:
        today = datetime.date.today().isoformat()
        text = re.sub(r"^- Kit version: *\S+.*$", f"- Kit version: {kit.version}", record, count=1, flags=re.M)
        line = f"- Last upgraded: {today} (from {installed or 'unknown'})"
        if re.search(r"^- Last upgraded:.*$", text, re.M):
            text = re.sub(r"^- Last upgraded:.*$", line, text, count=1, flags=re.M)
        else:
            text = re.sub(r"^(- Installed:.*)$", r"\1\n" + line, text, count=1, flags=re.M)
        minions_md.write_text(text)

    print()
    for key, title in (("replaced", ("Would update" if dry else "Updated") + " (never edited here, so replaced)"),
                       ("merged", ("Would merge" if dry else "Merged") + " (keeps your edits, adds the kit's change)"),
                       ("added", ("Would add" if dry else "Added") + " (new files the kit needs, or of add-ons you use)"),
                       ("settings", "Settings" + (" (would merge)" if dry else ""))):
        if groups[key]:
            print(f"{title}:")
            for item in groups[key]:
                print(f"  {item}")
    if groups["manual"]:
        print("Needs you (nothing written):")
        for rel, why in groups["manual"]:
            print(f"  {rel}: {why}")
    if groups["new"]:
        print("New in the kit, not installed here (copy the ones you want from the kit's template/):")
        for rel in groups["new"]:
            print(f"  {rel}")
    print(f"Unchanged: {counts['current']} up to date, {counts['customized']} customized with nothing new "
          f"from the kit, {counts['own']} your own files, {counts['removed']} removed on purpose (per MINIONS.md's Local customizations).")
    if not dry:
        print()
        if installed != kit.version and minions_md.exists():
            print(f"docs/ai/MINIONS.md now records kit version {kit.version}.")
        print("Review the changes (git diff) and run the project's checks before committing."
              + (" Merge the files under 'Needs you', or ask Claude to." if groups["manual"] else ""))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except RuntimeError as exc:
        print(f"upgrade: {exc}", file=sys.stderr)
        sys.exit(1)
