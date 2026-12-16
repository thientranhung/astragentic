#!/usr/bin/env bash
# Stage an immutable Astraler harness release inside a target repository.
#
# This is deliberately NOT the semantic installer. Its entire job is to copy this package
# into `<target>/.astraler/releases/<version>/` and stop. It edits no project file, so a
# staging run is always safe to repeat and always safe to abandon.
#
# The semantic half runs afterwards: an agent reads ADAPT-HARNESS.md and integrates the
# release using project context, the previously applied release, and this candidate.
#
# Two properties this script is responsible for:
#   IDEMPOTENT   an identical rerun re-stages nothing and says so.
#   IMMUTABLE    a release directory, once written, is a fixed record of what was shipped.
#                Changed content at an unchanged VERSION is refused, because the adaptation
#                agent reads that directory as the manifest of what the package contained,
#                and --apply's three-way arbitration compares against it.
set -euo pipefail

HARNESS_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Route explicitly before any legacy checks or source normalization.
RUNTIME=claude
RUNTIME_ARGS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --runtime) RUNTIME="${2:?--runtime requires claude, omp or codex}"; shift 2 ;;
    *) RUNTIME_ARGS+=("$1"); shift ;;
  esac
done
case "$RUNTIME" in
  codex) exec python3 "$HARNESS_ROOT/runtimes/codex/stage.py" "${RUNTIME_ARGS[@]}" ;;
  claude|omp) set -- "${RUNTIME_ARGS[@]+"${RUNTIME_ARGS[@]}"}" ;;
  *) echo "Unknown runtime: $RUNTIME (claude | omp | codex)" >&2; exit 2 ;;
esac
RUNTIME_FLAG=""
if [ "$RUNTIME" = omp ]; then RUNTIME_FLAG=" --runtime omp"; fi
PAYLOAD="$HARNESS_ROOT/harness"
# TWO LAYOUTS, because this script now ships INSIDE a release. The package keeps its prompts
# under `prompts/`; staging flattens them to the release root, so the copy that lands in
# `.astraler/releases/<v>/` finds `ADAPT-HARNESS.md` beside itself and no `prompts/` at all.
# Shipping the installer without teaching it that made the fix inert exactly where it was sent.
if [ -f "$HARNESS_ROOT/prompts/ADAPT-HARNESS.md" ]; then
  ADAPT_PROMPT="$HARNESS_ROOT/prompts/ADAPT-HARNESS.md"
  UNINSTALL_PROMPT="$HARNESS_ROOT/prompts/UNINSTALL-HARNESS.md"
  ADOPTION_SKILLS="$HARNESS_ROOT/prompts/adoption-skills"
else
  ADAPT_PROMPT="$HARNESS_ROOT/ADAPT-HARNESS.md"
  UNINSTALL_PROMPT="$HARNESS_ROOT/UNINSTALL-HARNESS.md"
  ADOPTION_SKILLS="$HARNESS_ROOT/adoption-skills"
fi
RELEASE_NOTES="$HARNESS_ROOT/RELEASE-NOTES.md"
VERSION="$(cat "$HARNESS_ROOT/VERSION")"

for REQUIRED in "$PAYLOAD" "$ADAPT_PROMPT" "$UNINSTALL_PROMPT" "$ADOPTION_SKILLS" "$RELEASE_NOTES" \
                "$HARNESS_ROOT/README.md" "$HARNESS_ROOT/check-requirements.sh"; do
  [ -e "$REQUIRED" ] || { echo "ERROR: package is incomplete, missing $REQUIRED" >&2; exit 1; }
done

# The release notes own this version's semantic intent, and the adaptation agent is told to
# read them first. A heading that does not match VERSION means one of the two was bumped
# without the other, and the agent would read the wrong release's intent.
if ! grep -qx "# \(Astragentic\|Astraler Harness\) $VERSION" "$RELEASE_NOTES"; then
  echo "ERROR: RELEASE-NOTES.md needs a heading '# Astragentic $VERSION' (or '# Astraler Harness $VERSION')." >&2
  exit 1
fi

# Skills that exist in both .agents/skills/ and .claude/skills/ must be byte-identical,
# except for known-divergent pairs that carry legitimate adapter differences. A fix landing
# in one copy but not the other is invisible to the runtime that loads the other — measured
# three times across two skills, each found in the field rather than at staging (AST-093).
SKILL_SYNC_FAIL=0
# ALLOWLIST A PAIR ONLY WHILE IT ACTUALLY DIVERGES. No pair diverges today: `codex-arm`, the
# last one, is now byte-identical in both trees. A dead exemption masks any future drift in
# exactly the pair it names, so an entry that no longer describes a real difference is worse
# than no allowlist, and an unused one fails the validation loop below.
# To add one: name EXACT FILE PAIRS as space-separated `<skill>/<file>` entries
# (e.g. DIVERGENT_ALLOWLIST="my-skill/SKILL.md other-skill/WATCHING.md"), never a skill
# directory. Exempting a directory skipped every file under it, so an auxiliary runtime file
# could sit missing or drifted in one tree indefinitely while the SKILL.md files stayed
# legitimately different — the exemption covering more than the difference it was granted for.
DIVERGENT_ALLOWLIST=""
# EVERY FILE, not just SKILL.md. WATCHING.md, CLEANUP.md and project-status-sync.sh are all
# loaded at runtime and none of them was compared.
for agents_file in "$PAYLOAD/.agents/skills"/*/*; do
  [ -f "$agents_file" ] || continue
  skill_name="$(basename "$(dirname "$agents_file")")"
  base_name="$(basename "$agents_file")"
  claude_file="$PAYLOAD/.claude/skills/$skill_name/$base_name"
  case " $DIVERGENT_ALLOWLIST " in *" $skill_name/$base_name "*) continue ;; esac
  if [ ! -f "$claude_file" ]; then
    echo "ERROR: .agents/skills/$skill_name/$base_name has no .claude/ twin" >&2
    echo "  A file present in one tree and absent from the other is unreachable on the" >&2
    echo "  runtime that loads the other tree, and the old check skipped it silently." >&2
    SKILL_SYNC_FAIL=1
    continue
  fi
  if ! diff -q "$agents_file" "$claude_file" >/dev/null 2>&1; then
    echo "ERROR: .agents/skills/$skill_name/$base_name differs from its .claude/ twin" >&2
    diff "$agents_file" "$claude_file" | sed 's/^/    /' >&2
    SKILL_SYNC_FAIL=1
  fi
done
# The reverse direction: a skill or file that exists only under .claude/ was invisible,
# because the loop above never iterated that tree.
for claude_file in "$PAYLOAD/.claude/skills"/*/*; do
  [ -f "$claude_file" ] || continue
  skill_name="$(basename "$(dirname "$claude_file")")"
  base_name="$(basename "$claude_file")"
  case " $DIVERGENT_ALLOWLIST " in *" $skill_name/$base_name "*) continue ;; esac
  if [ ! -f "$PAYLOAD/.agents/skills/$skill_name/$base_name" ]; then
    echo "ERROR: .claude/skills/$skill_name/$base_name has no .agents/ twin" >&2
    SKILL_SYNC_FAIL=1
  fi
