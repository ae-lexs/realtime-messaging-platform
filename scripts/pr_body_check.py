# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""PR body check (#84). Run by scripts/pr-body-check.sh; standard library only.

Usage: pr_body_check.py TEMPLATE BODY

The required headings are the `## ` headings of TEMPLATE, in order, so the
template is their only source. BODY fails (exit 1) when:
  - a required heading is missing, or the required headings are out of order;
  - a required section is empty once HTML comments are removed (the template's
    prompts are comments, so an unfilled section is empty);
  - a claim item, a list item under one of CLAIM_SECTIONS, has no link and no
    "(no link: <reason>)" escape at its end.
A link is an inline markdown link with a non-empty target ([text](target)),
a bare http(s) URL (in parentheses too), an issue or PR reference (#N or
owner/repo#N), or a bare commit SHA: 7 to 40 lowercase hex characters with at
least one digit and one letter, alone or as owner/repo@sha. GitHub autolinks
all of these outside backticks; text in backticks doesn't count, nor does a
reference-style link ([text][ref]). The escape is case-insensitive. The number of escapes
is printed so a reviewer sees them. Decisions: Alexis, 2026-12-05, #84 D1-D2.
Trade-offs joined the claim sections in #109: a link must be present, not resolve.
Exit 2: usage, an unreadable file, or a template missing a claim section.
"""

import re
import sys

CLAIM_SECTIONS = ("What", "How Tested", "Trade-offs", "Rollout and verification")

HEADING = re.compile(r"^##[ \t]+(.+?)[ \t]*#*[ \t]*$")
FENCE = re.compile(r"^[ \t]{0,3}(`{3,}|~{3,})")
ITEM = re.compile(r"^([ \t]*)(?:[-*+]|\d{1,9}[.)])[ \t]+(.*)$")
CODE_SPAN = re.compile(r"(`+)(?:(?!\1).)*?\1")
MD_LINK = re.compile(r"\]\(\s*<?[^)\s>]+")
BARE_URL = re.compile(r"(?<!\w)<?https?://[^\s>)]+")
SHA = re.compile(r"(?<![0-9A-Za-z/#._-])(?=[0-9a-f]*[0-9])(?=[0-9a-f]*[a-f])[0-9a-f]{7,40}(?![0-9A-Za-z_-])")
ISSUE_REF = re.compile(r"(?<![\w/#&])(?:[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)?#\d+(?![\w-])")
ESCAPE = re.compile(r"\(no link:\s*\S.*\)[.;,]?\s*$", re.I)


def die(msg):
    print(f"pr-body-check: {msg}", file=sys.stderr)
    sys.exit(2)


def read(path):
    try:
        with open(path, encoding="utf-8-sig") as f:
            return f.read().replace("\r\n", "\n").replace("\r", "\n")
    except OSError as e:
        die(f"cannot read {path}: {e.strerror}")
    except UnicodeDecodeError as e:
        die(f"{path} is not UTF-8 (byte {e.start})")


def strip_comments(text):
    """Blank out HTML comments, keeping newlines so line numbers hold."""
    return re.sub(r"<!--.*?-->", lambda m: re.sub(r"[^\n]", " ", m.group(0)), text, flags=re.S)


def lines_outside_fences(text):
    """(line number, line) pairs, with fenced code blocks left out."""
    out, fence = [], None
    for n, line in enumerate(text.split("\n"), 1):
        m = FENCE.match(line)
        if fence:
            if m and m.group(1)[0] == fence[0] and len(m.group(1)) >= len(fence):
                fence = None
            continue
        if m:
            fence = m.group(1)
            continue
        out.append((n, line))
    return out


def sections(text):
    """[(heading, line number, [(line number, line), ...])] for every `## ` heading."""
    found = []
    for n, line in lines_outside_fences(strip_comments(text)):
        m = HEADING.match(line)
        if m:
            found.append((m.group(1), n, []))
        elif found:
            found[-1][2].append((n, line))
    return found


def items(body_lines):
    """[(line number, text)] for each list item, continuation lines joined."""
    out = []
    for n, line in body_lines:
        m = ITEM.match(line)
        if m:
            out.append([n, m.group(2), len(m.group(1))])
        elif out and line.strip() and (len(line) - len(line.lstrip())) > out[-1][2]:
            out[-1][1] += " " + line.strip()
        elif not line.strip():
            continue
        elif out:
            out[-1][2] = 10**9  # a flush-left paragraph ends the item
    return [(n, t) for n, t, _ in out]


def has_link(text):
    plain = CODE_SPAN.sub(" ", text)
    return bool(MD_LINK.search(plain) or BARE_URL.search(plain) or SHA.search(plain) or ISSUE_REF.search(plain))


def main(argv):
    if len(argv) != 3:
        die("usage: pr_body_check.py TEMPLATE BODY")
    required = [h for h, _, _ in sections(read(argv[1]))]
    if not required:
        die(f"template {argv[1]} has no '## ' headings")
    for c in CLAIM_SECTIONS:
        if c not in required:
            die(f"template {argv[1]} has no '## {c}' heading, a claim section of this check")

    body = sections(read(argv[2]))
    problems, escapes = [], 0
    seen = {}
    for h, n, lines in body:
        seen.setdefault(h, (n, lines))
    for h in required:
        if h not in seen:
            problems.append(f"missing heading: ## {h}")
    present = [h for h, _, _ in body if h in required]
    order = [h for i, h in enumerate(present) if h not in present[:i]]
    if order != [h for h in required if h in seen]:
        problems.append(f"required headings out of order: found {' / '.join(order)}; the template's order is {' / '.join(required)}")

    for h in required:
        if h not in seen:
            continue
        n, lines = seen[h]
        if not any(l.strip() for _, l in lines):
            problems.append(f"line {n}: empty section: ## {h}")
            continue
        if h not in CLAIM_SECTIONS:
            continue
        for ln, text in items(lines):
            if ESCAPE.search(text):
                escapes += 1
            elif not has_link(text):
                problems.append(f"line {ln}: claim item has no link (## {h}): {text[:80]}")

    for p in problems:
        print(f"pr-body-check: {p}")
    print(f"pr-body-check: {escapes} '(no link: …)' escape(s) in claim items")
    if problems:
        print(f"pr-body-check: FAIL, {len(problems)} problem(s). Rules: CONTRIBUTING.md, section PR Description Template")
        return 1
    print("pr-body-check: PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
