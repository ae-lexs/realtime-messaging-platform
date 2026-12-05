# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""govulncheck judge (#94). Run by scripts/govulncheck.sh; standard library only.

Usage: govulncheck_check.py SCAN_JSON WAIVERS_JSON

SCAN_JSON is `govulncheck -format json` output: a stream of JSON messages
(config, progress, SBOM, osv, finding). With -format json govulncheck always
exits 0, so this script sets the exit code (#94 D2 (b); govulncheck doc.go,
"Exit codes").

What fails (#94 D2 (b), Alexis, 2026-12-05):
- A called finding: one whose trace starts at a function, which govulncheck
  reports only when RMP code reaches the vulnerable symbol. Package- and
  module-level findings (imported, not called) are listed and don't fail,
  as govulncheck's own exit code does.
- A called finding is waived only by an entry in WAIVERS_JSON, and only when
  it has no tagged fix: no fixed version, or a pseudo-version
  (vX.Y.Z-0.yyyymmddhhmmss-abcdefabcdef; Go modules reference, "Pseudo-versions").
  govulncheck has no suppression of its own (golang/go#59507).
- A waiver that is expired, unused, or names a finding with a tagged fix fails.

WAIVERS_JSON is a JSON list of objects with exactly these keys:
  id       the Go vulnerability ID, GO-YYYY-NNNN
  reason   why it can't be fixed now
  issue    https://github.com/OWNER/REPO/issues/N tracking the fix
  expires  YYYY-MM-DD, the last day the waiver holds (UTC)

Exit 0: no unwaived called finding and every waiver valid.
Exit 1: a called finding not waived, or an expired, unused or disallowed waiver.
Exit 2: usage, or input it can't read or doesn't recognise: a missing or
malformed waiver file, scan output without a config message, a scan below
symbol level, a finding without a trace. It fails closed rather than pass
input it can't judge.
"""

import datetime
import json
import re
import sys

ID_RE = re.compile(r"^GO-\d{4}-\d{4,}$")
ISSUE_RE = re.compile(r"^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/issues/[1-9][0-9]*$")
DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
PSEUDO_RE = re.compile(r"\d{14}-[0-9a-f]{12}$")
WAIVER_KEYS = {"id", "reason", "issue", "expires"}


def die(msg):
    print(f"govulncheck: {msg}", file=sys.stderr)
    sys.exit(2)


def read_text(path, what):
    try:
        with open(path, encoding="utf-8-sig") as f:
            return f.read()
    except OSError as e:
        die(f"cannot read the {what} {path}: {e.strerror}")
    except UnicodeDecodeError as e:
        die(f"the {what} {path} is not UTF-8 (byte {e.start})")


def messages(text):
    dec = json.JSONDecoder()
    i, n, out = 0, len(text), []
    while True:
        while i < n and text[i].isspace():
            i += 1
        if i >= n:
            return out
        try:
            obj, i = dec.raw_decode(text, i)
        except json.JSONDecodeError as e:
            die(f"the scan output is not JSON ({e.msg} at char {e.pos}); expected govulncheck -format json")
        if not isinstance(obj, dict):
            die(f"the scan output holds a {type(obj).__name__}, not a govulncheck message")
        out.append(obj)


def load_waivers(path):
    text = read_text(path, "waiver file")
    try:
        data = json.loads(text)
    except json.JSONDecodeError as e:
        die(f"the waiver file {path} is not JSON ({e.msg}); expected a list, [] for none")
    if not isinstance(data, list):
        die(f"the waiver file {path} is not a JSON list (got {type(data).__name__}); [] for none")
    waivers = {}
    for n, w in enumerate(data, 1):
        where = f"waiver {n}"
        if not isinstance(w, dict):
            die(f"{where} is not an object")
        unknown = set(w) - WAIVER_KEYS
        if unknown:
            die(f"{where} has unknown keys: {', '.join(sorted(unknown))} (allowed: id, reason, issue, expires)")
        for key in sorted(WAIVER_KEYS):
            if not isinstance(w.get(key), str) or not w[key].strip():
                die(f"{where} needs a non-empty string '{key}'")
        if not ID_RE.match(w["id"]):
            die(f"{where}: id '{w['id']}' is not a Go vulnerability ID (GO-YYYY-NNNN)")
        if not ISSUE_RE.match(w["issue"]):
            die(f"{where}: issue '{w['issue']}' is not a link https://github.com/OWNER/REPO/issues/N")
        try:
            if not DATE_RE.match(w["expires"]):
                raise ValueError
            expires = datetime.date.fromisoformat(w["expires"])
        except ValueError:
            die(f"{where}: expires '{w['expires']}' is not a date YYYY-MM-DD")
        if w["id"] in waivers:
            die(f"{where}: duplicate waiver for {w['id']}")
        waivers[w["id"]] = dict(w, expires_date=expires)
    return waivers


def level(trace):
    first = trace[0]
    if first.get("function"):
        return "symbol"
    if first.get("package"):
        return "package"
    return "module"


def call_site(trace):
    # The trace runs from the vulnerable symbol to the entry point in RMP code.
    last = trace[-1]
    pos = last.get("position") or {}
    fn = ".".join(x for x in (last.get("package"), last.get("function")) if x)
    where = f" ({pos['filename']}:{pos['line']})" if pos.get("filename") and pos.get("line") else ""
    return f"{fn}{where}"


def main(argv):
    if len(argv) != 3:
        die("usage: govulncheck_check.py SCAN_JSON WAIVERS_JSON")
    waivers = load_waivers(argv[2])
    msgs = messages(read_text(argv[1], "scan output"))

    configs = [m["config"] for m in msgs if "config" in m]
    if len(configs) != 1 or not isinstance(configs[0], dict):
        die(f"the scan output has {len(configs)} config messages, expected 1; not govulncheck -format json output")
    cfg = configs[0]
    if cfg.get("scan_level") != "symbol":
        die(f"scan_level is {cfg.get('scan_level')!r}, expected 'symbol': called findings can't be told apart")

    called, other = {}, {}
    for m in msgs:
        if "finding" not in m:
            continue
        f = m["finding"]
        trace = f.get("trace") if isinstance(f, dict) else None
        if not isinstance(trace, list) or not trace or not all(isinstance(t, dict) for t in trace):
            die(f"a finding has no trace: {json.dumps(f)[:120]}")
        osv = f.get("osv")
        if not isinstance(osv, str) or not ID_RE.match(osv):
            die(f"a finding has no Go vulnerability ID: {json.dumps(f)[:120]}")
        lvl = level(trace)
        target = called if lvl == "symbol" else other
        # One entry per (ID, module): an advisory can cover several modules, and
        # govulncheck emits several findings per ID (#94 review F1). The first
        # trace per module is kept for the message.
        module = trace[0].get("module") or ""
        target.setdefault(osv, {}).setdefault(
            module, {"fixed": f.get("fixed_version") or "", "trace": trace, "level": lvl})

    print(
        f"govulncheck: {cfg.get('scanner_name')} {cfg.get('scanner_version')}, {cfg.get('go_version')}, "
        f"DB {cfg.get('db_last_modified')}"
    )
    for osv in sorted(set(other) - set(called)):
        for module in sorted(other[osv]):
            o = other[osv][module]
            t = o["trace"][0]
            print(f"  imported, not called ({o['level']}): {osv} {t.get('module')}@{t.get('version')} "
                  f"(fixed in {o['fixed'] or 'no version'})")

    today = datetime.datetime.now(datetime.timezone.utc).date()
    failures, waived, waived_ids = [], [], set()
    for osv in sorted(called):
        # Every module the ID is called in, each on its own line. A waiver covers
        # the ID only if no called module has a tagged fix: decided over all of
        # them, so the order of the findings can't change the result (F1).
        lines, tagged = [], []
        for module in sorted(called[osv]):
            c = called[osv][module]
            t = c["trace"][0]
            lines.append(f"{osv} {t.get('module')}@{t.get('version')} (fixed in {c['fixed'] or 'no version'}), "
                         f"called from {call_site(c['trace'])}")
            if c["fixed"] and not PSEUDO_RE.search(c["fixed"]):
                tagged.append(c["fixed"])
        w = waivers.get(osv)
        if w is None:
            failures.extend(lines)
        elif tagged:
            failures.extend(f"{line}: waiver refused, {osv} has a tagged fix ({', '.join(tagged)}); upgrade instead"
                            for line in lines)
        elif w["expires_date"] < today:
            failures.extend(f"{line}: waiver expired {w['expires']} ({w['issue']})" for line in lines)
        else:
            waived_ids.add(osv)
            waived.append(f"waived {osv} until {w['expires']}: {w['reason']} ({w['issue']})")
            waived.extend(f"  {line}" for line in lines)
    for osv in sorted(set(waivers) - set(called)):
        failures.append(f"waiver for {osv} is unused: no called finding has that ID; remove it from the waiver file")

    for line in waived:
        print(f"  {line}")
    if failures:
        n = len(called) - len(waived_ids)
        print(f"govulncheck: FAIL: {n} called vulnerabilities not waived, {len(failures)} problems:", file=sys.stderr)
        for line in failures:
            print(f"  {line}", file=sys.stderr)
        print(
            "Fix: upgrade each module to its fixed version (go get MODULE@VERSION; go mod tidy). "
            "A called finding with no tagged fix may be waived in scripts/govulncheck-waivers.json "
            "(CONTRIBUTING.md, govulncheck).",
            file=sys.stderr,
        )
        return 1
    print(f"govulncheck: PASS (0 called vulnerabilities not waived, {len(waived_ids)} waived)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