done
# VALIDATE EVERY ALLOWLISTED PAIR BEFORE EXEMPTING IT. Both sync loops skip an allowlisted
# pair before asking whether its twin exists, so deleting either copy left the check green —
# the exemption hiding exactly the missing-twin case the reverse loop was added to catch.
# A pair must EXIST on both sides and must ACTUALLY differ, or the exemption is a defect.
for pair in $DIVERGENT_ALLOWLIST; do
  a="$PAYLOAD/.agents/skills/$pair"
  c="$PAYLOAD/.claude/skills/$pair"
  skill_name="$pair"
  if [ ! -f "$a" ] || [ ! -f "$c" ]; then
    echo "ERROR: allowlisted pair '$pair' is missing on one side" >&2
    echo "  An exemption may not stand in for a file that is not there." >&2
    SKILL_SYNC_FAIL=1
    continue
  fi
  if diff -q "$a" "$c" >/dev/null 2>&1; then
    echo "ERROR: '$skill_name' is in DIVERGENT_ALLOWLIST but the copies are identical" >&2
    echo "  Remove it from the allowlist — it is masking future drift in this pair." >&2
    SKILL_SYNC_FAIL=1
  fi
done
[ "$SKILL_SYNC_FAIL" -eq 0 ] || {
  echo >&2
  echo "Sync the copies before staging. A fix in one but not the other is unreachable" >&2
  echo "on the runtime that loads the other copy." >&2
  exit 1
}

