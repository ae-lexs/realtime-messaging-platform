# shared-from: ae-lexs/ai-software-factory@793ee95a4d529cc1ddeb2feeda3d7b16bfb9b2a5 scripts/adr_amendment_check.py
# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""ADR amendment check (standards/adr-amendments.md).

Compares each changed ADR between two snapshots and fails when its decision
text changed without a proper amendment. Run through scripts/adr-amendment-check.sh,
which extracts the snapshots from git; this file never calls git.

Usage: adr_amendment_check.py BASE_DIR HEAD_DIR PATH...
  BASE_DIR/PATH is the file before (absent: a new ADR), HEAD_DIR/PATH after
  (absent: the ADR was deleted).

Decision text is the whole ADR except:
  - the bookkeeping metadata lines `- **Amended**:` and `- **Published**:`
    before the first `## ` heading, and
  - the `## Changelog` section.

When decision text changed, every rule must hold:
  R1 a new Changelog row: | vX.Y | YYYY-MM-DD | ... |
  R2 the row states Reason:, Evidence: (a URL, a #number or a commit SHA) and
     Security change: yes|no
  R3 its version is higher than every version in the old Changelog
  R4 the new version appears in a metadata line (for example `- **Amended**:`)
  R5 the new version marks the change in the body, for example "(v1.3"
  R6 no original text disappears: each removed line is still present in the
     new body (`~~` strike-through markers ignored), so it stays visible
"""

from __future__ import annotations

import difflib
import re
import sys
from pathlib import Path

BOOKKEEPING = re.compile(r"^- \*\*(Amended|Published)\*\*:")
CHANGELOG_HEAD = re.compile(r"^## Changelog\s*$")
ROW = re.compile(r"^\|\s*v?(\d+)\.(\d+)(?:\.(\d+))?\s*\|\s*([^|]*?)\s*\|(.*)\|\s*$")
DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
EVIDENCE_REF = re.compile(r"https?://\S+|#\d+|\b[0-9a-f]{7,40}\b")


def split(text: str) -> tuple[list[str], list[str], list[str]]:
    """Return (metadata lines, decision-text lines, changelog lines)."""
    meta, body, changelog = [], [], []
    in_header, in_changelog = True, False
    for line in text.splitlines():
        if line.startswith("## "):
            in_header = False
            in_changelog = bool(CHANGELOG_HEAD.match(line))
            (changelog if in_changelog else body).append(line)
            continue
        if in_changelog:
            changelog.append(line)
        elif in_header and line.startswith("- **"):
            meta.append(line)
            if not BOOKKEEPING.match(line):
                body.append(line)  # Status, Date, Supersedes: decision text
        else:
            body.append(line)
    return meta, body, changelog


def rows(changelog: list[str]) -> dict[str, tuple[tuple[int, int, int], str, str]]:
    """Changelog rows keyed by their raw line: (version, date, text)."""
    out = {}
    for line in changelog:
        m = ROW.match(line)
        if m:
            version = (int(m[1]), int(m[2]), int(m[3] or 0))
            out[line] = (version, m[4], m[5])
    return out


def vstr(v: tuple[int, int, int]) -> str:
    return f"v{v[0]}.{v[1]}" + (f".{v[2]}" if v[2] else "")


def norm(s: str) -> str:
    return " ".join(s.replace("~~", "").split())


def check(path: str, base: str | None, head: str | None) -> list[str]:
    if base is None:
        return []  # a new ADR is not an amendment
    if head is None:
        return ["ADR deleted: supersede it with a Status change and an amendment instead"]

    _, base_body, base_log = split(base)
    head_meta, head_body, head_log = split(head)
    if base_body == head_body:
        return []  # only bookkeeping or the Changelog changed

    errors: list[str] = []
    old_rows, new_rows = rows(base_log), rows(head_log)
    added = [v for k, v in new_rows.items() if k not in old_rows]
    if not added:
        errors.append("R1 decision text changed, but no new Changelog row (| vX.Y | YYYY-MM-DD | ... |)")
        new_version = None
    else:
        new_version, date, text = max(added, key=lambda r: r[0])
        plain = text.replace("*", "")
        if not DATE.match(date):
            errors.append(f"R1 the new row's date '{date}' is not YYYY-MM-DD")
        reason = re.search(r"Reason:\s*(.+?)(?:Evidence:|Security change:|$)", plain)
        if not reason or len(reason[1].strip(" .")) < 10:
            errors.append("R2 the new row has no 'Reason:' (a plain statement of why)")
        evidence = re.search(r"Evidence:\s*(.+?)(?:Security change:|$)", plain)
        if not evidence or not EVIDENCE_REF.search(evidence[1]):
            errors.append("R2 the new row has no 'Evidence:' with a URL, #number or commit SHA")
        if not re.search(r"Security change:\s*(yes|no)\b", plain, re.IGNORECASE):
            errors.append("R2 the new row has no 'Security change: yes|no'")
        old_max = max((r[0] for r in old_rows.values()), default=(0, 0, 0))
        if new_version <= old_max:
            errors.append(f"R3 version {vstr(new_version)} is not above the previous {vstr(old_max)}")

    if new_version is not None:
        token = vstr(new_version)
        if not any(token in line for line in head_meta):
            errors.append(f"R4 {token} is not in the ADR's metadata (add it to '- **Amended**:')")
        body_text = "\n".join(head_body)
        if f"({token}" not in body_text:
            errors.append(f"R5 the body has no '({token}' marker at the amended text")

    head_text = norm("\n".join(head_body))
    for op, i1, i2, _, _ in difflib.SequenceMatcher(a=base_body, b=head_body, autojunk=False).get_opcodes():
        if op in ("replace", "delete"):
            for n, line in enumerate(base_body[i1:i2], start=i1):
                if line.strip() and norm(line) not in head_text:
                    errors.append(f"R6 original text removed (old body line {n + 1}): keep it, struck through with ~~, next to the amendment")
    return errors


def main(argv: list[str]) -> int:
    if len(argv) < 4:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    base_dir, head_dir, paths = Path(argv[1]), Path(argv[2]), argv[3:]
    failed = False
    for path in paths:
        b, h = base_dir / path, head_dir / path
        errors = check(
            path,
            b.read_text(encoding="utf-8") if b.exists() else None,
            h.read_text(encoding="utf-8") if h.exists() else None,
        )
        if errors:
            failed = True
            print(f"FAIL {path}")
            for e in errors:
                print(f"  {e}")
        else:
            print(f"ok   {path}")
    if failed:
        print("adr-amendment-check: FAILED (standards/adr-amendments.md)")
        return 1
    print(f"adr-amendment-check: passed ({len(paths)} ADR(s))")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
