# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""Pin check (#113). Run by scripts/pin-check.sh; standard library only.

Usage: pin_check.py ROOT

Every tool version comes from one file, ROOT/versions.env (#89 D5 (a)): one
NAME=value line per tool, comments and blank lines allowed. This check reads
every file in ROOT/docker/ and every workflow in ROOT/.github/workflows/, and
refuses a line (exit 1) that (#89 D6 (a)):
  - installs or names `@latest`;
  - reads a floating release, `stable.txt`;
  - runs `go install PKG` where PKG's version is not `@${NAME}` or `@$NAME`
    with NAME defined in versions.env. A missing version, a literal version
    (`@v1.2.3`) and an unknown NAME are refused: the one file is the source.
Comment lines (`#` first) are not read. `@latest` and `stable.txt` are refused
anywhere else on a line, a trailing comment included (fails safe). A trailing
comment is cut before `go install` is parsed only at a `#` that starts a word
outside quotes, as the shell reads it: `echo "see #1" && go install x@latest`
is read whole (review F1).

Fails closed (K1): a missing or unreadable versions.env, one with no NAME=value
line, a line in another shape or a NAME defined twice (review F2), a missing docker/ or workflows folder, a folder
with no file, or an unreadable file, is exit 2 with its own message.
Exit 0: every install is pinned through versions.env.
"""

import re
import sys
from pathlib import Path

# A value is a version: no quote, space, `$` or backquote, so sourcing the file
# (the Dockerfiles do) runs nothing but assignments.
ENTRY = re.compile(r"^([A-Z][A-Z0-9_]*)=([A-Za-z0-9._+-]+)$")
INSTALL = re.compile(r"\bgo\s+install\s+((?:-\S+\s+)*)(\S+)")
PINNED = re.compile(r"@\$(?:\{([A-Z][A-Z0-9_]*)\}|([A-Z][A-Z0-9_]*))$")


class Refusal(Exception):
    pass


def read(path):
    try:
        return path.read_text(encoding="utf-8")
    except OSError as e:
        raise Refusal(f"can't read {path}: {e.strerror or e}") from e
    except UnicodeDecodeError as e:
        raise Refusal(f"can't read {path}: not UTF-8") from e


def versions(root):
    path = root / "versions.env"
    names = {}
    first = {}
    for n, raw in enumerate(read(path).splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        m = ENTRY.match(line)
        if not m:
            raise Refusal(f"{path}:{n}: not a NAME=value line (unexpected shape)")
        name = m.group(1)
        if name in names:
            raise Refusal(f"{path}:{n}: {name} is defined twice (first on line {first[name]})")
        names[name] = m.group(2)
        first[name] = n
    if not names:
        raise Refusal(f"{path}: no NAME=value line")
    return names


def files(root):
    out = []
    for folder, pattern in ((root / "docker", "*"), (root / ".github" / "workflows", "*.y*ml")):
        if not folder.is_dir():
            raise Refusal(f"{folder}: not a folder")
        found = sorted(p for p in folder.glob(pattern) if not p.name.startswith("."))
        if not found:
            raise Refusal(f"{folder}: no file to read")
        out += found
    return out


def strip_comment(line):
    """LINE without a trailing comment: cut at a `#` that starts a word outside
    single or double quotes, as the shell reads it (a backslash escapes the next
    character outside single quotes). A line whose quotes don't close is
    returned whole (fails safe: more is read, not less)."""
    quote = None
    word_start = True  # the last character read was unquoted, unescaped space
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and quote != "'":
            i += 2
            word_start = False
            continue
        if quote:
            if c == quote:
                quote = None
        elif c in "'\"":
            quote = c
        elif c == "#" and word_start:
            return line[:i]
        word_start = quote is None and c.isspace()
        i += 1
    return line


def check_line(line, names):
    """The reasons a line is refused (empty when it passes)."""
    reasons = []
    if "@latest" in line:
        reasons.append("installs @latest")
    if "stable.txt" in line:
        reasons.append("reads a floating release (stable.txt)")
    for m in INSTALL.finditer(strip_comment(line)):
        pkg = m.group(2).rstrip(";&|\\")
        if "@" not in pkg:
            reasons.append(f"go install {pkg} has no version")
            continue
        if pkg.endswith("@latest"):
            continue
        p = PINNED.search(pkg)
        if not p:
            reasons.append(f"go install {pkg}: a literal version, not a name from versions.env")
            continue
        name = p.group(1) or p.group(2)
        if name not in names:
            reasons.append(f"go install {pkg}: {name} is not in versions.env")
    return reasons


def main(argv):
    if len(argv) != 2:
        print("pin-check: usage: pin_check.py ROOT", file=sys.stderr)
        return 2
    root = Path(argv[1])
    try:
        names = versions(root)
        texts = [(f, read(f)) for f in files(root)]
    except Refusal as e:
        print(f"pin-check: FAILED CLOSED. {e}", file=sys.stderr)
        return 2
    refused = []
    for f, text in texts:
        rel = f.relative_to(root)
        for n, raw in enumerate(text.splitlines(), 1):
            line = raw.strip()
            if line.startswith("#"):
                continue
            for why in check_line(line, names):
                refused.append(f"{rel}:{n}: {why}")
    for x in refused:
        print(x)
    print(f"pin-check: {len(texts)} file(s), {len(refused)} refused")
    return 1 if refused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