# Role-adapter parity by role name (8.0.0): every Claude adapter under .claude/agents/<role>.md
# must have a matching Agy adapter under .agents/agents/<role>/agent.md, and vice versa.
# Not byte-identical: Agy adapters declare explicit `tools:` frontmatter for write/read-only gating.
AGENT_PARITY_FAIL=0
for claude_agent in "$PAYLOAD/.claude/agents"/*.md; do
  [ -f "$claude_agent" ] || continue
  role_name="$(basename "$claude_agent" .md)"
  agy_agent="$PAYLOAD/.agents/agents/$role_name/agent.md"
  if [ ! -f "$agy_agent" ]; then
    echo "ERROR: .claude/agents/$role_name.md has no .agents/agents/$role_name/agent.md adapter" >&2
    AGENT_PARITY_FAIL=1
  fi
done
for agy_dir in "$PAYLOAD/.agents/agents"/*; do
  [ -d "$agy_dir" ] || continue
  role_name="$(basename "$agy_dir")"
  if [ ! -f "$agy_dir/agent.md" ]; then
    echo "ERROR: .agents/agents/$role_name/ is missing agent.md" >&2
    AGENT_PARITY_FAIL=1
  fi
  if [ ! -f "$PAYLOAD/.claude/agents/$role_name.md" ]; then
    echo "ERROR: .agents/agents/$role_name/agent.md has no .claude/agents/$role_name.md twin" >&2
    AGENT_PARITY_FAIL=1
  fi
done
[ "$AGENT_PARITY_FAIL" -eq 0 ] || {
  echo >&2
  echo "Keep .claude/agents/<role>.md and .agents/agents/<role>/agent.md in role-name parity before staging." >&2
  exit 1
}

# Auto-update the ledger header count from actual content before staging.
# A hand-maintained count in a file copied wholesale on every release is a tax every
# downstream project pays when it drifts — measured: two consecutive releases shipped with
# a stale header, and the adapted project had to fix it twice.
LEDGER="$PAYLOAD/.agents/memory/recurring-failure-modes.md"
if [ -f "$LEDGER" ]; then
  ACTUAL_COUNT=$(grep -c '^### AST-' "$LEDGER")
  FIRST_AST=$(grep -m1 -oE 'AST-[0-9]+' "$LEDGER" | head -1)
  LAST_AST=$(grep -oE '^### AST-[0-9]+' "$LEDGER" | tail -1 | grep -oE 'AST-[0-9]+')
  WITHDRAWN=$(grep -c 'withdrawn' "$LEDGER" | head -1)
  if [ "$WITHDRAWN" -gt 0 ]; then
    HEADER_NEW="Status: current · $ACTUAL_COUNT entries ($FIRST_AST … $LAST_AST, 067 withdrawn) · AST-001…034 carried into 1.0.0 unchanged"
  else
    HEADER_NEW="Status: current · $ACTUAL_COUNT entries ($FIRST_AST … $LAST_AST) · AST-001…034 carried into 1.0.0 unchanged"
  fi
  HEADER_OLD=$(sed -n '3p' "$LEDGER")
  if [ "$HEADER_OLD" != "$HEADER_NEW" ]; then
    sed -i '' "3s|.*|$HEADER_NEW|" "$LEDGER"
    echo "Ledger header auto-updated: $ACTUAL_COUNT entries ($FIRST_AST … $LAST_AST)"
  fi
fi

APPLY=0
PLAN=0
ARGS=()
for a in "$@"; do
  case "$a" in
    --apply) APPLY=1 ;;
    --plan)  APPLY=1; PLAN=1 ;;
    *) ARGS+=("$a") ;;
  esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"

TARGET="${1:-}"
[ -n "$TARGET" ] || {
  echo "Usage: $0 <target-repo-path> [--runtime claude|omp|codex] [--project-name NAME] [--plan|--apply]" >&2
  echo "  (default)  stage only — edits no project file" >&2
  echo "  --plan     show what --apply would write; writes nothing" >&2
  echo "  --apply    write the payload in; owner files kept, diverged paths reported" >&2
  exit 2
}
shift

PROJECT_NAME=""
while [ $# -gt 0 ]; do
  case "$1" in
    --project-name) PROJECT_NAME="${2:?--project-name needs a value}"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

[ -d "$TARGET" ] || { echo "Target does not exist: $TARGET" >&2; exit 2; }
TARGET="$(cd "$TARGET" && pwd)"
if [ -z "$PROJECT_NAME" ]; then
  EXISTING="$TARGET/.astraler/PROJECT_NAME"
  if [ -f "$EXISTING" ]; then
    PROJECT_NAME="$(cat "$EXISTING")"
  else
    PROJECT_NAME="$(basename "$TARGET")"
  fi
fi

# WHICH CHECKOUT — this stages to a FIXED path under $TARGET, and nothing about git stops it
# from landing in a checkout that some other session is holding. Measured 2026-08-20: an
# adaptation agent was given its own worktree so the two sessions would stop colliding, the
# release was staged into the MAIN checkout anyway, and the agent's merge aborted on a
# CANDIDATE it had never touched and an untracked releases/ directory it had never written.
# A worktree stops git operations from colliding; it does nothing about a tool writing to a
# fixed disk path (AST-106, now landing on the stager itself — AST-117).
#
# So: stage into the checkout that will RUN the adaptation, and if a session is resident in
# the target, tell it before staging. The warning below exists because that is knowable here
# and the operator usually is not thinking about it.
if command -v git >/dev/null 2>&1 && git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1; then
  WT_COUNT="$( { git -C "$TARGET" worktree list 2>/dev/null || true; } | wc -l | tr -d ' ')"
  if [ "${WT_COUNT:-1}" -gt 1 ]; then
    echo "NOTE: $TARGET has $WT_COUNT checkouts (worktrees). Staging writes to THIS one:"
    echo "        $TARGET/.astraler/"
    echo "      If the session doing the adaptation works in a different worktree, the"
    echo "      candidate will not be in its tree, and its merge will meet files it never"
    echo "      wrote. Stage into that checkout instead, or tell the resident session first."
    echo
  fi
fi

STATE_ROOT="$TARGET/.astraler"
RELEASES_DIR="$STATE_ROOT/releases"
RELEASE_DIR="$RELEASES_DIR/$VERSION"
CANDIDATE_FILE="$STATE_ROOT/CANDIDATE"
# The applied version has ONE home, and it is ADAPT-HARNESS section 7's:
# .astraler/state/applied-version. 2.3.30 invented .astraler/APPLIED beside it, and on a
# project carrying both they disagreed immediately - state/ said 2.3.3 while APPLIED said
# 2.3.32. Two homes for one fact, in the package that keeps saying so.
APPLIED_FILE="$STATE_ROOT/state/applied-version"
PROJECT_NAME_FILE="$STATE_ROOT/PROJECT_NAME"

# A plan must not replace a different candidate or create project state.
if [ "$PLAN" -eq 1 ]; then
  STAGING_DIR="$(mktemp -d)"
else
  mkdir -p "$RELEASES_DIR"
  STAGING_DIR="$(mktemp -d "$STATE_ROOT/staging.XXXXXX")"
fi
cleanup() { [ ! -d "$STAGING_DIR" ] || rm -rf "$STAGING_DIR"; }
trap cleanup EXIT

cp -R "$PAYLOAD" "$STAGING_DIR/harness"
# The general form of the same rule: anything the PACKAGE's own git ignores inside the payload
# is local residue, not payload. Measured on 2.20.2: the engine writes
# `.claude-plugin/types/` beside the dispatch mod when a session loads it (with its own
# `.gitignore: *`), cp -R shipped it, and the adopter's installer reported those five files as
# "ignored by your project" — ignored by the release's own rule, and never meant to ship.
# 7.0.1: only when the package IS its git's top level. A staged release under a project's
# .astraler/releases/<v>/ sits inside the PROJECT's git, whose `/.astraler/*` rule marks every
# payload file ignored, and this filter emptied the staging copy (one project, 2026-11-27:
# `.astraler/releases/7.0.0/install.sh . --plan` exit 1, ledger-index.sh missing).
if [ "$(git -C "$HARNESS_ROOT" rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$HARNESS_ROOT" && pwd -P)" ]; then
  git -C "$HARNESS_ROOT" ls-files --others --ignored --exclude-standard -z -- "$PAYLOAD" 2>/dev/null \
    | while IFS= read -r -d '' IGN; do
        REL="${IGN#harness/}"
        [ -n "$REL" ] && [ "$REL" != "$IGN" ] && rm -rf "$STAGING_DIR/harness/$REL"
      done || true
fi
# TRACKER SKILLS: ship the one the project names. The package keeps all three adapters as
# source, but a project runs one tracker, and the other two were loaded into every payload
# for nothing (measured 2026-10-18: github Read 35 times in 30 days, jira and linear 0).
# `docs/agents/issue-tracker.md` names the tracker (the contract in tracker-contract.md); it is
# read for the capitalised words GitHub / Jira / Linear. Exactly one named -> the project gets
# that one. None named or several named (a fresh target with no file, or a doc that compares
# trackers) -> all three, and adoption picks later. THE STAGED RELEASE KEEPS ALL THREE: the
# release directory is immutable and compared byte-for-byte on every restage, so a selection
# made at staging time breaks the moment the project writes its tracker doc and restages the
# same version (found by the 4.1.0 arm). The selection is made at --apply, below, on the copy.
tracker_named() { # -> github|jira|linear, or empty when none or several are named
  local doc="$TARGET/docs/agents/issue-tracker.md" named="" n=0 pair
  [ -f "$doc" ] || { echo ""; return; }
  # 6.1.24: an adapter named by its skill name wins over the words. One project's doc names
  # `jira-issue-tracker` and says the tracker "moved from Linear to Jira": the words counted two
  # and the project got all three adapters.
  named="$(grep -o -E '\b(github|jira|linear)-issue-tracker\b' "$doc" | sort -u)"
  if [ -n "$named" ] && [ "$(printf '%s\n' "$named" | wc -l | tr -d ' ')" = 1 ]; then echo "${named%-issue-tracker}"; return; fi
  named=""
  for pair in GitHub:github Jira:jira Linear:linear; do
    if grep -qw "${pair%%:*}" "$doc"; then named="${pair##*:}"; n=$((n+1)); fi
  done
  [ "$n" -eq 1 ] && echo "$named" || echo ""
}
# ADOPTION-TIME SKILLS ship beside ADAPT-HARNESS.md, not in the payload: adaptation reads them
# once, no session loads them afterwards.
[ -d "$ADOPTION_SKILLS" ] && cp -R "$ADOPTION_SKILLS" "$STAGING_DIR/adoption-skills"
cp "$ADAPT_PROMPT"                    "$STAGING_DIR/ADAPT-HARNESS.md"
# Staged beside its mirror, and for the same reason the release directory is immutable: removal
# is classified against THIS release's bytes, so the prompt that does the classifying has to be
# the one that shipped with them.
cp "$UNINSTALL_PROMPT"                "$STAGING_DIR/UNINSTALL-HARNESS.md"
# Derive badges and quickstart versions only in the shipped README. The source
# may be an owner's checkout, a shared cache or a prior immutable release.
sed -E "s|badge/version-[0-9]+\.[0-9]+\.[0-9]+-blue|badge/version-$VERSION-blue|g; \
        s|badge/failure_modes-[0-9]+_measured-red|badge/failure_modes-${ACTUAL_COUNT:-0}_measured-red|g; \
        s#releases/[0-9]+\.[0-9]+\.[0-9]+/(ADAPT-HARNESS\.md|ADAPT-RUNTIME\.md|check-requirements\.sh)#releases/$VERSION/\\1#g; \
        s|bash -s -- [0-9]+\.[0-9]+\.[0-9]+|bash -s -- $VERSION|g" \
  "$HARNESS_ROOT/README.md" > "$STAGING_DIR/README.md"
cp "$RELEASE_NOTES"                   "$STAGING_DIR/RELEASE-NOTES.md"
cp "$HARNESS_ROOT/check-requirements.sh" "$STAGING_DIR/check-requirements.sh"
# ...and into the PAYLOAD, so adaptation lands it in the project's scripts/ beside
# check-reachability.py. Staged-only was asymmetric: one self-check survived in the repo and
# the other lived solely inside .astraler/releases/, which a project may legitimately ignore —
# so deleting that directory took the repo's own doctor with it (AST-059). One source file
# here, copied to two destinations; the package keeps a single home for it.
cp "$HARNESS_ROOT/check-requirements.sh" "$STAGING_DIR/harness/scripts/check-requirements.sh"
# REGENERATE THE DERIVED FILES AGAINST THE STAGED TREE, not the source tree. The line above
# INJECTS a file the source does not have at that path, and it cites ledger entries — so an
# index generated from the source is stale for the payload by exactly those citations, and the
# staging gate below then refuses the release. Measured downstream: five rows short, and the
# immutability rule correctly refused an in-place repair, leaving `--plan` and `--apply` both
# unreachable for the release that shipped it. Derived files are derived from what SHIPS.
bash "$STAGING_DIR/harness/scripts/ledger-index.sh" >/dev/null 2>&1 || true
python3 "$STAGING_DIR/harness/scripts/ledger-rules.py" "$STAGING_DIR" >/dev/null 2>&1 || true
cp "$HARNESS_ROOT/VERSION"            "$STAGING_DIR/VERSION"
# STAGE THE INSTALLER ITSELF. Every "Upgrade from" note and ADAPT-HARNESS tell an operator to
# run `./install.sh <target> --apply`, and the staged release did not contain one — so the
# arbitration logic, the owner-path rules and any fix to them were unreachable from the only
# place the instructions point at. A downstream project reported it after computing arbitration
# BY HAND because there was nothing to run. An instruction that names a file the release does
# not ship is the class commit 037c847 was written to close, arriving one directory over.
cp "$HARNESS_ROOT/install.sh"         "$STAGING_DIR/install.sh"
cp "$HARNESS_ROOT/verify-release.py"  "$STAGING_DIR/verify-release.py"
# Templates are optional: 1.0.0 ships none, because the adaptation agent derives project
# docs from the repo itself rather than scaffolding them. Staged when a later version adds
# them, so this line needs no revisit then.
[ -d "$HARNESS_ROOT/templates" ] && cp -R "$HARNESS_ROOT/templates" "$STAGING_DIR/templates"
[ -f "$HARNESS_ROOT/astragentic.sh" ] && cp "$HARNESS_ROOT/astragentic.sh" "$STAGING_DIR/astragentic.sh"
# The shared adapter is independent of the optional Codex distribution.
ROUTER="$(dirname "$ADAPT_PROMPT")/ADAPT-RUNTIME.md"
if [ -f "$ROUTER" ]; then
  cp "$ROUTER" "$STAGING_DIR/ADAPT-RUNTIME.md"
elif [ "$RUNTIME" = omp ]; then
  echo "ERROR: OMP setup requires ADAPT-RUNTIME.md in this release." >&2
  exit 1
fi
if [ -f "$ROUTER" ] && [ -d "$HARNESS_ROOT/runtimes/codex" ]; then
  mkdir -p "$STAGING_DIR/runtimes"
  cp -R "$HARNESS_ROOT/runtimes/codex" "$STAGING_DIR/runtimes/codex"
  [ ! -f "$HARNESS_ROOT/get.sh" ] || cp "$HARNESS_ROOT/get.sh" "$STAGING_DIR/get.sh"
fi
# Source snapshots have no Git ignore metadata. Clean only the staging copy.
find "$STAGING_DIR" -type d \( -name __pycache__ -o \
  -path '*/harness/.claude/skills/astragentic-dispatch/.claude-plugin/types' \) -prune -exec rm -rf {} +
