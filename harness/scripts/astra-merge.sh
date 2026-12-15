#!/usr/bin/env bash
# astra-merge.sh — 1-shot fail-closed PR merge, local base sync, tracker write-back, and safe worker cleanup.
#
# Usage:
#   scripts/astra-merge.sh <ticket-id> --pr <number> [--base <branch>] [--squash] \
#     [--worktree <abs-path>] [--terminal <term_handle>] [--tab <herdr-tab-id>] \
#     [--moved <text>] [--gate-cmd <cmd>] [--skip-review-check] [--dry-run]
#
# Replaces piecemeal merge + sync + ticket-done + worker teardown turns with a single fail-closed
# command that enforces:
#   1. Self-close guard (never closes caller's own Orca terminal, Herdr tab, or repo root worktree)
#   2. Latest submitted GitHub PR review verification (`Verdict: approve` + `Reviewed: <sha>`)
#   3. Optional project merge-gate command (`--gate-cmd`)
#   4. SHA-locked GitHub merge (`--match-head-commit <headRefOid>`)
#   5. Local base fast-forward (`git fetch origin <base> --prune && git merge --ff-only origin/<base>`)
#   6. Tracker write-back (`scripts/ticket-done.sh`, if present)
#   7. Safe worker cleanup (explicitly passed terminal/tab/worktree only, never `worktree remove --force`)
set -euo pipefail

usage() {
  cat <<'EOF'
Usage:
  scripts/astra-merge.sh <ticket-id> --pr <number> [--base <branch>] [--squash] \
    [--worktree <abs-path>] [--terminal <term_handle>] [--tab <herdr-tab-id>] \
    [--moved <text>] [--gate-cmd <cmd>] [--skip-review-check] [--dry-run]

Exit codes:
  0  Success (or dry-run passed all safety & review checks)
  1  Merge/review/gate/sync/cleanup failure (fail-closed)
  2  Invalid usage or self-close / main-checkout safety refusal
EOF
}

TICKET_ID=""
PR=""
BASE=""
SQUASH=0
WORKTREE=""
TERMINAL=""
TAB=""
MOVED=""
GATE_CMD=""
SKIP_REVIEW_CHECK=0
DRY_RUN=0

need_arg() {
  if [ "$2" -lt 2 ]; then
    echo "astra-merge: option '$1' requires a value" >&2
    exit 2
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --pr)
      need_arg "$1" $#
      PR="$2"
      shift 2
      ;;
    --base)
      need_arg "$1" $#
      BASE="$2"
      shift 2
      ;;
    --squash)
      SQUASH=1
      shift
      ;;
    --worktree)
      need_arg "$1" $#
      WORKTREE="$2"
      shift 2
      ;;
    --terminal)
      need_arg "$1" $#
      TERMINAL="$2"
      shift 2
      ;;
    --tab)
      need_arg "$1" $#
      TAB="$2"
      shift 2
      ;;
    --moved)
      need_arg "$1" $#
      MOVED="$2"
      shift 2
      ;;
    --gate-cmd)
      need_arg "$1" $#
      GATE_CMD="$2"
      shift 2
      ;;
    --skip-review-check)
      SKIP_REVIEW_CHECK=1
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -*)
      echo "astra-merge: unknown option '$1'" >&2
      usage >&2
      exit 2
      ;;
    *)
      if [ -z "$TICKET_ID" ]; then
        TICKET_ID="$1"
        shift
      else
        echo "astra-merge: unexpected positional argument '$1'" >&2
        usage >&2
        exit 2
      fi
      ;;
  esac
done

if [ -z "$TICKET_ID" ]; then
  echo "astra-merge: missing required <ticket-id>" >&2
  usage >&2
  exit 2
fi

if ! printf '%s' "$PR" | grep -Eq '^[1-9][0-9]*$'; then
  echo "astra-merge: --pr must be a positive PR number (got '${PR}')" >&2
  exit 2
