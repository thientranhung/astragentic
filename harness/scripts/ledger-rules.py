#!/usr/bin/env python3
"""ledger-rules.py — derive RULES.md, the rule half of the ledger, from the ledger itself.

WHY THIS EXISTS. Every role is told to reach the ledger through `INDEX.md` and then
`grep -A40 '^### AST-0NN'`. That protocol is right — it keeps a 51k-token file out of every
session — but the 40 lines it returns are roughly a quarter rule and three quarters incident
narrative, because entry size inflated about fifteen-fold across this package's life: the
AST-001…009 group averages 21 words, the AST-070s average 519. Narrative is what makes a rule
survive an argument with an operator who wants to skip it, so it is not waste. It is simply the
wrong shape for a lookup, and until now there was only one shape available.

WHAT IT DOES NOT DO. It does not edit, reorder or remove anything. The ledger stays append-only
and stays the source of truth; this output is derived and disposable, and says so at the top.
Where the two disagree the ledger is right and this file needs regenerating.

Usage:  python3 scripts/ledger-rules.py [repo-root]
        python3 scripts/ledger-rules.py --check    # non-zero when RULES.md is stale
"""

import os
import re
import sys

# A rule is a SENTENCE, not a word count. The first version took 38 words and cut AST-011 at
# "Codex end-of-p" and AST-012 at "The surviving core:" — precisely where the rule began. The
# second version took the opening 320 chars of every entry, which is almost always incident
# narrative ("Found by...", "Measured in the field..."), truncating 61/67 rows mid-story.
# Extract the distilled rule sentence (explicit rule cue -> bold takeaway -> first non-narrative
# sentence), strip tables/code/Bound metadata before flattening, and omit inactive entries
# (superseded/reverted/withdrawn) into a footer note.
MAX_CHARS = 240
_SENT = re.compile(r"(?<=[.!?])\s+")

# Status modifiers, strongest last: an entry whose header or opening declares it superseded is
# superseded, whatever the header's first word says. Anchored so incidental prose ("both
# superseded before anyone ran them", AST-054) does not flip a promoted entry.
_STATUSES = ("open", "proposed", "promoted", "closed", "reverted", "superseded", "withdrawn")
_INACTIVE = frozenset(("superseded", "reverted", "withdrawn"))

_RULE_CUE = re.compile(
    r"(?:^|\*\*)\s*(?:The rule\.?|The narrow rule[^:.]*:|Standing consequence:|"
    r"The general shape:|Generalises past this case:|The surviving core:|"
    r"Lesson:|Rule:|Fix:)\s*",
    re.I,
)
_NARRATIVE_START = re.compile(
    r"^(?:Found by|Also found by|Measured\b|Reported by|Live incident|"
    r"First real installation|Eleven defects|Seventh escape|Third occurrence|"
    r"Two new mechanisms|The prior package|A consuming project|In an adapted|"
    r"Reported upstream)",
    re.I,
)
_META_BOLD = re.compile(
    r"^(?:Found by|Measured|Note|That reading|The queue|And the counter|"
    r"This entry corrects|It is not too young|But the fold|It fell back)",
    re.I,
)


def clean_body(raw_lines):
    """Strip fenced code, markdown tables, and trailing Bound/Enforced/Wired metadata lines."""
    kept = []
    in_code = False
    for ln in raw_lines:
        s = ln.strip()
        if s.startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        if re.match(r"^(?:Bound|Enforced by|Wired):", s):
            break
        if s.startswith("|") and s.endswith("|"):
            continue
        kept.append(ln)
    text = re.sub(r"\s+", " ", " ".join(kept)).strip()
    text = re.sub(r"\s+Bound:\s+`.*$", "", text).strip()
    return text


def _balance_markdown(text):
    """Ensure markdown bold and inline-code delimiters remain balanced after trimming."""
    if text.count("`") % 2 == 1:
        idx = text.rfind("`")
        text = text[:idx].rstrip()
    if text.count("**") % 2 == 1:
        idx = text.rfind("**")
        # Close bold if it opened an emphasis phrase, otherwise strip the stray opener
        if idx < len(text) - 2:
            text = text + "**"
        else:
            text = text[:idx].rstrip()
    return text