find "$STAGING_DIR" \( -name '.DS_Store' -o -name '*.py[co]' \) -delete

# THE SELF-CHECKS RUN HERE, at staging. Commit 54c85c2 kept them out of role contracts on
# purpose — a rule in a contract is read every time a role starts, and most projects never
# edit the harness. That argument holds, and it leaves exactly one moment where the cadence
# belongs: the release. This script already refuses to stage on a bad RELEASE-NOTES heading
# and on skill-sync drift; it ran none of the three checks written to catch the rest.
SELFCHECK_FAIL=0
# Invoke each check DIRECTLY with quoted arguments. Storing them as strings and running an
# unquoted "$cmd" field-splits a root like `/tmp/Astraler Repo` into two arguments, and all
# four checks then fail on a perfectly valid checkout — a gate that refuses correct installs
# teaches its operator to bypass it.
run_selfcheck() {  # $1 = label, rest = argv
  _label="$1"; shift
  if ! _out="$("$@" 2>&1)"; then
    echo "ERROR: $_label failed — the release does not ship until it passes" >&2
    printf '%s\n' "$_out" | sed 's/^/    /' >&2
    SELFCHECK_FAIL=1
  fi
}
echo "Astragentic $VERSION: checking staged files, documentation and ledger ($RUNTIME)" >&2
run_selfcheck check-reachability python3 "$HARNESS_ROOT/harness/scripts/check-reachability.py" "$HARNESS_ROOT"
run_selfcheck docs-staleness     bash    "$HARNESS_ROOT/harness/scripts/docs-staleness-audit.sh" "$HARNESS_ROOT"
# These two run against the STAGED tree: it is what a project receives, and it differs from the
# source by the injected check-requirements.sh above.
run_selfcheck ledger-index       bash    "$STAGING_DIR/harness/scripts/ledger-index.sh" --check
run_selfcheck ledger-rules       python3 "$STAGING_DIR/harness/scripts/ledger-rules.py" "$STAGING_DIR" --check
# The suite reproduces every invocation-shape defect this package has shipped — INCLUDING three
# that stage releases, so it invokes this script. Without the guard below that is unbounded
# recursion, which is what the first attempt did: install.sh -> selftest -> install.sh, until a
# timeout. The comment warning about nesting was already written when I wrote the bug.
if [ -z "${ASTRALER_IN_SELFTEST:-}" ] && [ "$SELFCHECK_FAIL" -eq 0 ]; then
  proof=0
  python3 "$HARNESS_ROOT/verify-release.py" "$STAGING_DIR" "$VERSION" || proof=$?
  case "$proof" in
    0)
      echo "Astragentic $VERSION: verified upstream regression coverage; checking local $RUNTIME runtime" >&2
      run_selfcheck launcher python3 "$STAGING_DIR/harness/scripts/astra-launch.py" --help
      if [ "$RUNTIME" = omp ]; then
        run_selfcheck omp omp --version
        run_selfcheck extension node --check "$STAGING_DIR/harness/scripts/hook-omp.mjs"
      else
        run_selfcheck plugin claude plugin validate "$STAGING_DIR/harness/.claude/skills/astragentic-dispatch"
        for hook in session.start session.receive turn.complete 'tool.call{tool=Bash}'; do
          if ! grep -Fq "$hook" <<<"$_out"; then
            echo "ERROR: Claude plugin missing $hook" >&2
            SELFCHECK_FAIL=1
          fi
        done
      fi ;;
    3)
      echo "Astragentic $VERSION: no verified upstream result; running full selftest (may take several minutes)" >&2
      ASTRALER_IN_SELFTEST=1 ASTRALER_SELFTEST_RUNTIME="$RUNTIME" run_selfcheck selftest bash "$HARNESS_ROOT/harness/scripts/selftest.sh" ;;
    *) exit "$proof" ;;
  esac
fi
[ "$SELFCHECK_FAIL" -eq 0 ] || {
  echo >&2
  echo "Three checks, run together on purpose: they catch different classes, and a release" >&2
  echo "that ran only one shipped defects of the other two." >&2
  exit 1
}

echo "Astragentic $VERSION: comparing release and project files" >&2
if [ -d "$RELEASE_DIR" ]; then
  if diff -qr "$STAGING_DIR" "$RELEASE_DIR" >/dev/null 2>&1; then
    echo "Astraler release $VERSION is already staged and unchanged."
  else
    echo "ERROR: staged release $VERSION differs from this package source." >&2
    echo >&2
    echo "  staged at: $RELEASE_DIR" >&2
    echo >&2
    echo "Releases are immutable: the adaptation agent reads that directory as the record" >&2
    echo "of what $VERSION shipped, and --apply arbitrates against it. Bump VERSION and add a" >&2
    echo "matching RELEASE-NOTES.md heading before staging changed content." >&2
    echo >&2
    echo "Differences:" >&2
    diff -qr "$STAGING_DIR" "$RELEASE_DIR" 2>&1 | sed "s|$STAGING_DIR|<package>|g; s|$RELEASE_DIR|<staged>|g; s|^|  |" >&2
    exit 1
  fi
