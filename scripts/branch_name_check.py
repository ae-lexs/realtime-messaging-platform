# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""Branch-name check (#83). Run by scripts/branch-name-check.sh; standard library only.

Usage: branch_name_check.py RULES BRANCH

A branch is named <type>/<issue>-<slug>: <type> from the Types table under
"### Types" in RULES (CONTRIBUTING.md, its only source), <issue> the issue
number without a leading zero, <slug> lower-case letters and digits in words
joined by single hyphens, at most 40 characters. That is the shape the
factory's standards adapter renders (scripts/repo-standards.sh branch-name).
No exemptions and no network call (Alexis, 2026-12-05, #83 D1-D3).
Exit 0: pass. Exit 1: the name fails; the pattern and allowed types are
printed. Exit 2: usage, an unreadable file, or RULES without the Types table.
"""

import re
import sys

FORM = re.compile(r"^(?P<type>[a-z]+)/(?P<issue>[1-9][0-9]*)-(?P<slug>[a-z0-9]+(?:-[a-z0-9]+)*)$")
ROW = re.compile(r"^\|\s*`([^`]+)`\s*\|")
SLUG_MAX = 40


def die(msg):
    print(f"branch-name-check: {msg}", file=sys.stderr)
    sys.exit(2)


def read(path):
    try:
        with open(path, encoding="utf-8-sig") as f:
            return f.read()
    except OSError as e:
        die(f"cannot read {path}: {e.strerror}")
    except UnicodeDecodeError as e:
        die(f"{path} is not UTF-8 (byte {e.start})")


def table(text, heading):
    """First-column code values of the first table under a '### heading' section."""
    out, inside = [], False
    for line in text.splitlines():
        if line.startswith("#"):
            if inside:
                break
            inside = line.strip() == f"### {heading}"
            continue
        if inside:
            m = ROW.match(line)
            if m:
                out.append(m.group(1))
            elif out and not line.startswith("|"):
                break
    return out


def main(argv):
    if len(argv) != 3 or not argv[2]:
        die("usage: branch_name_check.py RULES BRANCH (BRANCH not empty)")
    types = table(read(argv[1]), "Types")
    if not types:
        die(f"{argv[1]} has no Types table under '### Types'")

    branch = argv[2]
    problems = []
    m = FORM.match(branch)
    if not m:
        problems.append(f"'{branch}' is not <type>/<issue>-<slug> (issue number without a leading zero; slug in lower-case letters and digits, words joined by single hyphens)")
        t = branch.split("/", 1)[0]
        if "/" in branch and re.fullmatch(r"[a-z]+", t) and t not in types:
            problems.append(f"unknown type '{t}'")
    else:
        if m.group("type") not in types:
            problems.append(f"unknown type '{m.group('type')}'")
        if len(m.group("slug")) > SLUG_MAX:
            problems.append(f"slug is {len(m.group('slug'))} characters, at most {SLUG_MAX}")

    if problems:
        for p in problems:
            print(f"branch-name-check: {p}")
        print(f"branch-name-check: types: {', '.join(types)}")
        print("branch-name-check: render a name with: scripts/repo-standards.sh branch-name ae-lexs/realtime-messaging-platform <issue> <type> \"<issue title>\" (ai-software-factory), or by hand: git branch -m <type>/<issue>-<slug>")
        print("branch-name-check: FAIL. Rules: CONTRIBUTING.md, section Branch Names")
        return 1
    print("branch-name-check: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