def _take_rule(sentences, idx):
    """Return the rule sentence at idx (plus next if idx is a short lead-in or unclosed bold)."""
    first = sentences[idx].lstrip("- ").strip()
    out = [first]
    nxt = idx + 1
    if nxt < len(sentences) and (len(first) < 45 or first.count("**") % 2 == 1):
        out.append(sentences[nxt].lstrip("- ").strip())
    joined = " ".join(out)
    if len(joined) <= MAX_CHARS + 50:
        return _balance_markdown(joined), False
    if len(first) <= 300:
        return _balance_markdown(first), False
    trimmed = first[:MAX_CHARS].rsplit(" ", 1)[0]
    return _balance_markdown(trimmed), True


def summarise(body):
    """Extract the actionable rule sentence(s) from an entry body. Returns (text, truncated)."""
    sentences = [s.strip() for s in _SENT.split(body) if s.strip()]
    if not sentences:
        return "", False

    # Short entries fit intact without slicing.
    if len(body) <= 280:
        return _balance_markdown(body), False

    # Priority 1: explicit rule/lesson/fix cue (prefer last, usually the distilled rule).
    cues = [i for i, s in enumerate(sentences) if _RULE_CUE.search(s)]
    if cues:
        return _take_rule(sentences, cues[-1])

    # Priority 2: substantial bold takeaway sentence (prefer last non-meta bold sentence).
    bolds = []
    for i, s in enumerate(sentences):
        m = re.search(r"\*\*([^*]{28,})\*\*", s)
        if m and not _META_BOLD.match(m.group(1)):
            bolds.append(i)
    if bolds:
        return _take_rule(sentences, bolds[-1])

    # Priority 3: first non-narrative sentence(s) within budget.
    start = 1 if len(sentences) > 1 and _NARRATIVE_START.match(sentences[0]) else 0
    out, n = [], 0
    for sent in sentences[start:]:
        sent = sent.lstrip("- ").strip()
        if not sent:
            continue
        if out and n + len(sent) > MAX_CHARS:
            return _balance_markdown(" ".join(out)), True
        out.append(sent)
        n += len(sent) + 1
        if n >= MAX_CHARS:
            return _balance_markdown(" ".join(out)), len(sentences) > start + len(out)
    return _balance_markdown(" ".join(out)), False


def status_of(header, body):
    """Every modifier the entry carries, superseded/reverted/withdrawn winning over promoted."""
    found = [w for w in _STATUSES if re.search(r"\b%s\b" % w, header, re.I)]
    head = body[:300]
    for strong in ("superseded", "reverted", "withdrawn"):
        pat = (
            r"(?:^|\.\s+)%s\b|\b(?:this entry|entry|rule|fix|loop)\s+is\s+%s\b|\b%s by\b"
            % (strong, strong, strong)
        )
        if re.search(pat, head, re.I) and strong not in found:
            found.append(strong)
    if not found:
        return ""
    for strong in ("withdrawn", "reverted", "superseded"):
        if strong in found:
            return strong
    return found[-1]


def locate(root):
    """Return (ledger_path, dest_rules_path) or None.

    Precedence:
    1. Package layout (`harness/.agents/memory/recurring-failure-modes.md`).
    2. Adapted project with applied-version archive (`.astraler/releases/<ver>/harness/.agents/memory/recurring-failure-modes.md`)
       -> source is the archive, target RULES.md is `.agents/memory/RULES.md`.
    3. Legacy project layout (`.agents/memory/recurring-failure-modes.md`).
    """
    pkg_mem = os.path.join(root, "harness", ".agents", "memory")
    pkg_ledger = os.path.join(pkg_mem, "recurring-failure-modes.md")
    if os.path.isfile(pkg_ledger):
        return pkg_ledger, os.path.join(pkg_mem, "RULES.md")

    proj_mem = os.path.join(root, ".agents", "memory")
    applied_file = os.path.join(root, ".astraler", "state", "applied-version")
    if os.path.isfile(applied_file):
        try:
            ver = open(applied_file, encoding="utf-8").read().strip()
        except OSError:
            ver = ""
        if ver:
            arch = os.path.join(
                root, ".astraler", "releases", ver, "harness", ".agents", "memory", "recurring-failure-modes.md"
            )
            if os.path.isfile(arch):
                return arch, os.path.join(proj_mem, "RULES.md")

    proj_ledger = os.path.join(proj_mem, "recurring-failure-modes.md")
    if os.path.isfile(proj_ledger):
        return proj_ledger, os.path.join(proj_mem, "RULES.md")

    return None