elif [ "$PLAN" -eq 1 ]; then
  RELEASE_DIR="$STAGING_DIR"
else
  mv "$STAGING_DIR" "$RELEASE_DIR"
  echo "Staged Astraler release $VERSION at $RELEASE_DIR"
fi

if [ "$PLAN" -eq 0 ]; then
  printf '%s\n' "$VERSION"      > "$CANDIDATE_FILE"
  printf '%s\n' "$PROJECT_NAME" > "$PROJECT_NAME_FILE"
fi


# ---------------------------------------------------------------------------
# --apply: write the PAYLOAD straight into the project.
#
# The default run still edits no project file. --apply is the opt-in that skips semantic
# adaptation for files a release overwrites wholesale anyway — role contracts, adapters,
# skills, scripts, the ledger. Making an agent read a 20k-word prompt to "integrate" a file
# that gets replaced whole is latency, not safety.
#
# What it will NOT do, and why:
#   - OWNER FILES are never overwritten. `.agents/orchestrator.md` carries the owner's runtime
#     and model rows (AST-041), and `.claude/settings.json` carries owner-tuned Claude hooks.
#     Written only when absent.
#   - A payload path the PROJECT has diverged on is reported, never overwritten. A project can
#     author a file at a path the payload only starts shipping later, and overwriting it is
#     silent data loss (ADAPT-HARNESS §4).
# ---------------------------------------------------------------------------
if [ "$APPLY" -eq 1 ]; then
  echo
  if [ "$PLAN" -eq 1 ]; then
    echo "--plan: what an --apply would do to $TARGET (nothing is written)"
  else
    echo "--apply: writing payload into $TARGET"
  fi
  echo

  # Scaffold: written once, never overwritten.
  OWNER_PATHS=".agents/orchestrator.md .claude/settings.json"
  # The arbiter for "did the project change this, or did the package?" is the release the
  # project last received. `state/applied-version` records it — but a project may predate
  # project adapted before that has a full harness and no marker. Fall back to the newest
  # staged release below this one: it is what the project was last given, whatever integrated it.
  PREV_VERSION="$(cat "$APPLIED_FILE" 2>/dev/null || true)"
  if [ -z "$PREV_VERSION" ] || [ ! -d "$RELEASES_DIR/$PREV_VERSION/harness" ]; then
    # `|| true` because grep exits 1 when nothing survives the filter, and under
    # `set -euo pipefail` that status reaches the assignment and kills the script — silently,
    # mid-run, with no diagnostic. The state that triggers it is ordinary: a project whose
    # applied-version names a release it no longer has staged, and no older one staged either,
    # which is every project that prunes or gitignores `.astraler/releases/`. Measured on a
    # 2.6.1 project taking 2.7.0: `--apply` printed its header, wrote nothing, and exited 1
    # without a word. An operator reads that as done.
    PREV_VERSION="$(ls "$RELEASES_DIR" 2>/dev/null | grep -v "^$VERSION\$" \
      | sort -t. -k1,1n -k2,2n -k3,3n | tail -1 || true)"
    if [ -n "$PREV_VERSION" ]; then
      echo "  (applied-version names a release that is not staged — comparing against $PREV_VERSION)"
      echo
    else
      echo "  NO BASELINE: no staged release to compare against, so every project file that"
      echo "  differs from this one is a CONFLICT rather than an update. That is the safe"
      echo "  reading and it is noisy on purpose — nothing is overwritten without you saying so."
      echo
    fi
  fi
  PREV_DIR="$RELEASES_DIR/$PREV_VERSION/harness"
  [ -n "$PREV_VERSION" ] && [ -d "$PREV_DIR" ] || PREV_DIR=""

  N_NEW=0; N_UPD=0; N_SAME=0; N_OWNER=0; N_CONFLICT=0; N_KEPT=0; NEW_PATHS=""
  CONFLICTS=""
  TRACKER_ONLY="$(tracker_named)"; N_SKIP_TRACKER=0
  if [ -n "$TRACKER_ONLY" ]; then echo "Tracker skill: ${TRACKER_ONLY}-issue-tracker only (docs/agents/issue-tracker.md names it); the other two stay in the release, not the project"
  else echo "Tracker skill: all three (docs/agents/issue-tracker.md absent or names none or several)"; fi

  while IFS= read -r SRC; do
    REL="${SRC#$RELEASE_DIR/harness/}"
    # One tracker skill per project (4.1.0): the two the project did not name are not copied.
    case "$REL" in
      .agents/skills/*-issue-tracker/*|.claude/skills/*-issue-tracker/*)
        _tk="${REL#*/skills/}"; _tk="${_tk%%-issue-tracker/*}"
        if [ -n "$TRACKER_ONLY" ] && [ "$_tk" != "$TRACKER_ONLY" ]; then N_SKIP_TRACKER=$((N_SKIP_TRACKER+1)); continue; fi ;;
      # 9.0.0 (Zero-Sediment Memory): keep the 151 KB raw narrative ledger in the staged release
      # archive (.astraler/releases/<v>/harness/.agents/memory/) for audit/self-checks, and ship
      # only the distilled RULES.md + INDEX.md into the project's git tree.
      .agents/memory/recurring-failure-modes.md)
        continue ;;
    esac
    DST="$TARGET/$REL"

    # owner files: only when absent
    OWNED=0
    # Exact match OR directory prefix: an entry naming a directory has to
    # own every file under it, or the scaffold rule protects the name and not the contents.
    for o in $OWNER_PATHS; do
      case "$REL" in "$o"|"$o"/*) OWNED=1 ;; esac
    done
    if [ "$OWNED" -eq 1 ]; then
      if [ -e "$DST" ]; then
        echo "  owner   $REL (kept — yours)"; N_OWNER=$((N_OWNER+1))
        # Keeping the owner's file is right for their TUNING and wrong for the HOOK SET: hooks
        # are safety machinery the release ships, so a project that keeps its copy keeps the
        # hooks it had on install day and is told nothing. Measured on a 2.7.10 project: the
        # release carried a hook event the project lacked, this branch printed "kept — yours",
        # and the missing hook was invisible. Report the gap; merging is ADAPT-HARNESS §4's job,
        # because only a reader can tell an owner's deliberate removal from a stale copy.
        if [ "$REL" = ".claude/settings.json" ] && [ "$RUNTIME" = omp ]; then
          if ! cmp -s "$SRC" "$DST"; then
            echo "          ACTION: review Claude hooks against the candidate; OMP leaves existing settings untouched."
          fi
        elif [ "$REL" = ".claude/settings.json" ]; then
          MISSING_HOOKS="$(python3 - "$SRC" "$DST" <<'PY' 2>/dev/null || true
import json, sys
def events(p):
    try:
        with open(p) as f: return set(json.load(f).get("hooks", {}))
    except Exception: return None
ship, proj = events(sys.argv[1]), events(sys.argv[2])
# None means unreadable/unparseable — say nothing rather than claim every hook is missing.
if ship is not None and proj is not None:
    print(" ".join(sorted(ship - proj)))
PY
)"
          # EVENT NAMES ARE NOT ENOUGH, and that gap is the whole point of this advisory. A
          # release that adds a hook SCRIPT under an event the project ALREADY declares shows
          # no missing event, so the branch below says nothing and the owner keeps a file with
          # none of the new machinery in it. Measured 2026-09-16: 2.10.0 registers
          # hook-tracker-status.py on SessionStart; a project already had SessionStart for the
          # contract re-arm, so the only signal it would ever have received was silence.
          MISSING_SCRIPTS=""
          for _hs in "$RELEASE_DIR"/harness/scripts/hook-*.py; do
            [ -f "$_hs" ] || continue
            _hb="$(basename "$_hs")"
            # Only a script the shipped settings.json names belongs in it: hook-agy.py is wired
            # from .agents/agents/<role>/hooks.json, and --plan named it as a possible removal
            # on every upgrade (one downstream project, 9.0.12).
            grep -q "$_hb" "$SRC" 2>/dev/null || continue
            grep -q "$_hb" "$DST" 2>/dev/null || MISSING_SCRIPTS="$MISSING_SCRIPTS $_hb"
          done
          # MERGE WHAT CANNOT BE A DELIBERATE REMOVAL. A hook event, or a hook script under an
          # event, that the project has never had — absent from its file AND from the previously
          # applied release (or no previous release at all, the greenfield case) — is not
          # something the owner took out; it is machinery the project never received. Those are
          # merged here, additively: every owner key and every existing hook entry untouched,
          # each addition named. What a PREVIOUS release shipped and the project lacks may be a
          # deliberate removal, so it stays an ACTION for ADAPT-HARNESS §4's reader. Measured
          # 2026-10-10 on a greenfield install: Claude Code had already written a settings.json
          # (permissions), the file read as owner-kept, all four events were reported missing,
          # and the adapting agent handed the owner the merge as a to-do.
          MERGED_EVENTS=""; MERGED_SCRIPTS=""
          if { [ -n "$MISSING_HOOKS" ] || [ -n "$MISSING_SCRIPTS" ]; } && [ "$PLAN" -eq 0 ]; then
            _MERGE_OUT="$(python3 - "$SRC" "$DST" "${PREV_DIR:-}" <<'PY' 2>/dev/null || true
import json, sys, os
src, dst, prev = sys.argv[1], sys.argv[2], sys.argv[3]
def load(p):
    try:
        with open(p) as f: return json.load(f)
    except Exception: return None
def scripts_of(entries):
    out = set()
    for e in entries or []:
        for h in (e or {}).get("hooks", []) or []:
            cmd = str((h or {}).get("command", ""))
            for tok in cmd.replace("/", " ").replace('"', " ").split():
                if tok.startswith("hook-") and tok.endswith(".py"): out.add(tok)
    return out
ship, proj = load(src), load(dst)
if not isinstance(ship, dict) or not isinstance(proj, dict): sys.exit(0)
prev_hooks = {}
if prev:
    pv = load(os.path.join(prev, ".claude", "settings.json"))   # PREV_DIR already ends in /harness
    if isinstance(pv, dict) and isinstance(pv.get("hooks"), dict): prev_hooks = pv["hooks"]
ph = proj.setdefault("hooks", {})
if not isinstance(ph, dict): sys.exit(0)
with open(dst) as f: dst_text = f.read()
merged_ev, merged_sc, remaining_ev, remaining_sc = [], [], [], []
for ev, entries in (ship.get("hooks", {}) or {}).items():
    if ev not in ph:
        if ev in prev_hooks: remaining_ev.append(ev); continue
        ph[ev] = entries; merged_ev.append(ev); continue
    # event exists: add entries whose scripts the file never names, unless a previous release had them
    prev_sc = scripts_of(prev_hooks.get(ev))
    for e in entries or []:
        sc = scripts_of([e])
        missing = [x for x in sc if x not in dst_text]
        if not missing: continue
        if any(x in prev_sc for x in missing): remaining_sc.extend(missing); continue
        ph[ev].append(e); merged_sc.extend(missing)
if merged_ev or merged_sc:
    with open(dst, "w") as f:
        json.dump(proj, f, indent=2, ensure_ascii=False); f.write("\n")
print(" ".join(merged_ev)); print(" ".join(merged_sc)); print(" ".join(remaining_ev)); print(" ".join(sorted(set(remaining_sc))))
PY
)"
            MERGED_EVENTS="$(printf '%s\n' "$_MERGE_OUT" | sed -n 1p)"
            MERGED_SCRIPTS="$(printf '%s\n' "$_MERGE_OUT" | sed -n 2p)"
            MISSING_HOOKS="$(printf '%s\n' "$_MERGE_OUT" | sed -n 3p)"
            MISSING_SCRIPTS="$(printf '%s\n' "$_MERGE_OUT" | sed -n 4p)"
          fi
          if [ -n "$MERGED_EVENTS$MERGED_SCRIPTS" ]; then
            echo "          MERGED into your file (owner keys and existing hooks kept):"
            [ -n "$MERGED_EVENTS" ]  && echo "            events:  $MERGED_EVENTS"
            [ -n "$MERGED_SCRIPTS" ] && echo "            scripts: $MERGED_SCRIPTS"
          fi
          if [ -n "$MISSING_SCRIPTS" ]; then
            echo "          ACTION: this release ships hook script(s) your copy never names, and a"
            echo "          previous release did ship them, so this may be your own removal:"
            echo "         $MISSING_SCRIPTS"
            echo "          Decide, and if they belong, copy their entries from the candidate's .claude/settings.json."
          fi
          if [ -n "$MISSING_HOOKS" ]; then
            echo "          ACTION: this release ships hook event(s) your copy has no entry for,"
            echo "          and a previous release did ship them, so this may be your own removal:"
            echo "          $MISSING_HOOKS"
            echo "          Merge them in, keeping your own keys and hooks (ADAPT-HARNESS §4)."
          fi
        fi
        # The same defect one file over, and it swallowed this package's OWN headline fix.
        # 2.9.0 is titled "a rule reaches every runtime, or it reaches one" and its central
        # change was the compaction rules landing in all five `.codex/profiles/*.config.toml`.
        # Those are scaffold, so every already-adapted project hit the branch above, printed
        # "kept — yours", and received none of it — silently, while the receipt said the
        # upgrade was clean. An owner file protects the owner's TUNING (model, effort); it was
        # never meant to protect a stale copy from a safety fix the owner cannot see.
        #
        # Report, never merge: only a reader can tell an owner's deliberate edit from a copy
        # that has simply fallen behind. The arbiter is the same one the payload branch uses —
        # if the release changed this file since the project's last one, there is something
        # new in it by definition.
        if [ -n "$PREV_DIR" ] && [ -f "$PREV_DIR/$REL" ] && ! cmp -s "$PREV_DIR/$REL" "$SRC"; then
          echo "          ACTION: this release CHANGED this scaffold file since $PREV_VERSION,"
          echo "          and your copy was kept, so that change is not in your tree."
          echo "          Diff it and merge everything that is not your own tuning:"
          echo "            diff \"$PREV_DIR/$REL\" \"$SRC\""
        fi
      else
        [ "$PLAN" -eq 1 ] || { mkdir -p "$(dirname "$DST")"; cp "$SRC" "$DST"; }
        echo "  NEW     $REL (owner file, scaffolded — fill its <set-me> rows)"; N_NEW=$((N_NEW+1)); NEW_PATHS="$NEW_PATHS$REL
"
      fi
      continue
    fi

    if [ ! -e "$DST" ]; then
      [ "$PLAN" -eq 1 ] || { mkdir -p "$(dirname "$DST")"; cp "$SRC" "$DST"; }
      echo "  NEW     $REL"; N_NEW=$((N_NEW+1)); NEW_PATHS="$NEW_PATHS$REL
"; continue
    fi

    if cmp -s "$SRC" "$DST"; then N_SAME=$((N_SAME+1)); continue; fi

    # Differs. Did the PROJECT diverge, or is this just a newer payload?
    # The previous applied release is the arbiter: if the project's copy still matches what
    # the last release shipped, the project never touched it and this is a clean upgrade.
    # Three-way, and the first branch is the one a two-way check gets wrong: when the package
    # has shipped no change since the prior release, a project's edit is not a conflict — there
    # is nothing to reconcile it against. Measured on a real upgrade: five .codex profiles the
    # owner had filled in reported CONFLICT while the release carried no change to any of them.
    if [ -n "$PREV_DIR" ] && [ -f "$PREV_DIR/$REL" ] && cmp -s "$PREV_DIR/$REL" "$SRC"; then
      echo "  kept    $REL (yours; release ships no change here)"; N_KEPT=$((N_KEPT+1))
    elif [ -n "$PREV_DIR" ] && [ -f "$PREV_DIR/$REL" ] && cmp -s "$PREV_DIR/$REL" "$DST"; then
      [ "$PLAN" -eq 1 ] || cp "$SRC" "$DST"; echo "  UPDATED $REL"; N_UPD=$((N_UPD+1))
    elif [ -z "$PREV_DIR" ]; then
      # No arbiter at all, and the file already exists and differs. Whether the project wrote
      # it or an older payload did is unknowable here, so this fails CLOSED. Overwriting on a
      # guess is the silent-data-loss case ADAPT-HARNESS §4 measured.
      echo "  CONFLICT $REL — exists and differs, no prior release to compare; NOT overwritten"
      CONFLICTS="$CONFLICTS$REL"$'\n'; N_CONFLICT=$((N_CONFLICT+1))
    else
      echo "  CONFLICT $REL — project diverged from $PREV_VERSION; NOT overwritten"
      CONFLICTS="$CONFLICTS$REL"$'\n'; N_CONFLICT=$((N_CONFLICT+1))
    fi
  done < <(find "$RELEASE_DIR/harness" -type f ! -name '.DS_Store' | sort)

  # DELETIONS. The loop above iterates the CANDIDATE's files and therefore has no concept of a
  # path the PREVIOUS release carried and this one does not. A RENAME is invisible to it as a
  # deletion: 2.7.6 renamed `ledger-rules.sh` to `.py`, an apply wrote the new name and left
  # the old, and the adapted project carried two byte-identical copies of one script under two
  # names. Nothing downstream catches it either — `check-payload-drift` does not watch it, and
  # the integration check cannot, because a file the release does not ship is not a file that
  # DIFFERS from the release. Left alone, every rename this package ever makes leaves a fossil
  # in every adapted repo, forever.
  #
  # Reported, not removed: a project may have adopted the old path on purpose, and deleting
  # files during an upgrade is how an upgrade destroys work. The operator decides.
  # BASELINE IS EVERY OLDER RELEASE ON DISK, not just the applied one. A rename is only visible
  # on the single upgrade step that performs it, so comparing `applied - candidate` misses it
  # for ANY project that skips a release — which is the case this package exists to serve, and
  # was the situation of the project that found this. Verified downstream by restoring the real
  # fossil and re-running: the applied-only baseline still answered 0.
  #
  # The union of every staged release older than the candidate is what a project may actually
  # be carrying, and it costs one extra walk of directories already on disk.
  N_GONE=0; GONE=""
  # 7.0.1: a path the Codex overlay's manifest owns is that installer's, not a leftover of this
  # payload. `.codex/agents/astragentic-*.toml` left harness/ in 4.0.0 and came back rendered by
  # runtimes/codex/install.py; reported here as "deleted upstream", and removing it fails the
  # Codex doctor (one project, 2026-11-27: 2 of 3 deleted-upstream lines were these)
  CODEX_OWNED=""
  [ -f "$TARGET/.codex/astragentic/manifest.json" ] && \
    CODEX_OWNED="$(grep -oE '"[^"]+": *"[0-9a-f]{64}"' "$TARGET/.codex/astragentic/manifest.json" | sed -E 's/^"([^"]+)".*/\1/' || true)"
  BASELINE_DIRS=()
  for _d in "$RELEASES_DIR"/*/harness; do
    [ -d "$_d" ] || continue
    _v="$(basename "$(dirname "$_d")")"
    [ "$_v" = "$VERSION" ] && continue
    BASELINE_DIRS+=("$_d")
  done
  if [ "${#BASELINE_DIRS[@]}" -gt 0 ]; then
    while IFS= read -r OLDREL; do
      [ -n "$OLDREL" ] || continue
      [ -e "$RELEASE_DIR/harness/$OLDREL" ] && continue      # still shipped
      [ -e "$TARGET/$OLDREL" ] || continue                    # already gone from the project
      [ -n "$CODEX_OWNED" ] && printf '%s\n' "$CODEX_OWNED" | grep -qxF -- "$OLDREL" && continue   # the Codex overlay's
      # OWNER PATHS ARE EXCLUDED BECAUSE A PROJECT KEEPS ITS OWN — but that reasoning holds
      # only while the path still means something. A retired owner-kept directory would carry
      # its dead name into every adapted repo without a word, so only the two files that have
      # never been renamed stay excluded: the orchestrator and settings.json, both edited by
      # hand every release.
      case "$OLDREL" in .agents/orchestrator.md|.claude/settings.json) continue ;; esac
      GONE="$GONE  $OLDREL"$'\n'; N_GONE=$((N_GONE+1))
    done < <(for _d in "${BASELINE_DIRS[@]}"; do (cd "$_d" && find . -type f ! -name '.DS_Store' | sed 's|^\./||'); done | sort -u)
  fi
  if [ "$N_GONE" -gt 0 ]; then
    echo
    echo "DELETED upstream — an earlier release shipped these, $VERSION does not, and they are"
    echo "still in the project. Usually a rename; check for the new name before removing."
    printf '%s' "$GONE"
    echo "  (not removed automatically: a project may have adopted one of these on purpose)"
  fi

  echo
  echo "  new $N_NEW · updated $N_UPD · unchanged $N_SAME · kept $N_KEPT · owner-kept $N_OWNER · conflicts $N_CONFLICT · deleted-upstream $N_GONE"
  # A NEW payload path the project's .gitignore swallows is written and never committed, so a
  # worktree cut from HEAD does not have it (AST-036) and nothing here said so: a project with
  # a `.agents/skills/*` ignore rule and per-name exceptions lost two new skills this way, and
  # found out at check-requirements after the merge. Say it at the one moment it is cheap.
  if [ -n "$NEW_PATHS" ] && git -C "$TARGET" rev-parse --git-dir >/dev/null 2>&1; then
    # `|| true` twice on purpose: under `set -e` the substitution's status is the last
    # iteration's, and check-ignore answers 1 for every path that is NOT ignored — which is the
    # normal case. 2.20.1 shipped without it and --apply died here, after the summary and before
    # the stamp, on every run.
    IGNORED_NEW="$(printf '%s' "$NEW_PATHS" | while IFS= read -r P; do
      [ -n "$P" ] && git -C "$TARGET" check-ignore -q -- "$P" 2>/dev/null && echo "$P" || true; done || true)"
    if [ -n "$IGNORED_NEW" ]; then
      echo
      echo "  IGNORED — these NEW payload paths match the project's .gitignore, so they will not be"
      echo "  committed and no worktree will see them. Add an allow rule (!path) for each, then commit:"
      printf '%s\n' "$IGNORED_NEW" | sed 's|^|    |'
    fi
  fi
  # --apply lands the payload; ADAPT-HARNESS section 7 still owns the semantic half.
  #
  # DO NOT STAMP OVER OUTSTANDING CONFLICTS. `applied-version` is the arbiter for the NEXT
  # upgrade and the ownership manifest `check-reachability.py` reads. Stamping it while files
  # are unreconciled tells both consumers a release landed cleanly when it did not, and the
  # lie is silent. A run with conflicts leaves the previous marker in place; re-run once the
  # conflicts are resolved, or stamp by hand having decided.
  if [ "$PLAN" -eq 0 ]; then
    # The project's own release view (3.3.0): `.astraler/astragentic.sh update` reads the
    # stamp, asks the remote for its newest tag and prints the gap and the one-liner. One home,
    # beside the state it reads; refreshed with EVERY apply, conflicts or not — a project that
    # stamped by hand after a conflict kept the previous script for a whole release (4.1.1).
    if [ -f "$RELEASE_DIR/astragentic.sh" ]; then
      mkdir -p "$STATE_ROOT"
      cp "$RELEASE_DIR/astragentic.sh" "$STATE_ROOT/astragentic.sh" && chmod +x "$STATE_ROOT/astragentic.sh"
      echo "  .astraler/astragentic.sh written — \`.astraler/astragentic.sh update$RUNTIME_FLAG\` says when a newer release exists."
    fi
    if [ "$N_CONFLICT" -gt 0 ]; then
      echo "  NOTE: applied-version NOT stamped — $N_CONFLICT conflict(s) outstanding."
      echo "        Resolve them, then re-run, or write $VERSION into $APPLIED_FILE by hand."
    else
      mkdir -p "$(dirname "$APPLIED_FILE")"; printf '%s\n' "$VERSION" > "$APPLIED_FILE"
    fi
  fi

  if [ "$N_CONFLICT" -gt 0 ]; then
    echo
    echo "CONFLICTS — the project changed these and so did the package. Decide each:"
    printf '%s' "$CONFLICTS" | sed 's|^|  |'
    echo
    if [ -n "$PREV_DIR" ]; then
      echo "  diff .astraler/releases/$PREV_VERSION/harness/<path> <path>   # what YOU changed"
    fi
    echo "  diff .astraler/releases/$VERSION/harness/<path> <path>   # what the release brings"
  fi

  echo
  if [ "$PLAN" -eq 1 ]; then
    echo "Nothing written. Rerun with$RUNTIME_FLAG --apply to write it."
    exit 0
  fi
  PENDING_FILE="$TARGET/.astraler/state/apply-incomplete"
  if [ "$N_CONFLICT" -gt 0 ]; then
    # LEAVE A DURABLE TRACE, because exit 3 does not survive the moment. A later check has to
    # tell "an apply stopped here" from "a newer release is staged and nobody has started it" —
    # two states that look identical when all you compare is applied-version against CANDIDATE.
    # Collapsing them turned a healthy project's own acceptance gate red the instant someone
    # upstream ran `install.sh`, with no action by that project and nothing wrong with it.
    mkdir -p "$(dirname "$PENDING_FILE")"
    { echo "version: $VERSION"; echo "at: $(date -u +%FT%TZ)"; echo "conflicts:";
      printf '%s' "$CONFLICTS" | sed 's|^|  |'; } > "$PENDING_FILE"
    # PARTIALLY applied, and it must not read as success. The non-conflicting files are
    # already on disk while `applied-version` still names the previous release, so ownership
    # checks run against the old manifest over a hybrid payload. Exit 3 — distinct from 1 so
    # automation can tell "pending arbitration" from "this run failed".
    echo "Payload PARTIALLY applied — $N_CONFLICT conflict(s) outstanding."
    echo "The non-conflicting files are written; applied-version still names the previous"
    echo "release, so this checkout is a hybrid until each conflict above is decided."
    # THE HAND STAMP IS THE NORMAL EXIT, NOT A RARE ONE. A reconciled file differs from both the
    # old release and the new one, so a re-run reports the same CONFLICT for ever: three-way
    # arbitration can never clear it. Measured on the first adopted project, every upgrade with a
    # conflict ended here. The old wording read as an escape for the unusual case.
    echo "Reconcile each one (three-way against .astraler/releases/<applied>/harness). A re-run"
    echo "will report the same CONFLICT for ever, because a reconciled file differs from both"
    echo "releases. So once every conflict is reconciled, this is the normal way out: record each"
    echo "decision in the receipt, stamp $VERSION into .astraler/state/applied-version, AND"
    echo "delete .astraler/state/apply-incomplete — that file is what says the work is not"
    echo "finished, and a stamp alone leaves it behind asserting the opposite."
    exit 3
  fi
  rm -f "$PENDING_FILE"
  if [ "$RUNTIME" = omp ]; then
    echo "Shared payload applied; role assignments unchanged. OMP adaptation and validation still pending."
    echo "Read .astraler/releases/$VERSION/ADAPT-RUNTIME.md completely and execute its OMP route."
    exit 0
  fi
  echo "Payload applied. ADAPT-HARNESS.md still owns the semantic half — the project entry doc,"
  echo "the ledger namespace, and anything above listed as CONFLICT."
  exit 0
fi

NEXT_PROMPT=ADAPT-HARNESS.md
SETUP_AGENT="root Claude Code agent"
if [ -f "$RELEASE_DIR/ADAPT-RUNTIME.md" ]; then
  NEXT_PROMPT=ADAPT-RUNTIME.md
  SETUP_AGENT="current agent (Claude Code, OMP, Codex, or a supported runtime)"
  if [ "$RUNTIME" = omp ]; then SETUP_AGENT="current OMP agent"; fi
fi
cat <<EOF

No project files were changed. The agent-driven install/upgrade is ready.

Give your $SETUP_AGENT this instruction:

  Read .astraler/releases/$VERSION/$NEXT_PROMPT completely and execute it.

It will inspect this project, compare any previously applied release, integrate the
candidate, verify the result by artifact, and record the applied version.

To remove the harness later, the mirror of that instruction is:

  Read .astraler/releases/<applied>/UNINSTALL-HARNESS.md completely and execute it.
EOF
