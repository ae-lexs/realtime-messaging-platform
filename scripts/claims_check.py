# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""Claims check (#89). Run by scripts/claims-check.sh; standard library only.

Usage: claims_check.py ROOT

Reads every line of ROOT/CONTRIBUTING.md and ROOT/docs/standards/*.md that
says a rule is "enforced", "CI-enforced", "checked" or "blocking"
(case-insensitive, whole words; "Compiler-enforced" counts). Such a line is a
claim, and it fails (exit 1) unless it names a tool that runs, and names no
tool that is known not to run (#89 D1-D3).

What runs is derived from the repo's config (D2 (c)), not a hand-kept list:
  - linters and formatters enabled in ROOT/.golangci.yml;
  - in ROOT/.github/workflows/*.y*ml: job ids and job names (they count only
    in backticks or followed by "job" or "CI job", since "lint" or "Build" are
    ordinary words), the commands of `run:` lines (the command, and the command
    with its first argument that is not a flag, e.g. `go test`), scripts and
    make targets a `run:` line calls, and actions in `uses:` (trivy-action
    names `trivy`);
  - rule names in ROOT/terraform/.tflint.hcl.
REVIEWED adds what config can't show, one reason per entry; NOT_RUN lists tools
the docs have named that don't run.

Exempt (D3 (a)): a line with "Review-enforced", and a line carrying the marker
`<!-- claims-check: not-a-claim -->` (or with the marker alone on the line
before it). Fenced code blocks are skipped.

Fails closed (K1): a missing or unreadable config or doc, a .golangci.yml with
no enabled linter, a workflows folder with no workflow, or no doc to read, is
exit 2 with its own message. Exit 0: every claim names a tool that runs.
"""

import re
import sys
from pathlib import Path

CLAIM = re.compile(r"(?<![A-Za-z0-9_])(ci-enforced|enforced|checked|blocking)(?![A-Za-z0-9_])", re.I)
MARKER = "<!-- claims-check: not-a-claim -->"
FENCE = re.compile(r"^[ \t]{0,3}(`{3,}|~{3,})")
# A tool name: a plain word, or a command and one plain argument.
PLAIN = re.compile(r"^[a-z0-9][a-z0-9._/-]*( [a-z0-9][a-z0-9._/-]*)?$")

# What config can't show that a tool runs. Each entry: name -> reason.
REVIEWED = {
    "arch-go": "scripts/arch-check.sh runs it; the Architecture job calls make lint-arch, which runs that script",
    "compiler": "the Build job runs go build ./cmd/..., and go test compiles every package",
    "gitleaks": "scripts/gitleaks-scan.sh runs it; the gitleaks workflow calls that script",
}
# Tools the docs have named that don't run. Naming one fails the line.
NOT_RUN = {
    "go-arch-lint": "never installed or run; the layer rules are arch-go's (#87)",
}
# Commands too generic to count as naming a tool on their own.
GENERIC = {"go", "cd", "git", "make", "echo", "docker", "terraform", "buf", "for", "do", "done",
           "if", "then", "else", "fi", "set", "export", "test", "[", "[[", "uv", "bash", "sh",
           "run", "true", "false", "exit", "curl", "gh", "cat", "printf", "mkdir", "cp", "rm"}
# Enabled linters that are also English words: they count only in backticks.
WORDS = {"exhaustive", "revive"}


class Refusal(Exception):
    pass


def read(path):
    try:
        return path.read_text(encoding="utf-8")
    except OSError as e:
        raise Refusal(f"can't read {path}: {e.strerror or e}") from e
    except UnicodeDecodeError as e:
        raise Refusal(f"can't read {path}: not UTF-8") from e


def golangci_names(root):
    """Linters and formatters under `enable:` in .golangci.yml."""
    text = read(root / ".golangci.yml")
    names, section, in_enable, enable_indent = set(), None, False, 0
    for raw in text.splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        indent = len(line) - len(line.lstrip())
        if indent == 0:
            section = line.rstrip(":").strip()
            in_enable = False
            continue
        if line.strip() == "enable:" and section in ("linters", "formatters"):
            in_enable, enable_indent = True, indent
            continue
        if in_enable:
            m = re.match(r"^\s*-\s*([A-Za-z0-9_-]+)\s*$", line)
            if m and indent >= enable_indent:
                names.add(m.group(1).lower())
            elif indent <= enable_indent:
                in_enable = False
    if not names:
        raise Refusal(f"{root / '.golangci.yml'}: no linter or formatter under enable: (unexpected shape)")
    return names


def command_names(cmd):
    """The command of a shell line, and the command with its first non-flag argument."""
    out = set()
    for part in re.split(r"&&|\|\||;|\|", cmd):
        toks = part.strip().split()
        while toks and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", toks[0]):
            toks = toks[1:]
        if not toks:
            continue
        first = toks[0].lower()
        if first.startswith("./"):
            first = first[2:]
        if first not in GENERIC:
            out.add(first)
        args = [t for t in toks[1:] if not t.startswith("-")]
        if args:
            out.add(f"{first} {args[0].lower()}")
            if first == "make":
                out.add(f"make {args[0].lower()}")
        for t in toks:
            t = t.strip("\"'")
            if t.startswith("./"):
                t = t[2:]
            if re.match(r"^scripts/[\w.-]+\.(sh|py)$", t):
                out.add(t.lower())
                out.add(t.split("/", 1)[1].lower())
    return out


def workflow_names(root):
    """(tools, jobs) from the workflows."""
    wf = root / ".github" / "workflows"
    if not wf.is_dir():
        raise Refusal(f"{wf}: not a folder")
    files = sorted(list(wf.glob("*.yaml")) + list(wf.glob("*.yml")))
    if not files:
        raise Refusal(f"{wf}: no workflow")
    tools, jobs = set(), set()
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
                        tools |= command_names(stripped)
                    continue
            if indent == 0 and stripped:
                in_jobs = stripped == "jobs:"
                continue
            if in_jobs and indent == 2 and re.match(r"^[A-Za-z0-9_-]+:$", stripped):
                jobs.add(stripped[:-1].lower())
                continue
            if in_jobs and indent == 4 and stripped.startswith("name:"):
                jobs.add(stripped[5:].strip().strip("\"'").lower())
                continue
            m = re.match(r"^(?:-\s*)?run:\s*(.*)$", stripped)
            if m:
                val = m.group(1).strip()
                if val in ("|", ">", "|-", ">-", ""):
                    block, block_indent = True, indent
                else:
                    tools |= command_names(val)
                continue
            m = re.match(r"^(?:-\s*)?uses:\s*([\w.-]+)/([\w.-]+)", stripped)
            if m:
                action = m.group(2).lower()
                tools.add(action)
                for suffix in ("-action", "/action"):
                    if action.endswith(suffix):
                        tools.add(action[: -len(suffix)])
                if action.startswith("setup-"):
                    tools.add(action[len("setup-"):])
    return tools, jobs


def tflint_names(root):
    text = read(root / "terraform" / ".tflint.hcl")
    return {m.lower() for m in re.findall(r'^\s*rule\s+"([^"]+)"', text, re.M)}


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


def word_in(name, text, backticked_only=False):
    esc = re.escape(name)
    if re.search(r"`[^`]*(?<![A-Za-z0-9_-])" + esc + r"(?![A-Za-z0-9_-])[^`]*`", text, re.I):
        return True
    if backticked_only:
        return False
    # "Compiler-enforced": a hyphen before "enforced" ends the name.
    return re.search(r"(?<![A-Za-z0-9_/-])" + esc + r"(?=-enforced|(?![A-Za-z0-9_-]))", text, re.I) is not None


def job_named(job, text):
    esc = re.escape(job)
    if re.search(r"`" + esc + r"`", text, re.I):
        return True
    return re.search(r"(?<![A-Za-z0-9_-])" + esc + r"(?:`)?\s+(?:CI\s+)?job\b", text, re.I) is not None


def check_line(line, tools, jobs):
    """None when the claim holds, else the reason it fails."""
    for name, why in NOT_RUN.items():
        if word_in(name, line):
            return f"names {name}, which doesn't run ({why})"
    for name in tools:
        if word_in(name, line, backticked_only=name in WORDS):
            return None
    for job in jobs:
        if job_named(job, line):
            return None
    return "names no linter, script or CI job that runs"


def main(argv):
    if len(argv) != 2:
        print("claims-check: usage: claims_check.py ROOT", file=sys.stderr)
        return 2
    root = Path(argv[1])
    try:
        tools = golangci_names(root) | tflint_names(root) | set(REVIEWED)
        wf_tools, jobs = workflow_names(root)
        tools |= wf_tools
        tools = {x for x in tools if x not in GENERIC and PLAIN.match(x)}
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
            why = check_line(line, tools, jobs)
            if why:
                failures.append(f"{rel}:{n}: {why}: {line.strip()[:160]}")
            prev = line
    for x in failures:
        print(x)
    print(f"claims-check: {claims} claim(s), {len(failures)} failing")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