def render(ledger_text):
    blocks = re.split(r"(?m)^(?=### AST-)", ledger_text)
    rows, skipped, truncated = [], [], []
    for blk in blocks[1:]:
        lines = blk.split("\n")
        header = lines[0]
        m = re.match(r"### (AST-\d+) — ([^·\n]+)", header)
        if not m:
            continue
        aid, title = m.group(1), m.group(2).strip()
        body = clean_body(lines[1:])
        status = status_of(header, body)
        if status in _INACTIVE:
            skipped.append((aid, status))
            continue
        rule, cut = summarise(body)
        if cut:
            rule += " …"
            truncated.append(aid)
        rows.append((aid, title, status, rule))

    out = ["# Ledger — rules only", "",
           "**Generated from `recurring-failure-modes.md`; do not hand-edit, rerun "
           "`scripts/ledger-rules.py`.**", "",
           "One line per active entry: the id, the lesson, and the distilled rule — without the "
           "incident narrative that produced it. Treat memory as a **historical record**: date "
           "new project claims and cite the commit (`as of <sha>`) for claims about code; when a "
           "rule changes, record the dated update and mark the old line `superseded`.", "",
           "**Full evidence archive:** lives in `astragentic` upstream and under "
           "`.astraler/releases/<version>/harness/.agents/memory/recurring-failure-modes.md` "
           "(not copied wholesale into project git trees from 9.0.0):", "",
           "```bash", "grep -A40 '^### AST-0NN' .astraler/releases/<version>/harness/.agents/memory/recurring-failure-modes.md", "```", "",
           "| ID | Lesson | Status | The rule |", "|---|---|---|---|"]
    for aid, title, status, rule in rows:
        out.append("| `%s` | %s | %s | %s |"
                   % (aid, title.replace("|", "\\|"), status, rule.replace("|", "\\|")))
    if skipped:
        out.append("")
        out.append("*Omitted inactive entries (superseded/reverted/withdrawn): %s. "
                   "Read those in the ledger.*"
                   % ", ".join("`%s` (%s)" % (a, s) for a, s in skipped))
    if truncated:
        out.append("")
        out.append("*Entries whose rule did not fit and end with `…`: %s. Read those in the "
                   "ledger.*" % ", ".join("`%s`" % t for t in truncated))
    return "\n".join(out) + "\n", len(rows)


def main():
    args = [a for a in sys.argv[1:] if a != "--check"]
    check = "--check" in sys.argv[1:]
    # Walk up to the payload rather than assuming a depth: `../..` is right under
    # `harness/scripts/` and one level too high in an adapted project, where this printed
    # "ledger not found" pointing at the repo's parent directory.
    if args:
        root = args[0]
    else:
        root = os.path.dirname(os.path.abspath(__file__))
        while root != "/":
            if locate(root):
                break
            root = os.path.dirname(root)
        else:
            root = os.getcwd()
    located = locate(root)
    if not located:
        print("STOP: ledger not found under %s" % root)
        return 1
    ledger, dest = located
    with open(ledger, encoding="utf-8") as fh:
        text, n = render(fh.read())

    if check:
        try:
            with open(dest, encoding="utf-8") as fh:
                current = fh.read()
        except OSError:
            print("STOP: RULES.md is missing — run scripts/ledger-rules.py")
            return 1
        if current != text:
            print("STOP: RULES.md is stale — run scripts/ledger-rules.py")
            return 1
        print("ok: RULES.md current (%d entries)" % n)
        return 0

    with open(dest, "w", encoding="utf-8") as fh:
        fh.write(text)
    print("wrote %s (%d entries)" % (dest, n))
    return 0


if __name__ == "__main__":
    sys.exit(main())