fi

PYTHON_BIN="$(command -v python3 || true)"
if [ -z "$PYTHON_BIN" ] && [ -x /usr/bin/python3 ]; then
  PYTHON_BIN="/usr/bin/python3"
fi
if [ -z "$PYTHON_BIN" ]; then
  echo "astra-merge: python3 is required" >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# Step 1: Self-close & main-checkout guard FIRST (runs even in --dry-run!)
# ---------------------------------------------------------------------------
if [ -n "$TERMINAL" ] && [ -n "${ORCA_TERMINAL_HANDLE:-}" ] && [ "$TERMINAL" = "$ORCA_TERMINAL_HANDLE" ]; then
  echo "astra-merge: REFUSED — --terminal '${TERMINAL}' matches current ORCA_TERMINAL_HANDLE; refusing to close own terminal" >&2
  exit 2
fi

if [ -n "$TAB" ] && [ -n "${HERDR_TAB_ID:-}" ] && [ "$TAB" = "$HERDR_TAB_ID" ]; then
  echo "astra-merge: REFUSED — --tab '${TAB}' matches current HERDR_TAB_ID; refusing to close own tab" >&2
  exit 2
fi

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [ -z "$ROOT" ]; then
  echo "astra-merge: must be run inside a git repository" >&2
  exit 2
fi
REAL_ROOT="$("$PYTHON_BIN" -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$ROOT")"

if [ -n "$WORKTREE" ]; then
  REAL_WT="$("$PYTHON_BIN" -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$WORKTREE")"
  if [ "$WORKTREE" = "$ROOT" ] || [ "$REAL_WT" = "$REAL_ROOT" ]; then
    echo "astra-merge: REFUSED — --worktree '${WORKTREE}' resolves to repository root '${REAL_ROOT}'; refusing to remove main checkout" >&2
    exit 2
  fi
  COMMON_DIR="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
  if [ -n "$COMMON_DIR" ] && [ "$(basename "$COMMON_DIR")" = ".git" ]; then
    MAIN_ROOT="$("$PYTHON_BIN" -c 'import os, sys; print(os.path.realpath(os.path.dirname(sys.argv[1])))' "$COMMON_DIR")"
    if [ "$REAL_WT" = "$MAIN_ROOT" ]; then
      echo "astra-merge: REFUSED — --worktree '${WORKTREE}' resolves to main checkout '${MAIN_ROOT}'; refusing to remove main checkout" >&2
      exit 2
    fi
  fi
fi

# ---------------------------------------------------------------------------
# Step 2: Verify PR & Latest Submitted Review (runs even in --dry-run!)
# ---------------------------------------------------------------------------
if ! PR_JSON="$(gh pr view "$PR" --json state,headRefName,headRefOid,baseRefName,reviews)"; then
  echo "astra-merge: failed to query PR #${PR} via gh pr view" >&2
  exit 1
fi

VERIFY_PY='
import datetime
from pathlib import Path
import json
import re
import subprocess
import sys

pr_num = sys.argv[1]
repo_root = sys.argv[2]
skip_review = sys.argv[3] == "1"

raw = sys.stdin.read()
try:
    data = json.loads(raw)
except ValueError as exc:
    sys.stderr.write(f"astra-merge: invalid JSON from gh pr view #{pr_num}: {exc}\n")
    sys.exit(1)

if not isinstance(data, dict):
    sys.stderr.write(f"astra-merge: unexpected payload from gh pr view #{pr_num}\n")
    sys.exit(1)

state = str(data.get("state") or "").upper()
if state != "OPEN":
    sys.stderr.write(f"astra-merge: PR #{pr_num} state is {state!r}, expected OPEN\n")
    sys.exit(1)

head_oid = str(data.get("headRefOid") or "").strip().lower()
head_ref = str(data.get("headRefName") or "").strip()
base_ref = str(data.get("baseRefName") or "").strip()

