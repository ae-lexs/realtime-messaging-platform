# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""PR title check (#82). Run by scripts/pr-title-check.sh; standard library only.

Usage: pr_title_check.py RULES TITLE_FILE

PRs squash-merge with the PR title as the commit subject on main, so the title
must be a Conventional Commits subject: <type>[(<scope>)][!]: <description>.
The allowed types and scopes are the first column of the tables under
"### Types" and "### Scopes" in RULES (CONTRIBUTING.md), so that file is their
only source. No rule beyond the form, a known type, a known scope and a
non-empty description (Alexis, 2026-12-05, #82 D1-D3).
Exit 0: pass. Exit 1: the title fails; the allowed types and scopes are
printed. Exit 2: usage, an unreadable file, or RULES without both tables.
"""

import re
import sys

FORM = re.compile(r"^(?P<type>[a-z]+)(?:\((?P<scope>[a-z0-9][a-z0-9-]*)\))?(?P<bang>!)?: (?P<desc>\S.*)$")
ROW = re.compile(r"^\|\s*`([^`]+)`\s*\|")


def die(msg):
    print(f"pr-title-check: {msg}", file=sys.stderr)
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
    if len(argv) != 3:
        die("usage: pr_title_check.py RULES TITLE_FILE")
    rules = read(argv[1])
    types, scopes = table(rules, "Types"), table(rules, "Scopes")
    if not types:
        die(f"{argv[1]} has no Types table under '### Types'")
    if not scopes:
        die(f"{argv[1]} has no Scopes table under '### Scopes'")

    title = read(argv[2]).replace("\r\n", "\n").rstrip("\n").strip()
    problems = []
    if "\n" in title:
        problems.append("a PR title is one line")
    else:
        m = FORM.match(title)
        if not m:
            problems.append(f"'{title}' is not in the form <type>(<scope>): <description> or <type>: <description> (lowercase type and scope, one space after the colon)")
        else:
            if m.group("type") not in types:
                problems.append(f"unknown type '{m.group('type')}'")
            if m.group("scope") and m.group("scope") not in scopes:
                problems.append(f"unknown scope '{m.group('scope')}' (omit the scope for a change across several parts, or add a row to the Scopes table)")

    if problems:
        for p in problems:
            print(f"pr-title-check: {p}")
        print(f"pr-title-check: types: {', '.join(types)}")
        print(f"pr-title-check: scopes: {', '.join(scopes)}")
        print("pr-title-check: FAIL. Rules: CONTRIBUTING.md, section Commit Conventions")
        return 1
    print("pr-title-check: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
