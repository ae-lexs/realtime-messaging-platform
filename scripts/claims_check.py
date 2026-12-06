# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""Claims check (#89). Run by scripts/claims-check.sh; standard library only.

Usage: claims_check.py ROOT

Reads every line of ROOT/CONTRIBUTING.md and ROOT/docs/standards/*.md that
says a rule is "enforced", "CI-enforced", "checked" or "blocking"
(case-insensitive, whole words; "Compiler-enforced" counts). Such a line is a
claim, and it fails (exit 1) unless it names, in backticks, a specific CI job
or a make target that a CI job runs, and names no tool known not to run.

The rule (#89 review attempt 1 F2, F3; Alexis, 2026-12-05): a bare tool or
command never counts on its own, even if the tool runs somewhere in CI, so
"depguard", `go test -tags=integration` and "the Go Lint job" all fail. What
counts is a backtick span whose whole text is:
  - a job id or job name from ROOT/.github/workflows/*.y*ml (`lint`,
    `Go Lint`); or
  - `make <target>`, where <target> is a target in ROOT/Makefile and a
    workflow's `run:` line calls `make <target>`.
NOT_RUN lists tools the docs have named that don't run; naming one fails the
line even next to a job.

Exempt (D3 (a)): a line with "Review-enforced", and a line carrying the marker
`<!-- claims-check: not-a-claim -->` (or with the marker alone on the line
before it). Fenced code blocks are skipped.

Fails closed (K1): a missing or unreadable Makefile, workflow or doc, a
Makefile with no target, a workflows folder with no workflow, or no
docs/standards folder, is exit 2 with its own message. Exit 0: every claim
names a backticked CI job or make target that runs.
"""

import re
import sys
from pathlib import Path

CLAIM = re.compile(r"(?<![A-Za-z0-9_])(ci-enforced|enforced|checked|blocking)(?![A-Za-z0-9_])", re.I)
MARKER = "<!-- claims-check: not-a-claim -->"
FENCE = re.compile(r"^[ \t]{0,3}(`{3,}|~{3,})")
# Tools the docs have named that don't run. Naming one fails the line.
NOT_RUN = {
    "go-arch-lint": "never installed or run; the layer rules are arch-go's (#87)",
}
# A backtick span: one or more backticks, the text, the same number again.
SPAN = re.compile(r"(`+)(.+?)\1")
MAKE_SPAN = re.compile(r"^make\s+([A-Za-z0-9_.-]+)$")
# A Makefile rule line: a target name, then ":" that isn't ":=".
TARGET = re.compile(r"^([A-Za-z0-9_.-]+)\s*:(?!=)")


class Refusal(Exception):
    pass


def read(path):
    try:
        return path.read_text(encoding="utf-8")
    except OSError as e:
        raise Refusal(f"can't read {path}: {e.strerror or e}") from e
    except UnicodeDecodeError as e:
        raise Refusal(f"can't read {path}: not UTF-8") from e


def make_calls(cmd):
    """Targets of every `make` command on a shell line."""
    out = set()
    for part in re.split(r"&&|\|\||;|\|", cmd):
        toks = part.strip().split()
        while toks and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", toks[0]):
            toks = toks[1:]
        if not toks or toks[0] != "make":
            continue
        for t in toks[1:]:
            if t.startswith("-") or "=" in t:
                continue
            out.add(t.lower())
    return out


def workflow_names(root):
    """(make targets a run: line calls, job ids and names) from the workflows."""
    wf = root / ".github" / "workflows"
    if not wf.is_dir():
        raise Refusal(f"{wf}: not a folder")
    files = sorted(list(wf.glob("*.yaml")) + list(wf.glob("*.yml")))
    if not files:
        raise Refusal(f"{wf}: no workflow")
    called, jobs = set(), set()
    for f in files:
        lines = read(f).splitlines()
        in_jobs, block, block_indent = False, False, 0
        for raw in lines:
            line = raw.rstrip()
            stripped = line.strip()
            indent = len(line) - len(line.lstrip())
            if block:
                if stripped and indent <= block_indent:
                    block = False
                else:
                    if stripped and not stripped.startswith("#"):
                        called |= make_calls(stripped)
                    continue
            if indent == 0 and stripped:
                in_jobs = stripped == "jobs:"
                continue
            if in_jobs and indent == 2 and re.match(r"^[A-Za-z0-9_-]+:$", stripped):
                jobs.add(stripped[:-1].lower())
                continue
            if in_jobs and indent == 4 and stripped.startswith("name:"):
                name = stripped[5:].strip().strip("\"'")
                if name and "${{" not in name:
                    jobs.add(name.lower())
                continue
            m = re.match(r"^(?:-\s*)?run:\s*(.*)$", stripped)
            if m:
                val = m.group(1).strip()
                if val in ("|", ">", "|-", ">-", ""):
                    block, block_indent = True, indent
                else:
                    called |= make_calls(val)
    return called, jobs


def makefile_targets(root):
    """Targets defined in ROOT/Makefile (special targets like .PHONY left out)."""
    path = root / "Makefile"
    names = set()
    for raw in read(path).splitlines():
        if raw.startswith(("\t", " ", "#")):
            continue
        m = TARGET.match(raw)
        if m and not m.group(1).startswith("."):
            names.add(m.group(1).lower())
    if not names:
        raise Refusal(f"{path}: no target (unexpected shape)")
    return names


def check_line(line, targets, called, jobs):
    """None when the claim holds, else the reason it fails."""
    for name, why in NOT_RUN.items():
        if re.search(r"(?<![A-Za-z0-9_-])" + re.escape(name) + r"(?![A-Za-z0-9_-])", line, re.I):
            return f"names {name}, which doesn't run ({why})"
    why = None
    for _, text in SPAN.findall(line):
        text = " ".join(text.split()).lower()
        if text in jobs:
            return None
        m = MAKE_SPAN.match(text)
        if m:
            target = m.group(1)
            if target not in targets:
                why = why or f"names `make {target}`, which is not a make target"
            elif target not in called:
                why = why or f"names `make {target}`, which no CI job runs"
            else:
                return None
    return why or "names no CI job or make target in backticks"


def doc_files(root):
    files = []
    c = root / "CONTRIBUTING.md"
    if not c.is_file():
        raise Refusal(f"{c}: not found")
    files.append(c)
    std = root / "docs" / "standards"
    if not std.is_dir():
        raise Refusal(f"{std}: not a folder")
    files += sorted(std.glob("*.md"))
    return files


def main(argv):
    if len(argv) != 2:
        print("claims-check: usage: claims_check.py ROOT", file=sys.stderr)
        return 2
    root = Path(argv[1])
    try:
        targets = makefile_targets(root)
        called, jobs = workflow_names(root)
        files = doc_files(root)
        texts = [(f, read(f)) for f in files]
    except Refusal as e:
        print(f"claims-check: FAILED CLOSED. {e}", file=sys.stderr)
        return 2

    failures, claims = [], 0
    for f, text in texts:
        rel = f.relative_to(root)
        in_fence, prev = False, ""
        for n, line in enumerate(text.splitlines(), 1):
            if FENCE.match(line):
                in_fence = not in_fence
                prev = line
                continue
            if in_fence or not CLAIM.search(line):
                prev = line
                continue
            if "review-enforced" in line.lower() or MARKER in line or prev.strip() == MARKER:
                prev = line
                continue
            claims += 1
            why = check_line(line, targets, called, jobs)
            if why:
                failures.append(f"{rel}:{n}: {why}: {line.strip()[:160]}")
            prev = line
    for x in failures:
        print(x)
    print(f"claims-check: {claims} claim(s), {len(failures)} failing")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