if not re.fullmatch(r"[0-9a-f]{40}", head_oid):
    sys.stderr.write(f"astra-merge: PR #{pr_num} has invalid headRefOid {head_oid!r}\n")
    sys.exit(1)

def parse_iso_ts(val):
    if not isinstance(val, str):
        return None
    s = val.strip()
    if not s:
        return None
    if s.endswith("Z") or s.endswith("z"):
        s = s[:-1] + "+00:00"
    m = re.match(r"^(\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2})(?:\.(\d+))?(.*)$", s)
    if not m:
        return None
    base_dt, frac, tz = m.groups()
    if frac:
        frac = (frac + "000000")[:6]
        s = f"{base_dt}.{frac}{tz}"
    else:
        s = f"{base_dt}{tz}"
    try:
        dt = datetime.datetime.fromisoformat(s)
    except ValueError:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=datetime.timezone.utc)
    return dt.timestamp()

if not skip_review:
    reviews = data.get("reviews")
    if not isinstance(reviews, list):
        sys.stderr.write(f"astra-merge: PR #{pr_num} payload missing reviews list\n")
        sys.exit(1)

    verdict_re = re.compile(r"^[ \t>*`-]*Verdict[ \t*`]*:[ \t*`]*(approve|changes)\b", re.IGNORECASE | re.MULTILINE)
    reviewed_re = re.compile(r"^[ \t>*`-]*Reviewed[ \t*`]*:[ \t*`]*([0-9a-f]{7,40})\b", re.IGNORECASE | re.MULTILINE)

    events = []
    for idx, item in enumerate(reviews):
        if not isinstance(item, dict):
            continue
        submitted_raw = item.get("submittedAt")
        ts = parse_iso_ts(submitted_raw)
        if ts is None:
            continue
        body = item.get("body")
        if not isinstance(body, str) or not body.strip():
            continue
        vm = verdict_re.search(body)
        sm = reviewed_re.search(body)
        if not vm or not sm:
            continue
        verdict = vm.group(1).lower()
        sha = sm.group(1).lower()
        # Tie-break: changes sorts after approve (1 > 0) so simultaneous verdicts fail closed.
        events.append((ts, 1 if verdict == "changes" else 0, idx, verdict, sha, str(submitted_raw)))

    if not events:
        sys.stderr.write(
            f"astra-merge: no submitted review with Verdict and Reviewed lines found on PR #{pr_num}\n"
        )
        sys.exit(1)

    events.sort(key=lambda e: (e[0], e[1], e[2]))
    _, _, _, latest_verdict, latest_sha, latest_at = events[-1]

    if latest_verdict != "approve":
        sys.stderr.write(
            f"astra-merge: latest submitted review on PR #{pr_num} is Verdict: {latest_verdict} "
            f"(submittedAt={latest_at}, Reviewed={latest_sha})\n"
        )
        sys.exit(1)

    sha_ok = False
    if len(latest_sha) == 40:
        sha_ok = (latest_sha == head_oid)
    else:
        proc = subprocess.run(
            ["git", "-C", repo_root, "rev-parse", "--verify", "--quiet", f"{latest_sha}^{{commit}}"],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        resolved = proc.stdout.strip().lower()
        sha_ok = (proc.returncode == 0 and resolved == head_oid)

    if not sha_ok:
        sys.stderr.write(
            f"astra-merge: latest approve review on PR #{pr_num} Reviewed={latest_sha} "
            f"does not resolve to PR headRefOid={head_oid}\n"
        )
        sys.exit(1)

# A print worker cannot provide a Claude mod receipt. Bind evidence to the
# most recent dispatch and the PR SHA, never to text in a terminal answer.
lanes = Path(repo_root) / ".astraler/state/lanes"
ticket = sys.argv[4]
latest = {}
for path in (lanes / "rex").glob("*/record.json"):
    row = json.loads(path.read_text())
    key = row["key"]
    if key not in latest or latest[key]["dispatched_at"] < row["dispatched_at"]:
        latest[key] = row
builder = latest.get("ticket:" + ticket)
if builder:
    if skip_review:
        sys.exit("astra-merge: Rex requires a submitted review")
    if builder["state"] != "answered" or builder["branch"] != head_ref or builder["head"] != head_oid:
        sys.exit("astra-merge: Rex Builder has not handed back this PR head")
    mode = builder["qa_required"]
    if mode != "none":
        qa = latest.get("qa:" + ticket)
        if (not qa or qa["state"] != "answered" or qa["head"] != head_oid
                or qa["dispatched_at"] <= events[-1][0]):
            sys.exit("astra-merge: Rex requires independent QA at this SHA after approval")
        report = lanes / f"qa-{ticket}.md"
        if not report.is_file() or report.stat().st_mtime < qa["dispatched_at"]:
            sys.exit("astra-merge: missing or stale Rex QA report")
        text = report.read_text()
        verdicts = re.findall(r"^[ \t>*]*Verdict:[ \t*]*(PASS|CONCERNS|FAIL)\b", text, re.I | re.M)
        reviewed = re.findall(r"^[ \t>*]*Reviewed:[ \t*`]*([0-9a-f]{40})\b", text, re.I | re.M)
        modes = re.findall(r"^[ \t>*]*Mode:[ \t*]*(walk|probe|verify)\b", text, re.I | re.M)
        if (len(verdicts) != 1 or verdicts[0].upper() == "FAIL" or reviewed != [head_oid]
                or [m.lower() for m in modes] != [mode]):
            sys.exit("astra-merge: expected Rex QA mode, full SHA and PASS or CONCERNS")

print(head_oid)
print(head_ref)
print(base_ref)
'

if ! PR_META="$(printf '%s' "$PR_JSON" | "$PYTHON_BIN" -c "$VERIFY_PY" "$PR" "$ROOT" "$SKIP_REVIEW_CHECK" "$TICKET_ID")"; then
  exit 1
fi

HEAD_OID="$(printf '%s\n' "$PR_META" | sed -n '1p')"
PR_BASE_REF="$(printf '%s\n' "$PR_META" | sed -n '3p')"

if [ -z "$BASE" ]; then
  BASE="${PR_BASE_REF:-${BASE_BRANCH:-main}}"
fi
if [ -z "$MOVED" ]; then
  MOVED="PR #${PR} merged"
fi
if [ "$SQUASH" -eq 1 ]; then
  MERGE_FLAG="--squash"
else
  MERGE_FLAG="--merge"
fi

# ---------------------------------------------------------------------------
# Dry-run: safety & review checks passed; print planned commands without mutating
# ---------------------------------------------------------------------------
if [ "$DRY_RUN" -eq 1 ]; then
  echo "astra-merge: DRY-RUN (steps 1-2 verified; no mutations will be performed)"
  if [ -n "$GATE_CMD" ]; then
    printf '  [gate] (cd %q && bash -c %q)\n' "$ROOT" "$GATE_CMD"
  fi
  printf '  [merge] gh pr merge %q %s --match-head-commit %q\n' "$PR" "$MERGE_FLAG" "$HEAD_OID"
  printf '  [sync] git -C %q fetch origin %q --prune && git -C %q merge --ff-only %q\n' \
    "$ROOT" "$BASE" "$ROOT" "origin/${BASE}"
  if [ -f "$ROOT/scripts/ticket-done.sh" ]; then
    printf '  [ticket-done] (cd %q && BASE_BRANCH=%q bash scripts/ticket-done.sh %q --moved %q)\n' \
      "$ROOT" "$BASE" "$TICKET_ID" "$MOVED"
  fi
  if [ -n "$TERMINAL" ]; then
    printf '  [terminal] orca terminal close --terminal %q --tab --json || true\n' "$TERMINAL"
  fi
  if [ -n "$TAB" ]; then
    printf '  [tab] herdr tab close %q || true\n' "$TAB"
  fi
  if [ -n "$WORKTREE" ]; then
    if [ -f "$ROOT/scripts/release-worktree-resources.sh" ]; then
      printf '  [release] (cd %q && bash scripts/release-worktree-resources.sh %q)\n' "$ROOT" "$WORKTREE"
    fi
    printf '  [worktree] git -C %q worktree remove %q\n' "$ROOT" "$WORKTREE"
  fi
  printf 'ASTRA_MERGE_DRY_RUN ticket=%s pr=%s sha=%s base=%s strategy=%s\n' \
    "$TICKET_ID" "$PR" "$HEAD_OID" "$BASE" "${MERGE_FLAG#--}"
  exit 0
fi

# ---------------------------------------------------------------------------
# Step 3: Optional project merge-gate command
# ---------------------------------------------------------------------------
if [ -n "$GATE_CMD" ]; then
  if ! (cd "$ROOT" && bash -c "$GATE_CMD"); then
    echo "astra-merge: gate command failed; merge aborted" >&2
    exit 1
  fi
fi

# ---------------------------------------------------------------------------
# Step 4: Merge locked to approved SHA
# ---------------------------------------------------------------------------
gh pr merge "$PR" "$MERGE_FLAG" --match-head-commit "$HEAD_OID"

# ---------------------------------------------------------------------------
# Step 5: Fast-forward local base
# ---------------------------------------------------------------------------
git -C "$ROOT" fetch origin "$BASE" --prune
CUR_BRANCH="$(git -C "$ROOT" symbolic-ref --quiet --short HEAD 2>/dev/null || true)"
if [ "$CUR_BRANCH" = "$BASE" ]; then
  git -C "$ROOT" merge --ff-only "origin/$BASE"
else
  git -C "$ROOT" fetch origin "${BASE}:${BASE}"
fi

# ---------------------------------------------------------------------------
# Step 6: Tracker write-back
# ---------------------------------------------------------------------------
if [ -f "$ROOT/scripts/ticket-done.sh" ]; then
  (cd "$ROOT" && BASE_BRANCH="$BASE" bash scripts/ticket-done.sh "$TICKET_ID" --moved "$MOVED")
fi

# ---------------------------------------------------------------------------
# Step 7: Safe worker cleanup (only for explicitly provided targets)
# ---------------------------------------------------------------------------
if [ -n "$TERMINAL" ]; then
  if [ -n "${ORCA_TERMINAL_HANDLE:-}" ] && [ "$TERMINAL" = "$ORCA_TERMINAL_HANDLE" ]; then
    echo "astra-merge: REFUSED — --terminal '${TERMINAL}' matches current ORCA_TERMINAL_HANDLE" >&2
    exit 2
  fi
  orca terminal close --terminal "$TERMINAL" --tab --json || true
fi

if [ -n "$TAB" ]; then
  if [ -n "${HERDR_TAB_ID:-}" ] && [ "$TAB" = "$HERDR_TAB_ID" ]; then
    echo "astra-merge: REFUSED — --tab '${TAB}' matches current HERDR_TAB_ID" >&2
    exit 2
  fi
  herdr tab close "$TAB" || true
fi

if [ -n "$WORKTREE" ]; then
  if [ -f "$ROOT/scripts/release-worktree-resources.sh" ]; then
    (cd "$ROOT" && bash scripts/release-worktree-resources.sh "$WORKTREE")
  fi
  git -C "$ROOT" worktree remove "$WORKTREE"
fi

# ---------------------------------------------------------------------------
# Step 8: Structured summary
# ---------------------------------------------------------------------------
printf 'ASTRA_MERGE_OK ticket=%s pr=%s sha=%s base=%s strategy=%s\n' \
  "$TICKET_ID" "$PR" "$HEAD_OID" "$BASE" "${MERGE_FLAG#--}"
