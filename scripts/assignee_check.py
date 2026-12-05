# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""Assignee check (#92). Run by scripts/assignee-check.sh; standard library only.

Usage: assignee_check.py ASSIGNEES_FILE

Every PR is assigned (ae-lexs/ai-software-factory#39, Alexis, 2026-11-29).
ASSIGNEES_FILE holds the PR's assignees as a JSON list of user objects: the
pull_request event's `assignees`, or `gh pr view N --json assignees --jq .assignees`.
Any assignee passes; there is no named login (Alexis, 2026-12-05, #92 D2).
Exit 0: at least one assignee. Exit 1: none; the fix is printed.
Exit 2: an unreadable file, or input that is not a list of objects with a
non-empty `login` (fails closed rather than pass a payload it can't read).
"""

import json
import sys


def die(msg):
    print(f"assignee-check: {msg}", file=sys.stderr)
    sys.exit(2)


def main(argv):
    if len(argv) != 2:
        die("usage: assignee_check.py ASSIGNEES_FILE")
    try:
        with open(argv[1], encoding="utf-8-sig") as f:
            text = f.read()
    except OSError as e:
        die(f"cannot read {argv[1]}: {e.strerror}")
    except UnicodeDecodeError as e:
        die(f"{argv[1]} is not UTF-8 (byte {e.start})")

    try:
        assignees = json.loads(text)
    except json.JSONDecodeError as e:
        die(f"the assignees are not JSON ({e.msg}); expected a list of user objects")
    if not isinstance(assignees, list):
        die(f"the assignees are not a JSON list (got {type(assignees).__name__}); expected a list of user objects")

    logins = []
    for i, a in enumerate(assignees):
        login = a.get("login") if isinstance(a, dict) else None
        if not isinstance(login, str) or not login.strip():
            die(f"assignee {i + 1} has no login: {json.dumps(a)[:80]}")
        logins.append(login)

    if not logins:
        print(
            "assignee-check: FAIL: the PR has no assignee. Every PR is assigned "
            "(CONTRIBUTING.md, Assignees). Fix: gh pr edit <number> --add-assignee <login>; "
            "the check reruns when the PR is assigned.",
            file=sys.stderr,
        )
        return 1
    print(f"assignee-check: PASS ({', '.join(logins)})")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
