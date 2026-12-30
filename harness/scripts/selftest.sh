#!/usr/bin/env bash
# selftest.sh — exercise this package's scripts the way they are actually invoked.
#
# WHY THIS EXISTS, and it is one sentence from a downstream project: **every defect a live
# upgrade found lived in the gap between a tested invocation and a real one** (AST-137). Not one
# of them needed a repository with history. They needed a caller that invokes differently than
# the author does — a different cwd, layout, argument position, ref form, or shell.
#
# So this file is not a unit test suite. It is a list of INVOCATION SHAPES, one per defect this
# package has actually shipped, and it fails on the shape rather than on the logic. Every case
# below was a real regression, in the release named beside it.
#
#   selftest.sh            run everything, print a summary, exit 1 on any failure
#   selftest.sh -v         also print each case as it runs
#
# ADDING A CASE: when a defect turns out to be an invocation-shape defect — and they nearly all
# are — add the shape here in the same commit as the fix. A case that reproduces the bug before
# the fix and passes after is worth more than the fix's own comment.
#
# AND THE OPERATIONAL RULE `AST-137` DOES NOT STATE, which the project that found the entry
# supplied afterwards: **every instance of it was caught by making the thing fail on purpose,
# and none by reading.** Restoring a real fossil into a tree and re-running. Passing a
# 40-character SHA instead of a branch name. Editing a payload file and watching the check stay
# green. Building an actual dual-homed symlink. In every case the code had already been read,
# by both of us, and read as correct.
#
# So a case here does not earn its place by asserting the right answer. It earns it by having
# been watched to FAIL first. If you add one that passed on the first run, you have written a
# test for the invocation you already believed in — which is the defect, not the check for it.

set -uo pipefail
VERBOSE=0; [ "${1:-}" = "-v" ] && VERBOSE=1

# LAYOUT-AWARE ROOT (2.7.16). A fixed `../..` is right under harness/scripts/ and lands on the
# repo's PARENT in every adapted project, where scripts/ sits at the root — two upgrade receipts
# in a row reported "46 cases cannot be run downstream". Resolve from where this file IS: the
# package is the tree whose scripts dir is `harness/scripts` with `install.sh` two levels up;
# anything else is an adapted project, where the package-only cases (installer, payload
# fixtures) are SKIPPED BY NAME rather than failing on a path that does not exist.
S="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ "$(basename "$(dirname "$S")")" = harness ] && [ -f "$S/../../install.sh" ]; then
  LAYOUT=package; ROOT="$(cd "$S/../.." && pwd)"
else
  LAYOUT=project; ROOT="$(cd "$S/.." && pwd)"
fi
SKIPPED=0
pkg_only() { # <section name> — true in package layout; otherwise say so and skip
  [ "$LAYOUT" = package ] && return 0
  SKIPPED=$((SKIPPED+1)); echo "  skip $1 — package layout only, not applicable in an adapted project"; return 1
}
PASS=0; FAIL=0; FAILED=""

ok()   { PASS=$((PASS+1)); [ "$VERBOSE" = 1 ] && printf '  ok   %s\n' "$1"; return 0; }
bad()  { FAIL=$((FAIL+1)); FAILED="$FAILED  $1\n"; printf '  FAIL %s\n     %s\n' "$1" "${2:-}"; }
have() { command -v "$1" >/dev/null 2>&1; }
# DEFINED WITH THE OTHER HELPERS, not beside its first caller. It lived inside the reachability
# section for two releases, four hundred lines below the top of the file, so a case added ABOVE
# that point called an undefined function — which in a shell is not an error a reader sees: the
# call returns non-zero and the case reports the FAILURE IT WAS WRITTEN TO CATCH. Measured
# 2026-09-20 on the install.sh fossil case, which passed by hand and failed here for a reason
# that had nothing to do with install.sh.
says() { # <haystack> <needle> — substring, with no pipeline and no exit status in the way
  case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# Evidence stamps go under this run's own TMP: install.sh runs this suite INSIDE this suite, and
# two runs sharing /tmp deleted each other's stamps mid-run (measured as a flaky "spaced path").
export HARNESS_STAMP_ROOT="$TMP/stamps"
# The hook log too (6.1.8): every writer this suite drives (the guard, both SessionStart hooks,
# tracker.sh, the dispatch mod, the nested install run) resolves its path from this variable.
# The mod did not, and 79,256 of the 79,459 REFUSED lines in one machine's live log were this
# suite's fixture key AB-N. A case that tests the default path unsets it under a temp HOME.
export HARNESS_HOOK_LOG="$TMP/hook.log"

# ---------------------------------------------------------------------------------------------
# hook-git-guard — 2.7.0 through 2.7.2 shipped three matchers, each bypassable and over-broad in
# a different way. The guard is an accidental-misuse lint by design; these are the cases that
# define that boundary, and half of them are commands it must NOT touch.
# ---------------------------------------------------------------------------------------------
guard() { # <expected deny|allow|no-opinion> <command>
  local want="$1"; shift
  local out got
  out="$(printf '%s' "$1" | python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash",
                  "tool_input":{"command":sys.stdin.read()}}))' \
    | HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$S/hook-git-guard.py" 2>/dev/null)"
  if [ -n "$out" ]; then got=deny; else got=allow; fi
  [ "$want" = "$got" ] && ok "guard $want: $1" || bad "guard $1" "expected $want, got $got"
}

echo "hook-git-guard — accidental misuse it must catch"
guard deny  'git add -A'
guard deny  'git add .'
guard deny  '/usr/bin/git add -A'                 # absolute exe (2.7.1)
guard deny  'git -c core.quotePath=false add -A'  # global option before subcommand (2.7.1)
guard deny  'cd /x && git add -A'
guard deny  'rm -rf .claude/worktrees/t1'
guard deny  'git worktree add -b b ./rel main'    # relative path (AST-028)

echo "hook-git-guard — correct work it must NOT block"
guard allow 'git add src/a.ts'
guard allow 'git worktree add -b b /tmp/abs main'
guard allow 'git worktree add ~/wt br'                     # ~ expands to absolute (2.7.1)
guard allow 'printf "%s" "rm -rf .claude/worktrees/x"'     # quoted DATA, not a command (2.7.1)
guard allow "printf '%s' ';' echo hi"                      # quoted operator (2.7.2)
guard allow 'grep -rn "git add -A" docs/'
guard allow 'git status --short'
guard deny  'echo "retire the pane (already closed)" && git add -A'  # quoted ( is data: judged

echo "hook-git-guard — a sweeping add is judged even on an unreadable line (4.0.2)"
# Measured downstream: six `git add -A && git commit -m "$(cat <<EOF` lines passed as
# no-opinion in two days while the bare form was refused seven times. The sweep is two words
# at the head of the line; the heredoc that made the line unreadable is the commit message.
guard deny  'git add -A && git commit -m "$(cat <<EOF
feat: thing

body
EOF
)"'
guard deny  'echo "done (ok) $(true)" && git add -A'   # was allow before 4.0.2: unreadable tail, readable sweep
guard deny  'if git add -A; then :; fi'
guard deny  'FOO=bar git add -A'
guard deny  'git add -A -- .'
guard deny  'git add -A .'
guard allow 'git add -A -- apps/server apps/dashboard'   # path-limited: ~100 of 163 downstream refusals were this shape
guard allow 'git add --all src/'
guard allow 'git add -A -- "apps/server"'            # a quoted pathspec is a path
guard deny  'git add -A
git commit -m "$(cat <<EOF
msg
EOF
)"'                                        # two lines: the sweep on line 1, the heredoc on line 2
guard allow 'git commit -m "$(cat <<EOF
docs: say never run git add -A in this repo
EOF
)"'                                         # the words inside the heredoc body are data
guard allow 'echo "$(git add -A)"'          # substitution inside quotes: data to this scan
guard allow 'cat <<EOF
git add -A
EOF'                                        # heredoc body
guard allow 'git add -A.txt'                # a file named -A.txt is a path, not the flag
guard deny  'xargs git add -A'              # a wrapper still runs the sweep (was out of scope before 4.0.2)

echo "hook-git-guard — a recursive rm on a folder the project lives in (9.1.16)"
# One downstream Builder, 2026-12-29: `rm -rf ".../2.PRIVATe"` on a filesystem that ignores case named the
# folder holding every project. The guard logged `allow`. The hook only reads; nothing here is removed.
PR="$TMP/Owner/Priv/proj"; mkdir -p "$PR/scripts" "$PR/build" "$TMP/Owner/Priv/other"
cp "$S/hook-git-guard.py" "$PR/scripts/"
( cd "$PR" && git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init \
  && git worktree add -q -b lane "$TMP/Owner/lane" && ln -s "$TMP/Owner/Priv" build/link ) >/dev/null 2>&1
guard_rm() { # <expected deny|allow> <command>
  local want="$1" out got
  out="$(python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash","cwd":sys.argv[1],
                  "tool_input":{"command":sys.argv[2]}}))' "$PR" "$2" \
    | HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$PR/scripts/hook-git-guard.py" 2>/dev/null)"
  if says "$out" "recursive rm on"; then got=deny; elif [ -z "$out" ]; then got=allow; else got="other: $out"; fi
  [ "$want" = "$got" ] && ok "guard rm $want: ${2//$TMP/TMP}" || bad "guard rm $2" "expected $want, got $got"
}
guard_rm deny  "rm -rf \"$TMP/Owner/Priv\" 2>/dev/null; ls"
guard_rm deny  "rm -rf $PR"
guard_rm deny  "rm -r -f $PR/.git"
guard_rm deny  "rm -rf $TMP/Owner/lane"                 # a checkout outside any worktrees/ folder
guard_rm deny  "rm -rf $TMP/Owner/Priv/*"
guard_rm deny  "cd $PR/build && rm -rf ../.."
guard_rm deny  "rm -rf ~"
guard_rm deny  'rm -rf "$HOME/"'
if [ -d "$TMP/oWNER/pRIV" ]; then
  guard_rm deny "rm -rf $TMP/oWNER/pRIV"
else
  ok "guard rm: wrong-case spelling skipped, this filesystem tells case apart"
fi
guard_rm allow "rm -rf build $PR/node_modules"
guard_rm allow "rm -rf $TMP/Owner/Priv/other"
guard_rm allow "rm -rf build/link"                      # removes the link, not its target
guard_rm allow "rm -f $PR/a.txt"
guard_rm allow "cd /nonexistent-dir; rm -rf build"
guard_rm allow 'rm -rf "$SOMEWHERE"'                    # not judged

echo "hook-git-guard — the paths a refusal suggests are shell-quoted, and a hostile name is a name (4.1.0)"
# The 4.1.0 arm planted `$(printf INJECTED)` as a filename and the suggested command ran it.
HG="$TMP/hostile"; rm -rf "$HG"; mkdir -p "$HG"
( cd "$HG" && git init -q && git config user.email t@t && git config user.name t && echo a > a.txt && git add a.txt && git commit -qm init \
  && echo b >> a.txt && touch '$(printf INJECTED)' && touch -- '-A' && mkdir -p 'd i r' && touch 'd i r/x y.txt' && touch ':(glob)*' ) >/dev/null 2>&1
sugg="$(cd "$HG" && printf '%s' '{"hook_event_name":"PreToolUse","tool_name":"Bash","cwd":"'"$HG"'","tool_input":{"command":"git add -A"}}' \
  | HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$S/hook-git-guard.py" 2>/dev/null \
  | python3 -c 'import sys,json;r=json.load(sys.stdin)["hookSpecificOutput"]["permissionDecisionReason"];i=r.find("git --literal-pathspecs add -- ");print(r[i:] if i>=0 else "")')"
if [ -n "$sugg" ] && ( cd "$HG" && eval "$sugg" >/dev/null 2>&1 && [ "$(git diff --cached --name-only | wc -l | tr -d ' ')" = "5" ] && ! ls INJECTED >/dev/null 2>&1 ); then
  ok "a refusal's suggested command stages the five changed files by name, including \$(…), -A, a space and :(glob)*"
else
  bad "guard suggested paths" "suggestion: '$sugg' — staged $(cd "$HG" && git diff --cached --name-only | wc -l | tr -d ' ') files"
fi

echo "hook-git-guard — a read-only role is refused the repository's write commands (4.2.0)"
# The BA talks and hands off; its contract says never commit/push/merge/dispatch. One
# downstream project shipped that rule as prose on 2026-10-21 with nothing under it. The
# guard reads the role from `agent_type` when the payload carries it, else from the marker
# hook-tracker-status.py writes at SessionStart (SessionStart carries agent_type; measured).
guard_role() { # <expected deny|allow> <extra payload json fields> <command> [guard script]
  local want="$1" extra="$2" cmd="$3" script="${4:-$S/hook-git-guard.py}"; local out got
  out="$(printf '%s' "$cmd" | python3 -c '
import sys, json
extra = json.loads(sys.argv[1])
p = {"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":sys.stdin.read()}}
p.update(extra); print(json.dumps(p))' "$extra" \
    | ASTRAGENTIC_ROLE_MARKER_DIR="$TMP" HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$script" 2>/dev/null)"
  if says "$out" '"permissionDecision": "deny"'; then got=deny; else got=allow; fi
  [ "$want" = "$got" ] && ok "guard($extra) $want: $cmd" || bad "guard role $cmd" "expected $want, got $got: $out"
}
# 7.0.0 — the PR Reviewer judges a PR and never writes the repository: its verdict and findings
# (`gh pr review`, `gh pr comment`) and reads pass; a commit, a push or a PR merge do not.
guard_role deny  '{"agent_type":"pr-reviewer"}' 'git commit -m "fix the finding myself"'
guard_role deny  '{"agent_type":"pr-reviewer"}' 'git push origin builder/AB-1'
guard_role deny  '{"agent_type":"pr-reviewer"}' 'gh pr merge 12 --merge'
guard_role allow '{"agent_type":"pr-reviewer"}' 'gh pr review 12 --comment --body-file /tmp/v.md'
guard_role allow '{"agent_type":"pr-reviewer"}' 'gh pr comment 12 --body "line 40 drops the error"'
guard_role allow '{"agent_type":"pr-reviewer"}' 'git fetch origin && git diff origin/main...HEAD'
guard_role deny  '{"agent_type":"ba"}' 'git commit -m "tidy"'
guard_role deny  '{"agent_type":"ba"}' 'cd /x && git push origin main'
guard_role deny  '{"agent_type":"ba"}' 'git commit -m "$(cat <<EOF
msg
EOF
)"'                                                    # whole text, heredoc included
guard_role deny  '{"agent_type":"ba"}' 'gh pr merge 12 --squash'
guard_role deny  '{"agent_type":"ba"}' 'bash scripts/ticket-done.sh AB-1'
guard_role deny  '{"agent_type":"ba"}' 'herdr agent start --cwd /x claude'
guard_role allow '{"agent_type":"ba"}' 'git log --oneline -5'
guard_role allow '{"agent_type":"ba"}' 'gh issue create --title "AB-9: x" --body-file /tmp/b.md'
# 6.1.27: the BA reproduces a defect in its own local stack and scoped tests; no worktree for it
guard_role allow '{"agent_type":"ba"}' 'cd apps/server && make dev-up DEV_SLUG=ba && go test ./internal/fulfillment/ -run TestRekey'
guard_role deny  '{"agent_type":"ba"}' 'git worktree add /x/.claude/worktrees/ba HEAD'
# 7.0.6: queries that only share a word with a write (nizzy BA, 2026-11-29: merge-base refused 3 times)
guard_role allow '{"agent_type":"ba"}' 'git merge-base --is-ancestor abc123 HEAD'
# 7.0.7 — a subagent's call carries the subagent's agent_type; the pane's marker still binds it
# (stub 2026-11-30: a general-purpose subagent in a BA pane committed). Row 61.
printf 'ba' > "$TMP/astragentic-role-sidSubBA"
guard_role deny  '{"session_id":"sidSubBA","agent_id":"a1","agent_type":"general-purpose"}' 'git commit -m "from a subagent"'
guard_role deny  '{"session_id":"sidSubBA","agent_id":"a1","agent_type":"Explore"}' 'git push origin main'
guard_role allow '{"session_id":"sidSubBA","agent_id":"a1","agent_type":"general-purpose"}' 'git log --oneline -5'
guard_role deny  '{"session_id":"sidSubBA"}' 'git commit -m "the pane itself"'
guard_role allow '{"agent_type":"ba"}' 'git merge-tree --write-tree main HEAD'
guard_role allow '{"agent_type":"ba"}' 'git worktree list --porcelain'
guard_role allow '{"agent_type":"ba"}' 'git stash list'
guard_role allow '{"agent_type":"ba"}' 'git tag --contains abc123'
guard_role deny  '{"agent_type":"ba"}' 'git merge --no-ff feat/x'
guard_role deny  '{"agent_type":"ba"}' 'git stash push -m x'
guard_role deny  '{"agent_type":"ba"}' 'git tag v1.0'
guard_role allow '{"agent_type":"builder"}' 'git commit -m "tidy"'    # the gate is the role's, not everyone's
# the marker path: no agent_type on the call, the SessionStart hook wrote the role for this session
printf '%s' '{"source":"startup","session_id":"sess-ba-1","agent_type":"ba"}' \
  | ASTRAGENTIC_ROLE_MARKER_DIR="$TMP" CLAUDE_PROJECT_DIR="$TMP/stamps" python3 "$S/hook-tracker-status.py" >/dev/null 2>&1
[ "$(cat "$TMP/astragentic-role-sess-ba-1" 2>/dev/null)" = "ba" ] && ok "hook-tracker-status writes the role marker from SessionStart's agent_type" \
  || bad "role marker" "hook-tracker-status did not write $TMP/astragentic-role-sess-ba-1"
guard_role deny  '{"session_id":"sess-ba-1"}' 'git merge builder/AB-1'
guard_role allow '{"session_id":"sess-none"}' 'git merge builder/AB-1'   # no marker, no agent_type: not a BA pane
# 7.0.6 + 9.0.0: the role overlay AND dynamic lane state ride SessionStart, not only the mod's
# prompt.compose (skipped on Team accounts: nizzy, 23 sessions after 7.0.5). Thomas by default,
# the lane's role from ASTRA_DISPATCH or from the record by session id, nothing on resume;
# dynamic notices emit even when no static overlay file exists; registered in settings.
OV="$TMP/overlay-repo"; mkdir -p "$OV/.astraler/project/overlays" "$OV/.astraler/state" "$OV/.agents"; git -C "$OV" init -q
printf 'CANARY-THOMAS\n' > "$OV/.astraler/project/overlays/thomas.md"
printf 'CANARY-QA\n' > "$OV/.astraler/project/overlays/qa.md"
printf 'CANARY-BUILDER\n' > "$OV/.astraler/project/overlays/builder.md"
printf 'pr\n' > "$OV/.astraler/project/review-gate"
printf '## Cross-vendor arm\n\n| Scope | Arm | Claude lens |\n|---|---|---|\n| ticket | no | no |\n' > "$OV/.agents/orchestrator.md"
printf '{"AB-1":{"role":"builder","session_id":"sess-res-1","kind":"quick","review_gate":"pr","pane_id":"p1","dispatcher":"sess-th","dispatcher_name":"thomas-main"}}' > "$OV/.astraler/state/dispatch-record.json"
ovr() { (cd "$OV" && printf '%s' "$1" | env -u ASTRA_DISPATCH CLAUDE_PROJECT_DIR="$OV" ${2:+ASTRA_DISPATCH="$2"} python3 "$S/hook-role-overlay.py" 2>/dev/null); }
o1="$(ovr '{"source":"startup","session_id":"s1"}')"; o2="$(ovr '{"source":"startup","session_id":"s2"}' 'qa:AB-1')"
o3="$(ovr '{"source":"compact","session_id":"sess-res-1"}')"; o4="$(ovr '{"source":"resume","session_id":"s1"}')"
mv "$OV/.astraler/project/review-gate" "$OV/gate"
printf '\n## Active assignments\n| pr-reviewer | codex | demo | high | |\n' >> "$OV/.agents/orchestrator.md"
warnOff="$(ovr '{"source":"startup","session_id":"s1"}')"
mv "$OV/gate" "$OV/.astraler/project/review-gate"
warnOn="$(ovr '{"source":"startup","session_id":"s1"}')"
if says "$warnOff" 'double review risk' && ! says "$warnOn" 'double review risk'; then ok 'reviewer assignment warns only with PR gate off'; else bad 'double review warning' "$warnOff $warnOn"; fi
rm -f "$OV/.astraler/project/overlays/builder.md"
o5="$(ovr '{"source":"startup","session_id":"sess-res-1"}' 'ticket:AB-1')"
if says "$o1" CANARY-THOMAS && says "$o1" 'REVIEW GATE: pr' && says "$o1" 'QUICK LANES: AB-1' \
   && says "$o2" CANARY-QA && ! says "$o2" CANARY-THOMAS \
   && says "$o3" CANARY-BUILDER && says "$o3" 'REVIEW: pr' && says "$o3" 'KIND: quick' && says "$o3" 'ARM: off' && says "$o3" 'CLAUDE LENS: off' && says "$o3" 'thomas-main (sess-th)' \
   && [ -z "$o4" ] && says "$o5" 'REVIEW: pr' && ! says "$o5" CANARY-BUILDER \
   && { [ "$LAYOUT" = project ] && grep -q hook-role-overlay.py "$ROOT/.claude/settings.json" || grep -q hook-role-overlay.py "$ROOT/harness/.claude/settings.json"; }; then
  ok "hook-role-overlay hands thomas/qa/builder their static overlay + dynamic lane state (Team-safe) at startup/compact, even without an overlay file, not on resume (7.0.6 + 9.0.0)"
else bad "role overlay" "thomas=[$o1] qa=[$o2] builder=[$o3] resume=[$o4] dynonly=[$o5]"; fi
# 9.0.3: a Herdr pane has no ASTRA_DISPATCH and, at its first SessionStart, no session id in the
# record; its tab label names the lane (inception gate-IN-649 got thomas.md as a QA, 2026-12-08)
printf '#!/bin/sh\n[ "$1 $2 $3" = "tab get t9" ] && printf %%s %s && exit 0\nexit 1\n' \
  "'{\"result\":{\"tab\":{\"label\":\"qa:IN-649\"}}}'" > "$TMP/fake-herdr"; chmod +x "$TMP/fake-herdr"
hov() { (cd "$OV" && printf '%s' '{"source":"startup","session_id":"fresh-1"}' | env -u ASTRA_DISPATCH -u ORCA_PANE_KEY CLAUDE_PROJECT_DIR="$OV" HERDR_TAB_ID=t9 HERDR_BIN_PATH="$TMP/fake-herdr" python3 "$1" 2>/dev/null); }
o6="$(hov "$S/hook-role-overlay.py")"
sed 's/^    m = re.match(r"^(ticket|spec|qa|review|resident):(.+)$", herdr_tab_label())$/    m = None/' "$S/hook-role-overlay.py" > "$TMP/overlay-no-label.py"
o7="$(hov "$TMP/overlay-no-label.py")"
if says "$o6" CANARY-QA && ! says "$o6" CANARY-THOMAS && says "$o7" CANARY-THOMAS && ! cmp -s "$S/hook-role-overlay.py" "$TMP/overlay-no-label.py"; then
  ok "a fresh Herdr pane takes its role from the tab label (qa:IN-649 -> qa overlay); planted: without the label read it gets thomas (9.0.3)"
else bad "herdr label overlay" "label=[$o6] planted=[$o7]"; fi
# 9.0.8: an Agy pane runs these hooks through hook-agy.py, from its role adapter's hooks.json
# (Agy 1.5.28: any stdout but a deny blocks, so an allow prints nothing; nizzy ran Thomas and
# Builder on Agy 2026-12-10 with no guard and no overlay)
agyh() { (cd "$OV" && printf '%s' "$2" | env -u ASTRA_DISPATCH -u HERDR_TAB_ID -u ORCA_PANE_KEY python3 "${3:-$S/hook-agy.py}" --role "$1" 2>/dev/null); }
apre() { printf '{"hookEventName":"PreToolUse","cwd":"%s","conversationId":"c1","toolCall":{"name":"%s","args":{"CommandLine":"%s"}}}' "$OV" "$1" "$2"; }
a1="$(agyh builder "$(apre run_command 'git add -A')")"
a2="$(agyh builder "$(apre run_command 'echo hi')")"
a3="$(agyh pr-reviewer "$(apre write_file '')")"
a4="$(agyh qa "$(printf '{"hookEventName":"SessionStart","cwd":"%s","conversationId":"c2"}' "$OV")")"
sed 's/^    if isinstance(at, str) and at in AGENT_ROLES:$/    if False:/' "$S/hook-role-overlay.py" > "$TMP/overlay-no-agent.py"
cp "$S/hook-agy.py" "$TMP/hook-agy-planted.py"; cp "$TMP/overlay-no-agent.py" "$TMP/hook-role-overlay.py"; cp "$S/hook-git-guard.py" "$TMP/hook-git-guard.py"
a5="$(agyh qa "$(printf '{"hookEventName":"SessionStart","cwd":"%s","conversationId":"c3"}' "$OV")" "$TMP/hook-agy-planted.py")"
rm -f "$TMP/hook-role-overlay.py" "$TMP/hook-git-guard.py"
wired="$(python3 - "${PAYLOAD_DIR:-$ROOT}" <<'PY'
import json, os, re, sys
base = sys.argv[1]
d = next((p for p in (os.path.join(base, ".agents", "agents"), os.path.join(base, "harness", ".agents", "agents")) if os.path.isdir(p)), None)
bad = []
for role in sorted(os.listdir(d)) if d else []:
    am = open(os.path.join(d, role, "agent.md")).read().split("---")[1]
    try:
        h = json.load(open(os.path.join(d, role, "hooks.json")))["astragentic"]
        ok = re.search(r"^hooks:\n  - hooks.json$", am, re.M) and all(("--role %s" % role) in g["hooks"][0]["command"] for g in h["PreToolUse"]) and ("--role %s" % role) in h["SessionStart"][0]["command"]
    except (OSError, ValueError, KeyError):
        ok = False
    if not ok:
        bad.append(role)
print("ok" if d and not bad else "missing:" + ",".join(bad))
PY
)"
if says "$a1" '"decision": "deny"' && says "$a1" 'git add' && [ -z "$a2" ] && says "$a3" '"decision": "deny"' \
   && says "$a4" injectSteps && says "$a4" CANARY-QA && ! says "$a4" CANARY-THOMAS && says "$a5" CANARY-THOMAS && [ "$wired" = ok ]; then
  ok "an Agy pane's hooks.json runs the git guard (git add -A refused, echo allowed with no output), refuses a PR Reviewer's write_file, and injects its role's overlay; every role adapter wires it; planted: an overlay with no agent_type fallback hands a qa pane thomas (9.0.8)"
else bad "agy hooks" "add=[$a1] echo=[$a2] write=[$a3] start=[$a4] planted=[$a5] wired=[$wired]"; fi
# planted: a guard with the role gate removed lets the BA commit
sed 's/if role in READ_ONLY_ROLES:/if False:/' "$S/hook-git-guard.py" > "$TMP/guard-no-role.py"
guard_role allow '{"agent_type":"ba"}' 'git commit -m "tidy"' "$TMP/guard-no-role.py"
# next batch after 6.1.28: git's -C <dir> before the subcommand, and Orca dispatch (planted
# 2026-11-26: both allowed in a BA pane while `git push` and `herdr agent start` were refused)
guard_role deny  '{"agent_type":"ba"}' 'git -C /x push origin main'
guard_role deny  '{"agent_type":"ba"}' 'orca terminal create --worktree path:/x --command claude'
guard_role deny  '{"agent_type":"quick-builder"}' 'orca worktree create --repo x --name y'

echo "hook-git-guard — the dev pane investigates in its own worktree, never ships (next batch after 6.1.28)"
# A downstream project ran an investigator role from prose; this guard allowed it 7 of 7 git and
# dispatch lines. It commits a draft fix on dev/<slug> in a linked worktree; nothing leaves it.
DG="$TMP/devgate"; rm -rf "$DG"; mkdir -p "$DG"
( cd "$DG" && git init -q -b main r && cd r && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init \
  && git worktree add -q --detach "$DG/r/.claude/worktrees/dev-a" HEAD \
  && git worktree add -q -b dev/x "$DG/r/.claude/worktrees/dev-x" HEAD \
  && git worktree add -q -b builder/y "$DG/r/.claude/worktrees/b-y" HEAD ) >/dev/null 2>&1
dv() { printf '{"agent_type":"dev","cwd":"%s"}' "$1"; }
DR="$DG/r"; DX="$DG/r/.claude/worktrees/dev-x"; DA="$DG/r/.claude/worktrees/dev-a"; DB="$DG/r/.claude/worktrees/b-y"
guard_role deny  "$(dv "$DR")" 'git commit -m t'                       # the main checkout is Thomas's
guard_role deny  "$(dv "$DB")" 'git commit -m t'                       # another pane's worktree
guard_role deny  "$(dv "$DX")" "cd $DB && git commit -m t"
guard_role deny  "$(dv "$DX")" "git -C $DR commit -m t"
guard_role deny  "$(dv "$DA")" 'git commit -m t'                       # detached: switch -c dev/<slug> first
guard_role deny  "$(dv "$DX")" 'git push origin dev/x'
guard_role deny  "$(dv "$DR")" 'git merge dev/x'
guard_role deny  "$(dv "$DR")" 'bash scripts/ticket-done.sh AB-1'
guard_role deny  "$(dv "$DR")" 'herdr pane run p1 claude'
guard_role deny  "$(dv "$DR")" 'gh pr create --fill'
guard_role deny  "$(dv "$DR")" 'gh issue edit 12 --add-label ready'
guard_role deny  "$(dv "$DA")" 'git checkout -b feature/z'
guard_role deny  "$(dv "$DR")" "git worktree add -b builder/z $DR/.claude/worktrees/z HEAD"
guard_role deny  "$(dv "$DR")" 'git reset --hard HEAD~1'
guard_role allow "$(dv "$DX")" 'git commit -m repro'
guard_role allow "$(dv "$DR")" "cd $DX && git commit -m repro"
guard_role allow "$(dv "$DR")" "git worktree add --detach $DR/.claude/worktrees/dev-b HEAD"
guard_role allow "$(dv "$DA")" 'git switch -c dev/a'
guard_role allow "$(dv "$DR")" 'git log --oneline -5'
# the allow path is a real commit: through the whole guard, then git itself
out="$(printf '%s' "$(dv "$DX")" | python3 -c 'import json,sys; p=json.loads(sys.stdin.read()); p.update({"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git commit --allow-empty -m repro"}}); print(json.dumps(p))' \
  | ASTRAGENTIC_ROLE_MARKER_DIR="$TMP" HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$S/hook-git-guard.py" 2>/dev/null)"
if ! says "$out" '"deny"' && git -C "$DX" -c user.email=t@t -c user.name=t commit -q --allow-empty -m repro \
   && [ "$(git -C "$DR" log -1 --format=%s dev/x)" = repro ] && [ "$(git -C "$DR" log -1 --format=%s main)" = init ]; then
  ok "a dev pane's draft commit lands on dev/x and main does not move"
else bad "dev commit" "guard: $out; dev/x=$(git -C "$DR" log -1 --format=%s dev/x 2>&1)"; fi
# planted: a guard with the dev gate removed lets the dev pane push to main
sed 's/if any(r in DEV_ROLES for r in roles):/if False:/' "$S/hook-git-guard.py" > "$TMP/guard-no-dev.py"
guard_role allow "$(dv "$DX")" 'git push origin main' "$TMP/guard-no-dev.py"
# an investigator reads history and gate scripts: these are reads, judged per command, not as text
guard_role allow "$(dv "$DX")" 'git merge-base main HEAD'
guard_role allow "$(dv "$DX")" 'git stash list'
guard_role allow "$(dv "$DX")" 'grep -n ticket-done.sh scripts/*'
guard_role allow "$(dv "$DX")" 'git log --grep "git push" --oneline'
guard_role allow "$(dv "$DX")" "cat > /tmp/findings.md <<'EOF'
the Builder never ran git push here
EOF"                                                   # a heredoc body fed to cat is data
guard_role deny  "$(dv "$DX")" 'x=$(git push origin main)'
guard_role deny  "$(dv "$DX")" 'git stash'
guard_role deny  "$(dv "$DR")" "git worktree remove $DB"              # another pane's worktree
guard_role deny  "$(dv "$DR")" 'orca terminal send --terminal t --text go'
# the marker path: no agent_type on the call, SessionStart wrote dev for this session
printf '%s' '{"source":"startup","session_id":"sess-dev-1","agent_type":"dev"}' \
  | ASTRAGENTIC_ROLE_MARKER_DIR="$TMP" CLAUDE_PROJECT_DIR="$TMP/stamps" python3 "$S/hook-tracker-status.py" >/dev/null 2>&1
guard_role deny  "{\"session_id\":\"sess-dev-1\",\"cwd\":\"$DX\"}" 'git push origin dev/x'
# Orca: messaging stays open for the BA (an inception BA used send|check), dispatch does not;
# the quick pane's own push from the root is its shape
guard_role allow '{"agent_type":"ba"}' 'orca orchestration send --to term_x --subject q --body hi'
guard_role allow '{"agent_type":"ba"}' 'orca orchestration check --terminal term_x'
guard_role deny  '{"agent_type":"ba"}' 'orca orchestration dispatch --task t1 --to term_x'
guard_role allow "{\"agent_type\":\"quick-builder\",\"cwd\":\"$DR\"}" "git -C $DR push origin main"

echo "hook-git-guard — a Builder's push of its own branch passes with a redirect or a quiet flag (9.1.14)"
# 23 refused pushes of the Builder's own branch in 15 sessions, 2026-12-16 to 25, differed from the
# accepted form only by a redirect or `-q`. A quoted '>' is git's own word and hides nothing after it.
BP="$TMP/bpush"; mkdir -p "$BP"; ( cd "$BP" && git init -q -b builder/AB-1 . && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m x )
for bp in 'allow|git push origin builder/AB-1 2>&1 | tail -20' 'allow|git push -q -u origin builder/AB-1 > /tmp/p.log 2>&1' 'allow|git push origin HEAD 2>/dev/null' \
          'deny|git push origin main 2>&1 | tail -3' 'deny|git push origin builder/AB-1 main 2>&1' 'deny|git push --force origin builder/AB-1 2>&1' 'deny|git push origin > builder/AB-1' \
          "deny|git push origin builder/AB-1 '>' --force" "deny|git push origin builder/AB-1 '>' main" "deny|git commit -m '>' --no-verify" "deny|git push origin builder/AB-1 \\> main"; do
  bp_out="$(cd "$BP" && python3 -c 'import json,sys;print(json.dumps(dict(hook_event_name="PreToolUse",tool_name="Bash",agent_type="builder",tool_input=dict(command=sys.argv[1]))))' "${bp#*|}" | python3 "$S/hook-git-guard.py" 2>&1)"
  case "$bp_out" in *'"deny"'*) bp_got=deny ;; '') bp_got=allow ;; *) bp_got="?" ;; esac
  [ "$bp_got" = "${bp%%|*}" ] && ok "builder push ${bp%%|*}: ${bp#*|}" || bad "builder push" "wanted ${bp%%|*}, got $bp_got: ${bp#*|}"
done

echo "hook-git-guard — the quick pane keeps one git shape, and no write-set (4.3.0, 4.4.0)"
# Six catalog-data commits in 30 days downstream, each paid for as a full Builder ticket to run
# a tool that existed. 4.4.0 dropped the declared write-set (owner, 2026-10-24); what the guard
# still holds is the shape: its own ops/* branch, ff-only onto main, a push of either, no rewrite.
QR="$TMP/quick-repo"; rm -rf "$QR"; mkdir -p "$QR/.astraler/project" "$QR/apps/server/catalog-data" "$QR/apps/server/internal"
( cd "$QR" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init )
quick() { # <expected deny|allow> <command> [guard script]
  local want="$1" cmd="$2" script="${3:-$S/hook-git-guard.py}"; local out got
  out="$(printf '%s' "$cmd" | python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":sys.stdin.read()},"agent_type":"quick-builder","cwd":sys.argv[1]}))' "$QR" \
    | ASTRAGENTIC_ROLE_MARKER_DIR="$TMP" HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$script" 2>/dev/null)"
  if says "$out" '"permissionDecision": "deny"'; then got=deny; else got=allow; fi
  [ "$want" = "$got" ] && ok "quick $want: ${cmd:0:70}" || bad "quick $cmd" "expected $want, got $got: $out"
}
echo x > "$QR/apps/server/catalog-data/images.json"; echo y > "$QR/apps/server/internal/a.go"
echo 'echo ok' > "$QR/.astraler/project/tracker-state.sh"
( cd "$QR" && git add apps/server/catalog-data/images.json apps/server/internal/a.go .astraler/project/tracker-state.sh )
quick allow 'git commit -m "catalog: 12 new images, a fix, a plug"'  # no write-set: data, code and plugs alike
quick deny  'git commit -m "$(cat <<EOF
x
EOF
)"'                                                                   # unreadable around git: refused, not skipped
quick allow 'git merge --ff-only ops/images-1022'
quick deny  'git merge ops/images-1022'
quick deny  'git merge --ff-only builder/AB-1'
quick allow 'git push origin main'
quick allow 'git push -u origin ops/images-1022'
quick deny  'git push origin feature/x'
quick deny  'git push --force origin main'
# 5.1.1 — the base is origin's HEAD: on a master-based project `push origin master` is the fast-forward
# push and `push origin main` is a stranger (inception, 2026-11-01: step 5 could not push master)
QB="$TMP/quick-bare"; rm -rf "$QB"; git init -q --bare -b master "$QB"
( cd "$QR" && git branch -q -M master && git remote add origin "$QB" && git push -q origin master && git remote set-head origin master ) >/dev/null 2>&1
quick allow 'git push origin master'
quick deny  'git push origin main'
( cd "$QR" && git remote remove origin && git branch -q -M main ) >/dev/null 2>&1
quick allow 'git worktree add -b ops/images-1022 /tmp/wt main'
quick deny  'git worktree add -b feat/x /tmp/wt main'
quick deny  'git rebase main'
# 4.6.0 renamed the agent quick-builder; a pane still launched under the old name is gated the same
out="$(printf '%s' 'git rebase main' | python3 -c "import json,sys; print(json.dumps({'hook_event_name':'PreToolUse','tool_name':'Bash','tool_input':{'command':sys.stdin.read()},'agent_type':'quick','cwd':sys.argv[1]}))" "$QR" | ASTRAGENTIC_ROLE_MARKER_DIR="$TMP" HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$S/hook-git-guard.py" 2>/dev/null)"
says "$out" '"permissionDecision": "deny"' && ok "quick deny under the pre-4.6.0 agent name: git rebase main" || bad "quick old name" "a pane launched as 'quick' was not gated: $out"
quick deny  'bash scripts/ticket-done.sh AB-1'
quick allow 'go run ./cmd/curated-images-upload --dir /tmp/imgs && git status --short'
# planted: a guard whose quick gate never runs lets the rebase through
sed 's/if any(r in QUICK_ROLES for r in roles):/if False:/' "$S/hook-git-guard.py" > "$TMP/guard-no-quick.py"
quick allow 'git rebase main' "$TMP/guard-no-quick.py"
( cd "$QR" && git reset -q )

echo "hook-git-guard — the registered wrapper's unreadable-file fallback runs the same guard (4.0.2)"
# Measured downstream: 27 whole-session blocks where python3 could not open the hook file
# ([Errno 1] under ~/Documents: macOS TCC on Python.app, or a sandbox) while the shell could
# stat it, and `onFailure: block` then refused every Bash call. The wrapper now runs the file
# from a shell read; this proves that form reaches the same verdict.
out="$(printf '%s' '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"git add -A"}}' \
  | HARNESS_HOOK_LOG="$TMP/hook.log" python3 -c "$(cat "$S/hook-git-guard.py")" 2>/dev/null)"
says "$out" '"permissionDecision": "deny"' \
  && ok "python3 -c \"\$(cat guard)\" denies git add -A like python3 guard does" \
  || bad "wrapper fallback" "the shell-read form did not deny: $out"

echo "hook-git-guard — a crash is recorded and gives no decision; the log is one line per event, outside /tmp (6.1.8)"
# Planted 2026-11-11: a string `tool_input` raised AttributeError and a lone surrogate raised
# UnicodeEncodeError inside log(), both exit 1, which Claude Code reads as a non-blocking error
# with no trace. Exit code, stdout and the log file are asserted, not the words printed.
CL="$TMP/crash.log"; : > "$CL"
out="$(printf '%s' '{"tool_name":"Bash","tool_input":"git add -A"}' | HARNESS_HOOK_LOG="$CL" python3 "$S/hook-git-guard.py" 2>/dev/null)"; crc=$?
if [ "$crc" -eq 0 ] && [ -z "$out" ] && [ "$(grep -c 'hook-git-guard CRASH(AttributeError)' "$CL")" -eq 1 ]; then
  ok "a payload that crashes the guard exits 0 with no decision and leaves one CRASH line naming the exception"
else
  bad "guard crash" "exit=$crc stdout='$out' log: $(cat "$CL")"
fi
: > "$CL"
out="$(printf '%s' '{"tool_name":"Bash","tool_input":{"command":"git status \ud800"}}' | HARNESS_HOOK_LOG="$CL" python3 "$S/hook-git-guard.py" 2>/dev/null)"; crc=$?
if [ "$crc" -eq 0 ] && [ -z "$out" ] && [ "$(wc -l < "$CL" | tr -d ' ')" -eq 1 ] && [ "$(grep -c 'hook-git-guard allow | git status' "$CL")" -eq 1 ]; then
  ok "a lone surrogate in the command is logged escaped, not raised from log()"
else
  bad "guard log encoding" "exit=$crc stdout='$out' log: $(cat "$CL" 2>/dev/null)"
fi
# The default path, with the override unset, under a HOME of this run's own: the file is
# created (its directory too) and a three-line command is one line.
rm -rf "$TMP/home-guard"; mkdir -p "$TMP/home-guard"
printf '%s' '{"tool_name":"Bash","tool_input":{"command":"git status\ngit log -1\ngit diff"}}' \
  | env -u HARNESS_HOOK_LOG HOME="$TMP/home-guard" python3 "$S/hook-git-guard.py" >/dev/null 2>&1
DL="$TMP/home-guard/.local/state/astragentic/harness-hook-events.log"
if [ -f "$DL" ] && [ "$(wc -l < "$DL" | tr -d ' ')" -eq 1 ] && [ "$(grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' "$DL")" -eq 1 ]; then
  ok "with no override the guard logs under ~/.local/state/astragentic, and a multi-line command is one timestamped line"
else
  bad "guard default log path" "expected one line in $DL, found: $(cat "$DL" 2>/dev/null || echo 'no file')"
fi

echo "hook-git-guard — self-close guard refuses closing this session's own Orca terminal or Herdr tab/pane (8.1.0)"
guard_self_close() { # <want deny|allow> <cmd> [script] [want_substr]
  local want="$1" cmd="$2" script="${3:-$S/hook-git-guard.py}" sub="${4:-}"
  local out got
  out="$(printf '%s' "$cmd" | python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash",
                  "tool_input":{"command":sys.stdin.read()},"cwd":sys.argv[1]}))' "$TMP" \
    | ORCA_TERMINAL_HANDLE=term_SELF HERDR_TAB_ID=tab_SELF HERDR_PANE_ID=pane_SELF \
      HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$script" 2>/dev/null)"
  if [ -n "$out" ]; then got=deny; else got=allow; fi
  if [ "$want" = "$got" ] && { [ -z "$sub" ] || says "$out" "$sub"; }; then
    ok "self-close guard $want: $cmd"
  else
    bad "self-close guard $cmd" "expected $want${sub:+ ($sub)}, got $got: $out"
  fi
}
guard_self_close deny  'git push origin main; orca terminal close --terminal term_SELF --json; echo after' "$S/hook-git-guard.py" 'ORCA_TERMINAL_HANDLE'
guard_self_close deny  '/usr/local/bin/orca terminal close --terminal=term_SELF --tab' "$S/hook-git-guard.py" 'ORCA_TERMINAL_HANDLE'
guard_self_close allow 'orca terminal close --terminal term_WORKER --json'
guard_self_close allow 'echo "orca terminal close --terminal term_SELF --json"'
guard_self_close deny  'herdr tab close tab_SELF' "$S/hook-git-guard.py" 'HERDR_TAB_ID'
guard_self_close deny  'git push origin main && herdr pane close pane_SELF' "$S/hook-git-guard.py" 'HERDR_PANE_ID'
guard_self_close allow 'herdr tab close tab_WORKER'
guard_self_close allow 'herdr pane close pane_WORKER'
sed 's/check_self_close(cmds, cmd)/pass/' "$S/hook-git-guard.py" > "$TMP/guard-no-self-close.py"
guard_self_close allow 'git push origin main; orca terminal close --terminal term_SELF --json; echo after' "$TMP/guard-no-self-close.py"
guard_self_close allow 'herdr tab close tab_SELF' "$TMP/guard-no-self-close.py"
guard_self_close allow 'herdr pane close pane_SELF' "$TMP/guard-no-self-close.py"
# the settings file of the layout this runs in: a project has no harness/ (nizzy, 4.1.0 receipt)
SJ="$ROOT/harness/.claude/settings.json"; [ "$LAYOUT" = project ] && SJ="$ROOT/.claude/settings.json"
if python3 - "$SJ" <<'PY' 2>/dev/null
import json, sys
d = json.load(open(sys.argv[1]))
cmds = [h.get("command", "") for arr in d.get("hooks", {}).values() for m in arr for h in m.get("hooks", [])]
py = [c for c in cmds if "python3" in c]
sys.exit(0 if py and all('exec python3 -c "$(cat "$s")"' in c for c in py) else 1)
PY
then
  ok "settings.json wrappers carry the found-but-unreadable fallback"
else
  bad "wrapper fallback registration" "settings.json has no shell-read fallback for the python hooks"
fi
# 9.0.8 — the launcher's own unittest ran in no suite (9.0.7 changed --effort and --yolo with it
# run by hand). Package layout only: tests/ is not shipped.
if [ "$LAYOUT" = package ] && [ -f "$ROOT/tests/test_astra_launch.py" ]; then
  lt="$(cd "$ROOT" && python3 -m unittest tests.test_astra_launch tests.test_astra_rex 2>&1 | tail -3)"
  if says "$lt" OK && ! says "$lt" FAILED; then ok "astra-launch.py unittest (argv per runtime, Agy effort, --yolo on read-only roles) passes (9.0.8: wired)"
  else bad "astra-launch unittest" "$lt"; fi
fi
# 6.1.8 — the inline SubagentStop command is a log writer too: run as registered, with the
# override unset under a temp HOME, it writes one timestamped line to the default path (2,348
# `HOOK: ` lines in one machine's log began with no timestamp). Package layout only: a project
# keeps its own settings.json, and running an older copy would write to the machine's log.
if [ "$LAYOUT" = package ]; then
  rm -rf "$TMP/home-sub"; mkdir -p "$TMP/home-sub"
  subcmd="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["hooks"]["SubagentStop"][0]["hooks"][0]["command"])' "$SJ" 2>/dev/null)"
  printf '%s' '{"agent_type":"Explore","agent_id":"a1","session_id":"s1"}' | env -u HARNESS_HOOK_LOG HOME="$TMP/home-sub" sh -c "$subcmd" >/dev/null 2>&1
  SL="$TMP/home-sub/.local/state/astragentic/harness-hook-events.log"
  if [ -n "$subcmd" ] && [ "$(grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]+Z HOOK: SubagentStop — type=Explore ' "$SL" 2>/dev/null)" = 1 ]; then
    ok "the registered SubagentStop command writes one timestamped line to the default log path"
  else
    bad "SubagentStop log line" "expected one timestamped line in $SL, found: $(cat "$SL" 2>/dev/null || echo 'no file')"
  fi
fi

# The distinction the shrink was FOR: unsupported structure must record no-opinion, not allow.
if grep -q 'no-opinion' "$TMP/hook.log" 2>/dev/null; then
  ok "guard logs no-opinion distinctly from allow (2.7.4)"
else
  bad "guard no-opinion logging" "expected a no-opinion entry in the fire log"
fi

if pkg_only "argument conventions"; then

# ---------------------------------------------------------------------------------------------
# Argument conventions — 2.7.2's `--check` was positional, and the wrong position exited 0 AND
# REWROTE the file it was asked about. Three scripts, one convention.
# ---------------------------------------------------------------------------------------------
echo "argument conventions — a check must not depend on flag position (2.7.2)"
# NEVER MUTATE THE TREE UNDER TEST. The first version of this case edited the repository's own
# INDEX.md and restored it afterwards, which is fine until a case fails, the script exits early,
# and the restore never runs — leaving the repo dirty and the next staging gate red for a reason
# that has nothing to do with the payload. A selftest that can damage what it inspects is worse
# than no selftest. Work on a throwaway copy of the payload instead.
COPY="$TMP/payload"; mkdir -p "$COPY"
cp -R "$ROOT/harness/.agents" "$ROOT/harness/scripts" "$COPY/" 2>/dev/null
IDX="$COPY/.agents/memory/INDEX.md"
if [ -f "$IDX" ]; then
  cp "$IDX" "$TMP/idx.clean"
  for form in "--check" ". --check" "--check ."; do
    cp "$TMP/idx.clean" "$IDX"; echo '<!-- selftest stale -->' >> "$IDX"
    before="$(shasum "$IDX" | cut -d' ' -f1)"
    (cd "$COPY" && bash "$COPY/scripts/ledger-index.sh" $form >/dev/null 2>&1); rc=$?
    after="$(shasum "$IDX" | cut -d' ' -f1)"
    if [ "$rc" -ne 0 ] && [ "$before" = "$after" ]; then
      ok "ledger-index '$form' fails on stale and writes nothing"
    else
      bad "ledger-index '$form'" "exit=$rc, file $([ "$before" = "$after" ] && echo unchanged || echo REWRITTEN)"
    fi
  done
  # 4.0.1 — bytecode is not a citation. 4.0.0's INDEX.md was generated beside a `__pycache__/`
  # and named `.pyc` files as citing files; the clean clone a project fetches regenerates without
  # them, and the release's own check 5 refused it on every fetch (found by nizzy-ecom, 2026-10-17).
  cp "$TMP/idx.clean" "$IDX"
  mkdir -p "$COPY/scripts/__pycache__"
  printf 'AST-001 AST-028 AST-050\n' > "$COPY/scripts/__pycache__/planted.cpython-314.pyc"
  (cd "$COPY" && bash "$COPY/scripts/ledger-index.sh" >/dev/null 2>&1)
  if grep -q 'cpython' "$IDX"; then
    bad "ledger-index bytecode" "INDEX.md names a .pyc under __pycache__ as a citing file"
  else
    ok "ledger-index ignores __pycache__ bytecode when counting citations"
  fi
  rm -rf "$COPY/scripts/__pycache__"
fi

fi

# ---------------------------------------------------------------------------------------------
# Root resolution — 2.7.0 assumed a fixed depth, which is right under harness/scripts/ and one
# level too high in an adapted project; 2.7.4 then depended on the caller's cwd.
# ---------------------------------------------------------------------------------------------
echo "root resolution — bare, with an explicit root, and from an unrelated cwd (2.7.1, 2.7.2)"
for inv in "bare" "explicit" "elsewhere"; do
  case "$inv" in
    bare)      out="$( (cd "$ROOT" && bash "$S/docs-staleness-audit.sh" 2>&1) )" ;;
    explicit)  out="$( bash "$S/docs-staleness-audit.sh" "$ROOT" 2>&1 )" ;;
    elsewhere) out="$( (cd "$TMP" && bash "$S/docs-staleness-audit.sh" 2>&1) )" ;;
  esac
  case "$out" in
    *"NO ROLE CONTRACTS"*|*"measured nothing"*) bad "docs-staleness $inv" "found no contracts" ;;
    *) ok "docs-staleness $inv" ;;
  esac
done
for inv in "bare" "explicit"; do
  case "$inv" in
    bare)     out="$( (cd "$ROOT" && python3 "$S/ledger-rules.py" --check 2>&1) )" ;;
    explicit) out="$( python3 "$S/ledger-rules.py" "$ROOT" --check 2>&1 )" ;;
  esac
  case "$out" in
    *"not found"*) bad "ledger-rules $inv" "$out" ;;
    *) ok "ledger-rules $inv" ;;
  esac
done

# The one that cost an adaptation step: this file is Python behind a `.sh` name.
# In an adapted project this check needs the staged release manifest; without one it hard-
# fails at check 0 by design, which is not the invocation shape this case is about.
if head -1 "$S/check-reachability.py" | grep -q python && { [ "$LAYOUT" = package ] || [ -d "$ROOT/.astraler/releases" ]; }; then
  # ASSERT THE INTERPRETER RAN, NOT THAT THE TREE IS CLEAN. This case is about invocation
  # shape — the file is python with a `.sh` name, and `bash -n` on it is the defect. It used
  # to assert exit 0, but check-reachability exits 1 on ANY finding, so an adapted project
  # with one legitimate finding read this as a broken invocation. Measured 2026-09-16 on the
  # first real project to run it: a benign Docker container name in a contract produced one
  # check-4 finding, and the suite reported the invocation as failed. A gate that cannot go
  # green on a healthy project is a gate people stop reading.
  _cr="$(python3 "$S/check-reachability.py" "$ROOT" 2>&1)"; _crx=$?
  case "$_cr" in
    *"Reachability check"*)
      [ "$_crx" -le 1 ] \
        && ok "check-reachability runs under python3 (never bash -n)" \
        || bad "check-reachability" "ran but exited $_crx — neither clean (0) nor findings (1)" ;;
    *) bad "check-reachability" "python3 invocation produced no header: ${_cr:-no output}" ;;
  esac
fi

# ---------------------------------------------------------------------------------------------
# check-simplify-markers — advisory kinds report on the BASE and stay silent about a ticket
# range, because a milestone marker cannot appear in one (2.7.3). And `--grep` is BASIC regex,
# where every kind name's parenthesis is a group (AST-136).
# ---------------------------------------------------------------------------------------------
echo "marker gate — advisory span and regex dialect (2.7.3, AST-136)"
R="$TMP/markers"; mkdir -p "$R"
( cd "$R" && git init -q . && git config user.email t@t && git config user.name t \
  && git commit -q --allow-empty -m init \
  && git commit -q --allow-empty -m 'qa(walk): s1 — PASS

Scope: s1
Mode: walk
Verdict: PASS (0 fail, 0 concerns)
Report: /tmp/g.md' ) >/dev/null 2>&1
B="$( cd "$R" && git rev-parse HEAD )"
( cd "$R" && for i in 1 2 3; do
    git checkout -q -b "t$i" && git commit -q --allow-empty -m "t$i" \
      && git checkout -q - && git merge -q --no-ff "t$i" -m "merge t$i"
  done ) >/dev/null 2>&1
# A 40-character SHA is what the router passes at merge; a branch name is what gets tested.
out="$( cd "$R" && bash "$S/check-simplify-markers.sh" "$B" HEAD --marker 'qa(walk)' 2>&1 | head -1 )"
case "$out" in
  *"never recorded"*) bad "advisory finds a marker on the base" "grep dialect: $out" ;;
  *"merge(s) since"*) ok  "advisory reports distance on the base, not absence in range" ;;
  *)                  bad "advisory line" "$out" ;;
esac
[ "${#out}" -le 100 ] && ok "advisory line fits one terminal width (${#out} chars)" \
                      || bad "advisory line width" "${#out} chars with a resolved SHA"

# ---------------------------------------------------------------------------------------------
# The Builder's simplify pass is retired (nizzy 2026-10-01..11-27: 1,224 markers in 705 merges, 661
# empty): the checker has no default kind, so a bare call names what to pass instead of STOPping a
# branch for a marker nobody owes.
RB="$TMP/bare-kind"; mkdir -p "$RB"; ( cd "$RB" && git init -q . && git commit -q --allow-empty -m base ) >/dev/null 2>&1
out="$( cd "$RB" && bash "$S/check-simplify-markers.sh" HEAD HEAD 2>&1 )"; rc=$?
if [ "$rc" -ne 0 ] && says "$out" "--marker 'arm(ticket)'" && ! says "$out" "STOP"; then
  ok "a bare check-simplify-markers call has no default kind: it exits non-zero and names --marker, never a simplify STOP"
else
  bad "bare checker call" "exit $rc: $out"
fi
# 7.0.0 — the slice gate is the integration review: a round under either name is the last round
# for both, so a project mid-rename never sees its ten-merge count start over.
RI="$TMP/alias-kind"; mkdir -p "$RI"; ( cd "$RI" && git init -q . && git commit -q --allow-empty -m base \
  && git commit -q --allow-empty -m 'arm(slice): s1 — PASS

Scope: slice s1
Vendor: claude
Verdict: PASS' && git checkout -q -b f && git commit -q --allow-empty -m f && git checkout -q - && git merge -q --no-ff f -m m1 ) >/dev/null 2>&1
newSeesOld="$( cd "$RI" && bash "$S/check-simplify-markers.sh" HEAD HEAD --marker 'arm(integration)' 2>&1 | head -1 )"
( cd "$RI" && git commit -q --allow-empty -m 'arm(integration): i1 — PASS

Scope: integration i1
Vendor: claude
Verdict: PASS' ) >/dev/null 2>&1
oldSeesNew="$( cd "$RI" && bash "$S/check-simplify-markers.sh" HEAD HEAD --marker 'arm(slice)' 2>&1 | head -1 )"
if says "$newSeesOld" '1 merge(s) since it' && says "$oldSeesNew" '0 merge(s) since it'; then
  ok "arm(integration) counts an old arm(slice) round as its last, and arm(slice) counts a new arm(integration) round (7.0.0 rename)"
else
  bad "integration alias" "new→old: $newSeesOld | old→new: $oldSeesNew"
fi
# check-simplify-markers — rule 5's fold allowance (4.5.0). A fold of up to 100 non-test lines
# on top of a simplify marker is GREEN with a NOTE; over it, STOP. Test files are outside the
# count. Planted 2026-10-26 against 4.4.0: the small fold exited 1 (57/244 downstream sessions
# re-ran the four-agent pass for folds of this size).
# ---------------------------------------------------------------------------------------------
# ---------------------------------------------------------------------------------------------
# 9.0.0: hook-test-run.py retired (8.0.0 removed the RED-first commit gate; nothing read its log).
# Verify settings.json no longer spawns hook-test-run.py on every Bash tool call.
# ---------------------------------------------------------------------------------------------
echo "hook-test-run retired — no PostToolUse Bash recorder in settings.json (9.0.0)"
if [ ! -e "$S/hook-test-run.py" ] && ! grep -q "hook-test-run.py" "$SJ"; then
  ok "hook-test-run.py is retired and absent from settings.json (9.0.0)"
else
  bad "hook-test-run retired" "script exists or still referenced in $SJ"
fi

echo "marker gate — fold allowance (4.5.0)"
R5="$TMP/fold"; mkdir -p "$R5"
( cd "$R5" && git init -q . && git config user.email t@t && git config user.name t \
  && printf 'a\n' > a.js && git add a.js && git commit -q -m init ) >/dev/null 2>&1
B5="$( cd "$R5" && git rev-parse HEAD )"
( cd "$R5" && printf 'b\n' >> a.js && printf 'x\n' > a.test.js && git add -A && git commit -q -m 'T-1: work' \
  && git commit -q --allow-empty -m 'simplify(increment): T-1 clean

Pass: Skill(skill: "simplify")' \
  && printf 'c\nd\ne\n' >> a.js && for i in $(seq 200); do echo "t$i" >> a.test.js; done \
  && git add -A && git commit -q -m 'T-1: fold' ) >/dev/null 2>&1
out="$( cd "$R5" && bash "$S/check-simplify-markers.sh" "$B5" HEAD --marker 'simplify(increment)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  0:GREEN) printf '%s' "$out" | grep -q 'within the fold allowance' \
             && ok "a 3-line fold (plus 200 test lines) on top of the marker is GREEN with a NOTE" \
             || bad "fold allowance note" "GREEN without the NOTE: $out" ;;
  *) bad "fold allowance" "exit $rc on a 3-line fold: $(printf '%s' "$out" | grep STOP | head -1)" ;;
esac
( cd "$R5" && for i in $(seq 150); do echo "line $i" >> a.js; done && git add -A && git commit -q -m 'T-1: big fold' ) >/dev/null 2>&1
out="$( cd "$R5" && bash "$S/check-simplify-markers.sh" "$B5" HEAD --marker 'simplify(increment)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  1:"NOT GREEN") printf '%s' "$out" | grep -q 'over the fold allowance' \
                   && ok "a 153-line fold on top of the marker STOPs and names the allowance" \
                   || bad "big fold STOP text" "$out" ;;
  *) bad "big fold" "exit $rc: $(printf '%s' "$out" | tail -n 1)" ;;
esac
# 6.1.2 — the Codex lane's provenance line. A Codex Builder's pass runs `astra-codex-simplify`, and
# its truthful marker was refused at the project's own commit-msg hook (a Codex project, 2026-11-10:
# `missing 'Pass: Skill(skill: "simplify")'`); marker-kinds.json merges `required` by union and
# could not replace the field. Planted against 6.1.1: the Codex form exits 1.
RC="$TMP/codexmarker"; mkdir -p "$RC"
( cd "$RC" && git init -q . && git config user.email t@t && git config user.name t \
  && printf 'a\n' > a.js && git add a.js && git commit -q -m init ) >/dev/null 2>&1
BC="$( cd "$RC" && git rev-parse HEAD )"
( cd "$RC" && printf 'b\n' >> a.js && git add -A && git commit -q -m 'T-2: work' \
  && git commit -q --allow-empty -m 'simplify(increment): T-2 clean

Pass: $astra-codex-simplify' ) >/dev/null 2>&1
out="$( cd "$RC" && bash "$S/check-simplify-markers.sh" "$BC" HEAD --marker 'simplify(increment)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  0:GREEN) ok "a simplify marker whose Pass: names the Codex skill (\$astra-codex-simplify) is GREEN (6.1.2)" ;;
  *) bad "codex simplify marker" "exit $rc: $(printf '%s' "$out" | grep STOP | head -1)" ;;
esac
( cd "$RC" && printf 'c\n' >> a.js && git add -A && git commit -q -m 'T-2: more' \
  && git commit -q --allow-empty -m 'simplify(increment): T-2 again

Pass: ran the four corners by hand' ) >/dev/null 2>&1
out="$( cd "$RC" && bash "$S/check-simplify-markers.sh" "$BC" HEAD --marker 'simplify(increment)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  1:"NOT GREEN") printf '%s' "$out" | grep -q 'Pass: does not start with one of' \
                   && ok "a Pass: naming neither skill form is NOT GREEN and the STOP lists both forms" \
                   || bad "foreign Pass text" "$out" ;;
  *) bad "foreign Pass" "exit $rc: $(printf '%s' "$out" | tail -n 1)" ;;
esac
# 4.5.1 — the allowance is simplify's only: a fold on top of an arm(ticket) receipt still STOPs
# (planted: exit 0 on 4.5.0).
RA="$TMP/armfold"; mkdir -p "$RA"
( cd "$RA" && git init -q . && git config user.email t@t && git config user.name t \
  && printf 'a\n' > a.js && git add a.js && git commit -q -m init ) >/dev/null 2>&1
BA="$( cd "$RA" && git rev-parse HEAD )"
( cd "$RA" && printf 'b\n' >> a.js && git add -A && git commit -q -m 'T-1: work' ) >/dev/null 2>&1
PA="$( cd "$RA" && git rev-parse HEAD )"
( cd "$RA" && git commit -q --allow-empty -m "arm(ticket): T-1 pass 1

Range: $BA..$PA
Reviewed: $PA
Vendor: codex
Pass: 1
Tests: RAN" && printf 'c\n' >> a.js && git add -A && git commit -q -m 'T-1: fold after receipt' ) >/dev/null 2>&1
out="$( cd "$RA" && bash "$S/check-simplify-markers.sh" "$BA" HEAD --marker 'arm(ticket)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  1:"NOT GREEN") ok "a 1-line fold on top of an arm(ticket) receipt still STOPs — the allowance is simplify's only (4.5.1)"
                 # 5.0.9 — the STOP named simplify's number on a kind that has none ("81 lines,
                 # over the fold allowance of 100", inception 2026-10-30).
                 if says "$out" 'fold allowance'; then bad "arm fold STOP text" "names simplify's allowance: $(printf '%s' "$out" | grep STOP | head -1)"
                 else ok "the arm fold STOP says no allowance applies to this kind, not simplify's number (5.0.9)"; fi ;;
  *) bad "arm fold" "exit $rc: $(printf '%s' "$out" | tail -n 1)" ;;
esac

# ---------------------------------------------------------------------------------------------
# check-simplify-markers — a merge head (5.0.9). Thomas gates on the merge commit, whose tree is
# base + branch, so `<marker>..<merge>` counted the base's drift — an upgrade commit, the QA
# report and gate history the protocol commits on the base before the merge — as unreviewed
# code. Planted 2026-10-30 against 5.0.8: both kinds STOP at 123 lines on this fixture
# (inception: simplify 119 = 38 branch + 81 upgrade, arm 81). And the protocol's own evidence
# paths shipped as no default: an arm log above the receipt STOPped every project that had not
# written the glob itself.
# ---------------------------------------------------------------------------------------------
echo "marker gate — a merge head measures the branch side; protocol evidence paths are defaults (5.0.9)"
RM="$TMP/mergehead"; mkdir -p "$RM"
( cd "$RM" && git init -q -b main . && git config user.email t@t && git config user.name t \
  && printf 'a\n' > a.js && git add a.js && git commit -q -m init \
  && git checkout -q -b t1 && printf 'b\n' >> a.js && git add -A && git commit -q -m 'T-1: work' \
  && git commit -q --allow-empty -m 'simplify(increment): T-1 clean

Pass: Skill(skill: "simplify")' ) >/dev/null 2>&1
SM="$( cd "$RM" && git rev-parse HEAD )"; FORK="$( cd "$RM" && git rev-parse main )"
( cd "$RM" && git commit -q --allow-empty -m "arm(ticket): T-1 pass 1

Range: 1 commits, 1 files
Reviewed: $SM
Vendor: codex
Pass: 1
Tests: RAN" \
  && git checkout -q main && for i in $(seq 120); do echo "u$i" >> upgrade.sh; done \
  && mkdir -p .scratch/qa .astraler/state/gate-history \
  && printf 'report\n' > .scratch/qa/T-1-walk-abc.md && printf 'gate\n' > .astraler/state/gate-history/T-1-walk-abc.md \
  && printf 'clean\n' > .astraler/state/qa-verified-clean.md \
  && git add -A && git commit -q -m 'upgrade + qa evidence' ) >/dev/null 2>&1
PRE="$( cd "$RM" && git rev-parse HEAD )"
( cd "$RM" && git merge -q --no-ff t1 -m 'merge T-1' ) >/dev/null 2>&1
MH="$( cd "$RM" && git rev-parse HEAD )"
out="$( cd "$RM" && bash "$S/check-simplify-markers.sh" "$PRE" "$MH" --marker 'simplify(increment)' --marker 'arm(ticket)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  0:GREEN) ok "a clean --no-ff merge over 120 lines of base drift plus QA evidence is GREEN for both kinds when <base> is the pre-merge tip (5.0.8: two STOPs at 123 lines)" ;;
  *) bad "merge head" "exit $rc: $(printf '%s' "$out" | grep STOP | head -2 | tr '\n' ' ')" ;;
esac
# The fork point as <base> puts both sides in range: the compare stays on the merge tree and
# the NOTE names the base to pass. Status quo, never a new GREEN.
out="$( cd "$RM" && bash "$S/check-simplify-markers.sh" "$FORK" "$MH" --marker 'simplify(increment)' 2>&1 )"; rc=$?
if [ "$rc" = 1 ] && says "$out" "Pass ${MH:0:9}^1"; then
  ok "the fork point as <base> keeps the STOP and the NOTE names <merge>^1 as the base to pass"
else
  bad "merge head, fork-point base" "exit $rc: $(printf '%s' "$out" | tail -n 2 | tr '\n' ' ')"
fi
# The field's usual shape: the Builder rebased before handback, so the branch is fast-forwardable
# and the --no-ff merge's tree IS the branch tip's. merge-tree must replay that as clean.
# A rebase strands the old receipt's Reviewed: (rule 7, by design), so the Builder re-fires the
# arm at the new tip; the fresh receipt is the one the head scope reads.
( cd "$RM" && git reset -q --hard "$PRE" && git checkout -q t1 && git rebase -q main ) >/dev/null 2>&1
SMR="$( cd "$RM" && git rev-parse HEAD )"
( cd "$RM" && git commit -q --allow-empty -m "arm(ticket): T-1 pass 1 after rebase

Range: 1 commits, 1 files
Reviewed: $SMR
Vendor: codex
Pass: 1
Tests: RAN" && git checkout -q main && git merge -q --no-ff t1 -m 'merge T-1 (rebased)' ) >/dev/null 2>&1
MHR="$( cd "$RM" && git rev-parse HEAD )"
out="$( cd "$RM" && bash "$S/check-simplify-markers.sh" "$PRE" "$MHR" --marker 'simplify(increment)' --marker 'arm(ticket)' 2>&1 )"; rc=$?
[ "$rc" = 0 ] && ok "a --no-ff merge of a rebased (fast-forwardable) branch is GREEN for both kinds" \
              || bad "merge head, rebased branch" "exit $rc: $(printf '%s' "$out" | grep STOP | head -1)"
( cd "$RM" && git reset -q --hard "$MH" ) >/dev/null 2>&1
# An edited merge commit: the branch side is covered, the merge carries one line of its own.
( cd "$RM" && printf 'z\n' >> a.js && git add -A && git commit -q --amend --no-edit ) >/dev/null 2>&1
MH2="$( cd "$RM" && git rev-parse HEAD )"
out="$( cd "$RM" && bash "$S/check-simplify-markers.sh" "$PRE" "$MH2" --marker 'simplify(increment)' --marker 'arm(ticket)' 2>&1 )"; rc=$?
if [ "$rc" = 1 ] && says "$out" 'not the clean three-way result' && says "$out" '1 line(s) in 1 file(s)'; then
  ok "a merge commit edited by one line STOPs naming the merge, not the branch (5.0.9)"
else
  bad "edited merge" "exit $rc: $(printf '%s' "$out" | grep STOP | head -1)"
fi
# Protocol evidence paths are defaults: an arm log committed above the receipt, no project file.
RL="$TMP/armlog"; mkdir -p "$RL"
( cd "$RL" && git init -q -b main . && git config user.email t@t && git config user.name t \
  && printf 'a\n' > a.js && git add a.js && git commit -q -m init ) >/dev/null 2>&1
BL="$( cd "$RL" && git rev-parse HEAD )"
( cd "$RL" && printf 'b\n' >> a.js && git add -A && git commit -q -m 'T-1: work' ) >/dev/null 2>&1
PL="$( cd "$RL" && git rev-parse HEAD )"
( cd "$RL" && git commit -q --allow-empty -m "arm(ticket): T-1 pass 1

Range: $BL..$PL
Reviewed: $PL
Vendor: codex
Pass: 1
Tests: RAN" && mkdir -p .scratch/gates && printf 'log\n' > .scratch/gates/arm-T-1-ticket-pass1.md \
  && git add -A && git commit -q -m 'T-1: arm log' ) >/dev/null 2>&1
out="$( cd "$RL" && bash "$S/check-simplify-markers.sh" "$BL" HEAD --marker 'arm(ticket)' 2>&1 )"; rc=$?
case "$rc:$(printf '%s' "$out" | tail -n 1)" in
  0:GREEN) ok "an arm log under .scratch/gates/ above the receipt is GREEN with no project evidence file (5.0.8: STOP)" ;;
  *) bad "default evidence globs" "exit $rc: $(printf '%s' "$out" | grep STOP | head -1)" ;;
esac

# ---------------------------------------------------------------------------------------------
# install.sh — the release must stage from a package root AND from inside a staged release
# (2.7.2), and from a path containing a space (2.7.1).
# ---------------------------------------------------------------------------------------------
# When install.sh is running THIS suite as a staging gate, these cases would stage again from
# inside a stage. Skipped there and exercised on a direct run, which is where they matter.
if pkg_only "install.sh layouts"; then
if [ -n "${ASTRALER_IN_SELFTEST:-}" ]; then
  echo "install.sh — layout cases skipped (running as install.sh's own staging gate)"
else
echo "install.sh — layouts and paths it is actually invoked from (2.7.1, 2.7.2)"
V="$(cat "$ROOT/VERSION" 2>/dev/null)"
T1="$TMP/plain"; mkdir -p "$T1"; ( cd "$T1" && git init -q . ) >/dev/null 2>&1
if bash "$ROOT/install.sh" "$T1" >/dev/null 2>&1 && [ -d "$T1/.astraler/releases/$V" ]; then
  ok "stages from the package root"
  # The installer ships INSIDE the release; staging flattens prompts/ to the release root.
  T2="$TMP/from-release"; mkdir -p "$T2"; ( cd "$T2" && git init -q . ) >/dev/null 2>&1
  if [ -f "$T1/.astraler/releases/$V/install.sh" ]; then
    ( cd "$T1/.astraler/releases/$V" && bash install.sh "$T2" ) >/dev/null 2>&1 \
      && [ -d "$T2/.astraler/releases/$V" ] \
      && ok "the staged installer runs from its own release directory" \
      || bad "staged installer" "cannot stage from inside .astraler/releases/$V"
  else
    bad "staged installer" "install.sh is not in the release — every upgrade note names it"
  fi
  # Field splitting broke all four staging checks on a valid checkout.
  SP="$TMP/Astraler Repo"; mkdir -p "$SP"
  cp -R "$ROOT/harness" "$ROOT/install.sh" "$ROOT/verify-release.py" "$ROOT/VERSION" "$ROOT/README.md" \
        "$ROOT/RELEASE-NOTES.md" "$ROOT/check-requirements.sh" "$ROOT/prompts" "$ROOT/astragentic.sh" "$SP/" 2>/dev/null
  T3="$TMP/spaced-target"; mkdir -p "$T3"; ( cd "$T3" && git init -q . ) >/dev/null 2>&1
  ( cd "$SP" && ASTRAGENTIC_REPO="$SP" bash install.sh "$T3" ) >/dev/null 2>&1 && [ -d "$T3/.astraler/releases/$V" ] \
    && ok "stages from a path containing a space" \
    || bad "spaced path" "a repository path with a space refused a valid install"

  # A RETIRED PATH IS REPORTED, NOT SKIPPED. The runtime-profile directories were removed from
  # the payload; a project that still carries one must be told by the "DELETED upstream"
  # report, because nothing else sees a file the release no longer ships. The fixture is an
  # earlier staged release that shipped the file, and a project that still has it.
  T4="$TMP/retired"; rm -rf "$T4"
  mkdir -p "$T4/.codex/profiles" "$T4/.astraler/releases/0.0.1/harness/.codex/profiles" "$T4/.astraler/state"
  ( cd "$T4" && git init -q . ) >/dev/null 2>&1
  printf 'x\n' > "$T4/.codex/profiles/builder.md"
  cp "$T4/.codex/profiles/builder.md" "$T4/.astraler/releases/0.0.1/harness/.codex/profiles/"
  printf '0.0.1\n' > "$T4/.astraler/state/applied-version"
  # 7.0.1: a path an old release shipped that the Codex overlay's manifest now owns is not reported
  mkdir -p "$T4/.codex/agents" "$T4/.astraler/releases/0.0.1/harness/.codex/agents" "$T4/.codex/astragentic"
  printf 'y\n' > "$T4/.codex/agents/astragentic-reviewer.toml"
  cp "$T4/.codex/agents/astragentic-reviewer.toml" "$T4/.astraler/releases/0.0.1/harness/.codex/agents/"
  printf '{"schema": 1, "files": {".codex/agents/astragentic-reviewer.toml": "%064d"}}\n' 0 > "$T4/.codex/astragentic/manifest.json"
  # The guard install.sh reads, set deliberately: this run is about the REPORT, and without it
  # it spawns a nested copy of this whole suite as its staging gate.
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T4" >/dev/null 2>&1
  out="$(ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T4" --apply 2>&1)"
  says "$out" "DELETED upstream" && says "$out" ".codex/profiles/builder.md" && ! says "$out" "astragentic-reviewer.toml" \
    && ok "a path an earlier release shipped and this one does not is reported as deleted upstream; one the Codex overlay's manifest owns is not (7.0.1)" \
    || bad "deleted-upstream report" "the retired file stays in the project and the receipt says clean"
  # --apply must EXIT 0 and stamp, not just print. 2.20.1 printed its whole summary and died
  # on the next line, before the stamp, and this suite passed it on the strings alone.
  if ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T1" --apply >/dev/null 2>&1 \
      && grep -qx "$V" "$T1/.astraler/state/applied-version" 2>/dev/null; then
    ok "--apply exits 0 and stamps applied-version on a fresh target"
  else
    bad "apply exit" "--apply failed or did not stamp $V on a fresh target"
  fi
  # 4.1.0 — a project that names its tracker gets that tracker skill only; one that names none
  # gets all three. The RELEASE keeps all three (it is immutable and restaged byte-for-byte; the
  # 4.1.0 arm showed a selection made at staging breaking the restage once the project wrote its
  # tracker doc); the selection is made on the project's copy at --apply.
  T6="$TMP/t6"; rm -rf "$T6"; mkdir -p "$T6/docs/agents"
  ( cd "$T6" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init ) >/dev/null 2>&1
  printf '# Issue tracker: GitHub Issues\n' > "$T6/docs/agents/issue-tracker.md"
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T6" --apply >/dev/null 2>&1
  proj6="$(ls -d "$T6"/.agents/skills/*-issue-tracker 2>/dev/null | wc -l | tr -d ' ')"
  rel6="$(ls -d "$T6"/.astraler/releases/*/harness/.agents/skills/*-issue-tracker 2>/dev/null | wc -l | tr -d ' ')"
  if [ "$proj6" = "1" ] && [ -d "$T6/.agents/skills/github-issue-tracker" ] && [ -d "$T6/.claude/skills/github-issue-tracker" ] && [ "$rel6" = "3" ]; then
    ok "a target naming GitHub gets github-issue-tracker only in both trees, while the staged release keeps all three"
  else
    bad "tracker selection" "project tracker skills=$proj6 (want 1, github), release tracker skills=$rel6 (want 3)"
  fi
  proj1="$(ls -d "$T1"/.agents/skills/*-issue-tracker 2>/dev/null | wc -l | tr -d ' ')"
  [ "$proj1" = "3" ] && ok "a target with no issue-tracker.md gets all three tracker skills" \
    || bad "tracker selection default" "expected 3 tracker skills on a fresh target, found $proj1"
  # stage first, write the tracker doc, then --apply the SAME version: the restage must not refuse
  T7="$TMP/t7"; rm -rf "$T7"; mkdir -p "$T7"
  ( cd "$T7" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init ) >/dev/null 2>&1
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T7" >/dev/null 2>&1
  mkdir -p "$T7/docs/agents"; printf '# Issue tracker: Linear\n' > "$T7/docs/agents/issue-tracker.md"
  if ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T7" --apply >/dev/null 2>&1 && [ -d "$T7/.agents/skills/linear-issue-tracker" ] && [ ! -d "$T7/.agents/skills/github-issue-tracker" ]; then
    ok "staging before the tracker doc, then --apply after it, applies the same version with the named tracker only"
  else
    bad "tracker restage" "a tracker doc written between staging and --apply refused the apply or copied the wrong skills"
  fi
  # 6.1.24: a doc naming the adapter skill and a former tracker in prose gets the named adapter
  T8="$TMP/t8"; rm -rf "$T8"; mkdir -p "$T8/docs/agents"
  ( cd "$T8" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init ) >/dev/null 2>&1
  printf '# Issue tracker\nMoved from Linear to Jira.\nLoad the `jira-issue-tracker` adapter.\n' > "$T8/docs/agents/issue-tracker.md"
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T8" --apply >/dev/null 2>&1
  proj8="$(ls -d "$T8"/.agents/skills/*-issue-tracker 2>/dev/null | wc -l | tr -d ' ')"
  if [ "$proj8" = "1" ] && [ -d "$T8/.agents/skills/jira-issue-tracker" ]; then
    ok "a tracker doc naming jira-issue-tracker and mentioning Linear in prose gets the Jira adapter only"
  else
    bad "tracker named by skill" "project tracker skills=$proj8 (want 1, jira)"
  fi
  # 7.0.1: the STAGED copy's own install.sh works in a project that ignores .astraler/ (one project,
  # 2026-11-27: the residue filter asked the project's git, every payload file read as ignored,
  # the staging copy was emptied and --plan exited 1 on a missing ledger-index.sh)
  T9="$TMP/t9"; rm -rf "$T9"; mkdir -p "$T9"
  ( cd "$T9" && git init -q && printf '/.astraler/*\n' > .gitignore && git add .gitignore && git -c user.name=t -c user.email=t@t commit -q -m init ) >/dev/null 2>&1
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T9" >/dev/null 2>&1
  if [ -f "$T9/.astraler/releases/$V/install.sh" ] && ASTRALER_IN_SELFTEST=1 bash "$T9/.astraler/releases/$V/install.sh" "$T9" --plan >/dev/null 2>&1; then
    ok "the staged release's own install.sh --plan runs in a project whose .gitignore ignores .astraler/ (7.0.1)"
  else
    bad "staged install.sh under an ignored .astraler/" "exit non-zero, or the release was not staged at $T9/.astraler/releases/$V"
  fi
  # 9.0.13: --plan names a hook script missing from an owner-kept settings.json only when the shipped
  # settings.json names it; hook-agy.py is wired from .agents/agents/<role>/hooks.json and was named
  # as a possible removal on every plan (one downstream project, 9.0.12)
  T11="$TMP/t11"; rm -rf "$T11"; mkdir -p "$T11"
  ( cd "$T11" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init ) >/dev/null 2>&1
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T11" --apply >/dev/null 2>&1
  python3 - "$T11/.claude/settings.json" <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
for ev, entries in d.get("hooks", {}).items():
    for e in entries:
        e["hooks"] = [h for h in e.get("hooks", []) if "hook-git-guard.py" not in h.get("command", "")]
json.dump(d, open(p, "w"), indent=2)
PY
  _p11="$(ASTRALER_IN_SELFTEST=1 bash "$T11/.astraler/releases/$V/install.sh" "$T11" --plan 2>&1)"
  _a11="$(printf '%s\n' "$_p11" | grep -A3 'ships hook script(s) your copy never names' | tr '\n' ' ')"
  if says "$_a11" "hook-git-guard.py" && ! says "$_a11" "hook-agy.py"; then
    ok "--plan names a removed settings.json hook script and never hook-agy.py, which Agy's hooks.json wires (9.0.13)"
  else
    bad "plan missing hook scripts" "ACTION lines: $_a11"
  fi
  # 7.0.1: an owner-launched role the package adds is launched by the applied release's README, so a
  # fresh project without its own launcher line is not failed on it (one project, 2026-11-27: `dev`)
  T10="$TMP/t10"; rm -rf "$T10"; mkdir -p "$T10"
  ( cd "$T10" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init ) >/dev/null 2>&1
  ASTRALER_IN_SELFTEST=1 bash "$ROOT/install.sh" "$T10" --apply >/dev/null 2>&1
  _r10="$(python3 "$T10/scripts/check-reachability.py" "$T10" 2>&1)"
  if [ -f "$T10/.astraler/releases/$V/README.md" ] && ! says "$_r10" "is owner-launched but the README never shows"; then
    ok "check-reachability reads an owner-launched role's launcher from the applied release's README (7.0.1)"
  else
    bad "owner-launched launcher in an adopted project" "$(printf '%s' "$_r10" | grep 'owner-launched' | head -2)"
  fi
  # 3.3.0: the project's release view lands beside the stamp it reads, executable.
  if [ -x "$T1/.astraler/astragentic.sh" ] && [ "$(cd "$T1" && bash .astraler/astragentic.sh version)" = "$V" ]; then
    ok "--apply writes .astraler/astragentic.sh, and \`version\` reads the stamp"
  else
    bad "astragentic.sh on apply" "not written, not executable, or version != $V"
  fi
else
  bad "install.sh staging" "did not stage $V into a fresh target"
fi
fi

fi

# ---------------------------------------------------------------------------------------------
# docs-staleness axis 4 — the only guard on "the payload names no project" compared an absolute
# path to the bare word "harness" and printed "(skipped)" on every run for four releases
# (2.7.15). Both cases here were watched to FAIL against the shipped condition before the fix.
# ---------------------------------------------------------------------------------------------
if pkg_only "docs-staleness axis 4"; then
echo "docs-staleness axis 4 — the project-noun guard runs in package layout, and catches (2.7.15)"
for inv in "bare" "explicit"; do
  case "$inv" in
    bare)     out="$( (cd "$ROOT" && bash "$S/docs-staleness-audit.sh" 2>&1) )" ;;
    explicit) out="$( bash "$S/docs-staleness-audit.sh" "$ROOT" 2>&1 )" ;;
  esac
  case "$out" in
    *"this axis is about the scaffold"*) bad "axis-4 runs ($inv)" "printed (skipped) in package layout" ;;
    *) ok "axis-4 runs ($inv)" ;;
  esac
done
PKG="$TMP/pkg"; mkdir -p "$PKG/harness/.agents/roles" "$PKG/harness/scripts"
cp "$ROOT/harness/.agents/roles/"*.md "$PKG/harness/.agents/roles/"
cp "$S/"*.sh "$PKG/harness/scripts/"; touch "$PKG/install.sh"
# The planted id is ASSEMBLED, not written literally — this file is inside axis 4's scan scope,
# and a literal here would be reported as the leak it exists to detect.
LEAK="QQQ-$((120+3))"
echo "leak $LEAK" > "$PKG/harness/.agents/roles/leak.md"
out="$( bash "$S/docs-staleness-audit.sh" "$PKG" 2>&1 )"
case "$out" in
  *"$LEAK"*) ok "axis-4 flags a planted id" ;;
  *) bad "axis-4 flags a planted id" "$LEAK not reported" ;;
esac

fi

# ---------------------------------------------------------------------------------------------
# release-worktree-resources — the cleanup SOCKET (2.7.15). An empty socket must say so and
# succeed; a present plug must run and its failure must propagate; a plug that exists but
# cannot run is a STOP, not a silent skip. The silent version of each is how 43 orphaned
# processes and 3,405 leftover databases accumulated downstream in one night.
# ---------------------------------------------------------------------------------------------
echo "release-worktree-resources — empty socket speaks, plug runs, plug failure propagates (2.7.15)"
R="$TMP/rwr"; mkdir -p "$R/wt"; (cd "$R" && git init -q . 2>/dev/null)
out="$( (cd "$R" && bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"no project cleanup declared"*"rc=0"*) ok "rwr empty socket: NOTE + exit 0" ;;
  *) bad "rwr empty socket" "$out" ;;
esac
mkdir -p "$R/.astraler/project"
printf '#!/bin/sh\necho "plug released: $1"\n' > "$R/.astraler/project/cleanup-worktree.sh"
out="$( (cd "$R" && bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"not executable"*"rc=1"*) ok "rwr non-executable plug: STOP + exit 1" ;;
  *) bad "rwr non-executable plug" "$out" ;;
esac
chmod +x "$R/.astraler/project/cleanup-worktree.sh"
out="$( (cd "$R" && bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"plug released: $R/wt"*"rc=0"*) ok "rwr plug runs with the worktree path" ;;
  *) bad "rwr plug runs" "$out" ;;
esac
printf '#!/bin/sh\nexit 3\n' > "$R/.astraler/project/cleanup-worktree.sh"
out="$( (cd "$R" && bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"WARN project plug exited 3"*"rc=1"*) ok "rwr plug failure propagates" ;;
  *) bad "rwr plug failure propagates" "$out" ;;
esac

# A compose stack rooted in the worktree is checked AFTER the plug, by Docker's own labels
# (2.13.0, AST-155). Downstream the plug ran `down -v` and every built image survived it — 99
# of them. `docker` is stubbed here so the case runs on a machine without Docker; the real
# shape (compose up, `down -v` leaves the image, `--rmi local` clears it) was run against
# Docker Desktop before this stub was written, and the stub prints what that run printed.
DK="$TMP/rwr-docker"; mkdir -p "$DK"
cat > "$DK/docker" <<EOF
#!/bin/sh
case "\$*" in
  version*) exit 0 ;;
  "ps -a --format"*) echo "stubproj|$R/wt/deploy"; echo "otherproj|$TMP/elsewhere" ;;
  images*stubproj*) cat "$DK/images" 2>/dev/null ;;
esac
exit 0
EOF
chmod +x "$DK/docker"
printf '#!/bin/sh\nexit 0\n' > "$R/.astraler/project/cleanup-worktree.sh"
printf 'stubproj-app\nshared-server\n' > "$DK/images"
out="$( (cd "$R" && PATH="$DK:$PATH" bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"otherproj"*|*"shared-server"*) bad "rwr compose scope" "checked a stack outside this worktree, or an image the project tags itself: $out" ;;
  *"'stubproj'"*"image stubproj-app"*"rc=1"*) ok "rwr names the image a plug's down -v left behind, and refuses the stamp" ;;
  *) bad "rwr compose leftover" "a built image survived the plug and nothing said so: $out" ;;
esac
: > "$DK/images"
out="$( (cd "$R" && PATH="$DK:$PATH" bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"no container, volume or built image left"*"rc=0"*) ok "rwr passes a stack the plug fully released" ;;
  *) bad "rwr compose clean" "$out" ;;
esac
# A stack every worktree shares carries the working_dir of whichever Builder last started it
# (measured downstream 2026-10-13: the one test Postgres, read as this worktree's, drew the
# `down -v` advice that would have dropped every live Builder's database). Declared in
# `.astraler/project/shared-compose-projects`, it is left alone; undeclared, it still refuses.
printf 'stubproj-app\n' > "$DK/images"
printf '# shared stacks\nstub*\n' > "$R/.astraler/project/shared-compose-projects"
out="$( (cd "$R" && PATH="$DK:$PATH" bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"'stubproj'"*"declared shared"*"rc=0"*) ok "rwr leaves a declared shared stack alone and stamps" ;;
  *) bad "rwr shared stack" "$out" ;;
esac
printf 'otherstack\n' > "$R/.astraler/project/shared-compose-projects"
out="$( (cd "$R" && PATH="$DK:$PATH" bash "$S/release-worktree-resources.sh" "$R/wt" 2>&1); echo "rc=$?" )"
case "$out" in
  *"WARN compose project 'stubproj'"*"shared-compose-projects"*"rc=1"*) ok "planted: a stack the declaration does not name is still refused, and the refusal names the declaration" ;;
  *) bad "rwr shared stack planted" "$out" ;;
esac
rm -f "$R/.astraler/project/shared-compose-projects"


# The release is ENFORCED by the git guard (2.7.15): an unstamped path is refused, a stamped
# one admitted. Watched to fail before the stamp existed — the guard allowed the removal.
# The stamped case then failed a SECOND way, and that one was real: the broker check's
# `bash -c "ps | grep …"` matched its own shell and refused every removal of an existing
# directory. Nothing had ever run this guard against a real directory before this case.
W="$TMP/wt-stamp"; mkdir -p "$W"
guard deny  "git worktree remove $W"
rm -f "$R/.astraler/project/cleanup-worktree.sh"   # the failing plug above must not stamp; an empty socket does
( cd "$R" && bash "$S/release-worktree-resources.sh" "$W" ) >/dev/null 2>&1
guard allow "git worktree remove $W"
mkdir -p "$TMP/wt-never-released"
guard deny  "git worktree remove --force $TMP/wt-never-released"   # --force is not a bypass
# ---------------------------------------------------------------------------------------------
# ticket-done — the SECOND enforced pin (2.8). A push of the base branch carrying a merge that
# names a ticket is refused until `ticket-done.sh <id>` has verified and stamped it; a push of
# any other branch is untouched; a tracker plug saying "open" blocks the stamp. Every case was
# watched to fail before the push block existed — the guard allowed all of them.
# ---------------------------------------------------------------------------------------------
echo "ticket-done — base push refused without the stamp, admitted with it, tracker plug decides (2.8)"
guard_in() { # <cwd> <expected deny|allow> <command>
  local cwd="$1" want="$2"; shift 2
  local out got
  out="$(printf '%s' "$1" | python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash","cwd":sys.argv[1],
                  "tool_input":{"command":sys.stdin.read()}}))' "$cwd" \
    | HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$S/hook-git-guard.py" 2>/dev/null)"
  if [ -n "$out" ]; then got=deny; else got=allow; fi
  [ "$want" = "$got" ] && ok "guard $want: $1" || bad "guard $1" "expected $want, got $got"
}
TD="$TMP/td"; mkdir -p "$TD"; ( cd "$TD" && git init -q -b main . && git config user.email t@t && git config user.name t \
  && git commit -q --allow-empty -m init \
  && git remote add origin "$TD" && git update-ref refs/remotes/origin/main HEAD \
  && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main \
  && git checkout -qb builder/ABC-7 && git commit -q --allow-empty -m "feat: x" \
  && git checkout -q main && git merge -q --no-ff builder/ABC-7 -m "Merge ABC-7: x (AST-069)
Ledger: none" \
  && git checkout -qb feature/other && git commit -q --allow-empty -m "wip" && git checkout -q main ) >/dev/null 2>&1
guard_in "$TD" deny  "git push origin main"                       # merge for ABC-7, no stamp
guard_in "$TD" deny  "git push"                                   # bare push of the base
guard_in "$TD" allow "git push origin feature/other"              # not the base branch
mkdir -p "$TD/.astraler/project"
printf '#!/bin/sh\necho "open alice"\n' > "$TD/.astraler/project/tracker-state.sh"; chmod +x "$TD/.astraler/project/tracker-state.sh"
( cd "$TD" && bash "$S/ticket-done.sh" ABC-7 --moved none ) >/dev/null 2>&1 \
  && bad "ticket-done open ticket" "stamped a ticket the tracker says is open" \
  || ok "ticket-done refuses while the tracker says open"
guard_in "$TD" deny  "git push origin main"                       # still no stamp
printf '#!/bin/sh\necho "closed -"\n' > "$TD/.astraler/project/tracker-state.sh"
( cd "$TD" && bash "$S/ticket-done.sh" ABC-7 --moved none ) >/dev/null 2>&1 \
  && ok "ticket-done stamps a merged, closed, released ticket" \
  || bad "ticket-done closed ticket" "did not stamp"
guard_in "$TD" allow "git push origin main"
# ADAPT tells an MCP-only tracker project to print `unreachable -`; until 3.2.1 ticket-done read
# that as "not closed" and refused every ticket, so every base push on that project was blocked
# (measured on an adopting project, 2026-10-12). Unreachable stamps as UNVERIFIED, like no plug.
( cd "$TD" && git checkout -qb builder/ABC-15 && git commit -q --allow-empty -m "ABC-15 y" && git checkout -q main \
  && git merge -q --no-ff builder/ABC-15 -m "Merge ABC-15: y
Ledger: none" ) >/dev/null 2>&1
printf '#!/bin/sh\necho "unreachable -"\n' > "$TD/.astraler/project/tracker-state.sh"
if ( cd "$TD" && bash "$S/ticket-done.sh" ABC-15 --moved none ) >/dev/null 2>&1 \
   && grep -q "UNVERIFIED" "$HARNESS_STAMP_ROOT/harness-ticket-done/ABC-15" 2>/dev/null; then
  ok "ticket-done stamps an unreachable tracker as UNVERIFIED, as ADAPT promised"
else
  bad "ticket-done unreachable" "a plug printing 'unreachable -' (what ADAPT asks for) refused the ticket or left no UNVERIFIED stamp"
fi
printf '#!/bin/sh\necho "closed -"\n' > "$TD/.astraler/project/tracker-state.sh"
( cd "$TD" && bash "$S/ticket-done.sh" ABC-9 ) >/dev/null 2>&1 \
  && bad "ticket-done unmerged" "stamped a ticket with nothing on the base" \
  || ok "ticket-done refuses a ticket with nothing on the base"
# A branch with no commit of its own is an ancestor of the base too. Measured 2026-10-05: a
# ticket whose Builder had committed nothing was stamped done, the tracker plug saying closed.
( cd "$TD" && git branch builder/ABC-11 main ) >/dev/null 2>&1
( cd "$TD" && bash "$S/ticket-done.sh" ABC-11 --moved none ) >/dev/null 2>&1 \
  && bad "ticket-done empty branch" "stamped a ticket whose branch never had a commit of its own" \
  || ok "ticket-done refuses a branch with no commit of its own"
# ...while a fast-forwarded branch, whose commits sit on the base's first-parent line exactly
# like the empty one's tip, still passes on its subject naming the ticket.
( cd "$TD" && git checkout -qb builder/ABC-12 && git commit -q --allow-empty -m "ABC-12: y" \
  && git checkout -q main && git merge -q --ff-only builder/ABC-12 ) >/dev/null 2>&1
( cd "$TD" && bash "$S/ticket-done.sh" ABC-12 --moved none ) >/dev/null 2>&1 \
  && ok "ticket-done stamps a fast-forwarded ticket by its subject" \
  || bad "ticket-done fast-forward" "refused a fast-forwarded ticket whose commit names it"
# WHERE THE STAMP LIVES, with no override, as in real use. It was /tmp, and a reboot emptied
# it: every finished ticket then read as unfinished to the push guard (measured downstream, 0
# stamps after a restart). The default is now the repository's git common dir. Both writer and
# reader must agree on it, or the guard refuses a push the stamp was written to allow.
( cd "$TD" && git checkout -q -b builder/ABC-14 main && git commit -q --allow-empty -m "ABC-14: z" \
  && git checkout -q main && git merge -q --no-ff builder/ABC-14 -m "Merge ABC-14: z
Ledger: none" ) >/dev/null 2>&1
( cd "$TD" && env -u HARNESS_STAMP_ROOT bash "$S/ticket-done.sh" ABC-14 --moved none ) >/dev/null 2>&1
if [ -f "$TD/.git/astraler-stamps/harness-ticket-done/ABC-14" ]; then
  ok "ticket-done stamps inside the git common dir by default"
else
  bad "ticket-done stamp home" "no stamp under .git/astraler-stamps — it would not survive a reboot"
fi
# 9.1.16 — a finished ticket's review and QA panes go with it. By exact title, in this checkout; a pane
# that printed inside the last minute is named, never closed; this session's own never.
mkdir -p "$TMP/orcabin"; cat > "$TMP/orcabin/orca" <<'ORCA'
#!/usr/bin/env python3
import json, os, sys, time
a, root, now = sys.argv[1:], os.environ["FAKE_ROOT"], time.time() * 1000
if a[:2] == ["terminal", "close"]:
    open(os.environ["FAKE_LOG"], "a").write(a[a.index("--terminal") + 1] + "\n"); print("{}"); sys.exit()
rows = [("review:ABC-14", "quiet", 9e5, root), ("qa:ABC-14", "under", 9e5, root + "/wt"), ("review:ABC-14", "busy", 0, root),
        ("review:ABC-141", "longer", 9e5, root), ("ticket:ABC-14", "builder", 9e5, root), ("qa:ABC-14", "other", 9e5, "/elsewhere"), ("qa:ABC-14", "self", 9e5, root)]
print(json.dumps({"result": {"terminals": [{"title": t, "handle": h, "connected": True, "lastOutputAt": now - q, "worktreePath": w} for t, h, q, w in rows]}}))
ORCA
chmod +x "$TMP/orcabin/orca"; : > "$TMP/orca-closed"
panes_out="$(cd "$TD" && env ORCA_TERMINAL_HANDLE=self ORCA_CLI_BIN_DIR="$TMP/orcabin" FAKE_ROOT="$TD" FAKE_LOG="$TMP/orca-closed" bash "$S/ticket-done.sh" ABC-14 --moved none 2>&1)"; panes_rc=$?
if [ "$panes_rc" -eq 0 ] && [ "$(sort "$TMP/orca-closed" | tr '\n' ' ')" = "quiet under " ] && grep -q "may still be working.*busy" <<<"$panes_out"; then
  ok "ticket-done closes the ticket's quiet review/QA panes and names one still printing (9.1.16)"
else
  bad "ticket-done gate panes" "rc=$panes_rc closed=$(tr '\n' ' ' < "$TMP/orca-closed") out=$panes_out"
fi
out="$(cd "$TD" && printf 'git push origin main' | python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash","cwd":sys.argv[1],"tool_input":{"command":sys.stdin.read()}}))' "$TD" \
  | env -u HARNESS_STAMP_ROOT HARNESS_HOOK_LOG="$TMP/hook.log" python3 "$S/hook-git-guard.py" 2>/dev/null)"
case "$out" in *ABC-14*) bad "guard reads the default stamp home" "refused a push for ABC-14 whose stamp is in .git/astraler-stamps" ;;
               *) ok "the push guard reads stamps from the same default home" ;; esac
# 6.1.8 — `--late "<reason>"`: a merge already on origin cannot be amended. One downstream ticket
# was merged GitHub-side with no Ledger: line, the project's plug refused it, and no run could
# ever stamp it. The plug here is that shape: it refuses a merge with no trailer unless
# TICKET_DONE_LATE is set. Exit codes and the stamp file, in the order the rule has to hold.
cat > "$TD/.astraler/project/ticket-done.sh" <<'PLUG'
#!/bin/sh
sha="$(git log main --format='%H %s' | grep " Merge $1:" | cut -d' ' -f1 | sed -n 1p)"
git show -s --format=%B "$sha" | grep '^Ledger: ' >/dev/null && exit 0
[ -n "${TICKET_DONE_LATE:-}" ] && { echo "admitted late: $TICKET_DONE_LATE"; exit 0; }
echo "no Ledger line" >&2; exit 1
PLUG
chmod +x "$TD/.astraler/project/ticket-done.sh"
( cd "$TD" && git checkout -q -b builder/ABC-16 main && git commit -q --allow-empty -m "ABC-16: w" \
  && git checkout -q main && git merge -q --no-ff builder/ABC-16 -m "Merge ABC-16: w" ) >/dev/null 2>&1
LS="$HARNESS_STAMP_ROOT/harness-ticket-done/ABC-16"
late_run() { ( cd "$TD" && "$@" ) >/dev/null 2>&1; printf '%s%s' "$?" "$([ -f "$LS" ] && echo +stamp)"; }
l1="$(late_run bash "$S/ticket-done.sh" ABC-16 --moved none --late "no trailer")"          # still local: amend it
( cd "$TD" && git update-ref refs/remotes/origin/main main )                                # now it is on origin
l2="$(late_run bash "$S/ticket-done.sh" ABC-16 --moved none)"                               # the plug refuses
l3="$(late_run env TICKET_DONE_LATE=inherited bash "$S/ticket-done.sh" ABC-16 --moved none)" # an inherited value is no declaration
printf '#!/bin/sh\necho "open alice"\n' > "$TD/.astraler/project/tracker-state.sh"
l4="$(late_run bash "$S/ticket-done.sh" ABC-16 --moved none --late "no trailer")"          # the tracker half still decides
printf '#!/bin/sh\necho "closed -"\n' > "$TD/.astraler/project/tracker-state.sh"
l5="$(late_run bash "$S/ticket-done.sh" ABC-16 --moved none --late "merged on GitHub, no trailer")"
if [ "$l1 $l2 $l3 $l4 $l5" = "1 1 1 1 0+stamp" ] && [ "$(grep -c '^  late: merged on GitHub, no trailer' "$LS")" -eq 1 ]; then
  ok "ticket-done --late: refused while the merge is still local, without the flag, on an inherited variable and on an open tracker; stamped with the reason once the merge is on origin"
else
  bad "ticket-done --late" "exit(+stamp) for [local, no flag, inherited env, tracker open, late] = [$l1 $l2 $l3 $l4 $l5], want [1 1 1 1 0+stamp]; stamp: $(cat "$LS" 2>/dev/null || echo none)"
fi
rm -f "$TD/.astraler/project/ticket-done.sh"

# THE PUSH GATE AS A GIT HOOK. hook-git-guard.py is silent on a heredoc, a $(...) or a ( ... )
# (26% of one day's commands downstream), and a ticket's merge reached origin/main unstamped
# inside a heredoc. pre-push-ticket-done.sh sees git's own refs. Refused unstamped, refused when
# the push sits in exactly the line shape the guard skips, allowed once stamped.
PR="$TMP/pp"; rm -rf "$PR"; mkdir -p "$PR"; git init -q --bare "$PR/remote.git"
( cd "$PR" && git init -q -b main work && cd work && git config user.email t@t && git config user.name t \
  && git commit -q --allow-empty -m init && git remote add origin "$PR/remote.git" && git push -q origin main \
  && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main \
  && mkdir -p hooks && printf '#!/bin/sh\nexec "%s" "$@"\n' "$S/pre-push-ticket-done.sh" > hooks/pre-push \
  && chmod +x hooks/pre-push && git config core.hooksPath hooks \
  && git checkout -qb builder/ABC-21 && git commit -q --allow-empty -m "ABC-21: x" \
  && git checkout -q main && git merge -q --no-ff builder/ABC-21 -m "Merge ABC-21: x" ) >/dev/null 2>&1
if ( cd "$PR/work" && HARNESS_STAMP_ROOT="$PR/stamps" git push -q origin main ) >/dev/null 2>&1; then
  bad "pre-push gate" "an unstamped ticket merge was pushed to the base branch"
else
  ok "pre-push refuses an unstamped ticket merge on the base branch"
fi
if ( cd "$PR/work" && X="$(git rev-parse HEAD)" && HARNESS_STAMP_ROOT="$PR/stamps" git push -q origin main ) >/dev/null 2>&1; then
  bad "pre-push gate, guard-blind shape" "a push behind a \$(...) went through, as it did past the guard"
else
  ok "pre-push refuses it in the line shape the guard cannot read"
fi
mkdir -p "$PR/stamps/harness-ticket-done"; : > "$PR/stamps/harness-ticket-done/ABC-21"
( cd "$PR/work" && HARNESS_STAMP_ROOT="$PR/stamps" git push -q origin main ) >/dev/null 2>&1 \
  && ok "pre-push admits the same push once the ticket is stamped" \
  || bad "pre-push stamped" "refused a push whose ticket carries its stamp"
# 5.0.6 — THE SAME THREE EXEMPTIONS, THROUGH THE HOOK. 5.0.4 put them in the guard only and
# planted its four cases on the guard only, so 179/0 passed while `git push` still refused a
# Shaper's merge (inception, 2026-10-29, ADAPTATION-REPORT.md at 66476b55). Each case is a real
# push through pre-push-ticket-done.sh: exit code, not output text.
pp_merge() { # <branch> <subject-and-body> — a fresh branch per call, merged onto main
  ( cd "$PR/work" && git checkout -qb "$1" && git commit -q --allow-empty -m "w" \
    && git checkout -q main && git merge -q --no-ff "$1" -m "$2" ) >/dev/null 2>&1
}
pp_push() { ( cd "$PR/work" && HARNESS_STAMP_ROOT="$PR/stamps" git push -q origin main ) >/dev/null 2>&1; }
pp_undo() { # rewind main AND the remote: after an admitted push the remote is ahead, and the next
            # push would be refused by git as non-fast-forward, which reads as a hook refusal
  ( cd "$PR/work" && git reset -q --hard HEAD~1 && git push -q --no-verify -f origin main ) >/dev/null 2>&1; }
pp_merge shaper/ABC-77 "merge: shaper ABC-77 — QA plan section
Ledger: none"
pp_push && ok "pre-push admits a Shaper's merge by its subject, no stamp" \
        || bad "pre-push shaper subject" "refused a shaper/ merge that closes no ticket"
pp_undo
mkdir -p "$PR/work/.astraler/state"; printf '{"ABC-78":{"role":"shaper","pane_id":"p1"}}' > "$PR/work/.astraler/state/dispatch-record.json"
pp_merge builder/ABC-78a "Merge ABC-78: spec and plan landed
Ledger: none"
pp_push && ok "pre-push admits a merge whose dispatch record says role=shaper" \
        || bad "pre-push record shaper" "refused a merge the record marks as a Shaper's"
pp_undo
printf '{"ABC-78":{"role":"builder","pane_id":"p1"}}' > "$PR/work/.astraler/state/dispatch-record.json"
pp_merge builder/ABC-78b "Merge ABC-78: spec and plan landed
Ledger: none"
if pp_push; then bad "pre-push record builder" "pushed the same unstamped merge once the record says builder"
else ok "pre-push still refuses the same merge when the record says role=builder"; fi
pp_undo
rm -f "$PR/work/.astraler/state/dispatch-record.json"
pp_merge builder/ABC-79 "Merge ABC-79: records only

Ticket-done: n/a — lands no ticket's work
Ledger: none"
pp_push && ok "pre-push admits a merge carrying a Ticket-done: n/a trailer" \
        || bad "pre-push n/a trailer" "refused a merge that declares it lands no ticket's work"
pp_undo
# 6.1.8 — the same narrowing as the guard, through the hook: the role word right before the id
pp_merge shaper/ABC-82 "Merge shaper/ABC-82: spec and QA plan
Ledger: none"
pp_push && ok "pre-push admits \`Merge shaper/<id>: …\`, no stamp" \
        || bad "pre-push shaper/ subject" "refused the second real Shaper merge shape"
pp_undo
pp_merge builder/ABC-83 "Merge ABC-83: fix the QA - walk report
Ledger: none"
if pp_push; then bad "pre-push QA mid-subject" "a Builder's unstamped merge was pushed because its subject mentions QA"; pp_undo
else ok "pre-push refuses a Builder's unstamped merge that mentions QA after its id"; ( cd "$PR/work" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1; fi
pp_merge builder/ABC-84 "Merge ABC-84: shaper: brief wording
Ledger: none"
if pp_push; then bad "pre-push shaper mid-subject" "a Builder's unstamped merge was pushed because its subject mentions shaper"; pp_undo
else ok "pre-push refuses a Builder's unstamped merge that mentions shaper after its id"; ( cd "$PR/work" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1; fi
# first-parent parity (guard since 4.0.3): a merge INSIDE the builder branch naming another
# ticket is not a merge onto the base and owes no stamp
( cd "$PR/work" && git checkout -qb builder/ABC-80 && git commit -q --allow-empty -m "ABC-80: a" \
  && git checkout -qb builder/ABC-81 main && git commit -q --allow-empty -m "ABC-81: b" \
  && git checkout -q builder/ABC-80 && git merge -q --no-ff builder/ABC-81 -m "Merge branch 'builder/ABC-81' into builder/ABC-80" \
  && git checkout -q main && git merge -q --no-ff builder/ABC-80 -m "Merge ABC-80: a" ) >/dev/null 2>&1
: > "$PR/stamps/harness-ticket-done/ABC-80"
pp_push && ok "pre-push reads first-parent merges only: a sync merge inside the branch owes no stamp" \
        || bad "pre-push first-parent" "refused a push for ABC-81, a merge inside the builder branch, not onto main"
pp_undo

# THE SAME EMPTY BRANCH, ON A HISTORY LONGER THAN A PIPE BUFFER. The check above lived as
# `git rev-list --first-parent | grep -qx` under pipefail: grep -q exits at the first line, and
# once rev-list has more than 64 KB to write it takes SIGPIPE, failing the pipeline and stamping
# the empty branch. Deterministic past ~1600 commits (the reviewer measured 10/10 on a 2392-
# commit project, 98 KB), invisible on the short fixture above — which is why it shipped.
TB="$TMP/td-big"; mkdir -p "$TB"
( cd "$TB" && git init -q -b main . && git config user.email t@t && git config user.name t \
  && { for i in $(seq 1 1800); do
         printf 'commit refs/heads/main\ncommitter t <t@t> %s +0000\ndata 3\nc%s\n' "$((1700000000+i))" "$((i % 10))"
         [ "$i" -gt 1 ] || true
       done; } | git fast-import --quiet \
  && git remote add origin "$TB" && git update-ref refs/remotes/origin/main main \
  && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main \
  && git checkout -q main && git branch builder/ABC-13 main ) >/dev/null 2>&1
mkdir -p "$TB/.astraler/project"
printf '#!/bin/sh\necho "closed -"\n' > "$TB/.astraler/project/tracker-state.sh"; chmod +x "$TB/.astraler/project/tracker-state.sh"
if [ "$(git -C "$TB" rev-list --count main 2>/dev/null)" -ge 1700 ]; then
  ( cd "$TB" && bash "$S/ticket-done.sh" ABC-13 --moved none ) >/dev/null 2>&1 \
    && bad "ticket-done empty branch, long history" "stamped an empty branch once rev-list outran the pipe buffer" \
    || ok "ticket-done refuses an empty branch on a history longer than a pipe buffer"
else
  bad "ticket-done long-history fixture" "fast-import did not build 1700+ commits"
fi

# ---------------------------------------------------------------------------------------------
# The `Ledger:` line — a rule nothing could refuse until 2.9.0. Measured in this package on
# 2026-09-14: 1 of the last 60 commits carried it, while the contract had required it since 2.0
# and the project's own site advertised it. These were watched to fail against the guard as it
# stood. The last case is the point of the whole check: a merge whose PROSE mentions the ledger
# is the shape a careful author produces when they mean to comply, and accepting it would pass
# on exactly the merges that skipped the step.
# ---------------------------------------------------------------------------------------------
echo "ledger line — declared, not mentioned (2.9.0)"
LD="$TMP/ld"; mkdir -p "$LD"; ( cd "$LD" && git init -q -b main . && git config user.email t@t && git config user.name t \
  && git commit -q --allow-empty -m init \
  && git remote add origin "$LD" && git update-ref refs/remotes/origin/main HEAD \
  && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main ) >/dev/null 2>&1
LDN=0
ld_merge() { # <subject-and-body> — a fresh branch each call; reusing one silently fails the
             # checkout, leaves the range empty, and turns a deny case green for the wrong reason
  LDN=$((LDN+1))
  ( cd "$LD" && git checkout -qb "builder/ABC-1-$LDN" && git commit -q --allow-empty -m "w" \
    && git checkout -q main && git merge -q --no-ff "builder/ABC-1-$LDN" -m "$1" ) >/dev/null 2>&1
}
mkdir -p "$HARNESS_STAMP_ROOT/harness-ticket-done" && : > "$HARNESS_STAMP_ROOT/harness-ticket-done/ABC-1"
ld_merge "Merge ABC-1: no declaration at all"
guard_in "$LD" deny  "git push origin main"            # no Ledger: line anywhere
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
ld_merge "Merge ABC-1: declared nothing

Ledger: none"
guard_in "$LD" allow "git push origin main"            # `Ledger: none` IS a declaration
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
ld_merge "Merge ABC-1: declared an entry

Ledger: AST-042"
guard_in "$LD" allow "git push origin main"
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
ld_merge "Merge ABC-1: wrote the ledger and moved on

This one updated the Ledger: carefully, see the entry."
guard_in "$LD" deny  "git push origin main"            # a MENTION is not a declaration
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
# 5.0.4 — a Shaper's merge closes no ticket: `shaper/<epic>` with no stamp pushes when the record
# says role=shaper, or the subject carries the branch shape, or a `Ticket-done: n/a` trailer; the
# same id as a Builder merge with no stamp is still refused (nizzy, 2026-10-29: an open epic's
# merge was refused and the subject reworded to hide the id)
ld_merge "merge: shaper ABC-77 — QA plan section

Ledger: none"
guard_in "$LD" allow "git push origin main"            # subject names the shaper
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
mkdir -p "$LD/.astraler/state"; printf '{"ABC-78":{"role":"shaper","pane_id":"p1"}}' > "$LD/.astraler/state/dispatch-record.json"
ld_merge "Merge ABC-78: spec and plan landed

Ledger: none"
guard_in "$LD" allow "git push origin main"            # record says shaper
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
printf '{"ABC-78":{"role":"builder","pane_id":"p1"}}' > "$LD/.astraler/state/dispatch-record.json"
ld_merge "Merge ABC-78: spec and plan landed

Ledger: none"
guard_in "$LD" deny  "git push origin main"            # ...and the same merge as a Builder's is refused
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
ld_merge "Merge ABC-79: records only

Ticket-done: n/a — lands no ticket's work
Ledger: none"
guard_in "$LD" allow "git push origin main"            # explicit trailer
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
# 6.1.8 — the role word stands right before the id. Planted 2026-11-11, 2 of 2 passed with no
# stamp: a Builder's merge that only mentions QA or shaper after its id. Each carries
# `Ledger: none` and is alone in the range, so a deny here is the missing stamp and nothing else.
ld_merge "Merge shaper/ABC-82: spec and QA plan

Ledger: none"
guard_in "$LD" allow "git push origin main"            # the second real Shaper shape
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
ld_merge "Merge ABC-83: fix the QA - walk report

Ledger: none"
guard_in "$LD" deny  "git push origin main"            # a Builder's merge that mentions QA
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
ld_merge "Merge ABC-84: shaper: brief wording

Ledger: none"
guard_in "$LD" deny  "git push origin main"            # ...or shaper
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
rm -f "$LD/.astraler/state/dispatch-record.json"
ld_merge "Merge ABC-1: empty value

Ledger:"
guard_in "$LD" deny  "git push origin main"            # a bare key declares nothing
( cd "$LD" && git reset -q --hard HEAD~1 ) >/dev/null 2>&1
# 4.0.3 — a Builder's sync merge of the base into its branch is in the pushed range and owes no
# Ledger line; only first-parent merges onto the base are judged. Measured downstream: two
# pushes refused on such merges, ten minutes of history rewriting each.
LDN=$((LDN+1))
( cd "$LD" && git checkout -qb "builder/ABC-1-$LDN" && git commit -q --allow-empty -m "w1" \
  && git checkout -q main && git commit -q --allow-empty -m "base moved" \
  && git checkout -q "builder/ABC-1-$LDN" && git merge -q --no-ff main -m "sync main into ticket (no ledger line)" \
  && git checkout -q main && git merge -q --no-ff "builder/ABC-1-$LDN" -m "Merge ABC-1: with sync below

Ledger: none" ) >/dev/null 2>&1
guard_in "$LD" allow "git push origin main"            # the sync merge is second-parent history

# ---------------------------------------------------------------------------------------------
# Residency by REAL cwd (2.8, adopted from a downstream project's ten-case proof). Real
# fabricated processes with real cwds, never a mock of lsof. Cases 1 and 2 are the two the
# argv form got WRONG in opposite directions: a resident whose argv never names the path, and
# a non-resident whose argv does. Watched to fail against the `pgrep -f <path>` guard.
# ---------------------------------------------------------------------------------------------
echo "worktree reaper — whole cwd, never the caller's own worktree (9.1.14)"
# Real processes. Watched to fail on 9.1.13: the caller stood in the worktree and an outsider whose cwd
# held a space was killed (one downstream project, 2026-12-25: Orca's terminal host, three panes down).
if have lsof; then
  RP="$TMP/reap dir"; mkdir -p "$RP/wt/a dir/b" "$RP/wt-2" "$RP/Application Support/orca"
  ( cd "$RP/Application Support/orca" && exec sleep 600 ) & rp_out=$!
  ( cd "$RP/wt/a dir/b" && exec sleep 600 ) & rp_in=$!
  ( cd "$RP/wt-2" && exec sleep 600 ) & rp_sib=$!
  sleep 0.5
  rp_state() { local s="" p; for p in $rp_out $rp_in $rp_sib; do kill -0 "$p" 2>/dev/null && s="$s:up" || s="$s:down"; done; echo "$s"; }
  ( cd "$RP/wt" && bash "$S/reap-worktree-processes.sh" "$RP/wt" ) >/dev/null 2>&1; rp_rc=$?
  [ "$rp_rc$(rp_state)" = "4:up:up:up" ] && ok "a call from inside the worktree is refused and kills nothing" || bad "reaper from inside" "$rp_rc$(rp_state)"
  ( cd "$RP" && bash "$S/reap-worktree-processes.sh" "$RP/wt" ) >/dev/null 2>&1; rp_rc=$?
  [ "$rp_rc$(rp_state)" = "0:up:down:up" ] && ok "from the base: a resident under a spaced path is reaped, a spaced outsider and a sibling live" || bad "reaper from the base" "$rp_rc$(rp_state)"
  # the shape a Builder ran in the field: the wrapper, "$PWD", detached; its plug must not run either
  mkdir -p "$RP/wt/.astraler/project"; printf 'touch "$1/plug-ran"\n' > "$RP/wt/.astraler/project/cleanup-worktree.sh"; chmod +x "$RP/wt/.astraler/project/cleanup-worktree.sh"
  ( cd "$RP/wt" && git init -q . ); ( cd "$RP/wt" && exec sleep 600 ) & rp_in=$!
  ( cd "$RP/wt" && ( bash "$S/release-worktree-resources.sh" "$PWD" >/dev/null 2>&1; echo $? > "$RP/rc" ) & )
  for _ in $(seq 60); do [ -s "$RP/rc" ] && break; sleep 0.5; done
  [ "$(cat "$RP/rc" 2>/dev/null)$(rp_state)$([ -e "$RP/wt/plug-ran" ] && echo :plug)" = "4:up:up:up" ] && ok "release from inside, detached: refused before the reap and the project plug" || bad "release from inside" "$(cat "$RP/rc" 2>/dev/null)$(rp_state)"
  kill "$rp_in" 2>/dev/null; wait "$rp_in" 2>/dev/null
  # the misread itself, without the refusal in front of it: a relative cwd is no evidence
  sed '/^if cwd_matches "$(pwd -P)"/,/^fi$/d' "$S/reap-worktree-processes.sh" > "$TMP/reap-nofence.sh"
  ( cd "$RP/wt" && bash "$TMP/reap-nofence.sh" "$RP/wt" ) >/dev/null 2>&1; rp_rc=$?
  [ "$rp_rc$(rp_state)" = "0:up:down:up" ] && ok "the parser alone never reads a spaced outsider as resident" || bad "reaper parser" "$(rp_state)"
  kill "$rp_out" "$rp_sib" 2>/dev/null; wait "$rp_out" "$rp_sib" 2>/dev/null
else
  echo "  skip worktree reaper — lsof not installed on this machine"
fi

echo "dispatch-record.py — the dispatcher's half goes in beside the pane's (9.1.14)"
DR2="$TMP/drec"; mkdir -p "$DR2/.astraler/state"; ( cd "$DR2" && git init -q . )
printf '{"AB-1":{"pane_id":"p1","session_id":"s1"},"AB-2":{"pane_id":"p2"}}' > "$DR2/.astraler/state/dispatch-record.json"
( cd "$DR2" && python3 "$S/dispatch-record.py" patch AB-1 '{"write_set":["a.ts"]}' && python3 "$S/dispatch-record.py" delete AB-2 ) >/dev/null 2>&1; dr_rc=$?
( cd "$DR2" && python3 "$S/dispatch-record.py" patch AB-1 '{"pane_id":"x"}' ) >/dev/null 2>&1; dr_owned=$?
dr_got="$(python3 -c 'import json,sys;print(json.dumps(json.load(open(sys.argv[1])),sort_keys=True))' "$DR2/.astraler/state/dispatch-record.json")"
[ "$dr_rc:$dr_owned:$dr_got" = '0:1:{"AB-1": {"pane_id": "p1", "session_id": "s1", "write_set": ["a.ts"]}}' ] \
  && ok "patch keeps the pane's fields, delete drops one key, a field the mod owns is refused" || bad "dispatch-record.py" "$dr_rc:$dr_owned:$dr_got"
DR_MOD="$(dirname "$S")/.claude/skills/astragentic-dispatch/hooks/register.tsx"
if [ -f "$DR_MOD" ]; then
  python3 - "$S/dispatch-record.py" "$DR_MOD" <<'PY' && ok "its writer is the mod's, byte for byte" || bad "dispatch-record.py writer" "differs from RECORD_WRITER"
import re, sys
a = re.search(r"WRITER = r'''\n(.*?)'''", open(sys.argv[1]).read(), re.S).group(1)
b = re.search(r"const RECORD_WRITER = `\n(.*?)`\n", open(sys.argv[2]).read(), re.S).group(1)
sys.exit(a != b)
PY
fi

echo "worktree residency — by real cwd, fails closed without lsof (2.8)"
if have lsof; then
  RW="$TMP/resident-wt"; mkdir -p "$RW"; R2="$TMP/rwr"
  ( cd "$R2" && bash "$S/release-worktree-resources.sh" "$RW" ) >/dev/null 2>&1   # stamp it, so residency is the only question
  # A virtual shell job id ($!) may finish while its exec child still holds RW.
  # Own the actual child and reap it before starting the opposite case.
  for residency in inside outside; do
    if out="$(python3 - "$S/hook-git-guard.py" "$RW" "$residency" <<'PY' 2>&1
import json, os, shlex, subprocess, sys
hook, wt, case = sys.argv[1:]
inside = case == 'inside'
argv0 = 'app-server-broker' if inside else wt
payload = dict(hook_event_name='PreToolUse', tool_name='Bash',
               tool_input=dict(command='git worktree remove ' + shlex.quote(wt)))
with subprocess.Popen([argv0, '60'], executable='sleep', cwd=wt if inside else os.path.dirname(wt)) as child:
    try:
        out = subprocess.check_output([sys.executable, hook], input=json.dumps(payload), text=True)
        if child.poll() is not None:
            sys.exit('fixture exited before residency check')
        if inside:
            decision = json.loads(out)['hookSpecificOutput']
            if decision['permissionDecision'] != 'deny' or str(child.pid) not in decision['permissionDecisionReason']:
                sys.exit('expected denial naming resident pid %s: %s' % (child.pid, out))
        elif out.strip():
            sys.exit('expected allow for nonresident pid %s: %s' % (child.pid, out))
    finally:
        child.terminate()
PY
    )"; then ok "guard worktree residency: cwd $residency, argv opposite"
    else bad "guard worktree residency: cwd $residency" "$out"; fi
  done
  # lsof unreachable → fail closed
  PY3="$(command -v python3)"; NOPATH="$TMP/nopath"; mkdir -p "$NOPATH"; ln -sf "$PY3" "$NOPATH/python3"
  out="$(printf '%s' "git worktree remove $RW" | python3 -c '
import sys, json
print(json.dumps({"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":sys.stdin.read()}}))' \
    | PATH="$NOPATH" HARNESS_HOOK_LOG="$TMP/hook.log" "$PY3" "$S/hook-git-guard.py" 2>/dev/null)"
  case "$out" in *"cannot verify"*) ok "guard fails closed when lsof is unreachable" ;; *) bad "guard without lsof" "did not fail closed: ${out:-allowed}" ;; esac
  # the pure parser rejects a malformed listing outright
  # importlib would write scripts/__pycache__/*.pyc into the tree under test, and the ledger
  # index scans that directory for citations — a stale INDEX verdict from a test artefact.
  PYTHONDONTWRITEBYTECODE=1 "$PY3" - "$S/hook-git-guard.py" <<'PYT' && ok "malformed lsof listing rejects the whole table" || bad "lsof parser" "accepted a malformed listing"
import importlib.util, sys
spec = importlib.util.spec_from_file_location("g", sys.argv[1]); g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
assert g._parse_lsof_pcn(["p1","cx","n/a","p2","cy"], "0") is None          # trailing record missing n
assert g._parse_lsof_pcn(["p1","cx","n/a","zz"], "0") is None               # unknown tag
assert g._parse_lsof_pcn(["p1","cx","n/a","p2","cy","n/b"], "2") == {"1": g.resolve_path("/a")}
PYT
else
  echo "  skip worktree residency — lsof not installed on this machine"
fi

# ---------------------------------------------------------------------------------------------
# A RULE IS REGISTERED, OR IT IS INERT (2.7.13, 2.9.0).
#
# 2.7.13 is titled "the guard shipped for three runtimes and was registered on one". Claude is
# now the only role runtime, so what is left to pin is the half that still applies: every hook
# script the payload ships is named by .claude/settings.json, and the rules that outlive
# compaction are present in the Claude adapters. Both were watched to fail here before they
# were fixed.
# ---------------------------------------------------------------------------------------------
echo "one rule, registered where it is loaded"

# WHY THIS SECTION IS NO LONGER `pkg_only` (2.10.0). It was, and that was the same defect it
# exists to catch, one floor down. The payload is where these four files are AUTHORED; the
# adapted project is where they are actually LOADED, and it is the only place they can drift.
# The check that proves a rule reached the runtime must run where the runtime is.
PAY="$ROOT/harness"; [ "$LAYOUT" = project ] && PAY="$ROOT"
for role in thomas shaper builder qa pr-reviewer ba quick-builder dev; do
  cla="$PAY/.claude/agents/$role.md"
  # A project may not run all four roles, and a surface that does not exist there is not a
  # drifted surface. Absent files are reported as scope, never as a failure.
  present=0; miss=""
  [ -f "$cla" ] && present=1
  if [ "$present" -eq 0 ]; then
    SKIPPED=$((SKIPPED+1)); echo "  skip compaction rules: $role — no Claude adapter here"
    continue
  fi
  [ ! -f "$cla" ] || grep -qi 'survives compaction' "$cla" || miss="$miss claude"
  [ -z "$miss" ] && ok "compaction rules present in the Claude adapter: $role" \
                 || bad "compaction rules missing for $role" "absent on:$miss"
done

# Every hook script the payload ships must be named by the runtime's hook registration
# (.claude/settings.json). A script that ships and is registered nowhere is inert.
for hk in hook-git-guard.py hook-contract-reload.py hook-tracker-status.py; do
  inc=$(grep -c "$hk" "$PAY/.claude/settings.json" 2>/dev/null || echo 0)
  if [ "$inc" -gt 0 ]; then ok "registered in .claude/settings.json: $hk"
  else bad "$hk not registered" "shipped but named nowhere in .claude/settings.json — the hook is inert"; fi
done

# hook-contract-reload had no case at all until 2.9.0, which is its own finding: the hook that
# defends the one failure whose correlation was measured as total had never been watched to
# fire, or to stay quiet.
reload() { # <expect fire|silent> <json>
  local want="$1" out got
  out="$(printf '%s' "$2" | python3 "$S/hook-contract-reload.py" 2>/dev/null)"
  if [ -n "$out" ]; then got=fire; else got=silent; fi
  [ "$want" = "$got" ] && ok "contract-reload $want: $3" || bad "contract-reload $3" "expected $want, got $got"
}
reload fire   '{"hook_event_name":"SessionStart","source":"compact","agent_type":"builder"}' "compact re-arms"
reload silent '{"hook_event_name":"SessionStart","source":"startup"}'                        "startup does not"
reload silent '{"hook_event_name":"SessionStart","source":"clear"}'                          "clear does not"
reload silent 'not json at all'                                                              "malformed stdin is silent"
reload fire   '{"hook_event_name":"SessionStart","source":"compact"}'                        "no role named still re-arms"

# ---------------------------------------------------------------------------------------------
# hook-tracker-status.py (2.10.0) — the hook that deletes an obligation instead of raising its
# tier (AST-142). Every case below was watched to FAIL against an empty scripts/ before the
# script existed, which is the only thing that earns a case a place here (AST-137).
#
# What is actually under test is the FAILURE discipline, not the happy path: this fires at the
# top of every session on every runtime, so a plug that is missing, dead, slow or silent must
# cost one line on stderr and nothing else. A session-start hook that can abort a session is a
# worse defect than the one it fixes.
# ---------------------------------------------------------------------------------------------
echo "hook-tracker-status — the moment, and every way the plug can let it down"

TS="$TMP/tracker"; mkdir -p "$TS/.astraler/project"; ( cd "$TS" && git init -q . ) >/dev/null 2>&1
tstat() { # <expect inject|silent> <json> <label>
  local want="$1" out got
  out="$( cd "$TS" && printf '%s' "$2" | CLAUDE_PROJECT_DIR="$TS" python3 "$S/hook-tracker-status.py" 2>/dev/null )"
  case "$out" in *additionalContext*) got=inject ;; *) got=silent ;; esac
  [ "$want" = "$got" ] && ok "tracker-status $want: $3" \
                       || bad "tracker-status $3" "expected $want, got $got"
}

# An absent plug is an empty socket: a note, never a failure, and never a broken session.
tstat silent '{"hook_event_name":"SessionStart","source":"startup"}' "no plug is an empty socket"
( cd "$TS" && printf '%s' '{"source":"startup"}' | python3 "$S/hook-tracker-status.py" >/dev/null 2>&1 ) \
  && ok "exits 0 with no plug" || bad "exit status with no plug" "a session-start hook must never fail closed"

printf '#!/bin/sh\necho "| open | wip |"\necho "| 12 | 3 |"\n' > "$TS/.astraler/project/tracker-status.sh"
chmod +x "$TS/.astraler/project/tracker-status.sh"
tstat inject '{"hook_event_name":"SessionStart","source":"startup"}' "a working plug is injected"
tstat inject '{"hook_event_name":"SessionStart","source":"resume"}'  "resume injects"
tstat inject '{"source":"startup"}'                                  "a payload with no event name still injects"
# compact belongs to hook-contract-reload: re-fetching there hands the agent two snapshots of
# the same board taken seconds apart and no way to tell which one its summary was reasoning on.
tstat silent '{"hook_event_name":"SessionStart","source":"compact"}' "compact is not this hook's moment"
tstat silent 'not json at all'                                       "malformed stdin is silent"
out="$( cd "$TS" && printf '%s' '{"source":"startup"}' | CLAUDE_PROJECT_DIR="$TS" python3 "$S/hook-tracker-status.py" 2>/dev/null )"
case "$out" in *"12"*) ok "the plug's own output reaches the context" ;;
               *)      bad "plug output" "the injected block did not carry what the plug printed" ;; esac

printf '#!/bin/sh\nexit 4\n' > "$TS/.astraler/project/tracker-status.sh"
tstat silent '{"source":"startup"}' "a plug that exits non-zero fails open"
printf '#!/bin/sh\nexit 0\n' > "$TS/.astraler/project/tracker-status.sh"
tstat silent '{"source":"startup"}' "a plug that prints nothing fails open"
printf '#!/bin/sh\nyes ABCDEFGHIJ | head -2000\n' > "$TS/.astraler/project/tracker-status.sh"
out="$( cd "$TS" && printf '%s' '{"source":"startup"}' | CLAUDE_PROJECT_DIR="$TS" python3 "$S/hook-tracker-status.py" 2>/dev/null )"
case "$out" in *"Cut off at"*) ok "an oversized plug is truncated AND says so" ;;
               *)              bad "truncation" "a cut-off count that does not admit it is worse than none" ;; esac
chmod -x "$TS/.astraler/project/tracker-status.sh"
tstat silent '{"source":"startup"}' "a non-executable plug fails open"

# ---------------------------------------------------------------------------------------------
# check-reachability checks 9 and 10 (2.10.0) — from the audit in AST-140/141. Check 11 (a rule
# follows its role's runtime) retired in 4.0.0 with the second runtime it watched for.
# Each is driven through a FIXTURE built to trip it, because a check that has only ever been run
# against a clean tree has been watched to stay quiet and never watched to fire.
# ---------------------------------------------------------------------------------------------
if pkg_only "reachability 9/10 fixtures"; then
echo "reachability — mention is not invocation, an assertion is about now"

RX="$TMP/rx"; rm -rf "$RX"; mkdir -p "$RX"
cp -R "$ROOT/harness" "$RX/harness"; mkdir -p "$RX/prompts"
# A staged release FLATTENS prompts/ to its root, and this suite runs there too (install.sh
# stages, then runs the staged copy of itself). Take the file from whichever layout we are in,
# or the fixture is missing a surface every check below scans and the baseline case fails for
# a reason that has nothing to do with what is being tested.
cp "$ROOT/prompts/ADAPT-HARNESS.md" "$RX/prompts/" 2>/dev/null \
  || cp "$ROOT/ADAPT-HARNESS.md" "$RX/prompts/" 2>/dev/null
cp "$ROOT/README.md" "$ROOT/install.sh" "$ROOT/check-requirements.sh" "$RX/" 2>/dev/null

# CAPTURE, NEVER PIPE. This file runs under `set -o pipefail` and check-reachability.py exits 1
# when it has findings, so `rx | grep -q "the finding"` returns 1 — the pipeline inherits the
# tool's failure — and the case reads a CORRECT detection as a miss. The mirror is worse: the
# `goes quiet` cases were passing because grep found nothing on a clean tree, which is also what
# they would do if the tool were broken and printed nothing at all. Both halves were measured
# here on 2026-09-16 before this comment existed.
rx()  { python3 "$S/check-reachability.py" "$RX" 2>&1; }

out="$(rx)"
says "$out" "All reachability checks passed" \
  && ok "the fixture copy is clean before anything is broken" \
  || bad "fixture baseline" "the copy already fails; every case below would be meaningless"

# 9 — a script named ONLY in a comment and in a printed string. This is the exact shape that
# scored an orphan as wired downstream: two comments and one `note "... (reap with tools/X)"`.
#
# The fixture's filename is COMPOSED and never written out whole, because this file is itself a
# payload script: a literal name here is a real script-to-script edge, check 9 reads it as a
# call site, and the fixture reports itself wired. Measured — that is how the first version of
# this case failed.
MO="orph""an-fixture.sh"
cat > "$RX/harness/scripts/$MO" <<'EOS'
#!/bin/sh
echo "I am shipped and nobody runs me"
EOS
printf '\n# see scripts/%s for the same logic\n' "$MO" >> "$RX/harness/scripts/ledger-index.sh"
printf 'echo "run scripts/%s by hand if this is ever non-zero"\n' "$MO" >> "$RX/harness/scripts/ledger-index.sh"
out="$(rx)"
says "$out" "$MO is shipped and nothing calls it" \
  && ok "check 9 refuses a comment and a printed string as call sites" \
  || bad "check 9 mention-vs-invocation" "a mention was accepted as a call — the 2.10.0 defect is back"
# ...and the same script, genuinely invoked, must go quiet — verified against a PASSING verdict,
# not against the absence of a string, so a tool that printed nothing could not pass this.
printf 'sh "$(dirname "$0")/%s" >/dev/null 2>&1 || true\n' "$MO" >> "$RX/harness/scripts/ledger-index.sh"
out="$(rx)"
says "$out" "All reachability checks passed" \
  && ok "check 9 goes quiet once the script is really invoked" \
  || bad "check 9 accepts a real call" "a genuinely invoked script is still reported as an orphan"
rm -f "$RX/harness/scripts/$MO"
cp "$ROOT/harness/scripts/ledger-index.sh" "$RX/harness/scripts/ledger-index.sh"

# 10 — a present-tense binding to a file that does not exist, and the `(gone)` retirement.
printf '\n### AST-999 — fixture\n\nBound: `.agents/roles/no-such-role.md`.\n' \
  >> "$RX/harness/.agents/memory/recurring-failure-modes.md"
out="$(rx)"
says "$out" "asserts a live binding to .agents/roles/no-such-role.md" \
  && ok "check 10 catches a Bound: line whose target is gone" \
  || bad "check 10" "a dead present-tense binding passed — this is the four-release footnote again"
python3 - "$RX" <<'EOS'
import sys, os
p = os.path.join(sys.argv[1], "harness", ".agents", "memory", "recurring-failure-modes.md")
t = open(p).read().replace("`.agents/roles/no-such-role.md`.", "`.agents/roles/no-such-role.md` (gone).")
open(p, "w").write(t)
EOS
out="$(rx)"
says "$out" "All reachability checks passed" \
  && ok 'check 10 accepts (gone) as an explicit retirement' \
  || bad "check 10 (gone)" "an explicitly retired citation is still reported"
cp "$ROOT/harness/.agents/memory/recurring-failure-modes.md" \
   "$RX/harness/.agents/memory/recurring-failure-modes.md"

# 10 — THE SAME CLAIM WITH A STAR IN IT. `Bound: `x/*.toml`` was not a resolved binding, not a
# finding and not even a counted assertion: the pattern demanded both backticks and `*` was
# outside its character class, so the citation matched nothing at all. Two entries carried that
# shape while the files behind it were renamed away (2.12.0), and check 10 stayed green over
# both. Watched to fail here first: with the star, invisible; without it, caught (AST-147).
printf '\n### AST-998 — fixture\n\nBound: `.agents/roles/*.no-such-suffix.md`.\n' \
  >> "$RX/harness/.agents/memory/recurring-failure-modes.md"
out="$(rx)"
says "$out" "asserts a live binding to .agents/roles/*.no-such-suffix.md" \
  && ok "check 10 reads a globbed binding that matches no file" \
  || bad "check 10 glob" "a starred Bound: line was excused by the pattern that was meant to read it"
cp "$ROOT/harness/.agents/memory/recurring-failure-modes.md" \
   "$RX/harness/.agents/memory/recurring-failure-modes.md"
out="$(rx)"
says "$out" "All reachability checks passed" \
  && ok "check 10 stays quiet on the payload's own globbed bindings" \
  || bad "check 10 glob" "a live glob binding in the shipped ledger reads as rot"

# docs-staleness axis 4 must actually READ the shipped prompts. Three attempts at that scope
# fix each passed `bash -n`, printed `(clean)`, and scanned zero files — an array that read as
# unbound inside the process substitution, a guard that two byte-identical copies disagreed
# about, and finally the real cause: `$ROOT` here is the PAYLOAD dir, so `$ROOT/prompts` does
# not exist. A check whose verdict is indistinguishable between "nothing wrong" and "nothing
# read" is the failure this whole release is named for, so it is pinned by planting a token.
#
# The token is COMPOSED, never written whole: this file lives in scripts/, which axis 4 scans,
# so a literal project-shaped id here makes that axis report on the suite itself, forever. The
# same trap as the orphan fixture above — met twice in one afternoon, which is why both now
# build their fixture names at run time.
TOK="XY""Z-991"
PF="$RX/prompts/ADAPT-HARNESS.md"
if [ -f "$PF" ]; then
  cp "$PF" "$PF.orig"
  printf '\nFixture token: %s.\n' "$TOK" >> "$PF"
  out="$(bash "$S/docs-staleness-audit.sh" "$RX/harness" 2>&1)"
  says "$out" "$TOK" \
    && ok "docs-staleness axis 4 reads the shipped prompts" \
    || bad "axis 4 prompts scope" "a project-shaped id in ADAPT-HARNESS.md went unreported"
  mv "$PF.orig" "$PF"
  out="$(bash "$S/docs-staleness-audit.sh" "$RX/harness" 2>&1)"
  says "$out" "$TOK" \
    && bad "axis 4 prompts scope" "still reporting a token that was removed" \
    || ok "axis 4 goes quiet once the token is gone"
else
  SKIPPED=$((SKIPPED+1)); echo "  skip axis 4 prompts scope — no prompts/ in this layout"
fi

# 4 — a project's own vocabulary. Before 2.10.0 the only place to silence a skill-shaped token
# was the payload set inside check-reachability.py, so the project redid that edit on every
# upgrade and the error text told it to. Watched here both ways: red without the plug, green
# with it — the second half matters more, because an allowance that does not actually allow is
# how a gate stays permanently red and stops being read.
VOC="$TMP/rxvoc"; rm -rf "$VOC"; cp -R "$RX" "$VOC"
python3 - "$VOC" <<'EOS'
import sys, os
p = os.path.join(sys.argv[1], "harness", ".agents", "roles", "thomas.md")
open(p, "a").write("\n\nA container this project runs: `some-project-stage-server`.\n")
EOS
out="$(python3 "$S/check-reachability.py" "$VOC" 2>&1)"
says "$out" "names 'some-project-stage-server'" \
  && ok "check 4 flags a skill-shaped token it does not know" \
  || bad "check 4 vocabulary" "an unknown skill-shaped token passed unreported"
mkdir -p "$VOC/.astraler/project"
printf '# this project'"'"'s own words\nsome-project-stage-server\n' > "$VOC/.astraler/project/not-a-skill.txt"
out="$(python3 "$S/check-reachability.py" "$VOC" 2>&1)"
says "$out" "names 'some-project-stage-server'" \
  && bad "check 4 project vocabulary" "the plug was declared and the token is still reported" \
  || ok "check 4 accepts .astraler/project/not-a-skill.txt"

# 3 — PROJECT layout reads the adaptation prompt from the staged release. The checker looked
# for ADAPT-HARNESS.md at `<ROOT>/prompts/` and `<ROOT>/`, which are the package's and a staged
# release's homes; an adopted project has it at `.astraler/releases/<applied>/` only. So in every
# project check 3 ran without the prompt while the verdict's scope line still claimed it, and the
# first skill the prompt alone names (`astragentic-update-install`, 6.0.0) passed here and failed
# downstream (inception, 2026-11-08, first 5.1.x -> 6.0.x apply). The suite never saw it because
# every reachability fixture is package layout. This one is project layout: payload at the root,
# the release staged beside it, the prompt ONLY in the release dir, and a fixture skill that the
# prompt alone names. Green with the prompt in place, red the moment it is removed — both halves,
# because a surface that is claimed and never read is exactly the defect.
PRJ="$TMP/rxprj"; rm -rf "$PRJ"; mkdir -p "$PRJ/.astraler/releases/9.9.9" "$PRJ/.astraler/state"
cp -R "$RX/harness/." "$PRJ/"; cp -R "$RX/harness" "$PRJ/.astraler/releases/9.9.9/harness"
cp "$RX/prompts/ADAPT-HARNESS.md" "$PRJ/.astraler/releases/9.9.9/ADAPT-HARNESS.md"
cp "$RX/README.md" "$RX/check-requirements.sh" "$PRJ/" 2>/dev/null
echo 9.9.9 > "$PRJ/.astraler/state/applied-version"
# the project's entry doc names the two scripts the prompt tells it to run, as adopters do
printf '# fixture\nRun `scripts/check-reachability.py` and `scripts/docs-staleness-audit.sh` before a release.\n' > "$PRJ/AGENTS.md"
PS="prompt-only""-fixture-skill"
for d in "$PRJ" "$PRJ/.astraler/releases/9.9.9/harness"; do
  mkdir -p "$d/.claude/skills/$PS"
  printf -- '---\nname: %s\ndescription: named by the adaptation prompt and nothing else\n---\n' "$PS" > "$d/.claude/skills/$PS/SKILL.md"
done
printf '\nThe payload also ships `%s`.\n' "$PS" >> "$PRJ/.astraler/releases/9.9.9/ADAPT-HARNESS.md"
out="$(python3 "$S/check-reachability.py" "$PRJ" 2>&1)"
says "$out" "project layout" && says "$out" "All reachability checks passed" \
  && ok "check 3 reads the staged release's ADAPT-HARNESS.md in a project layout" \
  || bad "check 3 project prompt" "a skill the adaptation prompt names is reported unreached in a project: $(printf '%s' "$out" | grep FAIL | head -3)"
# 6.1.13 — check 10 in a project reads the project and its applied release, never the folder
# above it (nizzy at 6.1.12: exit 1, 16 findings, `thomas.md` among them while it sat in
# `.agents/roles/`; the walk started at the project's parent, which could not be listed). The
# parent here is unlistable: the ledger's own shorthand and package citations still resolve, and
# a binding to a file that exists nowhere is still named.
PAR="$TMP/rxpar"; chmod 755 "$PAR" 2>/dev/null; rm -rf "$PAR"; mkdir -p "$PAR"; cp -R "$PRJ" "$PAR/proj"
printf '\n## AST-998 fixture\n\nBound: `thomas.md`, `prompts/ADAPT-HARNESS.md`.\n' >> "$PAR/proj/.agents/memory/recurring-failure-modes.md"
chmod 111 "$PAR"
out="$(cd "$PAR/proj" && python3 "$S/check-reachability.py" 2>&1)"; rc=$?
printf '\nBound: `no-such-binding-file.md`.\n' >> "$PAR/proj/.agents/memory/recurring-failure-modes.md"
out2="$(cd "$PAR/proj" && python3 "$S/check-reachability.py" 2>&1)"; rc2=$?
chmod 755 "$PAR"
if [ "$rc" -eq 0 ] && [ "$rc2" -eq 1 ] && says "$out2" "live binding to no-such-binding-file.md" && [ "$(printf '%s' "$out2" | grep -c 'FAIL 10')" -eq 1 ]; then
  ok "check 10 in a project resolves the ledger against the project and its applied release with the parent folder unlistable, and still names a binding that exists nowhere (6.1.13)"
else
  bad "check 10 project layout" "exit $rc then $rc2: $(printf '%s' "$out" | grep -c 'FAIL 10') and $(printf '%s' "$out2" | grep -c 'FAIL 10') findings"
fi
# 9.0.3 — a fresh 9.x project carries the ledger only in its release archive (install.sh stopped
# copying it in 9.0.0). The archive's own `Bound:` lines cite `.agents/memory/recurring-failure-modes.md`,
# and the walk skipped every directory under `.astraler/releases/`, so check 10 failed every fresh
# install (scratch install of 9.0.2: exit 1, `FAIL 10`). Both halves: archive-only is clean, and a
# binding that exists nowhere is still named.
FRESH="$TMP/rxfresh"; rm -rf "$FRESH"; cp -R "$PRJ" "$FRESH"; rm -f "$FRESH/.agents/memory/recurring-failure-modes.md"
out="$(python3 "$S/check-reachability.py" "$FRESH" 2>&1)"; rc=$?
printf '\n## AST-997 fixture\n\nBound: `no-such-binding-file.md`.\n' > "$FRESH/.agents/memory/project-lessons.md"
out2="$(python3 "$S/check-reachability.py" "$FRESH" 2>&1)"; rc2=$?
if [ "$rc" -eq 0 ] && ! says "$out" "FAIL 10" && [ "$rc2" -eq 1 ] && says "$out2" "live binding to no-such-binding-file.md"; then
  ok "check 10 on a fresh 9.x project resolves the archive-only ledger and still names a dead binding (9.0.3)"
else
  bad "check 10 fresh project" "exit $rc then $rc2: $(printf '%s' "$out" | grep 'FAIL' | head -2)"
fi
rm -rf "$FRESH"
rm "$PRJ/.astraler/releases/9.9.9/ADAPT-HARNESS.md"
out="$(python3 "$S/check-reachability.py" "$PRJ" 2>&1)"
says "$out" "skill '$PS' is reached by nothing" \
  && ok "check 3 goes red once the staged prompt is gone" \
  || bad "check 3 project prompt (red half)" "with no prompt anywhere the fixture skill still passed — the surface is not being read"
# ...and mid-upgrade: applied-version still names the OLD release, whose prompt does not name
# the skill, while CANDIDATE names the new one, whose prompt does. install.sh stamps only on a
# conflict-free --apply; otherwise ADAPT-HARNESS §7 stamps AFTER §6's gate runs. Reading the
# applied prompt alone leaves a skill the new prompt names red in exactly that window, so every
# staged prompt the project is answerable for is read, as the ownership manifest already is.
mkdir -p "$PRJ/.astraler/releases/8.8.8"
cp "$RX/prompts/ADAPT-HARNESS.md" "$PRJ/.astraler/releases/8.8.8/ADAPT-HARNESS.md"
cp -R "$RX/harness" "$PRJ/.astraler/releases/8.8.8/harness"
echo 8.8.8 > "$PRJ/.astraler/state/applied-version"; echo 9.9.9 > "$PRJ/.astraler/CANDIDATE"
cp "$RX/prompts/ADAPT-HARNESS.md" "$PRJ/.astraler/releases/9.9.9/ADAPT-HARNESS.md"
printf '\nThe payload also ships `%s`.\n' "$PS" >> "$PRJ/.astraler/releases/9.9.9/ADAPT-HARNESS.md"
out="$(python3 "$S/check-reachability.py" "$PRJ" 2>&1)"
says "$out" "All reachability checks passed" \
  && ok "check 3 reads the CANDIDATE release's prompt while applied-version still names the old one" \
  || bad "check 3 mid-upgrade prompt" "the new release's prompt was not read before the stamp: $(printf '%s' "$out" | grep FAIL | head -3)"

fi
# A path is never built from unvetted input: a role name with a separator must not escape.
out="$(printf '%s' '{"hook_event_name":"SessionStart","source":"compact","agent_type":"../../etc/passwd"}' \
       | python3 "$S/hook-contract-reload.py" 2>/dev/null)"
case "$out" in
  *"/etc/passwd"*) bad "contract-reload path traversal" "a role name reached the emitted path" ;;
  *)               ok  "contract-reload refuses a role name that is not a bare identifier" ;;
esac

# ---------------------------------------------------------------------------------------------
# THE WATCHDOG ASKS ABOUT ONE PANE (2.13.0).
#
# Two downstream measurements: a Builder that worked and then stopped beside a busy sibling
# fired nothing, because STUCK needed NO pane working anywhere; and a pane that never started
# was invisible to all three alerts. Both were watched to be silent on the 2.12.0 analyzer
# before this section was written. The analyzer is the python inside `analyze()`, run here on a
# stubbed `herdr` and `pgrep`, poll after poll against one state dir, because the alerts it
# gained are about what happens ACROSS polls — a single call cannot fail them.
# ---------------------------------------------------------------------------------------------
echo "watchdog — a stall beside a busy sibling, a pane that never started, a run in the background"

WD="$S/herdr-watchdog.sh"
W="$TMP/wd"; mkdir -p "$W/bin" "$W/proj/.astraler/project" "$W/state"
awk '/^analyze\(\) \{/{f=1;next} f&&/^  python3 -c '"'"'$/{g=1;next} g&&/^'"'"' 2>\/dev\/null$/{exit} g{print}' "$WD" \
  | sed -e "s#\"'\"\$WORKSPACE_LABEL\"'\"#\"ws\"#" -e "s#\"'\"\$PROJECT_ROOT\"'\"#\"$W/proj\"#" \
        -e "s#\"'\"\$STATE_DIR\"'\"#\"$W/state\"#" > "$W/analyze.py"
printf '#!/bin/sh\necho %s\n' "'{\"result\":{\"workspaces\":[{\"label\":\"ws\",\"workspace_id\":\"w1\"}]}}'" > "$W/bin/herdr"
printf '#!/bin/sh\nexit 1\n' > "$W/bin/pgrep"
chmod +x "$W/bin/herdr" "$W/bin/pgrep"
# wd_polls <builder status>... : one poll per status, sibling always working, prints alerts per poll
wd_polls() {
  rm -rf "$W/state"; mkdir -p "$W/state"; local st
  for st in "$@"; do
    printf '{"result":{"agents":[{"pane_id":"w1:t","name":"thomas","agent_status":"done"},{"pane_id":"w1:b","name":"builder-x","agent_status":"%s"},{"pane_id":"w1:s","name":"builder-y","agent_status":"working"}]}}' "$st" \
      | PATH="$W/bin:$PATH" python3 "$W/analyze.py" 2>&1 | grep -v '^__' | grep '|w1:b' | cut -d'|' -f1 | tr '\n' ' '
    printf ';'
  done
}
if [ ! -s "$W/analyze.py" ]; then
  bad "watchdog analyzer extraction" "could not lift analyze() out of $WD — the fixture no longer matches the script"
else
  out="$(wd_polls working idle idle)"
  case "$out" in *";;STUCK ;"|*";; STUCK ;") ok "STUCK fires for a pane that worked and stopped, beside a busy sibling" ;;
                 *) bad "STUCK beside a busy sibling" "got '$out' — one working sibling is silencing every other pane again" ;; esac
  out="$(wd_polls idle idle)"
  case "$out" in ";NEVER_STARTED ;") ok "NEVER_STARTED fires on the second poll of a pane that never worked, and not the first" ;;
                 *) bad "NEVER_STARTED" "got '$out' — a pane that never started is invisible again, or fires on first sighting" ;; esac
  printf '#!/bin/sh\nexit 0\n' > "$W/proj/.astraler/project/work-in-flight.sh"; chmod +x "$W/proj/.astraler/project/work-in-flight.sh"
  out="$(wd_polls working idle idle)"
  case "$out" in *STUCK*) bad "work-in-flight plug" "STUCK fired while the project said a run is in flight: '$out'" ;;
                 *) ok "STUCK stays quiet while .astraler/project/work-in-flight.sh says a run is in flight" ;; esac
  printf '#!/bin/sh\nexit 7\n' > "$W/proj/.astraler/project/work-in-flight.sh"
  out="$(wd_polls working idle idle)"
  case "$out" in *STUCK*) bad "work-in-flight plug, broken" "a plug that errored read as nothing-in-flight: '$out'" ;;
                 *) ok "a work-in-flight plug that errors reads as in flight" ;; esac
  # A plug present without its exec bit raised inside the watchdog and read as IN FLIGHT on
  # every poll: STUCK muted for good, by a forgotten chmod (found supervising an adoption).
  printf '#!/bin/sh\nexit 0\n' > "$W/proj/.astraler/project/work-in-flight.sh"; chmod -x "$W/proj/.astraler/project/work-in-flight.sh"
  out="$(wd_polls working idle idle)"
  case "$out" in *STUCK*) ok "a non-executable work-in-flight plug does not mute STUCK" ;;
                 *) bad "work-in-flight plug, not executable" "STUCK went quiet behind a plug that cannot run: '$out'" ;; esac
  rm -f "$W/proj/.astraler/project/work-in-flight.sh"
  # A working pane with no watcher is WATCHER_LOST, unless the dispatch mod recorded it: since
  # 2.14 a Claude pane reports itself and runs no watcher, and the first live dispatch drew a
  # false WATCHER_LOST every time (fixed in 2.15.9). Both directions, or the case cannot fail.
  out="$(wd_polls working)"
  case "$out" in *WATCHER_LOST*) ok "a working pane with no watcher and no record is WATCHER_LOST" ;;
                 *) bad "WATCHER_LOST baseline" "a watcherless working pane went unreported: '$out'" ;; esac
  mkdir -p "$W/proj/.astraler/state"
  printf '{"ABC-9":{"role":"builder","pane_id":"w1:b","tab_id":"w1:tb","session_id":"s-1"}}' > "$W/proj/.astraler/state/dispatch-record.json"
  out="$(wd_polls working)"
  case "$out" in *WATCHER_LOST*) bad "self-reporting pane" "a pane the mod recorded drew WATCHER_LOST: '$out'" ;;
                 *) ok "a pane the dispatch mod recorded is not WATCHER_LOST" ;; esac
  # A recorded pane that worked and stopped is one that reported its turn end through the mod;
  # 26 STUCK alerts through one night said otherwise (nizzy-ecom, 2026-10-12). Nothing fires on
  # a self-reporting pane. The baseline above (no record → STUCK) keeps this case honest.
  out="$(wd_polls working idle idle)"
  case "$out" in *STUCK*|*NEVER_STARTED*|*BLOCKED*) bad "self-reporting pane, stopped" "a pane the mod recorded drew an alert after it reported: '$out'" ;;
                 *) ok "a pane the dispatch mod recorded draws no STUCK, NEVER_STARTED or BLOCKED" ;; esac
  rm -f "$W/proj/.astraler/state/dispatch-record.json"
fi

# ---------------------------------------------------------------------------------------------
# AN ALERT FIRES ON THE EDGE (3.2.0). The whole script runs here against a stubbed `herdr` that
# always answers the same stalled Builder, with no cooldown, for a few polls: once fires once.
# The 3.1.1 loop fires on every poll a condition holds (the overnight 26), so the case fails on it.
# ---------------------------------------------------------------------------------------------
echo "watchdog — one alert per episode, not one per poll"
# One label per run. The watchdog keys its lock, state and log on the workspace label under
# /tmp, so two selftests on one machine sharing `wdedge` shared one episode: the second run's
# `rm -rf` of the state dir erased the first run's fired_ stamp, and that watchdog alerted
# again (nizzy + inception, 2026-11-02, `update --apply` started 19 s apart: 218/1 on one, the
# other clean; the re-run passed). The load on the box was a bystander.
WDL="wdedge${TMP##*/}"
E="$TMP/wd-edge"; mkdir -p "$E/bin" "$E/repo/.agents"
( cd "$E/repo" && git init -q . && printf '| workspace-label | `%s` |\n' "$WDL" > .agents/orchestrator.md )
cat > "$E/bin/herdr" <<'EOS'
#!/bin/sh
case "$1 $2" in
  "agent list") echo '{"result":{"agents":[{"pane_id":"w9:t","name":"thomas","agent_status":"done","workspace_id":"w9"},{"pane_id":"w9:b","name":"builder-e","agent_status":"idle","workspace_id":"w9"}]}}' ;;
  "workspace list") echo '{"result":{"workspaces":[{"label":"'"$WD_LABEL"'","workspace_id":"w9"}]}}' ;;
  "agent prompt") echo "PROMPTED $3" >> "$E_LOG"; exit 0 ;;
  *) echo '{"result":{}}' ;;
esac
EOS
printf '#!/bin/sh\nexit 1\n' > "$E/bin/pgrep"; printf '#!/bin/sh\nexit 0\n' > "$E/bin/caffeinate"
chmod +x "$E/bin/"*
rm -f "/tmp/herdr-watchdog-$WDL.lock"; rm -rf "/tmp/herdr-watchdog-$WDL.state" "/tmp/herdr-watchdog-$WDL.log"
export E_LOG="$E/prompts.log" WD_LABEL="$WDL"; : > "$E_LOG"
# Started as a plain child and ended by its own PID: the script's `stop` signals a process
# group, and under a test runner that group can be the runner's (measured: the first draft of
# this case stopped the selftest). TERM lands on its `trap 'exit 0'`. Its helpers (lock holder,
# reaper) watch the parent and exit on their own; a `pkill -f` by argv would also kill another
# selftest's watchdog on the same machine.
PATH="$E/bin:$PATH" python3 - "$WD" "$E/repo" <<'PY' || bad "watchdog lifecycle" "fixture exited early or could not be reaped"
import subprocess, sys
with subprocess.Popen(['/bin/bash', sys.argv[1], '1', '0', '50'], cwd=sys.argv[2],
                      stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT) as watchdog:
    try:
        watchdog.wait(timeout=9)
        sys.exit('watchdog stopped before the end of the observation window')
    except subprocess.TimeoutExpired:
        pass
    finally:
        watchdog.terminate()
        try:
            watchdog.wait(timeout=3)
        except subprocess.TimeoutExpired:
            watchdog.kill()
            watchdog.wait()
PY
n="$(grep -c '^PROMPTED' "$E_LOG" 2>/dev/null || true)"
# seen on first poll, idle on the second → STUCK or NEVER_STARTED fires on poll 2; polls 3..8 must not repeat it
if [ "${n:-0}" -eq 1 ]; then ok "a condition that holds across eight polls alerts once"
elif [ "${n:-0}" -eq 0 ]; then bad "edge alert baseline" "no alert fired at all in nine seconds (log: $(cat "/tmp/herdr-watchdog-$WDL.log" 2>/dev/null | tail -3))"
else bad "alert per poll" "the same condition alerted $n times in nine seconds — level-triggered again"; fi
rm -f "/tmp/herdr-watchdog-$WDL.lock"; rm -rf "/tmp/herdr-watchdog-$WDL.state" "/tmp/herdr-watchdog-$WDL.log"
unset E_LOG WD_LABEL

# ---------------------------------------------------------------------------------------------
# The dispatch mod. On a Claude root it is the only thing that records a pane, delivers its
# brief and reports its turn end, so a mod that does not load leaves every Claude pane
# unwatched. Claude Code's own reader validates it the way the engine loads it, and a planted
# defect proves the reader names one: a check only ever seen passing has not been tested.
# ---------------------------------------------------------------------------------------------
# ---------------------------------------------------------------------------------------------
# get.sh — a shared cache survives two projects fetching the same release at once (5.0.2)
# ---------------------------------------------------------------------------------------------
# get.sh is not staged into a release and not copied by the layout cases, so it is exercised only
# where it exists (the package root), never from a stage or a copy.
if pkg_only "get.sh shared cache" && [ -f "$ROOT/get.sh" ]; then
echo "get.sh — two concurrent fetches of one release share the cache without deleting each other (5.0.2)"
GX="$TMP/getsh"; rm -rf "$GX"; mkdir -p "$GX/pkg" "$GX/t1" "$GX/t2" "$GX/cache"
( cd "$GX/pkg" && git init -q . && echo 0.0.5 > VERSION && printf '#!/bin/sh\nsleep 1\necho "stub install $(cat "$(dirname "$0")/VERSION") -> $1"\n' > install.sh \
  && git add -A && git -c user.name=t -c user.email=t@t commit -q -m v && git tag v0.0.5 ) >/dev/null 2>&1
for t in t1 t2; do ( cd "$GX/$t" && git init -q . && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init ) >/dev/null 2>&1; done
( cd "$GX/t1" && ASTRAGENTIC_REPO="$GX/pkg" ASTRAGENTIC_CACHE="$GX/cache" bash "$ROOT/get.sh" 0.0.5 > "$GX/out1" 2>&1; echo $? > "$GX/rc1" ) &
( cd "$GX/t2" && ASTRAGENTIC_REPO="$GX/pkg" ASTRAGENTIC_CACHE="$GX/cache" bash "$ROOT/get.sh" 0.0.5 > "$GX/out2" 2>&1; echo $? > "$GX/rc2" ) &
wait
leftovers="$(ls -d "$GX"/cache/.fetch-* "$GX"/cache/*.stale.* 2>/dev/null | wc -l | tr -d ' ')"
if [ "$(cat "$GX/rc1")" = 0 ] && [ "$(cat "$GX/rc2")" = 0 ] && says "$(cat "$GX/out1")" "stub install 0.0.5" && says "$(cat "$GX/out2")" "stub install 0.0.5" \
   && [ -f "$GX/cache/0.0.5/install.sh" ] && [ "$leftovers" = 0 ]; then
  ok "two get.sh runs on one cache both install v0.0.5, the cache holds one whole tree, no temp dirs left"
else
  bad "get.sh shared cache" "rc1=$(cat "$GX/rc1") rc2=$(cat "$GX/rc2") leftovers=$leftovers out1=$(head -3 "$GX/out1" | tr '\n' ' ') out2=$(head -3 "$GX/out2" | tr '\n' ' ')"
fi
# a missing tag says so; a clone that fails with the tag present does not claim the tag is missing
out="$(cd "$GX/t1" && ASTRAGENTIC_REPO="$GX/pkg" ASTRAGENTIC_CACHE="$GX/cache" bash "$ROOT/get.sh" 0.0.9 2>&1)"; rc=$?
if [ "$rc" = 1 ] && says "$out" "no release tag v0.0.9"; then ok "get.sh names a missing tag as missing"; else bad "get.sh missing tag" "rc=$rc $out"; fi
chmod 000 "$GX/cache" 2>/dev/null
out="$(cd "$GX/t1" && ASTRAGENTIC_REPO="$GX/pkg" ASTRAGENTIC_CACHE="$GX/cache/sub" bash "$ROOT/get.sh" 0.0.5 2>&1)"; rc=$?
chmod 755 "$GX/cache"
if [ "$rc" != 0 ] && ! says "$out" "no release tag"; then ok "get.sh with the tag present and the clone failing does not report the tag as missing"; else bad "get.sh clone failure wording" "rc=$rc $out"; fi
fi

echo "astragentic.sh update — installed vs latest, the gap's notes, the one-liner (3.3.0)"
# A local package with tags v0.0.9 and v0.0.10: the pair `sort` alone orders wrong, which is
# the planted shape below. The target has applied 0.0.9.
AX="$TMP/astra-update"; rm -rf "$AX"; mkdir -p "$AX/pkg" "$AX/proj/.astraler/state"
( cd "$AX/pkg" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m i
  for v in 0.0.9 0.0.10; do
    { printf '# Astragentic %s\n\n**Note for %s.**\n\n' "$v" "$v"; cat RELEASE-NOTES.md 2>/dev/null; } > RN.tmp; mv RN.tmp RELEASE-NOTES.md
    echo "$v" > VERSION; printf '#!/bin/sh\necho "get.sh stub: $*" > "%s/get-args"\necho "  new 2 · updated 1 · unchanged 0 · kept 0 · owner-kept 1 · conflicts 0 · deleted-upstream 1"\necho "DELETED upstream — an earlier release shipped these, $v does not, and they are"\necho "  .agents/roles/old-role.md"\necho "  (not removed automatically: a project may have adopted one of these on purpose)"\n' "$AX" > get.sh
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m "$v"; git tag "v$v"
  done ) >/dev/null 2>&1
( cd "$AX/proj" && git init -q ) >/dev/null 2>&1
echo 0.0.9 > "$AX/proj/.astraler/state/applied-version"
# The script lives at the package root, or at `.astraler/astragentic.sh` once applied.
AU=""
for cand in "$(dirname "$S")/../astragentic.sh" "$ROOT/astragentic.sh" "$ROOT/.astraler/astragentic.sh"; do
  [ -f "$cand" ] && { AU="$cand"; break; }
done
if [ -z "$AU" ]; then
  SKIPPED=$((SKIPPED+1)); echo "  skip astragentic.sh — not at the package root nor at .astraler/ in this layout"
else
out="$( (cd "$AX/proj" && ASTRAGENTIC_REPO="$AX/pkg" bash "$AU" update 2>&1); echo "rc=$?" )"
if says "$out" "installed 0.0.9 · latest 0.0.10" && says "$out" "Note for 0.0.10." && ! says "$out" "Note for 0.0.9." \
   && says "$out" "bash -s -- 0.0.10 --apply" && says "$out" "rc=0"; then
  ok "update names installed and latest, prints only the gap's notes, and the one-liner pins latest"
else
  bad "astragentic.sh update" "$out"
fi
echo 0.0.10 > "$AX/proj/.astraler/state/applied-version"
out="$( (cd "$AX/proj" && ASTRAGENTIC_REPO="$AX/pkg" bash "$AU" update 2>&1); echo "rc=$?" )"
says "$out" "installed 0.0.10 — this is the latest release" && says "$out" "rc=0" \
  && ok "update on the latest release says so and prints no one-liner" \
  || bad "astragentic.sh current" "$out"
echo 0.0.9 > "$AX/proj/.astraler/state/applied-version"; rm -f "$AX/get-args"
echo "stale receipt" > "$AX/proj/.astraler/state/ADAPTATION-REPORT.md"
out="$( (cd "$AX/proj" && ASTRAGENTIC_REPO="$AX/pkg" bash "$AU" update --apply 2>&1); echo "rc=$?" )"
if [ -f "$AX/get-args" ] && says "$(cat "$AX/get-args")" "0.0.10 --apply"; then
  ok "update --apply hands latest and --apply to the package's own get.sh"
else
  bad "astragentic.sh --apply" "$out / $(cat "$AX/get-args" 2>/dev/null)"
fi
# 5.0.0 — doctor: clean on the payload's own trees (exit 0), and a target missing one .claude
# copy, carrying a retired name in its overlay, and a mod with the old brief regex exits 1 and
# names all three. Planted first: the clean run alone proves nothing. Package layout only: it
# copies harness/ and runs the root astragentic.sh, neither of which an adapted project has at
# those paths (inception, 5.0.1: 1 fail on every project run until this guard, 5.0.3).
if pkg_only "doctor fixture"; then
AD="$TMP/doctor"; rm -rf "$AD"; mkdir -p "$AD"
cp -R "$ROOT/harness/.agents" "$ROOT/harness/.claude" "$AD/"
( cd "$AD" && git init -q . ) >/dev/null 2>&1
# 5.0.1 — the per-project OFF switch for the old plugin lives in .claude/settings.json and is not a
# retired reference (nizzy, 2026-10-29: doctor exit 1 on a clean project the moment the plugin was disabled)
printf '{ "enabledPlugins": { "mattpocock-skills@mattpocock": false } }\n' > "$AD/.claude/settings.json"
# 5.0.5 — a live Builder's worktree under .claude/worktrees/ is a whole checkout and not the project layer
mkdir -p "$AD/.claude/worktrees/builder-ABC-9/.agents/roles"; printf 'Skill(mattpocock-skills:tdd)\n' > "$AD/.claude/worktrees/builder-ABC-9/.agents/roles/builder.md"
out_clean="$(cd "$AD" && bash "$ROOT/astragentic.sh" doctor 2>&1)"; rc_clean=$?
# 5.1.0 — a declared UI standard: spine path committed on HEAD and an anti-slop skill that resolves
# read clean with their counts; an uncommitted path and a name with no SKILL.md are two findings
mkdir -p "$AD/.astraler/project" "$AD/docs" "$AD/.claude/skills/x-anti-slop"
printf '# DESIGN\n' > "$AD/docs/DESIGN.md"; printf -- '---\nname: x-anti-slop\n---\n' > "$AD/.claude/skills/x-anti-slop/SKILL.md"
( cd "$AD" && git add docs/DESIGN.md && git -c user.name=t -c user.email=t@t commit -q -m design ) >/dev/null 2>&1
printf 'docs/DESIGN.md\n' > "$AD/.astraler/project/design-spine"; printf 'x-anti-slop\n' > "$AD/.astraler/project/anti-slop-skills"
out_ui="$(cd "$AD" && bash "$ROOT/astragentic.sh" doctor 2>&1)"; rc_ui=$?
printf 'docs/DESIGN.md\ndocs/tokens.md\n' > "$AD/.astraler/project/design-spine"; printf 'no-such-skill\n' > "$AD/.astraler/project/anti-slop-skills"
rm -rf "$AD/.claude/skills/astra-ui"; mkdir -p "$AD/.astraler/project/overlays"
printf 'FLOW: 1 Skill(bmad-ux)\n' > "$AD/.astraler/project/overlays/dispatch-brief.md"
sed -i.bak 's#/\^\\/astra-implement-with-tdd\\b/#/^\\/mattpocock-skills:implement\\b/#' "$AD/.claude/skills/astragentic-dispatch/hooks/register.tsx" && rm -f "$AD/.claude/skills/astragentic-dispatch/hooks/register.tsx.bak"
out_bad="$(cd "$AD" && bash "$ROOT/astragentic.sh" doctor 2>&1)"; rc_bad=$?
if [ "$rc_clean" = 0 ] && says "$out_clean" "8/8 astra-* skills" && says "$out_clean" "no UI standard declared" && [ "$rc_ui" = 0 ] && says "$out_ui" "design-spine: 1/1 path(s) committed" && says "$out_ui" "anti-slop-skills: 1/1 skill(s) resolve" && [ "$rc_bad" = 1 ] && says "$out_bad" "astra-ui: SKILL.md missing in .claude" && says "$out_bad" "overlays/dispatch-brief.md" && says "$out_bad" "does not name /astra-implement-with-tdd" && says "$out_bad" "design-spine: 1/2 path(s) committed on HEAD; not on HEAD: docs/tokens.md" && says "$out_bad" "anti-slop-skills: 0/1 skill(s) resolve" && says "$out_bad" "doctor: 5 finding(s)"; then
  ok "astragentic.sh doctor (5.0.0/5.0.1/5.0.5/5.1.0): exit 0 on the payload (no UI standard declared, said so) and with a committed spine + a resolving anti-slop skill (1/1, 1/1); exit 1 naming a missing .claude copy, a retired name in an overlay, an old brief regex in the mod, an uncommitted spine path and an anti-slop name with no SKILL.md"
else
  bad "astragentic.sh doctor" "clean rc=$rc_clean / ui rc=$rc_ui: $out_ui / planted rc=$rc_bad: $out_bad"
fi
fi
# 4.1.0 — the receipt lands by the script's hand, not an agent's: a project had none for three
# releases applied this way (field audit 2026-10-18). 4.1.1 — one home, .astraler/state/, and
# overwritten: 4.1.0 appended to a second file at the root while ADAPT §7 overwrote this one.
rpt="$(cat "$AX/proj/.astraler/state/ADAPTATION-REPORT.md" 2>/dev/null)"
if says "$rpt" "## 0.0.10 applied" && says "$rpt" "(from 0.0.9)" && says "$rpt" "- new 2 · updated 1" && says "$rpt" "  - .agents/roles/old-role.md" && ! says "$rpt" "stale receipt" && [ ! -f "$AX/proj/ADAPTATION-REPORT.md" ]; then
  ok "update --apply overwrites .astraler/state/ADAPTATION-REPORT.md with the receipt (version, from, counts, deleted-upstream), no root copy"
else
  bad "astragentic.sh receipt" "ADAPTATION-REPORT.md after --apply: ${rpt:-<absent>}"
fi
out="$( (cd "$AX/proj" && ASTRAGENTIC_REPO="$AX/nowhere" bash "$AU" update 2>&1); echo "rc=$?" )"
says "$out" "could not list release tags" && says "$out" "rc=1" \
  && ok "an unreachable package remote is said, exit 1" \
  || bad "astragentic.sh offline" "$out"
# planted: plain `sort` reads 0.0.9 as newest and reports the target up to date
sed 's/sort -t\. -k1,1n -k2,2n -k3,3n/sort/' "$AU" > "$AX/lexical.sh"
out="$( (cd "$AX/proj" && ASTRAGENTIC_REPO="$AX/pkg" bash "$AX/lexical.sh" update 2>&1); echo "rc=$?" )"
says "$out" "latest 0.0.10" \
  && bad "astragentic.sh planted sort" "a lexical sort still found 0.0.10 — this case cannot fail" \
  || ok "planted: a lexical version sort misses 0.0.10, and the case says so"
fi

# ---------------------------------------------------------------------------------------------
echo "dispatch mod — the engine's reader loads it, and refuses a broken copy"
MOD="$(dirname "$S")/.claude/skills/astragentic-dispatch"
if [ ! -d "$MOD" ]; then
  bad "dispatch mod" "missing at $MOD — Claude panes would run unrecorded and unwatched"
elif [ "${ASTRALER_SELFTEST_RUNTIME:-}" = omp ]; then
  SKIPPED=$((SKIPPED+1)); echo "  skip Claude plugin validation — OMP installer does not invoke Claude"
elif ! have claude; then
  SKIPPED=$((SKIPPED+1)); echo "  skip dispatch mod — no claude CLI to validate it with"
else
  out="$(claude plugin validate "$MOD" 2>&1)"; rc=$?
  missing=""
  for h in session.start session.receive turn.complete "tool.call{tool=Bash}"; do
    says "$out" "$h" || missing="$missing $h"
  done
  if [ "$rc" -eq 0 ] && [ -z "$missing" ]; then
    ok "dispatch mod validates and hooks session.start, session.receive, turn.complete, tool.call"
  else
    bad "dispatch mod validation" "exit=$rc, hooks missing:${missing:- none}"
  fi
  rm -rf "$TMP/mod-broken"; cp -R "$MOD" "$TMP/mod-broken"
  python3 - "$TMP/mod-broken/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
anchor = "export const register: Register = on => {\n"
s = s.replace(anchor, anchor + "  on('session.end', ($, e, next) => { const leak = (x: any) => x; leak($); return next(e) })\n", 1)
open(p, 'w').write(s)
EOS
  if claude plugin validate "$TMP/mod-broken" >/dev/null 2>&1; then
    bad "dispatch mod planted defect" "the reader passed a module that leaks \$ — this check cannot fail"
  else
    ok "the reader refuses a planted defect in the dispatch mod"
  fi
fi

# ---------------------------------------------------------------------------------------------
echo "dispatch mod — a brief sent to \"name [ref]\" is cleared by the ack from \"name\""
# The driver transpiles register.tsx with the engine's own TypeScript and replays the hooks with
# a stub engine: a brief to the address SendMessage demands when names share a prefix, then the
# RECEIVED ack, whose envelope carries the bare name. Measured downstream (2026-10-13): the chip
# "not confirmed received" never cleared on 6 of 6 lanes, and outlived three retired lanes.
TSC_PKG=""
for cand in "$(npm root -g 2>/dev/null)/skillkit/node_modules/typescript" "$(npm root -g 2>/dev/null)/typescript"; do
  [ -f "$cand/package.json" ] && { TSC_PKG="$cand"; break; }
done
if ! have node || [ -z "$TSC_PKG" ] || [ ! -d "$MOD" ]; then
  SKIPPED=$((SKIPPED+1)); echo "  skip mod driver — needs node and a typescript package under npm root -g"
else
  cat > "$TMP/mod-drive.cjs" <<'DRVEOS'
// Drives the dispatch mod under node: transpiles register.tsx, stubs the engine, and replays
// a brief sent to a "name [ref]" address followed by its RECEIVED ack from the bare name.
const fs = require('fs'), path = require('path'), Module = require('module')
const [,, modDir, root, tsPath, mode] = process.argv
const isPane = mode === 'pane' || mode === 'qapane' || mode === 'qagate' || mode === 'reviewpane' || mode === 'orcapane' || mode === 'shaperpane' || mode === 'lensoff' || mode === 'recordpane'
const isOrca = mode === 'orcapane'
const isOrcaResume = String(mode).startsWith('orcaresume')  // 6.1.9: a pane Orca restored with a bare `claude --resume`
const isOrcaHost = isOrca || mode === 'orcadisp' || mode === 'orcaask' || isOrcaResume  // 6.1.1: a dispatcher at the root of an Orca-hosted session
const ts = require(tsPath)
const src = fs.readFileSync(path.join(modDir, 'hooks/register.tsx'), 'utf8')
const js = ts.transpileModule(src, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022, jsx: ts.JsxEmit.React, jsxFactory: 'h', jsxFragmentFactory: 'Fragment' } }).outputText
const state = new Map()
const engine = {
  atom: (id, init) => ({ id: `${id.plugin}.${id.key}`, init }),
  read: async (_$, a) => state.has(a.id) ? state.get(a.id) : a.init,
  update: async (_$, a, f) => { state.set(a.id, f(state.has(a.id) ? state.get(a.id) : a.init)) },
}
const origLoad = Module._load
Module._load = function (req, ...rest) { return req === 'claude-code' ? engine : origLoad.call(this, req, ...rest) }
globalThis.h = (type, props, ...children) => typeof type === 'function' ? type({ ...(props ?? {}), children }) : ({ type, props: props ?? {}, children })
globalThis.Fragment = 'Fragment'
const m = new Module(path.join(modDir, 'hooks/register.cjs')); m.filename = m.id; m.paths = []
m._compile(js, m.filename)
const hooks = {}
m.exports.register((name, a, b) => { const fn = typeof a === 'function' ? a : b; const sel = typeof a === 'function' ? null : a; (hooks[name] ??= []).push({ fn, sel }) })
const log = []
const herdrCalls = []
const orcaCalls = []
let liveAgents = []
let lastMessage = ''  // the session's newest message, as `$.session.messages({ last: 1 })` gives it
let tick = 0
let everyFn = async () => {}
const toasts = []
let ghShows = ''   // what `gh pr view --json reviews` prints in the stub
let orcaPanes = []
let selfSock
let homeDir
let selfOrca
let selfTab
let selfPane
const every = () => everyFn()
const $ = {
  env: { get: async k => k === 'HARNESS_HOOK_LOG' ? process.env.HARNESS_HOOK_LOG : k === 'CLAUDE_CODE_MESSAGING_SOCKET' ? selfSock : k === 'ASTRAGENTIC_REPO' ? root : k === 'HOME' ? homeDir : k === 'ASTRA_TURN_END_GRACE_MS' ? '120' : (k === 'ORCA_TERMINAL_HANDLE' && selfOrca !== undefined) ? selfOrca : (k === 'HERDR_TAB_ID' && selfTab !== undefined) ? selfTab : (k === 'HERDR_PANE_ID' && selfPane !== undefined) ? selfPane : (isOrcaHost && k === 'ORCA_PANE_KEY') ? 'tab5:leaf5' : (isOrcaHost && k === 'ORCA_TAB_ID') ? 'tab5' : (isOrcaHost && k === 'ORCA_TERMINAL_HANDLE') ? 'term_5' : (isOrca && k === 'ASTRA_DISPATCH') ? 'ticket:AB-5' : (isOrcaHost && k === 'ORCA_CLI_BIN_DIR') ? '/orca/bin' : isOrcaHost ? undefined : k === 'HERDR_ENV' ? '1' : (isPane && k === 'HERDR_TAB_ID') ? 't5' : (isPane && k === 'HERDR_PANE_ID') ? 'p5' : undefined },
  clock: { now: async () => { tick = Math.max(tick + 1, Date.now()); return tick }, every: (_ms, fn) => { everyFn = fn } },
  command: { register: () => {}, run: async () => ({}) },
  session: { id: async () => 'disp', send: async () => ({ isDelivered: true }), usage: async () => ({ startedAt: 0, context: { tokens: 1000, window: 1_000_000, percent: 0 } }), compact: async () => ({}), messages: async () => [{ role: 'assistant', text: lastMessage, toolUses: [] }] },
  fs: { read: async p => fs.readFileSync(p, 'utf8'), write: async (p, t) => fs.writeFileSync(p, t), exists: async p => fs.existsSync(p) },
  process: { run: async (argv, o = {}) => { if (argv[0] === 'gh' && ghShows !== null) return { exitCode: 0, stdout: ghShows, stderr: '' }; if (argv[0] === 'herdr') { herdrCalls.push(argv) } if (String(argv[0]).endsWith('/orca') || argv[0] === 'orca') { orcaCalls.push(argv); if (argv[1] === 'terminal' && argv[2] === 'list') return { exitCode: 0, stdout: JSON.stringify({ ok: true, result: { terminals: orcaPanes } }), stderr: '' }; const h = argv[1] === 'terminal' && argv[2] === 'show' ? argv[argv.indexOf('--terminal') + 1] : null; return { exitCode: 0, stdout: h ? `{"ok":true,"result":{"terminal":{"handle":"${h}","orphaned":${h !== 'term_5'},"connected":${h !== 'term_dead'}}}}` : '{"ok":true}', stderr: '' } } if (argv[0] === 'herdr') return { exitCode: 0, stdout: argv[1] === 'tab' ? ((mode === 'qapane' || mode === 'qagate') ? '{"result":{"tab":{"label":"qa:AB-5"}}}' : mode === 'reviewpane' ? '{"result":{"tab":{"label":"review:AB-5"}}}' : (mode === 'shaperpane' || mode === 'lensoff') ? '{"result":{"tab":{"label":"spec:AB-5"}}}' : '{"result":{"tab":{"label":"ticket:AB-5"}}}') : '{}', stderr: '' }; const r = require('child_process').spawnSync(argv[0], argv.slice(1), { cwd: o.cwd ?? root, encoding: 'utf8', env: { ...process.env, ...(o.env ?? {}) } }); return { exitCode: r.status ?? 1, stdout: r.stdout ?? '', stderr: r.stderr ?? '' } } },
  ui: { status: t => log.push(t), toast: t => toasts.push(t), open: () => {}, resolve: () => ({ Box: 'Box', Text: 'Text' }) },
  prompt: { submit: async () => {} },
  agent: { list: async () => liveAgents },
}
const fire = async (name, e, next) => {
  const list = (hooks[name] ?? []).filter(({ sel }) => !(sel && Object.entries(sel).some(([k, v]) => e?.[k] !== v)))
  if (name === 'tool.call') {  // the engine chains tool.call hooks: each one's `next` is the one after it
    let i = -1
    const call = async ev => { i++; if (i >= list.length) return (next ?? (x => x))(ev); return list[i].fn($, ev, call) }
    return call(e)
  }
  for (const { fn } of list) { const r = await fn($, e, next ?? (x => x)); if (r !== undefined && name !== 'session.start') return r }
}
const rows = async () => (await engine.read($, { id: 'astragentic-dispatch.board', init: [] })).map(r => `${r.key}:${r.state}:${r.note ?? ''}`).join(' ')
// the band above the prompt, as the text of its chips in order
const leaves = n => n == null || n === false ? [] : Array.isArray(n) ? n.flatMap(leaves) : typeof n === 'object' ? leaves(n.children) : [String(n)]
const band = async () => leaves(await fire('ui.render', { component: 'AbovePrompt', props: {} }, async () => null)).join('').replace(/\s+/g, ' ').trim()
;(async () => {
  if (mode === 'orcaask') {
    const assert = require('node:assert/strict')
    const dir = path.join(root, '.astraler/state/lanes/rex')
    const record = path.join(root, '.astraler/state/dispatch-record.json')
    fs.unlinkSync(record) // Orca OMP workers have no Claude record
    fs.mkdirSync(dir, { recursive: true })
    const ask = { id: 'a'.repeat(32), key: 'ticket:AB-5', turn: 2, count: 1, epoch: 1, text: 'PRIVATE' }
    const bells = []
    $.prompt.submit = async p => { bells.push(p.text) }
    fs.writeFileSync(path.join(dir, '.questions-tab6:leaf6'), JSON.stringify([{ ...ask, key: 'ticket:OTHER' }]))
    const marker = path.join(dir, '.questions-tab5:leaf5')
    const old = { id: ask.id, key: ask.key, turn: 1, state: 'answered', at: 1, answer: 'PRIVATE' }
    fs.writeFileSync(marker, JSON.stringify([old, { ...old, state: 'failed' }]))
    await fire('session.start', { cwd: root }, async () => ({}))
    await every()
    fs.writeFileSync(marker, '{'); await every()
    fs.writeFileSync(marker, JSON.stringify([null, ...[{ key: 'ticket:X\nPRIVATE' }, { count: '1' }, { turn: -1 }, { id: 'bad' }, { epoch: 1.5 }].map(p => ({ ...ask, ...p }))]))
    await every()
    assert.equal(bells.length, 0)
    fs.writeFileSync(marker, JSON.stringify([ask])); await every(); await every()
    assert.equal(bells.length, 1)
    assert.match(bells[0], /ticket:AB-5.*turn 2.*Owner action required: open that worker tab/i)
    assert.doesNotMatch(bells[0], /PRIVATE|TURN-END|RECEIVED/)
    fs.unlinkSync(marker); await every()
    fs.writeFileSync(marker, JSON.stringify([{ ...ask, epoch: 2 }]))
    await every(); await every()
    assert.equal(bells.length, 2)
    fs.writeFileSync(marker, JSON.stringify([{ ...ask, blocked: true, epoch: 2 }]))
    await every(); await every()
    assert.equal(bells.length, 3)
    assert.match(bells[2], /BLOCKED.*result a{32}/)
    assert.doesNotMatch(bells[2], /PRIVATE|Owner action required/)
    const done = { ...old, turn: 3, at: await $.clock.now() }
    fs.writeFileSync(marker, JSON.stringify([old, { ...ask, state: 'bogus', epoch: 3 }, { ...done, turn: 0 },
      { ...done, key: 'ticket:BAD\nPRIVATE' }, { ...done, at: 'bad' }, { ...done, id: 'not-an-id' }]))
    await every()
    assert.equal(bells.length, 3)
    fs.writeFileSync(marker, JSON.stringify([done, done])); await every(); await every()
    assert.equal(bells.length, 4)
    assert.match(bells[3], /ticket:AB-5.*turn 3.*answered.*result a{32}/i)
    const failed = { ...done, state: 'failed', error: 'PRIVATE' }
    fs.writeFileSync(marker, JSON.stringify([failed, { ...done, turn: 4 }, old])); await every(); await every()
    assert.equal(bells.length, 6)
    assert.match(bells[4], /ticket:AB-5.*turn 3.*failed.*result a{32}/i)
    assert.match(bells[5], /turn 4.*answered.*result a{32}/i)
    fs.writeFileSync(marker, JSON.stringify([{ ...done, at: await $.clock.now() }, { ...failed, id: 'b'.repeat(32), turn: 0 }]))
    await every(); await every()
    assert.equal(bells.length, 7)
    assert.match(bells[6], /before turn 1.*failed.*result b{32}/i)
    // 9.1.12: a failed turn in a worker that is still open is told apart from a dead worker
    fs.writeFileSync(marker, JSON.stringify([{ ...failed, id: 'c'.repeat(32), open: true, at: await $.clock.now() }]))
    await every(); await every()
    assert.equal(bells.length, 8)
    assert.match(bells[7], /turn 3: failed, worker still open.*may retry by itself.*result c{32}.*no patch, adoption or second Builder/i)
    assert.doesNotMatch(bells[4] + bells[6], /still open/)
    // the same turn, worker gone without a retry: it rings again, as a closed failure
    fs.writeFileSync(marker, JSON.stringify([{ ...failed, id: 'c'.repeat(32), at: await $.clock.now() }]))
    await every(); await every()
    assert.equal(bells.length, 9)
    assert.match(bells[8], /turn 3: failed\. Read scripts\/astra-rex\.py result c{32}/)
    // open with no new turn for 10 min: one reminder, also for a cut that predates this session
    const stale = { ...failed, id: 'd'.repeat(32), open: true, at: (await $.clock.now()) - 660000 }
    fs.writeFileSync(marker, JSON.stringify([stale])); await every(); await every()
    assert.equal(bells.length, 10)
    assert.match(bells[9], /turn 3: failed and still open after 10 min.*has not retried.*close d{32} --turn 3/)
    // a completion bell held through the dispatcher's own turn is dropped at the flush when that
    // turn closed the worker (record: collected), and delivered when it did not
    const lane = (id, row) => { fs.mkdirSync(path.join(dir, id), { recursive: true }); fs.writeFileSync(path.join(dir, id, 'record.json'), JSON.stringify(row)) }
    const closed = { ...done, id: 'e'.repeat(32), turn: 5, at: await $.clock.now() }
    const unread = { ...closed, id: 'f'.repeat(32) }
    lane(closed.id, { turn: 5, open: false, collected: 5 }); lane(unread.id, { turn: 5, open: false })
    await fire('turn.start', { text: 'x', turnId: 'h1' }, async () => ({}))
    fs.writeFileSync(marker, JSON.stringify([closed, unread])); await every(); await every()
    assert.equal(bells.length, 10)
    await fire('turn.complete', { reason: 'answer', answer: 'ok', turnId: 'h1' }, async () => ({}))
    assert.equal(bells.length, 11)
    assert.match(bells[10], /turn 5: answered.*result f{32}/)
    assert.doesNotMatch(bells[10], /e{32}/)
    // 9.1.13: a held bell for a turn the worker has since left is dropped at the flush (field:
    // 10 bells for 3 workers in one outage; a turn 6 BLOCKED rang an hour after the close at turn 7)
    const cut = 'ab'.repeat(16), gone = 'cd'.repeat(16)
    await fire('turn.start', { text: 'x', turnId: 'h2' }, async () => ({}))
    for (const turn of [1, 2, 3]) {
      lane(cut, { turn, open: true })
      fs.writeFileSync(marker, JSON.stringify([{ ...failed, id: cut, turn, open: true, at: await $.clock.now() }])); await every(); await every()
    }
    lane(gone, { turn: 6, open: true })
    fs.writeFileSync(marker, JSON.stringify([{ id: gone, key: failed.key, turn: 6, count: 1, epoch: 6, blocked: true }])); await every(); await every()
    lane(gone, { turn: 7, open: false, collected: 7 })
    assert.equal(bells.length, 11)
    await fire('turn.complete', { reason: 'answer', answer: 'ok', turnId: 'h2' }, async () => ({}))
    assert.equal(bells.length, 12)
    assert.match(bells[11], /turn 3: failed, worker still open/)
    assert.doesNotMatch(bells[11], /turn [126]:|turn ends arrived/)
    assert.doesNotMatch(bells.slice(3).join(' '), /PRIVATE|TURN-END|RECEIVED|Owner action required/)
    assert.equal(fs.existsSync(record), false)
    assert.equal(orcaCalls.some(argv => argv.includes('send')), false)
    const lanes = path.dirname(dir)
    for (const runtime of ['codex', 'agy']) {
      const lane = path.join(lanes, runtime + '-AB-5.md')
      const report = path.join(lanes, runtime + '-AB-5-r1-handback.md')
      const register = pane => fs.writeFileSync(lane, `runtime: ${runtime}\nhost: orca\ndispatcher: ${pane}\nhandback: ${report}\n`)
      const before = bells.length
      register('foreign'); fs.writeFileSync(report, 'PRIVATE'); await every()
      fs.utimesSync(report, 1, 1); register('tab5:leaf5'); await every()
      fs.unlinkSync(report); fs.symlinkSync(lane, report); await every(); fs.unlinkSync(report)
      assert.equal(bells.length, before)
      fs.writeFileSync(report, 'PRIVATE'); await every(); await every()
      assert.equal(bells.length, before + 1)
      assert.ok(bells[before].includes(runtime + '-AB-5-r1-handback.md'))
      assert.doesNotMatch(bells[before], /PRIVATE/)
    }
    console.log('Orca OMP bell replay passed')
    return
  }
  if (mode === 'tracker') {
    // 4.4.0: the tracker is read on events, never on the band's 30 s tick
    const calls = () => { try { return fs.readFileSync(path.join(root, 'tracker-calls'), 'utf8').length } catch { return 0 } }
    const settle = () => new Promise(r => setTimeout(r, 400))
    await fire('session.start', { cwd: root }, async () => ({})); await settle()
    const atStart = calls()
    for (let i = 0; i < 5; i++) await every()
    await settle()
    const afterTicks = calls()
    await fire('tool.call', { tool: 'Bash', command: 'git merge --no-ff feat/x' }, async () => ({})); await settle()
    const afterMerge = calls()
    const cmd = await fire('command.run', { command: 'tracker-refresh' }, async () => ({}))
    const afterCommand = calls()
    console.log(JSON.stringify({ atStart, afterTicks, afterMerge, afterCommand, band: (await band()).includes('open 3'), said: String(cmd?.text ?? '') }))
    return
  }
  if (mode === 'qapane') {
    // 4.6.1 — a QA pane runs under permissions, so its direct TURN-END send gets no classifier
    // verdict every turn; the band must say the record carries it and never advise bypass
    await fire('session.start', { cwd: root }, async () => ({}))
    // the dispatcher's brief gives the pane its address; without it the turn end has nowhere to go
    await fire('session.receive', { text: `<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/walk AB-5\nMODE: walk\n</cross-session-message>`, origin: { kind: 'plugin' } }, async () => ({}))
    $.session.send = async () => ({ isDelivered: false, reason: 'The server-side auto mode classifier gave no verdict for SendMessage' })
    await fire('turn.complete', { reason: 'answer', answer: 'walked\nVerdict: PASS\n3 cases, 0 blocking', turnId: 'q1' }, async () => ({}))
    const qaBand = await band()
    // 7.0.0: the walk's verdict reaches the ticket's own entry, where the PR gate reads it
    const qaVerdictRecorded = JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))['AB-5']?.qa_verdict === 'PASS'
    const wakeupQa = await (async () => { let ran = false; const r = await fire('tool.call', { tool: 'ScheduleWakeup', delaySeconds: 300 }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` })()
    // 9.0.5 — the QA model's own sends are refused, to the dispatcher by name, by address or by
    // any other name (inception 2026-12-09: held in the owner's pane); the mod's TURN-END is not a model send
    const qaSend = async (to) => { let seen = null; const r = await fire('session.send', { to, text: 'Verdict: PASS', origin: { kind: 'model' } }, async ev => { seen = ev.to; return { isDelivered: true } }); return seen === null && r?.isDelivered === false && /GATE_FILE/.test(String(r?.reason ?? '')) ? 'refused' : 'sent' }
    const qaSendRefused = [await qaSend('disp-07'), await qaSend('uds:/tmp/d.sock'), await qaSend('thomas')].join(',')
    console.log(JSON.stringify({ qaRecordPath: /by the record/.test(qaBand), qaNoBypassHint: !/shift\+tab/.test(qaBand), qaNotRed: !/not delivered to the dispatcher/.test(qaBand), wakeupQa, qaVerdictRecorded, qaSendRefused, qaBand }))
    return
  }
  if (mode === 'qagate') {
    // 7.0.2 — a QA gate pane briefed by `herdr agent prompt` (GATE.md § 3) has no dispatcher
    // address; its turn end goes by the record, and its verdict must still reach the ticket
    await fire('session.start', { cwd: root }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'QA walk complete.\n\n**Verdict: PASS**\n\nNo blocking findings.', turnId: 'g1' }, async () => ({}))
    const r = JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))
    console.log(JSON.stringify({ gatePending: Boolean(r['qa:AB-5']?.turn_end_pending), gateVerdict: r['AB-5']?.qa_verdict ?? null }))
    return
  }
  if (mode === 'reviewpane') {
    // 7.0.0 — a PR Reviewer pane: its verdict is recorded when its `gh pr review` succeeds, bound
    // to the HEAD it had checked out, on its own entry and the ticket's; a verdict naming another
    // SHA is refused before it posts; a plain comment records nothing
    await fire('session.start', { cwd: root }, async () => ({}))
    await fire('session.receive', { text: `<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/review AB-5\nPR: 12\nRound: 1\n</cross-session-message>`, origin: { kind: 'plugin' } }, async () => ({}))
    const head = require('child_process').spawnSync('git', ['rev-parse', 'HEAD'], { cwd: root, encoding: 'utf8' }).stdout.trim()
    const vf = path.join(root, 'verdict.md')
    const post = async (body, flags = '--comment --body-file verdict.md') => { fs.writeFileSync(vf, body); let ran = false; const r = await fire('tool.call', { tool: 'Bash', command: `gh pr review 12 ${flags}` }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
    const recNow = () => JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))
    const wrongSha = await post(`Verdict: approve\nReviewed: ${'0'.repeat(40)}\nRound: 1\n`)
    const afterWrong = recNow()['AB-5']?.review_verdict ?? null
    const plain = await post('line 40 drops the error', '--comment --body "line 40 drops the error"')
    fs.writeFileSync(vf, `Verdict: approve\nReviewed: ${head}\nRound: 1\n`)
    const noNumber = await (async () => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command: 'gh pr review --comment --body-file verdict.md' }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` })()
    // GitHub did not show it (a refused review): nothing is recorded
    ghShows = ''
    await post(`Verdict: approve\nReviewed: ${head}\nRound: 1\n`)
    const notShown = recNow()['AB-5']?.review_verdict ?? null
    const body = `Looks right.\n\nVerdict: approve\nReviewed: ${head}\nRound: 1\n`
    ghShows = body
    const approve = await post(body)
    const r2 = recNow()
    const recorded = r2['review:AB-5']?.review_verdict === 'approve' && r2['AB-5']?.review_verdict === 'approve' && r2['AB-5']?.review_sha === head && r2['AB-5']?.review_round_count === 1
    await post(body); await post(body)
    const fourth = await post(body)
    fs.unlinkSync(vf)
    console.log(JSON.stringify({ reviewWrongSha: wrongSha, reviewAfterWrong: afterWrong, reviewPlain: plain, reviewNoNumber: noNumber, reviewNotShown: notShown, reviewApprove: approve, reviewRecorded: recorded, reviewFourth: fourth }))
    return
  }
  if (mode === 'lensoff') {
    // 6.1.23 — the Claude lens column: `no` at spec means the Shaper runs no lens and its band
    // shows neither arm:spec nor lens:spec
    const orch = path.join(root, '.agents/orchestrator.md')
    fs.writeFileSync(orch, fs.readFileSync(orch, 'utf8').replace('| spec | yes |', '| spec | no | no |'))
    await fire('session.start', { cwd: root }, async () => ({}))
    await fire('session.receive', { text: `<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/astra-grill-with-docs\nUX: n/a — a cron job\n</cross-session-message>`, origin: { kind: 'plugin' } }, async () => ({}))
    const composed = await fire('prompt.compose', {}, async () => ({ sections: [] }))
    const all = (composed?.sections ?? []).map(s => String(s.text)).join('\n')
    const b = await band()
    console.log(JSON.stringify({ lensNotTold: !/Still read the committed spec/.test(all), lensOffSaid: /CLAUDE LENS: off at spec/.test(all), noLensChip: !/lens:spec/.test(b) && !/arm:spec/.test(b), b }))
    return
  }
  if (mode === 'shaperpane') {
    // 6.1.22 — spec arm off: the Shaper is still told to run the adversarial lens over its spec,
    // and its band shows that step in the arm's place, lit by the Agent call
    const orch = path.join(root, '.agents/orchestrator.md')
    fs.writeFileSync(orch, fs.readFileSync(orch, 'utf8').replace('| spec | yes |', '| spec | no |'))
    await fire('session.start', { cwd: root }, async () => ({}))
    await fire('session.receive', { text: `<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/astra-grill-with-docs\nUX: n/a — a cron job\n</cross-session-message>`, origin: { kind: 'plugin' } }, async () => ({}))
    const composed = await fire('prompt.compose', {}, async () => ({ sections: [] }))
    const specLensTold = (composed?.sections ?? []).some(s => /astra-adversarial-lens[\s\S]*Spec read: same-vendor/.test(String(s.text)))
    const before = await band()
    await fire('tool.call', { tool: 'Agent', input: { subagent_type: 'astragentic-dispatch:astra-adversarial-lens', model: 'opus', prompt: 'read the spec' } }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'spec read', turnId: 's1' }, async () => ({}))
    const after = await band()
    const rec = JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))
    console.log(JSON.stringify({ specLensTold, lensPending: /○ lens:spec|→ lens:spec/.test(before) && !/arm:spec/.test(before), lensRecorded: typeof rec['AB-5']?.skills_run?.['astra-adversarial-lens'] === 'number', lensLit: /✓ lens:spec/.test(after), after }))
    return
  }
  if (mode === 'orcapane') {
    // 6.1.0 — a pane Orca opened: identity from ORCA_* and ASTRA_DISPATCH (Orca rewrites titles),
    // herdr refused, orca allowed, `orca terminal close` on its own handle refused mid-turn
    await fire('session.start', { cwd: root }, async () => ({}))
    const rec = () => JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))
    const e5 = rec()['AB-5'] ?? {}
    const orcaRegistered = `${e5.role}:${e5.tab_id}:${e5.pane_id}:${e5.host}:${e5.terminal}`
    const cmdOf = async (command) => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
    const herdrInOrca = await cmdOf('herdr tab list')
    const herdrWhy = String((await fire('tool.call', { tool: 'Bash', command: 'herdr agent start x --kind claude' }, async () => ({})))?.deny ?? '')
    const orcaInOrca = await cmdOf('/orca/bin/orca terminal list --json')
    const docNamedOrca = await cmdOf('cat docs/codex/ORCA-DESIGN.md && ls orca-notes')
    const herdrCallsAtStart = herdrCalls.length
    // 9.1.14 — the dispatcher wrote the whole entry over: the pane takes it back and still reports;
    // a key that is gone, or names another pane, stays retired
    const recFile = path.join(root, '.astraler/state/dispatch-record.json')
    const put = r => fs.writeFileSync(recFile, JSON.stringify(r))
    const sentOver = []; $.session.send = async m => { sentOver.push(String(m.text).split('\n')[0]); return { isDelivered: true } }
    await fire('session.receive', { text: '<cross-session-message from="uds:/tmp/d.sock" from-name="thomas">\n/astra-implement-with-tdd AB-5\nREVIEW: n/a — docs\n</cross-session-message>' }, async () => ({}))
    await fire('skill.prompt', { skill: 'code-review' }, async () => ({}))
    const full5 = rec()['AB-5']
    const over = { branch: full5.branch, terminal: 'term_5', write_set: ['a.ts'] }
    const endTurn = async id => { sentOver.length = 0; await fire('turn.complete', { reason: 'answer', answer: 'handback', turnId: id }, async () => ({})); return sentOver.some(t => t.includes('TURN-END key=AB-5')) }
    put({ 'AB-5': over })
    const rang = await endTurn('o1'), back = rec()['AB-5']
    const reclaimed = [rang, back.pane_id === 'tab5:leaf5', back.session_id === full5.session_id, 'code-review' in (back.skills_run ?? {}), back.review_na === full5.review_na && Boolean(back.review_na), String(back.write_set) === 'a.ts'].join(',')
    put({ 'AB-5': { ...over, pane_id: 'tab5:leaf5' } }); await endTurn('o4')
    const handPane = rec()['AB-5'].session_id === full5.session_id
    put({}); const retiredGone = `${await endTurn('o2')}:${'AB-5' in rec()}`
    put({ 'AB-5': { ...over, pane_id: 'tab9:leaf9' } }); const retiredOther = `${await endTurn('o3')}:${rec()['AB-5'].pane_id}`
    // a new session on a key whose skills an earlier one ran; the same session again changes nothing
    put({ 'AB-5': { ...full5, session_id: 'dead', pane_gone_at: 7 } })
    await fire('session.start', { cwd: root }, async () => ({}))
    const flowNow = () => state.get('astragentic-dispatch.flow')
    const earlierSeen = `${flowNow().earlier.includes('code-review')}:${rec()['AB-5'].pane_gone_at === null}`
    await fire('skill.prompt', { skill: 'code-review' }, async () => ({}))
    await fire('session.start', { cwd: root }, async () => ({}))
    const earlierCleared = flowNow().ran.includes('code-review') && flowNow().earlier.length === 0
    console.log(JSON.stringify({ handPane, reclaimed, retiredGone, retiredOther, earlierSeen, earlierCleared }))
    console.log(JSON.stringify({ orcaRegistered, herdrInOrca, herdrWhy: herdrWhy.slice(0, 60), orcaInOrca, docNamedOrca, herdrCallsAtStart }))
    return
  }
  if (isOrcaResume) {
    // 6.1.9 — Orca restarted and restored the pane with `claude --resume <id>`: ORCA_PANE_KEY and
    // the session id are the old ones, ASTRA_DISPATCH is gone, the terminal handle is new (nizzy
    // 2026-11-12, 2 of 2 Builders ran as root sessions: no TURN-END, no gate). The pane takes its
    // role and key back from its own record entry; another session id or no entry stays root.
    const recPath = path.join(root, '.astraler/state/dispatch-record.json')
    // 6.1.24 — orcaresume-cross: the entry was written on HERDR (another host, another pane) and the
    // owner resumed the session in Orca (one downstream ticket, 2026-11-24); orcaresume-stray: the
    // same resume on a branch that is not the entry's (it was made from the base checkout)
    const here = require('child_process').execSync('git rev-parse --abbrev-ref HEAD', { cwd: root, encoding: 'utf8' }).trim()
    const cross = mode === 'orcaresume-cross' || mode === 'orcaresume-stray'
    const seed = { role: 'builder', host: cross ? 'herdr' : 'orca', pane_id: cross ? 'w9:pD' : 'tab5:leaf5', tab_id: cross ? 'w9' : 'tab5', terminal: cross ? null : 'term_old', session_id: mode === 'orcaresume-sid' ? 'someone-else' : 'disp', branch: mode === 'orcaresume-stray' ? 'ticket/other' : here, worktree: '/wt/AB-7', start_sha: 'abc', registered_at: 1, last_brief_received_at: 1, dispatcher: 'uds:/tmp/gone.sock' }
    fs.writeFileSync(recPath, JSON.stringify(mode === 'orcaresume-none' ? {} : { 'AB-7': seed }))
    await fire('session.start', { cwd: root }, async () => ({}))
    let ran = false
    const r = await fire('tool.call', { tool: 'ScheduleWakeup', delaySeconds: 300 }, async () => { ran = true; return {} })
    await fire('turn.complete', { reason: 'answer', answer: 'handback', turnId: 'r1' }, async () => ({}))
    const e7 = JSON.parse(fs.readFileSync(recPath, 'utf8'))['AB-7'] ?? {}
    const composedR = await fire('prompt.compose', {}, async () => ({ sections: [] }))
    const strayTold = (composedR?.sections ?? []).some(x => /^STOP — This session is the builder of AB-7/.test(String(x.text)) && /cd \/wt\/AB-7 && claude --resume disp/.test(String(x.text)))
    console.log(JSON.stringify({ strayTold, resumeHost: e7.host ?? null, resumeBranchKept: e7.branch === (mode === 'orcaresume-stray' ? 'ticket/other' : here), resumeGate: `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}`, resumeTerminal: e7.terminal ?? null, resumeTurnEnd: Boolean(e7.last_turn_end_at), resumePending: /TURN-END key=AB-7 pane=tab5:leaf5 reason=answer/.test(String(e7.turn_end_pending?.text ?? '')), resumeWhy: /host restart/.test(String(e7.turn_end_pending?.reason ?? '')) }))
    return
  }
  if (mode === 'record' || mode === 'recordpane') {
    // 9.0.12 — the record is written by many panes at once and read by all of them. Real child
    // processes overlap here (the default stub is spawnSync, where no race can happen).
    const recPath = path.join(root, '.astraler/state/dispatch-record.json')
    $.process.run = (argv, o = {}) => new Promise(res => { if (argv[0] === 'herdr') return res({ exitCode: 0, stdout: argv[1] === 'tab' ? '{"result":{"tab":{"label":"ticket:AB-5"}}}' : '{}', stderr: '' }); if (argv[0] === 'gh') return res({ exitCode: 1, stdout: '', stderr: '' }); require('child_process').execFile(argv[0], argv.slice(1), { cwd: o.cwd ?? root, encoding: 'utf8' }, (err, stdout, stderr) => res({ exitCode: err ? (typeof err.code === 'number' ? err.code : 1) : 0, stdout, stderr })) })
    const msg = (from, inner) => ({ text: `<cross-session-message from="uds:/tmp/${from}.sock" from-name="${from}">\n${inner}\n</cross-session-message>`, origin: { kind: 'plugin' } })
    const garbage = '{"AB-5": {"role": '
    const sentOut = []; $.session.send = async x => { sentOut.push(String(x?.text ?? '')); return { isDelivered: true } }
    if (mode === 'recordpane') {
      await fire('session.start', { cwd: root }, async () => ({}))
      await fire('session.receive', msg('d', '/astra-implement-with-tdd AB-5'), async () => ({}))
      fs.writeFileSync(recPath, garbage)
      await fire('turn.start', { text: 'x', turnId: 'r1' }, async () => ({}))
      await fire('turn.complete', { reason: 'answer', answer: 'handback at abc', turnId: 'r1' }, async () => ({}))
      await new Promise(r => setTimeout(r, 400))
      console.log(JSON.stringify({ paneUnreadable: sentOut.filter(t => / TURN-END key=AB-5 /.test(t)).length }))
      return
    }
    const keys = Array.from({ length: 12 }, (_, i) => `AB-${i + 1}`)
    const full = Object.fromEntries(keys.map((k, i) => [k, { role: 'builder', pane_id: `p${i}`, tab_id: `t${i}`, worktree: root, note: 'x'.repeat(i) }]))
    // weight, so that the read-to-write window is wide enough for 12 processes to meet in it
    const heavy = Object.fromEntries(Object.entries(full).map(([k, e]) => [k, { ...e, pad: Array(20000).fill('0123456789') }]))
    const bells = []; $.prompt.submit = async p => { bells.push(String(p.text)) }
    fs.writeFileSync(recPath, JSON.stringify(heavy, null, 2) + '\n')
    await fire('session.start', { cwd: root }, async () => ({}))
    let badReads = 0, looking = true
    const look = (async () => { while (looking) { try { JSON.parse(fs.readFileSync(recPath, 'utf8')) } catch { badReads++ } await new Promise(r => setTimeout(r, 1)) } })()
    await Promise.all(keys.map((k, i) => fire('session.receive', msg(`b${i}`, `[astragentic-dispatch] RECEIVED key=${k} pane=p${i}`), async () => ({}))))
    looking = false; await look
    let acked = -1; try { acked = Object.values(JSON.parse(fs.readFileSync(recPath, 'utf8'))).filter(e => e.acked_at).length } catch {}
    const leftover = fs.readdirSync(path.dirname(recPath)).filter(f => /\.tmp$/.test(f)).length
    const recordRace = `${acked}:${badReads}:${leftover}`
    // the shape found downstream: a whole object, then the tail of the longer one before it
    const whole = JSON.stringify(full, null, 2) + '\n'
    fs.writeFileSync(recPath, whole + whole.slice(-120))
    await fire('session.receive', msg('b1', '[astragentic-dispatch] TURN-END key=AB-2 pane=p1 reason=answer\ndone'), async () => ({}))
    await fire('session.receive', msg('b1', '[astragentic-dispatch] RECEIVED key=AB-2 pane=p1'), async () => ({}))
    let healed = false; try { healed = Object.keys(JSON.parse(fs.readFileSync(recPath, 'utf8'))).length === 12 } catch {}
    const recordTorn = `${bells.filter(t => /AB-2 ended its turn/.test(t)).length}:${healed}`
    // beyond repair: the turn end still reaches the model, merges wait, one bell says why
    fs.writeFileSync(recPath, garbage); bells.length = 0
    let passed = false
    await fire('session.receive', msg('b1', '[astragentic-dispatch] TURN-END key=AB-2 pane=p1 reason=answer\ndone'), async () => { passed = true; return {} })
    const m = await fire('tool.call', { tool: 'Bash', command: 'git merge --no-ff feat/x' }, async () => ({}))
    for (let i = 0; i < 4; i++) await every()
    const recordGarbage = `${passed}:${/not valid JSON/.test(String(m?.deny ?? ''))}:${bells.filter(t => /is not valid JSON/.test(t)).length}:${fs.readFileSync(recPath, 'utf8') === garbage}`
    console.log(JSON.stringify({ recordRace, recordTorn, recordGarbage }))
    return
  }
  if (mode === 'orcadisp') {
    // 6.1.1 — a dispatcher at the root of an Orca session (ORCA_PANE_KEY, no ASTRA_DISPATCH):
    // an `orca terminal close` whose --terminal is a shell substitution is refused (inception
    // 2026-11-09: 7 of 8 closes, no entry matched, six left behind); a literal handle on an entry
    // whose worktree is gone removes the entry; a terminal that shows `connected: false` is not alive
    await fire('session.start', { cwd: root }, async () => ({}))
    const recPath = path.join(root, '.astraler/state/dispatch-record.json')
    fs.writeFileSync(recPath, JSON.stringify({ 'AB-1': { role: 'builder', host: 'orca', pane_id: 't1:l1', tab_id: 't1', terminal: 'term_dead', worktree: path.join(root, 'no-such-worktree'), last_brief_received_at: 1, last_turn_end_at: 2 } }))
    const cmdOf = async (command) => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}:${String(r?.deny ?? '').includes('pass it literally') ? 'literal' : '-'}` }
    const closeSubst = await cmdOf('cd /p && orca terminal close --terminal $(python3 -c "import json;print(json.load(open(\'x\'))[\'AB-1\'][\'terminal\'])") --tab --json')
    const closeBacktick = await cmdOf('orca terminal close --terminal `cat h` --tab')
    // Nizzy: the pipeline succeeded but the loop hid both targets from the record hook.
    const closeFlow = [
      await cmdOf('echo "mine=$ORCA_TERMINAL_HANDLE" && for t in term_one term_two; do orca terminal close --terminal $t 2>&1 | tail -2; done'),
      await cmdOf('if true; then /usr/local/bin/orca terminal close --terminal="${t}"; fi'),
      await cmdOf('if false; then :; else orca terminal close --terminal term_$suffix; fi'),
      await cmdOf('echo "for t in term_one; do orca terminal close --terminal $t; done"'),
      await cmdOf('cat <<\'EOF\'\nfor t in term_one; do orca terminal close --terminal $t; done\nEOF'),
    ]
    const beforeLiteral = JSON.parse(fs.readFileSync(recPath, 'utf8'))['AB-1']
    const closeUntouched = beforeLiteral?.terminal === 'term_dead' && !beforeLiteral.tab_closed_at
    const closeLiteral = await cmdOf('orca terminal close --terminal term_dead --tab --json')
    const closeLiteralReaped = !('AB-1' in JSON.parse(fs.readFileSync(recPath, 'utf8')))
    fs.writeFileSync(recPath, JSON.stringify({ 'AB-1': { ...beforeLiteral, worktree: root }, 'AB-2': { ...beforeLiteral, terminal: 'term_busy' } }))
    const closeThen = await cmdOf('if true; then orca terminal close --terminal="term_dead"; fi')
    await cmdOf('if false; then orca terminal close --terminal term_busy; fi')
    const afterThen = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    const closeTracked = Boolean(afterThen['AB-1']?.tab_closed_at) && afterThen['AB-2']?.terminal === 'term_busy' && !afterThen['AB-2'].tab_closed_at
    // `git worktree remove` on an entry whose Orca terminal shows orphaned + connected (nizzy
    // 2026-11-10: two live Builders no UI pane hosted) keeps the entry with worktree_removed_at;
    // one whose terminal shows connected: false (closed) goes with the worktree
    const gitw = (...a) => require('child_process').spawnSync('git', a, { cwd: root, encoding: 'utf8' })
    const wtOf = n => { const p = path.join(root, n); gitw('worktree', 'add', '-q', '--detach', p, 'HEAD'); fs.writeFileSync(path.join(p, 'dirty.txt'), 'x'); return fs.realpathSync(p) }
    const wtLive = wtOf('wt-live'), wtDead = wtOf('wt-dead'), wtErr = wtOf('wt-err')
    fs.writeFileSync(recPath, JSON.stringify({
      'AB-2': { role: 'builder', host: 'orca', pane_id: 't2:l2', tab_id: 't2', terminal: 'term_orphan_live', worktree: wtLive, last_brief_received_at: 1, last_turn_end_at: 2 },
      'AB-3': { role: 'builder', host: 'orca', pane_id: 't3:l3', tab_id: 't3', terminal: 'term_dead', worktree: wtDead, last_brief_received_at: 1, last_turn_end_at: 2 },
      'AB-4': { role: 'builder', host: 'orca', pane_id: 't4:l4', tab_id: 't4', terminal: 'term_dead', worktree: wtErr, last_brief_received_at: 1, last_turn_end_at: 2 },
    }))
    const rmWt = async p => fire('tool.call', { tool: 'Bash', command: `git worktree remove ${p}` }, async () => { gitw('worktree', 'remove', '--force', p); return {} })
    await rmWt(wtLive); await rmWt(wtDead)
    // 9.0.0 — the removal succeeded and a later command in the same call exited 1 (one downstream
    // ticket, 2026-12-06: `… && git worktree remove <p> && git branch -d … ; echo …` → Exit code 1);
    // the entry stayed and counted as a live Builder until it was deleted by hand
    await fire('tool.call', { tool: 'Bash', command: `git worktree remove ${wtErr} && git branch -d gone` }, async () => { gitw('worktree', 'remove', '--force', wtErr); return { isError: true } })
    const afterRm = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    const removedThenErrReaped = !('AB-4' in afterRm)
    const orphanLiveKept = typeof afterRm['AB-2']?.worktree_removed_at === 'number'
    const disconnectedReaped = !('AB-3' in afterRm)
    // 9.0.6 — one shell word, quoted prefix + unquoted rest: `cd <root> && git worktree remove --force '<dir>'/<name>`
    // (nizzy 2026-12-09/10: 31 removals in this form; the quoted half resolved to the main checkout,
    // no entry matched, 8 review rows stayed 3–23 h). A closed tab whose worktree is gone is reaped by the poll.
    const wtMix = wtOf('wt-mix')
    const r5 = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    r5['AB-5'] = { role: 'builder', host: 'orca', pane_id: 't5:l5', tab_id: 't5', terminal: 'term_dead', worktree: wtMix, last_brief_received_at: 1, last_turn_end_at: 2 }
    r5['AB-6'] = { role: 'reviewer', host: 'herdr', pane_id: 'w9:p6', tab_id: 'w9:t6', tab_closed_at: 3, worktree: path.join(root, 'gone-review'), last_brief_received_at: 1, last_turn_end_at: 2 }
    r5['AB-8'] = { role: 'reviewer', host: 'herdr', pane_id: 'w9:p8', tab_id: 'w9:t8', tab_closed_at: 3, worktree: root, last_brief_received_at: 1, last_turn_end_at: 2 }
    fs.writeFileSync(recPath, JSON.stringify(r5))
    await fire('tool.call', { tool: 'Bash', command: `cd '${root}' && git worktree remove '${path.dirname(wtMix)}'/${path.basename(wtMix)}` }, async () => { gitw('worktree', 'remove', '--force', wtMix); return {} })
    const mixReaped = !('AB-5' in JSON.parse(fs.readFileSync(recPath, 'utf8')))
    await every()
    const afterGc = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    const closedGoneReaped = `${mixReaped}:${!('AB-6' in afterGc)}:${'AB-8' in afterGc}`
    // the session that opens a gate pane claims its entry, so only its poll rings the pane's
    // record-path bell (inception 2026-11-10: a 10-day-old Thomas session took 3 of 3 QA bells)
    selfSock = path.join(root, 'self.sock')
    await fire('tool.call', { tool: 'Bash', command: 'orca terminal create --worktree "path:/p" --title "qa:AB-9" --json --command "cd /p/.claude/worktrees/qa-AB-9 && ASTRA_DISPATCH=qa:AB-9 claude --agent qa"' }, async () => ({}))
    await fire('tool.call', { tool: 'Bash', command: 'orca terminal create --worktree "path:/p" --title "ticket:AB-10" --json --command "cd /w && ASTRA_DISPATCH=ticket:AB-10 claude"' }, async () => ({}))
    // 7.0.9 — the REPL's $ quotes an interpolated key mid-word: ASTRA_DISPATCH=qa:'AB-35'
    await fire('tool.call', { tool: 'Bash', command: "orca terminal create --worktree 'path:/p' --title qa:AB-35 --json --command \"cd /p && ASTRA_DISPATCH=qa:'AB-35' claude --agent qa\"" }, async () => ({}))
    const afterCreate = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    const createClaim = [afterCreate['qa:AB-9']?.dispatcher === `uds:${selfSock}` && afterCreate['qa:AB-9']?.role === 'qa', afterCreate['AB-10']?.dispatcher === `uds:${selfSock}` && afterCreate['AB-10']?.role === 'builder', afterCreate['qa:AB-35']?.dispatcher === `uds:${selfSock}`].join(',')
    selfSock = undefined
    // 6.1.7 — a lane key the shell has not expanded yet is refused at the create (nizzy 2026-11-11: a loop claimed `$t`)
    // 9.1.16 — a second review/QA pane under the same title is refused while the first is open; another
    // ticket's, another project's, and one closed in the same command are not in the way
    const pane = (title, handle, at = root) => ({ title, handle, worktreePath: at })
    const openGate = async (title, pre = '') => (await cmdOf(`cd /p; ${pre}orca terminal create --worktree 'path:/p' --title '${title}' --json --command 'cd /p && python3 tools/omp-pane.py pr-reviewer /w /b.md'`)).split(':').slice(0, 2).join(':')
    fs.mkdirSync(path.join(root, 'wt'), { recursive: true })
    orcaPanes = [pane('review:AB-40', 'term_r1'), pane('qa:AB-41', 'term_q1', `${root}/wt`), pane('review:AB-42', 'term_o', '/elsewhere')]
    const gatePanes = [await openGate('review:AB-40'), await openGate('qa:AB-41'), await openGate('review:AB-4'), await openGate('review:AB-42'), await openGate('qa:AB-40'), await openGate('review:AB-40', 'orca terminal close --terminal term_r1; ')].join(',')
    orcaPanes = []
    console.log(JSON.stringify({ gatePanes }))
    const claimLoop = (await cmdOf('for t in AB-11 AB-12; do orca terminal create --title "ticket:$t" --command "cd /w && ASTRA_DISPATCH=ticket:$t claude"; done')).slice(0, 9)
    const claimLoopNoEntry = !('$t' in JSON.parse(fs.readFileSync(recPath, 'utf8')))
    // 7.0.7 — a lane value with no role prefix is refused at the create: the pane would match no
    // identity and run as a root session, silently (nizzy 2026-11-30: 6 creates, ASTRA_DISPATCH=AB-1774)
    const bareKey = [
      (await cmdOf('orca terminal create --worktree "path:/p" --title "ticket:AB-30" --json --command "cd /w && ASTRA_DISPATCH=AB-30 claude --agent builder"')).slice(0, 9),
      (await cmdOf("orca terminal create --worktree 'path:/p' --title ticket:AB-31 --json --command 'cd /w && ASTRA_DISPATCH=\"AB-31\" claude'")).slice(0, 9),
      (await cmdOf('orca terminal create --worktree "path:/p" --title "ticket:AB-32" --json --command "cd /w && ASTRA_DISPATCH=ticket:AB-32 claude"')).slice(0, 8),
    ].join(',')
    // 6.1.12 — a pane is opened from the base checkout's workspace, never from the ticket's
    // (nizzy 2026-11-13: 28 of 28 creates named the base before a compaction, 15 of 15 named the
    // ticket checkout after it, every one a pane the owner could not see); a refused create
    // claims no entry; `worktree activate` on a ticket checkout is refused; the base form runs
    // even though its --command carries the checkout path and a `--worktree` of claude's own
    selfSock = path.join(root, 'self.sock')
    const paneHome = [
      await cmdOf('W=/p/.claude/worktrees/builder-AB-20; orca terminal create --worktree "path:$W" --title ticket:AB-20 --json --command "cd $W && ASTRA_DISPATCH=ticket:AB-20 claude"'),
      await cmdOf('W=$(pwd)/.claude/worktrees/gate-AB-21\norca terminal create --worktree "path:$W" --title "qa:AB-21" --json \\\n  --command "cd $W && ASTRA_DISPATCH=qa:AB-21 claude --agent qa"'),
      await cmdOf('for n in 22 23; do orca worktree activate --worktree "path:/p/.claude/worktrees/builder-AB-$n" --json; done'),
      await cmdOf('R=/p; W=$R/.claude/worktrees/builder-AB-24; orca terminal create --worktree "path:$R" --title ticket:AB-24 --json --command "cd $W && ASTRA_DISPATCH=ticket:AB-24 claude --worktree .claude/worktrees/x"'),
    ].map(s => s.split(':').slice(0, 2).join(':')).join(',')
    const afterHome = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    const paneHomeNoClaim = !('AB-20' in afterHome) && !('qa:AB-21' in afterHome) && 'AB-24' in afterHome
    selfSock = undefined
    // 6.1.9 — a mid-turn entry whose Orca terminal shows `connected: false` is a pane that is gone:
    // its worktree is removed and its terminal closed; the same entry on a connected terminal is refused
    const wtGone = wtOf('wt-gone'), wtBusy = wtOf('wt-busy')
    fs.writeFileSync(recPath, JSON.stringify({
      'AB-4': { role: 'builder', host: 'orca', pane_id: 't4:l4', tab_id: 't4', terminal: 'term_dead', worktree: wtGone, last_brief_received_at: 5 },
      'AB-6': { role: 'builder', host: 'orca', pane_id: 't6:l6', tab_id: 't6', terminal: 'term_busy', worktree: wtBusy, last_brief_received_at: 5 },
    }))
    const deniedMid = r => /is mid-turn/.test(String(r?.deny ?? '')) ? 'deny' : 'pass'
    const goneClose = deniedMid(await fire('tool.call', { tool: 'Bash', command: 'orca terminal close --terminal term_dead --tab --json' }, async () => ({ isError: true })))
    const busyClose = deniedMid(await fire('tool.call', { tool: 'Bash', command: 'orca terminal close --terminal term_busy --tab --json' }, async () => ({ isError: true })))
    const goneRemove = `${deniedMid(await rmWt(wtGone))}:${fs.existsSync(wtGone) ? 'kept' : 'removed'}`
    const busyRemove = `${deniedMid(await rmWt(wtBusy))}:${fs.existsSync(wtBusy) ? 'kept' : 'removed'}`
    const goneMidTurn = [goneClose, busyClose, goneRemove, busyRemove].join(',')
    // 6.1.9 — the dispatcher restarted with Orca too: the entry a restored pane wrote names the old
    // dispatcher's socket, which is gone; this session's poll rings it once and keeps the entry
    const rung = []; $.prompt.submit = async p => { rung.push(String(p.text).split('\n')[0]) }
    selfSock = path.join(root, 'self.sock')
    fs.writeFileSync(recPath, JSON.stringify({ 'AB-7': { role: 'builder', host: 'orca', pane_id: 'tab7:leaf7', tab_id: 'tab7', terminal: 'term_7', session_id: 's7', dispatcher: `uds:${root}/gone.sock`, last_brief_received_at: 1, last_turn_end_at: 2, last_turn_reason: 'answer', turn_end_pending: { at: 2, reason: 'the pane was resumed without its launch environment (a host restart); its dispatcher address went with the old process', text: '[astragentic-dispatch] TURN-END key=AB-7 pane=tab7:leaf7 reason=answer\nhandback' } } }))
    await every(); await every()
    const after7 = JSON.parse(fs.readFileSync(recPath, 'utf8'))['AB-7']
    const restartBell = `${rung.filter(b => b.includes('builder AB-7 ended its turn (answer)')).length}:${Boolean(after7?.turn_end_pending?.woken_at)}:${after7?.pane_id === 'tab7:leaf7'}`
    // 9.1.14 — a pane that died mid-turn rings once, on the second poll; a connected one, and one
    // whose turn had ended, never
    rung.length = 0
    const mid = { role: 'builder', host: 'orca', pane_id: 'x:y', tab_id: 'x', worktree: root, last_brief_received_at: 5 }
    const keep7 = JSON.parse(fs.readFileSync(recPath, 'utf8'))
    fs.writeFileSync(recPath, JSON.stringify({ 'AB-40': { ...mid, terminal: 'term_dead' }, 'AB-41': { ...mid, terminal: 'term_live' }, 'AB-42': { ...mid, terminal: 'term_dead', last_turn_end_at: 6 } }))
    await every(); const goneFirst = rung.length
    await every(); await every(); await every()
    const goneRow = (state.get('astragentic-dispatch.board') ?? []).map(r => `${r.key}=${r.state}`).join(' ')
    const back40 = JSON.parse(fs.readFileSync(recPath, 'utf8')); back40['AB-40'].terminal = 'term_live'
    fs.writeFileSync(recPath, JSON.stringify(back40)); await every()
    const goneCleared = !JSON.parse(fs.readFileSync(recPath, 'utf8'))['AB-40'].pane_gone_at
    const goneBell = `${goneFirst}:${rung.filter(b => /AB-40.*pane-gone/.test(b)).length}:${rung.length}:${goneRow}`
    fs.writeFileSync(recPath, JSON.stringify(keep7))
    // 9.1.14 — worktree seeding: no plug is said once; with one, every literal add runs it and a
    // path only the shell can expand is named
    const addWt = async (command, ...made) => String(((await fire('tool.call', { tool: 'Bash', command }, async () => { made.forEach(n => fs.mkdirSync(path.join(root, n), { recursive: true })); return {} }))?.context ?? []).join('|'))
    const plugAt = path.join(root, '.astraler/project/setup-worktree.sh'), hadPlug = fs.existsSync(plugAt)
    const plugWas = hadPlug ? fs.readFileSync(plugAt) : null
    fs.rmSync(plugAt, { force: true })
    const noPlug = [await addWt(`git worktree add ${root}/s1 main`, 's1'), await addWt(`git worktree add ${root}/s2 main`, 's2')].map(t => /no \.astraler\/project\/setup-worktree\.sh/.test(t)).join(',')
    fs.mkdirSync(path.dirname(plugAt), { recursive: true }); fs.writeFileSync(plugAt, 'touch "$1/seeded"\n')
    await addWt(`git worktree add ${root}/s3 main && git worktree add ${root}/s4 main`, 's3', 's4')
    const twoAdds = ['s3', 's4'].map(n => fs.existsSync(path.join(root, n, 'seeded'))).join(',')
    const varAdd = /did NOT run for \S*\$t/.test(await addWt('for t in a b; do git worktree add /w/$t main; done'))
    if (plugWas) fs.writeFileSync(plugAt, plugWas); else fs.rmSync(plugAt, { force: true })
    console.log(JSON.stringify({ goneCleared, goneBell, noPlug, twoAdds, varAdd }))
    selfSock = undefined
    // 8.1.0 — self-close guard: refusing to close THIS session's own ORCA_TERMINAL_HANDLE
    // even inside a chained command, while allowing a worker's handle
    selfOrca = 'term_SELF'
    const closeSelfLoop = await cmdOf('for i in 1; do orca terminal close --terminal term_SELF; done')
    console.log(JSON.stringify({ closeFlow, closeUntouched, closeThen, closeTracked, closeSelfLoop }))
    const selfCloseOrcaChained = await (async () => {
      let ran = false
      const r = await fire('tool.call', { tool: 'Bash', command: 'git push origin main; orca terminal close --terminal term_SELF --json; echo after' }, async () => { ran = true; return {} })
      return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}:${/ORCA_TERMINAL_HANDLE/.test(String(r?.deny ?? '')) ? 'self' : '-'}`
    })()
    const selfCloseOrcaWorker = await (async () => {
      let ran = false
      const r = await fire('tool.call', { tool: 'Bash', command: 'orca terminal close --terminal term_WORKER --json' }, async () => { ran = true; return {} })
      return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}`
    })()
    selfOrca = undefined
    console.log(JSON.stringify({ closeSubst, closeBacktick, closeLiteral, closeLiteralReaped, orphanLiveKept, disconnectedReaped, removedThenErrReaped, closedGoneReaped, createClaim, claimLoop, claimLoopNoEntry, bareKey, paneHome, paneHomeNoClaim, restartBell, goneMidTurn, selfCloseOrcaChained, selfCloseOrcaWorker }))
    return
  }
  if (isPane) {
    // the dispatched side: a turn end with a live agent is held; the next turn start ends the hold
    await fire('session.start', { cwd: root }, async () => ({}))
    const rec = () => JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))
    const registered = rec()['AB-5']?.pane_id === 'p5'
    liveAgents = [{ id: 'a1', status: 'running', description: 'Standards axis code review' }]
    await fire('turn.complete', { reason: 'answer', answer: 'working', turnId: 't1' }, async () => ({}))
    const paneHeld = rec()['AB-5']?.waiting_on?.n === 1 && rec()['AB-5']?.waiting_on?.what?.[0] === 'Standards axis code review [running]' // 5.0.8: the status rides with the description
    liveAgents = []
    await fire('turn.start', { text: '', turnId: 't2' }, async () => ({}))
    await new Promise(r => setTimeout(r, 300))
    const paneCleared = rec()['AB-5']?.waiting_on === null && log[log.length - 1] === undefined
    // the arm row: `ticket: no` in orchestrator.md reaches the Builder as a system-prompt section
    const composed = await fire('prompt.compose', {}, async () => ({ sections: [] }))
    const armOffSection = (composed?.sections ?? []).some(s => String(s.text).includes('ARM: off'))
    // 8.0.0 — mandatory TDD commit-time test-file gate removed: content commits without a test file pass
    const cmdOf = async (command) => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
    const git = (...a) => require('child_process').spawnSync('git', a, { cwd: root, encoding: 'utf8' })
    fs.writeFileSync(path.join(root, 'app.js'), 'x'); git('add', 'app.js')
    const commitNoTest = await cmdOf('git commit -m "feat: thing"')
    fs.writeFileSync(path.join(root, 'app.test.js'), 'x'); git('add', 'app.test.js')
    const commitWithTest = await cmdOf('git commit -m "feat: thing with its test"')
    git('reset', '-q'); try { fs.unlinkSync(path.join(root, 'app.js')); fs.unlinkSync(path.join(root, 'app.test.js')) } catch {}
    // the project's refused-in-dispatched-panes list: a listed command is refused in this pane
    fs.mkdirSync(path.join(root, '.astraler/project'), { recursive: true })
    fs.writeFileSync(path.join(root, '.astraler/project/refused-in-dispatched-panes'), '# shared test database\n\\bmake\\s+db-down\n\n# a plain comment is not a reason\n# reason: the station runs the whole suite; run only your touched packages\n\\bmake\\s+itest-local\\b\n\\bgo\\s+test\\s+\\./\\.\\.\\.\n')
    const refusedListed = await cmdOf('cd apps/server && make db-down')
    const refusedOther = await cmdOf('cd apps/server && make db-up')
    // a `# reason:` line directly above a pattern is the refusal's text; db-down's plain comment is
    // not, and a pattern with none keeps the default (one downstream ask, 2026-10-22: a listed whole-suite run was told "the owner runs it")
    const denyOf = async (command) => String((await fire('tool.call', { tool: 'Bash', command }, async () => ({})))?.deny ?? '')
    const whyItest = await denyOf('make itest-local')
    const whyGo = await denyOf('go test ./...')
    const whyDb = await denyOf('make db-down')
    const refusedWhy = !whyDb.includes('shared test database') && whyItest.includes('the station runs the whole suite') && !whyItest.includes('the owner runs it')
      && whyGo.includes('the owner runs it') && !whyGo.includes('the station runs')
    // the context ceiling: a turn that ends over it is compacted at the next tick, between turns
    let compacted = 0
    $.session.usage = async () => ({ startedAt: 0, context: { tokens: 350_000, window: 1_000_000, percent: 35 } })
    $.session.compact = async () => { compacted++; return {} }
    await fire('turn.complete', { reason: 'answer', answer: 'done', turnId: 't3' }, async () => ({}))
    await every()
    // 4.3.1 — a send to the pane's OWN fork ("code-review [ce2df1]") is not readdressed to the
    // dispatcher; a send to a role name still is (one downstream ticket, 2026-10-22)
    await fire('session.receive', { text: '<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/astra-implement-with-tdd AB-5\nQA: none — no surface\n</cross-session-message>', origin: { kind: 'plugin' } }, async () => ({}))
    liveAgents = [{ id: 'a-7f3-ce2df1', name: 'code-review', status: 'running', description: 'Review the changes' }]
    const sendTo = async (to) => { let seen = null; await fire('session.send', { to, text: 'Report your final findings summary now.', origin: { kind: 'model' } }, async ev => { seen = ev.to; return { isDelivered: true } }); return seen }
    const sendToFork = await sendTo('code-review [ce2df1]')
    const sendToForkById = await sendTo('a-7f3-ce2df1')
    const sendToRole = await sendTo('thomas')
    // 5.0.7 — a BARE ref ("ce2df1", no name, no brackets) of the pane's own FINISHED fork is
    // rewritten to the fork's name, which is what resumes it; a bare ref no agent carries is
    // refused with the reason and does not reach the dispatcher (nizzy, 2026-10-30: three sends
    // on two Builders went to the dispatcher as replies, and the Builder looped on the answer)
    // 5.0.8 — a FINISHED own agent takes no message, by bare ref, by name or by raw id (one downstream ticket, 2026-10-30:
    // a resumed completed fork held the TURN-END 20 min); a live one is reached, a bare ref by name
    const refuseTo = async (to) => { let seen = null; const r = await fire('session.send', { to, text: 'Report your findings now (final answer)', origin: { kind: 'model' } }, async ev => { seen = ev.to; return { isDelivered: true } }); return seen === null && r?.isDelivered === false && /finished/.test(String(r?.reason ?? '')) ? 'refused' : `seen=${seen} res=${JSON.stringify(r)}` }
    liveAgents = [{ id: 'a-7f3-ce2df1', name: 'code-review', status: 'running', description: 'Review the changes' }]
    const sendToBareRef = await sendTo('ce2df1')
    liveAgents = [{ id: 'a-7f3-ce2df1', name: 'code-review', status: 'completed', description: 'Review the changes' }]
    const sendToDoneRef = await refuseTo('ce2df1')
    const sendToDoneName = await refuseTo('code-review')
    const sendToDoneId = await refuseTo('a-7f3-ce2df1')
    let unknownSeen = null
    const unknownRes = await fire('session.send', { to: 'ffff01', text: 'Report your findings now (final answer)', origin: { kind: 'model' } }, async ev => { unknownSeen = ev.to; return { isDelivered: true } })
    const sendToUnknownRef = unknownSeen === null && unknownRes?.isDelivered === false && /agent ref/.test(String(unknownRes?.reason ?? '')) ? 'refused' : `seen=${unknownSeen} res=${JSON.stringify(unknownRes)}`
    // 6.1.24 — a SUBAGENT's send to the dispatcher (by name or address) is refused with the way back
    // to its parent; the pane's own send still goes (one downstream spec lens, 2026-11-23)
    const subTry = async (to) => { let seen = null; const r = await fire('session.send', { to, text: 'Pass 2: 7 findings', origin: { kind: 'model' }, agentId: 'a-lens-1' }, async ev => { seen = ev.to; return { isDelivered: true } }); return seen === null && r?.isDelivered === false && /subagent of this pane/.test(String(r?.reason ?? '')) ? 'refused' : `seen=${seen}` }
    const subSend = [await subTry('disp-07'), await subTry('uds:/tmp/d.sock'), await subTry('team-lead')].join(',')
    liveAgents = []
    // 4.3.2 — the band: the step invoked most recently is "…" (running, with the pane's live agent
    // count) until a later step is invoked or a turn ends with nothing live; the step after it
    // is "○", not a yellow "next"; before any step the first is "→" (one downstream ticket,
    // 2026-10-22: a built-in code-review read ✓ while its four agents still ran, and the owner read
    // the yellow step after it as the pane hanging there)
    // 4.5.3 — ui is owed or it is not: no FLOW line → no ui chip; FLOW without astra-ui → `n/a ui`;
    // `UX: n/a` → `n/a ui` even when FLOW names it; FLOW with astra-ui → a required `○ ui` (one
    // downstream ticket, 2026-10-26: the dim `· ux` read as waiting on a ticket with no UI)
    const bandNoFlow = await band()
    // 7.0.0 option B: the PR gate is the project's plug; these band cases read a PR-gate Builder
    const gatePlug = path.join(root, '.astraler/project/review-gate')
    fs.mkdirSync(path.dirname(gatePlug), { recursive: true }); fs.writeFileSync(gatePlug, '# trial\npr\n')
    const brief = (lines) => fire('session.receive', { text: `<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/astra-implement-with-tdd AB-5\nQA: none — no surface\n${lines}\n</cross-session-message>`, origin: { kind: 'plugin' } }, async () => ({}))
    await brief('FLOW: 1 Skill(astra-review) → 2 arm(ticket)')
    const bandUxOff = await band()
    await brief('UX: n/a — gate tooling, no surface\nFLOW: 1 Skill(astra-ui) → 2 Skill(astra-review)')
    const bandUxNa = await band()
    await brief('## Glance\n- **List:** the seller must see the overdue row first.\n## States\n- empty: …\n## Criteria\n1. **Overdue first** (FR-1)\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)\n  → 3 arm(ticket)')
    const bandNext = await band()
    // 7.0.0: a Builder briefed now is under the PR gate, so its row ends at ui (review and arm are the
    // Reviewer's); the step-in-progress logic is read on the ui step
    await fire('skill.prompt', { skill: 'astra-ui' }, async () => ({}))
    liveAgents = [{ id: 'r1', status: 'running', description: 'ui' }, { id: 'r2', status: 'running', description: 'ui' }, { id: 'r3', status: 'pending', description: 'ui' }, { id: 'r4', status: 'running', description: 'ui' }]
    await fire('turn.complete', { reason: 'answer', answer: 'auditing', turnId: 't4' }, async () => ({}))
    const bandHeld = await band()
    liveAgents = []
    await fire('turn.start', { text: '', turnId: 't5' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'done', turnId: 't5' }, async () => ({}))
    const bandDone = await band()
    // an agent spawned after that clean turn end (a follow-up brief, no new step) re-lights nothing
    liveAgents = [{ id: 'x1', status: 'running', description: 'explore' }]
    const bandAfterAgent = await band()
    liveAgents = []
    // two steps stamped in the same millisecond (4.3.2 downstream, 2026-10-22): the later step in
    // flow order is the one running
    { const r = rec(); const t = Math.max(tick, Date.now()) + 10; r['AB-5'].skills_last = { ...(r['AB-5'].skills_last ?? {}), 'astra-implement-with-tdd': t, 'astra-ui': t }; fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify(r)) }
    liveAgents = [{ id: 'x2', status: 'running', description: 'arm lens' }]
    await fire('turn.complete', { reason: 'answer', answer: 'arming', turnId: 't6' }, async () => ({}))
    const bandTie = await band()
    liveAgents = []
    // 7.0.0: a Builder briefed under the PR gate does not review its own change: astra-review is refused
    // 7.0.4 — the engine can withhold skill.prompt from this mod (Team/Enterprise account: the built-in
    // cc-plugin-sec-default runs outermost); the Skill tool call still records the step, and a call
    // that does reach skill.prompt is logged once, not twice (one downstream project, 2026-11-28: Orca Builders read skills_run {})
    const skillByTool = await (async () => {
      await fire('tool.call', { tool: 'Skill', skill: 'zz-withheld' }, async () => ({}))
      const held = typeof rec()['AB-5']?.skills_run?.['zz-withheld'] === 'number'
      await fire('tool.call', { tool: 'Skill', skill: 'zz-both' }, async () => { await fire('skill.prompt', { skill: 'zz-both' }, async () => ({})); return {} })
      const once = (rec()['AB-5']?.skills_log ?? []).filter(x => x.skill === 'zz-both').length
      // 9.0.3 — a refused call (tool_use_error) is not recorded
      await fire('tool.call', { tool: 'Skill', skill: 'zz-refused' }, async () => ({ isError: true }))
      const refused = 'zz-refused' in (rec()['AB-5']?.skills_run ?? {})
      return `${held}:${once}:${refused}`
    })()
    // 7.0.5 — a held TURN-END whose agents all finished wakes the pane on the tick, after two
    // ticks at 0 (nizzy 11-26..28: holds of 20–26 min released only by a steer); one tick at 0, or
    // an agent still running, wakes nothing
    const heldWake = await (async () => {
      const subs = []; const keep = $.prompt.submit; $.prompt.submit = async x => { subs.push(String(x?.text ?? '')) }
      const keepCompacted = compacted; const keepUsage = $.session.usage; $.session.usage = async () => ({ startedAt: 0, context: { tokens: 1000, window: 1_000_000, percent: 0 } })
      liveAgents = [{ id: 'cr1', status: 'running', description: 'code-review angle' }]
      await fire('turn.complete', { reason: 'answer', answer: 'waiting on the review', turnId: 'tw1' }, async () => ({}))
      await every(); const running = subs.length
      liveAgents = [{ id: 'cr1', status: 'idle', description: 'code-review angle' }]
      await every(); const oneTick = subs.length
      await every(); const woke = subs.length === 1 && /has finished/.test(subs[0])
      await every(); const once = subs.length === 1
      liveAgents = []; $.prompt.submit = keep; $.session.usage = keepUsage; compacted = keepCompacted  // the ticks also run a compaction an earlier band turn left due
      return `${running}:${oneTick}:${woke}:${once}`
    })()
    const reviewInBuilder = await (async () => { let ran = false; const r = await fire('tool.call', { tool: 'Skill', skill: 'astra-review' }, async () => { ran = true; return {} }); const c = await fire('tool.call', { tool: 'Skill', skill: 'code-review' }, async () => ({})); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}:builtin-${c?.deny ? 'deny' : 'pass'}` })()
    // the switch both ways: with the plug a brief stamps the PR gate and the prompt says so; without
    // it the next brief clears the stamp (the record is patched, so null must be written), the
    // Builder's own astra-review runs, and the prompt carries no REVIEW: pr
    const gateSwitch = await (async () => {
      const sec = async () => ((await fire('prompt.compose', {}, async () => ({ sections: [] })))?.sections ?? []).map(s => String(s.text)).join('\n')
      const rv = async () => { let ran = false; const r = await fire('tool.call', { tool: 'Skill', skill: 'astra-review' }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
      const on = `${rec()['AB-5'].review_gate}:${/^REVIEW: pr/m.test(await sec())}`
      fs.unlinkSync(gatePlug)
      await brief('FLOW: 1 Skill(astra-review) → 2 arm(ticket)')
      const off = `${rec()['AB-5'].review_gate}:${/^REVIEW: pr/m.test(await sec())}:${await rv()}`
      fs.writeFileSync(gatePlug, 'pr\n')
      await brief('FLOW: 1 Skill(astra-review) → 2 arm(ticket)')
      return `${on}|${off}|${rec()['AB-5'].review_gate}`
    })()
    // 8.0.0 — mandatory TDD RED-first & commit-time test-file gate removed: a content commit after
    // a brief without a RED test run or test file is allowed, no tdd chip appears on the band, and
    // a plain steering message still moves last_message_received_at without moving last_brief_received_at
    const runLog = path.join('/tmp/harness-test-runs', fs.realpathSync(String(rec()['AB-5']?.worktree ?? root)).replace(/[^A-Za-z0-9]+/g, '_').replace(/^_+|_+$/g, '') + '.log')
    try { fs.unlinkSync(runLog) } catch {}
    fs.writeFileSync(path.join(root, 'order.js'), 'x'); git('add', 'order.js')
    const orderDeny = async (command) => { const r = await fire('tool.call', { tool: 'Bash', command }, async () => ({})); return r?.deny ? String(r.deny) : 'pass' }
    const commitNoRed = (await orderDeny('git commit -m "feat: order, no red run and no test"')) === 'pass'
    const noTddChip = !/\btdd\b/.test(await band())
    await new Promise(r => setTimeout(r, 5))
    await fire('session.receive', { text: '<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\nPlease also cover the empty-list case before you hand back.\n</cross-session-message>', origin: { kind: 'plugin' } }, async () => ({}))
    const steer = typeof rec()['AB-5']?.last_message_received_at === 'number' && rec()['AB-5'].last_message_received_at > rec()['AB-5'].last_brief_received_at
    git('reset', '-q'); try { fs.unlinkSync(path.join(root, 'order.js')) } catch {}
    const tddRemoved = { commitNoRed, noTddChip, steer }
    // 4.6.0 — a quick ticket: `kind` on the record (the dispatcher wrote it from the tracker's
    // label), the band's first row says so and drops the exempt steps, a content commit with no
    // test file passes, and the prompt carries the KIND section
    const recPath5 = path.join(root, '.astraler/state/dispatch-record.json')
    { const r = rec(); r['AB-5'].kind = 'quick'; fs.writeFileSync(recPath5, JSON.stringify(r)) }
    await brief('FLOW: 1 Skill(code-review)')
    const bandQuickText = (await band()).replace(/⛔ \S+ refused/, '')   // the last refusal's chip names its gate
    const bandQuick = /builder AB-5 quick/.test(bandQuickText) && !/\btdd\b/.test(bandQuickText) && !/simplify/.test(bandQuickText) && !/\bui\b/.test(bandQuickText) && /\breview\b/.test(bandQuickText) && /\bimplement\b/.test(bandQuickText)
    fs.writeFileSync(path.join(root, 'q.js'), 'q'); git('add', 'q.js')
    const commitQuick = await cmdOf('git commit -m "quick: no test file"')
    const composedQuick = await fire('prompt.compose', {}, async () => ({ sections: [] }))
    const kindSection = (composedQuick?.sections ?? []).some(s => /KIND: quick/.test(String(s.text)))
    git('reset', '-q'); try { fs.unlinkSync(path.join(root, 'q.js')) } catch {}
    { const r = rec(); r['AB-5'].kind = null; fs.writeFileSync(recPath5, JSON.stringify(r)) }
    await brief('FLOW: 1 Skill(astra-review)')
    const bandRebrief = await band()
    // 8.0.0 — no tdd chip on the Builder band after a re-brief
    const rebriefNoTdd = !/\btdd\b/.test(bandRebrief) && /\bimplement\b/.test(bandRebrief) && /\breview\b/.test(bandRebrief)
    const quick = { band: bandQuick, commit: commitQuick, section: kindSection, rebriefNoTdd }
    const bandText = { bandNoFlow, bandUxOff, bandUxNa, bandNext, bandHeld, bandDone, bandAfterAgent, bandTie }
    // 4.6.1 — a dispatched pane waits by ending its turn: ScheduleWakeup is refused (3 of 4
    // Builder panes reached for it downstream, 2026-10-27); `stop: true` passes so an armed
    // heartbeat can be turned off
    const toolOf = async (ev) => { let ran = false; const r = await fire('tool.call', ev, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
    const wakeup = await toolOf({ tool: 'ScheduleWakeup', delaySeconds: 300, prompt: 'x', noop: true, reason: 'wait' })
    const wakeupStop = await toolOf({ tool: 'ScheduleWakeup', stop: true })
    // 6.1.7 — a companion review launched --background and never read parks the pane: its TURN-END says so
    const armSent = []
    $.session.send = async (m) => { armSent.push(String(m?.text ?? '')); return { isDelivered: true } }
    await fire('turn.start', { text: '', turnId: 'ta1' }, async () => ({}))
    await toolOf({ tool: 'Bash', command: 'node "$CC" adversarial-review --background --model gpt-6.2-astra --base main focus' })
    await fire('turn.complete', { reason: 'answer', answer: 'waiting for the completion notification', turnId: 'ta1' }, async () => ({}))
    await fire('turn.start', { text: '', turnId: 'ta2' }, async () => ({}))
    await toolOf({ tool: 'Bash', command: 'node "$CC" result job-1 | tee -a "$OUT"' })
    await fire('turn.complete', { reason: 'answer', answer: 'arm read', turnId: 'ta2' }, async () => ({}))
    const armOpenNamed = armSent.length >= 2 && /Arm job open/.test(armSent[0]) && !/Arm job open/.test(armSent[armSent.length - 1])
    // 6.1.10 — a pane that opened browser tabs and did not close them says so on its TURN-END;
    // a tab new the hook refused or that failed is not counted, and the line goes when all are closed
    armSent.length = 0
    await fire('turn.start', { text: '', turnId: 'tt1' }, async () => ({}))
    await toolOf({ tool: 'Bash', command: 'agent-browser --session AB-5 --pin-tab --cdp 12463 tab new 2>&1; agent-browser --session AB-5 --pin-tab --cdp 12463 tab new "https://x.localhost/orders"' })
    await fire('tool.call', { tool: 'Bash', command: 'agent-browser --pin-tab --cdp 12463 tab new' }, async () => ({ isError: true }))
    await toolOf({ tool: 'Bash', command: 'agent-browser --session AB-5 --pin-tab --cdp 12463 tab close t3 2>&1' })
    await fire('turn.complete', { reason: 'answer', answer: 'walked', turnId: 'tt1' }, async () => ({}))
    await fire('turn.start', { text: '', turnId: 'tt2' }, async () => ({}))
    await toolOf({ tool: 'Bash', command: 'agent-browser --cdp 12463 --session AB-5 --pin-tab tab close' })
    await fire('turn.complete', { reason: 'answer', answer: 'closed', turnId: 'tt2' }, async () => ({}))
    const tabsNamed = `${(armSent[0].match(/Browser tabs open: (\d+)/) ?? [])[1] ?? 'none'}:${/Browser tabs open/.test(armSent[armSent.length - 1]) ? 'still' : 'gone'}`
    // a Builder pane is launched with bypass; a send with no classifier verdict there means the
    // pane left that mode, and the band says so
    $.session.send = async () => ({ isDelivered: false, reason: 'The server-side auto mode classifier gave no verdict for SendMessage' })
    await fire('turn.complete', { reason: 'answer', answer: 'done', turnId: 'tz' }, async () => ({}))
    const bypassHint = /shift\+tab/.test(await band())
    const bandRead = {
      noFlow: /→ implement ○ review( ○ arm)?$/.test(bandNoFlow) && !/\btdd\b/.test(bandNoFlow) && !/\bui\b/.test(bandNoFlow),
      // under the PR gate the review chip is the Builder's built-in check (next batch after 7.0.0); 8.0.0 dropped the tdd chip
      uxOff: /→ implement n\/a ui ○ review$/.test(bandUxOff) && !/\btdd\b/.test(bandUxOff),
      uxNa: /→ implement n\/a ui ○ review$/.test(bandUxNa) && !/\btdd\b/.test(bandUxNa),
      next: /→ implement ○ ui ○ review$/.test(bandNext) && !/\btdd\b/.test(bandNext) && !/…/.test(bandNext) && !/· ui/.test(bandNext),
      held: /… ui \(4 agents\)/.test(bandHeld) && !/✓ ui/.test(bandHeld) && !/→/.test(bandHeld),
      done: /✓ ui/.test(bandDone) && !/…/.test(bandDone) && /→ implement/.test(bandDone),
      afterAgent: /✓ ui/.test(bandAfterAgent) && !/…/.test(bandAfterAgent),
      tie: /… ui \(1 agent\)/.test(bandTie) && !/… implement/.test(bandTie),
    }
    // 5.0.9 — a turn that ends on an API error writes its first line on the record and shows a
    // desktop notification from the pane itself (one project, 2026-10-30: three panes lost auth
    // together, the bells rang into a dead dispatcher, the owner found out 36 h later)
    herdrCalls.length = 0
    await fire('turn.start', { text: '', turnId: 'td1' }, async () => ({}))
    // 9.0.13 — the event's `answer` never holds the error (0 of 88 field bells named it; live probe,
    // 2.1.346: ""), the session's last message does
    const cutSent = []; const keepCut = $.session.send; $.session.send = async m => { cutSent.push(String(m?.text ?? '')); return { isDelivered: true } }
    lastMessage = 'Your organization has disabled Claude subscription access for Claude Code · Use an API key instead'
    await fire('turn.complete', { reason: 'error', answer: 'Now replace that whole test', turnId: 'td1' }, async () => ({}))
    $.session.send = keepCut; lastMessage = ''
    const cutNamed = [...cutSent, String(rec()['AB-5']?.turn_end_pending?.text ?? '')].some(x => /reason=error\nStopped on: Your organization has disabled/.test(x))
    const deadErr = rec()['AB-5']?.last_turn_error
    const deadRecorded = deadErr?.reason === 'error' && /disabled Claude subscription/.test(String(deadErr?.text ?? ''))
    const deadNotified = herdrCalls.some(a => a[1] === 'notification' && a[2] === 'show' && /AB-5 was cut off \(error\)/.test(String(a[3])) && /disabled Claude subscription/.test(String(a[5])))
    await fire('turn.start', { text: '', turnId: 'td2' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'back', turnId: 'td2' }, async () => ({}))
    const deadCleared = rec()['AB-5']?.last_turn_error === null
    // 5.1.2 — the TURN-END carries the mod's own agent count beside the Builder's words: five
    // finished code-review seats (idle) are not a hold, the turn end is sent, and its text says
    // 0 running so the dispatcher can read "waiting on my agents" as a parked pane (nizzy
    // 2026-11-01: 374 min). A list the engine cannot give is said, never counted as 0.
    const sentTexts = []
    $.session.send = async ({ text }) => { sentTexts.push(text); return { isDelivered: true } }
    liveAgents = ['angleA', 'angleB', 'angleC', 'angleReuse', 'angleAltitude'].map((name, i) => ({ id: `s${i}`, name, status: 'idle', description: 'review angle' })).concat([{ id: 'done1', status: 'completed', description: 'intent review' }])
    // 6.1.1 — the last agent's result is queued before the Stop (measured 6 ms after it, 20 of 20
    // on two projects): a turn end with 0 running and an idle roster is held for the grace
    // (ASTRA_TURN_END_GRACE_MS=120 here, 5 s shipped) and dropped when a main turn starts inside it
    await fire('turn.start', { text: '', turnId: 'tp0' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'Waiting on the efficiency lens. Ending this turn.', turnId: 'tp0' }, async () => ({}))
    const parkedHeld = sentTexts.length === 0
    await fire('turn.start', { text: '', turnId: 'tp0b' }, async () => ({}))  // the queued result starts the next turn inside the grace
    await new Promise(r => setTimeout(r, 300))
    const parkedWakeDropped = parkedHeld && sentTexts.length === 0
    liveAgents = [{ id: 'eff', name: 'simplify-efficiency', status: 'running', description: 'efficiency lens' }]
    await fire('turn.complete', { reason: 'answer', answer: 'applying the findings', turnId: 'tp0b' }, async () => ({}))  // held: one still runs, no grace timer armed
    liveAgents = ['angleA', 'angleB', 'angleC', 'angleReuse', 'angleAltitude'].map((name, i) => ({ id: `s${i}`, name, status: 'idle', description: 'review angle' })).concat([{ id: 'done1', status: 'completed', description: 'intent review' }])
    await fire('turn.start', { text: '', turnId: 'tp1' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'The five angle sub-agents are still in-roster. I will end this turn and wait for its completion notification.', turnId: 'tp1' }, async () => ({}))
    const parkedNotYet = sentTexts.length === 0
    // 9.0.6 — nothing woke the pane and its words say it waits: it is steered once, no bell yet
    // (one downstream Builder, 2026-12-09: the bell rang, the dispatcher repeated "waiting", 7 h parked)
    const steers = []; const keepSubmit = $.prompt.submit; $.prompt.submit = async p => { steers.push(String(p?.text ?? '')) }
    await new Promise(r => setTimeout(r, 300))
    const parkSteered = parkedNotYet && sentTexts.length === 0 && steers.length === 1 && /every agent and background job this pane was waiting on has finished/.test(steers[0])
    // the steered turn parks again with the same words: now the bell goes, and no second steer
    await fire('turn.start', { text: steers[0] ?? '', turnId: 'tp1s' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'Still waiting for the completion notification.', turnId: 'tp1s' }, async () => ({}))
    await new Promise(r => setTimeout(r, 300))
    $.prompt.submit = keepSubmit
    const parkSteerOnce = parkSteered && steers.length === 1
    const parkedSent = parkSteerOnce && sentTexts.length === 1 && /TURN-END key=AB-5/.test(sentTexts[0]) && rec()['AB-5']?.waiting_on === null
    // "0 s" is the fixture's 120 ms grace rounded; the shipped line says 5 s
    const parkedLine = parkedSent && /\nAgents: 0 running, 5 idle, 1 ended — nothing of this pane's own is running, and nothing woke it in the 0 s after the turn end; an idle teammate never does/.test(sentTexts[0])
    $.agent.list = async () => { throw new Error('no agent api') }
    await fire('turn.start', { text: '', turnId: 'tp2' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'done', turnId: 'tp2' }, async () => ({}))
    const parkedUnavailable = sentTexts.length === 2 && /\nAgents: list unavailable\n/.test(sentTexts[1])
    $.agent.list = async () => liveAgents
    liveAgents = []
    // 6.1.24 — a backgrounded shell job holds the turn end as a live agent does; its
    // task-notification turn ends the hold, and a persistent Monitor is a watch, never a hold
    // (one downstream project, 2026-11-24: three Builders rang TURN-END "Agents: 0 running" while
    // their integration run was still out)
    liveAgents = []
    const recB = () => JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))['AB-5'] ?? {}
    await fire('turn.start', { text: '', turnId: 'bg0' }, async () => ({}))
    await fire('tool.call', { tool: 'Bash', command: 'go test -tags=integration ./...', run_in_background: true }, async () => ({ result: { stdout: '', stderr: '', interrupted: false, backgroundTaskId: 'bsh1' } }))
    await fire('tool.call', { tool: 'Monitor', description: 'tail the server log', persistent: true }, async () => ({ result: { taskId: 'mon1', timeoutMs: 0, persistent: true } }))
    await fire('turn.complete', { reason: 'answer', answer: 'waiting for the background run', turnId: 'bg1' }, async () => ({}))
    const bgHeldW = recB().waiting_on
    const bgHeld = bgHeldW?.n === 1 && bgHeldW?.what?.[0] === 'shell bsh1: go test -tags=integration ./... [running]'
    await fire('turn.start', { text: '<task-notification>\n<task-id>bsh1</task-id>\n<status>completed</status>\n</task-notification>', turnId: 'bg2' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'tests green, handing back', turnId: 'bg3' }, async () => ({}))
    const bgReleased = recB().waiting_on === null
    // a job that ends inside a running turn arrives as a queued_command attachment, not a turn start
    await new Promise(r => setTimeout(r, 300))  // let bg3's grace bell land first: it clears waiting_on
    await fire('turn.start', { text: 'run the slow suite', turnId: 'bg4' }, async () => ({}))
    await new Promise(r => setTimeout(r, 100))  // the turn start clears an old hold asynchronously; in a pane seconds pass here
    await fire('tool.call', { tool: 'Bash', command: 'go test -tags=integration ./internal/...', run_in_background: true }, async () => ({ result: { stdout: '', stderr: '', interrupted: false, backgroundTaskId: 'bsh2' } }))
    await fire('prompt.attachment', { type: 'queued_command', text: '<task-notification>\n<task-id>bsh2</task-id>\n<status>completed</status>\n</task-notification>', origin: 'engine' }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'suite green, handing back', turnId: 'bg5' }, async () => ({}))
    const bgMidTurn = recB().waiting_on === null
    // 7.0.7 — on a Team account the attachment is skipped and the same notice comes as a
    // prompt.submit with origin task-notification (canary 2026-11-30); it releases the hold too
    await new Promise(r => setTimeout(r, 300))
    await fire('turn.start', { text: 'run the parity suite', turnId: 'bg6' }, async () => ({}))
    await new Promise(r => setTimeout(r, 100))
    await fire('tool.call', { tool: 'Bash', command: 'pnpm -r test', run_in_background: true }, async () => ({ result: { stdout: '', stderr: '', interrupted: false, backgroundTaskId: 'bsh3' } }))
    await fire('prompt.submit', { text: '<task-notification>\n<task-id>bsh3</task-id>\n<status>completed</status>\n</task-notification>', origin: { kind: 'task-notification' } }, async () => ({}))
    await fire('turn.complete', { reason: 'answer', answer: 'parity green, handing back', turnId: 'bg7' }, async () => ({}))
    const bgSubmit = recB().waiting_on === null
    const bgShell = `${bgHeld}:${bgReleased}:${bgMidTurn}:${bgSubmit}`
    // 9.0.3 — a slash brief that arrives mid-turn goes back to its sender, unrecorded and not
    // handed to the turn; a steer mid-turn still reaches it (inception shaper-arch-1208)
    const busyBrief = await (async () => {
      await new Promise(r => setTimeout(r, 300))
      const out = []; const keepSend = $.session.send; $.session.send = async x => { out.push(String(x?.text ?? '')); return { isDelivered: true } }
      await fire('turn.start', { text: 'working', turnId: 'bb1' }, async () => ({}))
      const before = recB().last_brief_received_at
      let passed = false
      const r = await fire('session.receive', { text: '<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\n/astra-to-spec AB-5\nTDD: n/a — planted\n</cross-session-message>', origin: { kind: 'plugin' } }, async () => { passed = true; return {} })
      let steered = false
      await fire('session.receive', { text: '<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\nalso cover the empty case\n</cross-session-message>', origin: { kind: 'plugin' } }, async () => { steered = true; return {} })
      $.session.send = keepSend
      await fire('turn.complete', { reason: 'answer', answer: 'done', turnId: 'bb1' }, async () => ({}))
      return `${passed}:${Boolean(r?.consumed)}:${recB().last_brief_received_at === before}:${out.some(t => / BUSY key=AB-5 /.test(t))}:${steered}`
    })()
    // 9.0.12 — a steer to an idle pane becomes a plugin prompt: it names the session that sent it
    const steerSender = await (async () => {
      const subs = []; const keep = $.prompt.submit; $.prompt.submit = async x => { subs.push(String(x?.text ?? '')) }
      await fire('session.receive', { text: '<cross-session-message from="uds:/tmp/d.sock" from-name="disp-07">\ngate done\n</cross-session-message>', origin: { kind: 'plugin' } }, async () => ({}))
      $.prompt.submit = keep
      return `${subs.length}:${/^From the session disp-07 \(uds:\/tmp\/d\.sock\)[^\n]*:\ngate done/.test(subs[0] ?? '')}`
    })()
    console.log(JSON.stringify({ parkedHeld, parkedWakeDropped, parkedSent, parkedLine, parkedUnavailable, deadRecorded, deadNotified, deadCleared, cutNamed, quick, tddRemoved, registered, paneHeld, paneCleared, sendToFork, sendToForkById, sendToRole, bandRead, armOffSection, refusedListed, refusedOther, refusedWhy, compacted, commitNoTest, commitWithTest, wakeup, wakeupStop, armOpenNamed, bypassHint, sendToBareRef, sendToDoneRef, sendToDoneName, sendToDoneId, sendToUnknownRef, bandText, log , tabsNamed, subSend, bgShell, reviewInBuilder, gateSwitch, skillByTool, heldWake, busyBrief, steerSender}))
    return
  }
  await fire('session.start', {}, async () => ({}))
  await new Promise(r => setTimeout(r, 800))  // the newer-release lookup runs beside the start
  const latestChip = (await engine.read($, { id: 'astragentic-dispatch.banner', init: {} })).latest
  await fire('session.send', { to: 'builder-ab-1-32 [1c2d95]', text: '/astra-qa-verify AB-1', origin: { kind: 'model' } }, async () => ({ isDelivered: true }))
  const afterSend = await rows()
  const ack = `<cross-session-message from="uds:/tmp/x.sock" from-name="builder-ab-1-32">\n[astragentic-dispatch] RECEIVED key=AB-1 pane=p1\n</cross-session-message>`
  await fire('session.receive', { text: ack, origin: { kind: 'plugin' } }, async () => ({}))
  const afterAck = await rows()
  // retire the lane: the entry leaves the record, the next board refresh must forget the send
  await fire('session.send', { to: 'builder-ab-1-32', text: 'one more', origin: { kind: 'model' } }, async () => ({ isDelivered: true }))
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), '{}')
  await fire('prompt.submit', { text: 'hello', origin: { kind: 'composer' } }, async () => ({}))
  const afterRetire = await rows()
  // a retired pane wrote a stub entry (no pane_id) with a pending turn end: no bell, entry removed
  const bells = []; $.prompt.submit = async p => { bells.push(p.text.split('\n')[0]) }
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-2': { role: 'builder', turn_end_pending: { at: 1, reason: 'dead address', text: '[astragentic-dispatch] TURN-END key=AB-2 pane=p2 reason=answer\nWork is complete' } } }))
  await every()
  const stubBells = bells.length, stubLeft = Object.keys(JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))).length
  // 6.1.1 — a bell whose turn dies on an API error is not lost: it is held and rung at the next
  // clean turn end (12 of 937 and 12 of 1307 bell prompts on two projects died that way)
  bells.length = 0
  await fire('turn.start', { text: '[astragentic-dispatch] qa qa:AB-9 ended its turn (answer) — by the record\n\nIts last words:\nverdict filed', turnId: 'tb1' }, async () => ({}))
  await fire('turn.complete', { reason: 'error', answer: 'Your organization has disabled Claude subscription access for Claude Code', turnId: 'tb1' }, async () => ({}))
  const deadTurnBellHeld = bells.length === 0
  await fire('turn.start', { text: 'hello', turnId: 'tb2' }, async () => ({}))
  await fire('turn.complete', { reason: 'answer', answer: 'ok', turnId: 'tb2' }, async () => ({}))
  const deadTurnBellRerung = deadTurnBellHeld && bells.length === 1 && bells[0].includes('qa:AB-9 ended its turn')
  // a clean turn with no bell in it holds nothing back
  await fire('turn.start', { text: 'hello again', turnId: 'tb3' }, async () => ({}))
  await fire('turn.complete', { reason: 'answer', answer: 'ok', turnId: 'tb3' }, async () => ({}))
  const deadTurnNoDouble = bells.length === 1
  // a held turn end older than the ceiling rings once as held-stale, and the row reads stale
  bells.length = 0
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-3': { role: 'builder', pane_id: 'p3', tab_id: 't3', last_brief_received_at: Date.now() - 5 * 3600_000, waiting_on: { n: 8, at: Date.now() - 4 * 3600_000, what: ['code-review finder'] } } }))
  await every(); await every()
  const staleBells = bells.filter(b => b.includes('reason=held-stale')).length
  const staleRow = (await rows()).includes('— stale')
  // a bell for a lane another live session briefed is not this session's to ring (downstream
  // 2026-10-23: a held-stale rang in the BA pane); its own lane and a lane whose
  // dispatcher's socket is gone still ring here
  const otherSock = path.join(root, 'other.sock'); fs.writeFileSync(otherSock, ''); selfSock = path.join(root, 'self.sock')
  const held = d => ({ role: 'builder', pane_id: 'p3', tab_id: 't3', dispatcher: d, last_brief_received_at: Date.now() - 5 * 3600_000, waiting_on: { n: 1, at: Date.now() - 4 * 3600_000, what: ['x'] } })
  bells.length = 0
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-6': held(`uds:${otherSock}`), 'AB-7': held(`uds:${selfSock}`), 'AB-8': held(`uds:${root}/gone.sock`) }))
  await every()
  const ownerBells = ['AB-6', 'AB-7', 'AB-8'].map(k => bells.filter(b => b.includes(` ${k} has held`)).length).join('')
  // 6.1.20 — a Herdr gate lane is claimed by the session that creates its tab, so another root
  // session's poll leaves its record-path bell alone (one project 2026-11-22: a gate bell rang in a
  // day-old Thomas, 16 of 41 gate bells since 11-10); an unexpanded label claims nothing
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), '{}'); fs.writeFileSync(selfSock, '')
  await fire('tool.call', { tool: 'Bash', command: 'herdr tab create --workspace w1 --label "qa:AB-30" --cwd /p/.claude/worktrees/gate-AB-30 --no-focus' }, async () => ({}))
  await fire('tool.call', { tool: 'Bash', command: "herdr '--session' 'team' tab create --workspace w1 --label 'qa:AB-32' --no-focus" }, async () => ({}))
  await fire('tool.call', { tool: 'Bash', command: 'herdr --session team tab create --workspace w1 --label qa:AB-33 --no-focus' }, async () => ({}))
  await fire('tool.call', { tool: 'Bash', command: 'for t in AB-31; do herdr tab create --workspace w1 --label "ticket:$t" --no-focus; done' }, async () => ({}))
  // 7.0.9 — the REPL's $ quotes an interpolated key mid-word: `--label qa:'AB-34'` (nizzy 2026-12-01:
  // 5 of 5 gate tabs in this form unclaimed, all 5 bells rang in a dev session; 1 of 1 bare form rang in Thomas)
  await fire('tool.call', { tool: 'Bash', command: "herdr tab create --workspace w2 --label qa:'AB-34' --cwd '/p'/.claude/worktrees/gate-'AB-34' --no-focus" }, async () => ({}))
  await fire('tool.call', { tool: 'Bash', command: "herdr tab create --workspace w2 --label qa:'$t' --no-focus" }, async () => ({}))
  const recH = JSON.parse(fs.readFileSync(path.join(root, '.astraler/state/dispatch-record.json'), 'utf8'))
  const pend = { at: Date.now(), reason: 'QA pane', text: '[astragentic-dispatch] TURN-END key=qa:AB-30 pane=p30 reason=answer\nFAIL' }
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'qa:AB-30': { ...recH['qa:AB-30'], pane_id: 'p30', tab_id: 't30', last_brief_received_at: Date.now(), turn_end_pending: pend } }))
  const mySock = selfSock; selfSock = otherSock; bells.length = 0
  await every()
  const gateBellOther = bells.filter(b => b.includes('qa:AB-30 ended its turn')).length
  selfSock = mySock; bells.length = 0
  await every()
  const gateBellOwner = bells.filter(b => b.includes('qa:AB-30 ended its turn')).length
  const herdrClaim = [recH['qa:AB-30']?.dispatcher === `uds:${mySock}` && recH['qa:AB-30']?.role === 'qa', !('$t' in recH) && !('AB-31' in recH), gateBellOther, gateBellOwner, ['qa:AB-32', 'qa:AB-33', 'qa:AB-34'].every(k => recH[k]?.dispatcher === `uds:${mySock}`), !Object.keys(recH).some(k => k.includes('$'))].join(',')
  selfSock = undefined
  // a subagent's turn.start (Claude Code 2.1.299 fires it with agentId) must not hold bells
  bells.length = 0
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-4': { role: 'builder', pane_id: 'p4', tab_id: 't4', session_name: 'builder-ab-4', last_brief_received_at: Date.now() - 60_000 } }))
  await fire('turn.start', { text: '', turnId: 'sub-1', agentId: 'a-sub-1' }, async () => ({}))
  const end = `<cross-session-message from="uds:/tmp/y.sock" from-name="builder-ab-4">\n[astragentic-dispatch] TURN-END key=AB-4 pane=p4 reason=answer\nDone</cross-session-message>`
  await fire('session.receive', { text: end, origin: { kind: 'plugin' } }, async () => ({}))
  const subagentHeld = bells.length === 0
  // a bell held during the dispatcher's own turn is flushed at turn.complete, and the "held"
  // status line goes with it (measured on nizzy 2026-10-20: it outlived its flush by hours)
  bells.length = 0
  await fire('turn.start', { text: '', turnId: 'main-1' }, async () => ({}))
  await fire('session.receive', { text: end, origin: { kind: 'plugin' } }, async () => ({}))
  const heldShown = log.some(t => typeof t === 'string' && t.includes('held until this turn ends'))
  await fire('turn.complete', { reason: 'answer', answer: 'ok', turnId: 'main-1' }, async () => ({}))
  const heldCleared = heldShown && bells.length === 1 && log[log.length - 1] === undefined
  // a merge of a Builder whose pane recorded skills but not astra-review is refused before it runs;
  // the same merge with the full record goes through; an entry with an empty record is not judged
  const mergeOf = async (skills, extra = {}, cmd = 'git merge --no-ff builder/AB-6', others = {}) => {
    fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-6': { role: 'builder', pane_id: 'p6', tab_id: 't6', session_id: 's6', branch: 'builder/AB-6', skills_run: skills, ...extra }, ...others }))
    let nextRan = false
    const r = await fire('tool.call', { tool: 'Bash', command: cmd }, async () => { nextRan = true; return {} })
    const d = r?.deny ? String(r.deny) : ''
    return `${r?.deny ? 'deny' : 'pass'}:${nextRan ? 'ran' : 'held'}${d && /has no record of: [^.]*\btdd\b/.test(d) ? ':tdd' : ''}${/astra-ui \(a UI ticket/.test(d) ? ':ui' : ''}${/anti-slop \(none of x-anti-slop on the record/.test(d) ? ':slop' : ''}`
  }
  const full = { 'astra-implement-with-tdd': 1, 'astra-review': 1, 'code-review': 1, 'codex-arm': 1 }
  const mergeGap = await mergeOf({ ...full, 'astra-review': undefined })
  const mergeFull = await mergeOf(full)
  // 5.1.0 — a UI ticket (ux_owed on the record, from the brief's FLOW) owes astra-ui and one of the
  // project's anti-slop skills on the record; a record from before 5.1.0 (no ux_owed) is not judged
  const slopPlug = path.join(root, '.astraler/project/anti-slop-skills')
  fs.mkdirSync(path.dirname(slopPlug), { recursive: true }); fs.writeFileSync(slopPlug, '# house rules\nx-anti-slop\n')
  const stamped = { ux_owed: true, ui_standard: ['x-anti-slop'] }
  const mergeUiNeither = await mergeOf(full, stamped)
  const mergeUiNoSlop = await mergeOf({ ...full, 'astra-ui': 1 }, stamped)
  const mergeUiFull = await mergeOf({ ...full, 'astra-ui': 1, 'x-anti-slop': 1 }, stamped)
  const mergeUiNotOwed = await mergeOf(full, { ux_owed: false, ui_standard: null })
  // a lane dispatched under 5.0.9: ux_owed true, no stamp — judged by its own brief, not the plug
  const mergeUiPreStamp = await mergeOf(full, { ux_owed: true })
  const mergeUiQuick = await mergeOf({ 'astra-implement-with-tdd': 1, 'code-review': 1 }, { ...stamped, kind: 'quick' })
  fs.unlinkSync(slopPlug)
  const mergeUi = { mergeUiNeither, mergeUiNoSlop, mergeUiFull, mergeUiNotOwed, mergeUiPreStamp, mergeUiQuick }
  const mergeEmpty = await mergeOf({})
  // 8.0.0 — mandatory TDD RED-first and test-file merge checks removed: merges without tdd skill,
  // test file, or RED run pass when the required review checks are satisfied
  const gitq = (...a) => require('child_process').spawnSync('git', a, { cwd: root, encoding: 'utf8' })
  const baseSha = gitq('rev-parse', 'HEAD').stdout.trim()
  gitq('checkout', '-q', '-b', 'builder/AB-6')
  fs.writeFileSync(path.join(root, 'feat.js'), 'f'); fs.writeFileSync(path.join(root, 'feat.test.js'), 't')
  gitq('add', 'feat.js', 'feat.test.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'feat with test')
  gitq('checkout', '-q', '-')
  const mergeTddByBranch = await mergeOf({ ...full, 'astra-implement-with-tdd': undefined }, { start_sha: baseSha })
  gitq('branch', '-q', '-D', 'builder/AB-6'); gitq('checkout', '-q', '-b', 'builder/AB-6')
  fs.writeFileSync(path.join(root, 'feat.js'), 'f2'); gitq('add', 'feat.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'feat alone')
  gitq('checkout', '-q', '-')
  const mergeTddNoTest = await mergeOf({ ...full, 'astra-implement-with-tdd': undefined }, { start_sha: baseSha, last_brief_received_at: 10, first_content_commit_at: 20, red_run_at: null })
  // 7.0.0 — the PR gate: a lane briefed under 7.0.0 merges on the PR Reviewer's approve AT THE
  // BRANCH HEAD (no in-Builder review asked), a commit after the approve is refused, and QA the
  // brief declared must end a turn after the approve
  gitq('branch', '-q', '-D', 'builder/AB-6'); gitq('checkout', '-q', '-b', 'builder/AB-6')
  fs.writeFileSync(path.join(root, 'feat.js'), 'p1'); fs.writeFileSync(path.join(root, 'feat.test.js'), 'pt1')
  gitq('add', 'feat.js', 'feat.test.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'pr feat with test')
  gitq('checkout', '-q', '-')
  const prTip = gitq('rev-parse', 'builder/AB-6').stdout.trim()
  const prSkills = { 'astra-implement-with-tdd': 1, 'code-review': 1 }
  const prBase = { start_sha: baseSha, review_gate: 'pr' }
  const prNoVerdict = await mergeOf(prSkills, prBase)
  const prChanges = await mergeOf(prSkills, { ...prBase, review_verdict: 'changes', review_sha: prTip, review_at: 5 })
  const prApproved = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip, review_at: 5 })
  gitq('checkout', '-q', 'builder/AB-6'); fs.writeFileSync(path.join(root, 'feat.js'), 'p2'); gitq('add', 'feat.js')
  gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'a fix after the approve'); gitq('checkout', '-q', '-')
  const prPushedAfter = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip, review_at: 5 })
  const prTip2 = gitq('rev-parse', 'builder/AB-6').stdout.trim()
  const prQaBefore = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9, qa_required: 'walk', qa_verdict: 'PASS', qa_verdict_at: 7 })
  const prQaFail = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9, qa_required: 'walk', qa_verdict: 'FAIL', qa_verdict_at: 11 })
  const prQaAfter = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9, qa_required: 'walk', qa_verdict: 'PASS', qa_verdict_at: 11 })
  // 7.0.2 — a gate pane's verdict that reached only the QA entry's pending turn end (7.0.1 and earlier)
  const qaPend = (at, v) => ({ 'qa:AB-6': { role: 'qa', pane_id: 'q6', turn_end_pending: { at, reason: 'QA pane', text: `[astragentic-dispatch] TURN-END key=qa:AB-6 pane=q6 reason=answer\nQA walk complete.\n\n**Verdict: ${v}**` } } })
  const prQaPending = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9, qa_required: 'walk' }, undefined, qaPend(11, 'PASS'))
  const prQaPendingOld = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9, qa_required: 'walk' }, undefined, qaPend(7, 'PASS'))
  const prQaPendingFail = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9, qa_required: 'walk' }, undefined, qaPend(11, 'FAIL'))
  // the protocol's own evidence on top of an approve (a QA report) does not owe another round
  gitq('checkout', '-q', 'builder/AB-6'); fs.mkdirSync(path.join(root, '.scratch/qa'), { recursive: true }); fs.writeFileSync(path.join(root, '.scratch/qa/AB-6.md'), 'report')
  gitq('add', '-f', '.scratch/qa/AB-6.md'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'qa report'); gitq('checkout', '-q', '-')
  const prEvidenceAfter = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9 })
  // 7.0.2 — a clean merge of the base into the branch after the approve owes no new round, though
  // the base side carries code commits; a merge of a branch that is not on the base still does
  const baseName = gitq('rev-parse', '--abbrev-ref', 'HEAD').stdout.trim()
  const hadOrigin = gitq('rev-parse', '--verify', '-q', `refs/remotes/origin/${baseName}`).status === 0
  const originWas = hadOrigin ? gitq('rev-parse', `refs/remotes/origin/${baseName}`).stdout.trim() : ''
  fs.writeFileSync(path.join(root, 'base-moved.js'), 'b1'); gitq('add', 'base-moved.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'base moves on with code')
  gitq('update-ref', `refs/remotes/origin/${baseName}`, 'HEAD')
  gitq('checkout', '-q', '-b', 'side/AB-6x'); fs.writeFileSync(path.join(root, 'side.js'), 's1'); gitq('add', 'side.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'side work'); gitq('checkout', '-q', baseName)
  gitq('checkout', '-q', 'builder/AB-6'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'merge', '-q', '--no-edit', baseName); gitq('checkout', '-q', baseName)
  const prBaseMerge = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9 })
  gitq('checkout', '-q', 'builder/AB-6'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'merge', '-q', '--no-edit', 'side/AB-6x'); gitq('checkout', '-q', baseName)
  const prSideMerge = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9 })
  gitq('branch', '-q', '-D', 'side/AB-6x')
  if (hadOrigin) gitq('update-ref', `refs/remotes/origin/${baseName}`, originWas); else gitq('update-ref', '-d', `refs/remotes/origin/${baseName}`)
  // the commit merged is the one judged: a merge by the sha of a commit before the approve is
  // refused although the branch tip carries the approve plus evidence
  const prMergedOlder = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9 }, `git merge --no-ff ${prTip}`)
  // the Builder's own check stays owed under the PR gate: an approve without the built-in on the record is refused
  const prNoSelfCheck = await mergeOf({ 'astra-implement-with-tdd': 1 }, { ...prBase, review_verdict: 'approve', review_sha: prTip2, review_at: 9 })
  const prOldLane = await mergeOf(prSkills, { start_sha: baseSha })
  const prEmptyRecord = await mergeOf({}, prBase)
  const prGate = { prNoVerdict, prChanges, prApproved, prPushedAfter, prQaBefore, prQaFail, prQaAfter, prQaPending, prQaPendingOld, prQaPendingFail, prEvidenceAfter, prBaseMerge, prSideMerge, prMergedOlder, prNoSelfCheck, prOldLane, prEmptyRecord }
  // 8.0.0 — cross-vendor PR Reviewer GitHub fallback & cross-runtime QA lane file fallback:
  // when pr-reviewer ran on another runtime (Agy/Codex) without writing dispatch-record.json, the
  // merge gate queries GitHub submitted reviews via `gh` (`--json reviews`, `--state open`),
  // ignores discussion comments, resolves short SHAs via git, reconciles cached local approves
  // against newer GitHub `changes`, and reads `.astraler/state/lanes/qa-<key>.md` for QA fallback.
  const prGhFallback = await (async () => {
    const prCurTip = gitq('rev-parse', 'builder/AB-6').stdout.trim()
    const ghBin = path.join(root, 'ghbin')
    fs.mkdirSync(ghBin, { recursive: true })
    const ghStub = path.join(ghBin, 'gh')
    const ghData = path.join(root, 'gh-stub-out.json')
    const ghMode = path.join(root, 'gh-stub-mode')
    fs.writeFileSync(ghStub, `#!/bin/sh\nm="$(cat "${ghMode}" 2>/dev/null || echo view)"\nif [ "$m" = "fail" ]; then exit 1; fi\ncase " $* " in *"--json reviews "*) ;; *) exit 2 ;; esac\nif [ "$m" = "list" ]; then\n  if [ "$1" = "pr" ] && [ "$2" = "view" ]; then exit 1; fi\n  if [ "$1" = "pr" ] && [ "$2" = "list" ]; then\n    case " $* " in *" --state open "*) cat "${ghData}"; exit 0 ;; *) exit 3 ;; esac\n  fi\n  exit 1\nfi\ncat "${ghData}"\n`)
    fs.chmodSync(ghStub, 0o755)
    const savedPathGh = process.env.PATH
    process.env.PATH = `${ghBin}:${savedPathGh}`
    ghShows = null
    const setGh = (obj, m = 'view') => { fs.writeFileSync(ghMode, m); fs.writeFileSync(ghData, JSON.stringify(obj)) }
    const tOlder = '2026-12-06T02:50:00Z'
    const tApprove = '2026-12-06T03:00:00Z'
    const tChanges = '2026-12-06T03:10:00Z'
    const msBefore = Date.parse('2026-12-06T02:59:00Z')
    const msAfter = Date.parse('2026-12-06T03:05:00Z')
    // (a) latest review approve at tip → passes; QA timestamp must be after submittedAt
    setGh({ reviews: [{ body: `Looks solid.\n\nVerdict: approve\nReviewed: ${prCurTip}`, submittedAt: tApprove }] })
    const approveTip = await mergeOf(prSkills, prBase)
    const mismatches = []
    const checkReview = async (expected, ...args) => {
      const got = await mergeOf(...args)
      if (got !== expected) mismatches.push({expected, got, args})
    }
    await checkReview('pass:ran', prSkills)
    await checkReview('deny:held', full, { review_verdict: 'changes', review_at: msAfter })
    await checkReview('pass:ran', prSkills, {}, undefined, { 'review:AB-6': { role: 'pr-reviewer' } })
    await checkReview('deny:held', prSkills, { qa_required: 'walk', qa_verdict: 'PASS', qa_verdict_at: msBefore })
    await checkReview('deny:held', { 'astra-implement-with-tdd': 1 })
    await checkReview('pass:ran', { 'astra-implement-with-tdd': 1 }, { review_na: 'REVIEW: n/a — spec only' })
    const approveQaBefore = await mergeOf(prSkills, { ...prBase, qa_required: 'walk', qa_verdict: 'PASS', qa_verdict_at: msBefore })
    const approveQaAfter = await mergeOf(prSkills, { ...prBase, qa_required: 'walk', qa_verdict: 'PASS', qa_verdict_at: msAfter })
    // cross-runtime QA lane file fallback (`.astraler/state/lanes/qa-<key>.md`, case-insensitive)
    const lanesDir = path.join(root, '.astraler/state/lanes')
    fs.mkdirSync(lanesDir, { recursive: true })
    const qaFile = path.join(lanesDir, 'qa-ab-6.md')
    fs.writeFileSync(qaFile, 'QA walk complete.\n\n**Verdict: PASS**\n')
    fs.utimesSync(qaFile, msBefore / 1000, msBefore / 1000)
    const qaFileBefore = await mergeOf(prSkills, { ...prBase, qa_required: 'walk' })
    fs.utimesSync(qaFile, msAfter / 1000, msAfter / 1000)
    const qaFileAfter = await mergeOf(prSkills, { ...prBase, qa_required: 'walk' })
    fs.rmSync(lanesDir, { recursive: true, force: true })
    // short SHA in submitted review resolved uniquely via git
    setGh({ reviews: [{ body: `**Verdict: approve**\nReviewed: ${prCurTip.slice(0, 7)}`, submittedAt: tApprove }] })
    const approveShortReview = await mergeOf(prSkills, prBase)
    // discussion comment quoting `Verdict: approve` after a `changes` review is ignored
    setGh({
      reviews: [{ body: `Verdict: changes\nReviewed: ${prCurTip}`, submittedAt: tApprove }],
      comments: [{ body: `Quoting:\nVerdict: approve\nReviewed: ${prCurTip}`, createdAt: tChanges }],
    })
    const commentIgnored = await mergeOf(prSkills, prBase)
    // (b) older approve followed by newer changes → refused (even if listed newest-first)
    setGh({
      reviews: [
        { body: `Verdict: changes\nReviewed: ${prCurTip}`, submittedAt: tChanges },
        { body: `Verdict: approve\nReviewed: ${prCurTip}`, submittedAt: tApprove },
      ],
    })
    const approveThenChanges = await mergeOf(prSkills, prBase)
    await checkReview('deny:held', full)
    await checkReview('deny:held', prSkills, { review_na: 'REVIEW: n/a — spec only' })
    // cached local approve is overridden by a newer GitHub changes review, but not an older one
    const localApproveOverridden = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prCurTip, review_at: Date.parse(tApprove) })
    setGh({ reviews: [{ body: `Verdict: changes\nReviewed: ${prCurTip}`, submittedAt: tOlder }] })
    const localApproveNewer = await mergeOf(prSkills, { ...prBase, review_verdict: 'approve', review_sha: prCurTip, review_at: Date.parse(tApprove) })
    // (c) approve for older SHA != tip (code committed after prTip) → refused
    setGh({ reviews: [{ body: `Verdict: approve\nReviewed: ${prTip}`, submittedAt: tApprove }] })
    const approveOlderSha = await mergeOf(prSkills, prBase)
    await checkReview('deny:held', prSkills)
    // (d) gh non-zero exit → fail closed
    setGh({}, 'fail')
    const failClosed = await mergeOf(prSkills, prBase)
    const waiver = { review_na: 'REVIEW: n/a — docs only' }
    await checkReview('pass:ran', { 'astra-implement-with-tdd': 1 }, waiver)
    await checkReview('deny:held', full, waiver, undefined, { 'review:AB-6': { role: 'pr-reviewer' } })
    fs.mkdirSync(lanesDir, { recursive: true })
    const reviewLane = path.join(lanesDir, 'review-AB-6.md')
    fs.writeFileSync(reviewLane, 'role: pr-reviewer\nruntime: codex\n')
    await checkReview('deny:held', full, waiver)
    fs.unlinkSync(reviewLane)
    // (e) gh pr view fails, gh pr list --head <ref> --state open succeeds → passes
    setGh([{ reviews: [{ body: `Verdict: approve\nReviewed: ${prCurTip}`, submittedAt: tApprove }] }], 'list')
    const listFallback = await mergeOf(prSkills, prBase)
    ghShows = ''
    process.env.PATH = savedPathGh
    fs.rmSync(ghBin, { recursive: true, force: true })
    try { fs.unlinkSync(ghData); fs.unlinkSync(ghMode) } catch {}
    console.log('review routing mismatches:', JSON.stringify(mismatches))
    return { approveTip, approveQaBefore, approveQaAfter, qaFileBefore, qaFileAfter, approveShortReview, commentIgnored, approveThenChanges, localApproveOverridden, localApproveNewer, approveOlderSha, failClosed, listFallback }
  })()
  // 5.0.9 — the merged ticket is the merge's argument, not a word in its message (one project,
  // 2026-10-31: a merge by sha whose -m body routed a station finding to a live lane noted that
  // lane as "merged owing a QA walk"; the same set feeds the refusal, so a gapped live lane
  // cited in the message would refuse another lane's merge)
  gitq('branch', '-q', '-D', 'builder/AB-6'); gitq('checkout', '-q', '-b', 'builder/AB-6')
  fs.writeFileSync(path.join(root, 'feat.js'), 'f3'); fs.writeFileSync(path.join(root, 'feat.test.js'), 't3')
  gitq('add', 'feat.js', 'feat.test.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'feat with test')
  gitq('checkout', '-q', '-'); gitq('checkout', '-q', '-b', 'builder/AB-7', baseSha)
  fs.writeFileSync(path.join(root, 'live.js'), 'l'); gitq('add', 'live.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'live lane')
  gitq('checkout', '-q', '-')
  const ab6Sha = gitq('rev-parse', 'builder/AB-6').stdout.trim()
  const lane = (p, branch, skills) => ({ role: 'builder', pane_id: p, tab_id: `t${p}`, session_id: `s${p}`, branch, skills_run: skills, qa_required: 'walk', start_sha: baseSha, last_turn_end_at: 5 })
  const mergeBySha = async (ab7Skills) => {
    fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-6': lane('p6', 'builder/AB-6', full), 'AB-7': lane('p7', 'builder/AB-7', ab7Skills) }))
    let nextRan = false
    const r = await fire('tool.call', { tool: 'Bash', command: `git merge --no-ff ${ab6Sha} -m "merge: AB-6 — the thing; station reds routed to AB-7 and #12"` }, async () => { nextRan = true; return {} })
    const notes = (r?.context ?? []).map(String).join('\n')
    return `${r?.deny ? 'deny' : 'pass'}:${nextRan ? 'ran' : 'held'}:${/AB-6 merged owing a QA walk/.test(notes) ? 'AB-6' : '-'}:${/AB-7 merged/.test(notes) ? 'AB-7' : '-'}`
  }
  const mergeByShaLiveGapped = await mergeBySha({ ...full, 'astra-review': undefined })
  const mergeByShaLiveFull = await mergeBySha(full)
  // 9.0.10 — stacked lanes (one project 2026-12-10): lane AB-8 merged AB-6's branch first, so its
  // branch carries AB-6's tip; merging AB-6 by branch or by sha must judge AB-6, not AB-8's gaps
  gitq('checkout', '-q', '-b', 'builder/AB-8', baseSha)
  gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'merge', '-q', '--no-ff', '--no-edit', 'builder/AB-6')
  fs.writeFileSync(path.join(root, 'stack.js'), 's'); gitq('add', 'stack.js'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '-m', 'stacked lane')
  gitq('checkout', '-q', '-')
  const stacked = async (command) => {
    fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-6': lane('p6', 'builder/AB-6', full), 'AB-8': lane('p8', 'builder/AB-8', { ...full, 'astra-review': undefined }) }))
    let nextRan = false
    const r = await fire('tool.call', { tool: 'Bash', command }, async () => { nextRan = true; return {} })
    return `${r?.deny ? 'deny' : 'pass'}:${nextRan ? 'ran' : 'held'}`
  }
  const stackedMerge = [await stacked('git merge --no-ff builder/AB-6 -m x'), await stacked(`git merge --no-ff ${ab6Sha} -m x`), await stacked('git merge --no-ff builder/AB-8 -m x')].join(',')
  gitq('branch', '-q', '-D', 'builder/AB-8'); gitq('clean', '-fdq', '--', 'stack.js')
  // 9.0.11 — syncing the base is no lane's merge: a fresh gapped lane whose tip is origin's base,
  // stale (already in HEAD) or ahead of HEAD, and one with a commit on top of it; its own merge,
  // by name, is still refused
  const syncBase = await (async () => {
    const own = gitq('symbolic-ref', '--short', 'HEAD').stdout.trim()
    const commit = (m) => gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '--allow-empty', '-m', m)
    const at = gitq('rev-parse', 'HEAD').stdout.trim()
    gitq('config', 'remote.origin.url', root); gitq('config', 'remote.origin.fetch', '+refs/heads/*:refs/remotes/origin/*')
    gitq('config', `branch.${own}.remote`, 'origin'); gitq('config', `branch.${own}.merge`, `refs/heads/${own}`)
    gitq('update-ref', `refs/remotes/origin/${own}`, at)
    const sync = `git merge --ff-only origin/${own}`
    gitq('branch', 'builder/AB-8', at)
    const out = [await stacked(sync)]
    gitq('checkout', '-q', 'builder/AB-8'); commit('landed on origin')
    gitq('update-ref', `refs/remotes/origin/${own}`, 'HEAD'); gitq('checkout', '-q', own)
    out.push(await stacked(sync))
    gitq('checkout', '-q', 'builder/AB-8'); commit('lane work'); gitq('checkout', '-q', own)
    out.push(await stacked(sync), await stacked('git merge --no-ff builder/AB-8 -m x'))
    gitq('branch', '-q', '-D', 'builder/AB-8'); gitq('update-ref', '-d', `refs/remotes/origin/${own}`)
    gitq('config', '--remove-section', 'remote.origin'); gitq('config', '--remove-section', `branch.${own}`)
    return out.join(',')
  })()
  // 7.0.5 — a merge into a detached gate worktree is not a base merge: no "merged owing" note
  // (nizzy 11-26..28: 31 such notes, all false); `git merge-tree` is not a merge at all
  const elsewhere = await (async () => {
    const gw = path.join(require('os').tmpdir(), `astra-gw-${process.pid}`)
    gitq('worktree', 'add', '-q', '--detach', gw, baseSha)
    fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-6': lane('p6', 'builder/AB-6', full) }))
    const notesOf = async (command) => { const r = await fire('tool.call', { tool: 'Bash', command }, async () => ({})); return /AB-6 merged owing a QA walk/.test((r?.context ?? []).map(String).join('\n')) ? 'note' : 'quiet' }
    const out = [await notesOf(`cd ${gw} && git merge --no-ff ${ab6Sha} -m gate`), await notesOf(`git -C ${gw} merge --no-ff ${ab6Sha} -m gate`), await notesOf(`git merge-tree ${baseSha} ${ab6Sha}`), await notesOf(`git merge --no-ff ${ab6Sha} -m base`)].join(',')
    gitq('worktree', 'remove', '--force', gw)
    return out
  })()
  gitq('branch', '-q', '-D', 'builder/AB-6'); gitq('branch', '-q', '-D', 'builder/AB-7'); gitq('clean', '-fdq', '--', 'feat.js', 'feat.test.js', 'live.js')
  // 5.0.9 — a lane whose last turn was cut reads `cut`, red, with the error's first line; its bell
  // says the pane is open and to steer it, never to redispatch (9.0.13: 83 of 86 went on); a launch whose argv repeats the executable is refused
  fs.writeFileSync(path.join(root, '.astraler/state/dispatch-record.json'), JSON.stringify({ 'AB-9': { role: 'builder', pane_id: 'p9', tab_id: 't9', session_id: 's9', last_brief_received_at: 10, last_turn_end_at: 20, last_turn_reason: 'error', last_turn_error: { at: 20, reason: 'error', text: 'Your organization has disabled Claude subscription access' } } }))
  await fire('prompt.submit', { text: 'hello', origin: { kind: 'composer' } }, async () => ({}))
  const deadRow = await rows()
  bells.length = 0
  await fire('session.receive', { text: `<cross-session-message from="uds:/tmp/y.sock" from-name="builder-ab-9">\n[astragentic-dispatch] TURN-END key=AB-9 pane=p9 reason=error\nYour organization has disabled Claude subscription access</cross-session-message>`, origin: { kind: 'plugin' } }, async () => ({}))
  const deadBell = bells.length === 1 && /ended its turn \(error\)\. Its model call failed and the turn was cut; the pane is open/.test(bells[0]) && /Do not redispatch over it/.test(bells[0]) && !/DEAD/.test(bells[0])
  const launchOf = async (command) => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
  await launchOf('herdr tab create --label review:AB-99')
  await launchOf('herdr tab create --label review:AB-99')
  if (toasts.filter(t => t.includes('AB-99: PR gate off')).length !== 1) throw Error('expected one double review warning for AB-99')
  const launchDoubled = await launchOf('herdr agent start "builder-ab-9" --kind claude --pane p9 --timeout 60000 -- claude --dangerously-skip-permissions --agent builder --model m')
  const launchPlain = await launchOf('herdr agent start "builder-ab-9" --kind claude --pane p9 --timeout 60000 -- --dangerously-skip-permissions --agent builder --model m')
  // the dispatcher learns every off scope: it runs the marker check at merge
  const composed = await fire('prompt.compose', {}, async () => ({ sections: [] }))
  const armOffDispatcher = (composed?.sections ?? []).some(s => /ARM: off at ticket[\s\S]*arm\(ticket\)/.test(String(s.text)))
  // 7.0.0 — a table from before the rename (`| slice | no |`) turns the INTEGRATION arm off
  const armOffIntegration = (composed?.sections ?? []).some(s => /ARM: off at ticket, integration[\s\S]*arm\(integration\)/.test(String(s.text)) && !/arm\(slice\)/.test(String(s.text)))
  // 6.1.13 — the write-back is owed once the work is on origin's base, not at the local merge
  // (nizzy 2026-11-13: 65 notes and 2 briefs refused while merges waited on their gate, the merge
  // undone twice to get a brief out). A merged, unstamped ticket: local only, the prompt carries
  // no note and a brief goes; on origin, both refuse. 7.0.5: the merge's own result no longer names
  // the ticket it just brought in (nizzy 11-26..28: 131 such notes on 77 tickets, all 77 stamped
  // afterwards; the push guard and the brief check hold it), and a ticket merged earlier still is.
  const owedWhen = await (async () => {
    const recFile = path.join(root, '.astraler/state/dispatch-record.json'); const keep = fs.readFileSync(recFile, 'utf8')
    const cur = gitq('rev-parse', '--abbrev-ref', 'HEAD').stdout.trim(); const start = gitq('rev-parse', 'HEAD').stdout.trim()
    gitq('update-ref', `refs/remotes/origin/${cur}`, start); gitq('symbolic-ref', 'refs/remotes/origin/HEAD', `refs/remotes/origin/${cur}`)
    gitq('checkout', '-q', '-b', 'builder/AB-30'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '--allow-empty', '-m', 'feat: AB-30')
    gitq('checkout', '-q', cur); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'merge', '-q', '--no-ff', 'builder/AB-30', '-m', 'merge AB-30')
    fs.writeFileSync(recFile, JSON.stringify({ 'AB-30': { role: 'builder', branch: 'builder/AB-30', start_sha: start, last_brief_received_at: 1, last_turn_end_at: 2 } }))
    const noteOf = async () => { const r = await fire('prompt.submit', { text: 'hello', origin: { kind: 'composer' } }, async ev => ev); return /AB-30 reached the base/.test(JSON.stringify(r?.context ?? [])) }
    const briefOf = async () => { const r = await fire('session.send', { to: 'builder-ab-31', text: '/astra-implement-with-tdd AB-31\nQA: none — no surface', origin: { kind: 'model' } }, async () => ({ isDelivered: true })); return /AB-30 reached the base/.test(String(r?.reason ?? '')) }
    const mergeNote = await fire('tool.call', { tool: 'Bash', command: 'git merge --no-ff builder/AB-30 -m x' }, async () => ({}))
    // a later merge of another branch still names AB-30, merged before it and still unstamped
    gitq('checkout', '-q', '-b', 'side/AB-30y'); gitq('-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '--allow-empty', '-m', 'side'); gitq('checkout', '-q', cur)
    const laterNote = await fire('tool.call', { tool: 'Bash', command: 'git merge --no-ff side/AB-30y -m y' }, async () => ({}))
    gitq('branch', '-q', '-D', 'side/AB-30y')
    const out = { localNote: await noteOf(), localBriefRefused: await briefOf(), mergeResult: /AB-30 reached the base/.test(JSON.stringify(mergeNote?.context ?? [])), laterMerge: /AB-30 reached the base[\s\S]*Gate the merge first/.test(JSON.stringify(laterNote?.context ?? [])) }
    gitq('update-ref', `refs/remotes/origin/${cur}`, 'HEAD')
    Object.assign(out, { pushedNote: await noteOf(), pushedBriefRefused: await briefOf() })
    gitq('reset', '-q', '--hard', start); gitq('branch', '-q', '-D', 'builder/AB-30'); gitq('update-ref', '-d', `refs/remotes/origin/${cur}`); gitq('symbolic-ref', '-d', 'refs/remotes/origin/HEAD')
    fs.writeFileSync(recFile, keep)
    return out
  })()
  // 4.1.0 — four gates a 30-day field audit saw fire 0 times, each driven here with its defect planted
  const sendBrief = async text => { const r = await fire('session.send', { to: 'builder-ab-9', text, origin: { kind: 'model' } }, async () => ({ isDelivered: true })); return r?.isDelivered === false ? `refused:${String(r.reason ?? '').slice(0, 140)}` : 'sent' }
  const recPath = path.join(root, '.astraler/state/dispatch-record.json')
  const orchPath = path.join(root, '.agents/orchestrator.md')
  const orchText = fs.readFileSync(orchPath, 'utf8')
  // (1) a brief with no QA line
  const briefNoQa = await sendBrief('/astra-implement-with-tdd AB-9\nWorktree: x · Branch: y · Base: main')
  // (1a) 8.1.0 — QA plan is optional: `QA: walk` without `QA plan:` goes; a nonexistent `QA plan:`
  // path is still refused to catch typos; an existing `QA plan:` path goes
  const briefWalkNoPlan = await sendBrief('/astra-implement-with-tdd AB-9\nQA: walk — checkout flow')
  const briefWalkBadPlan = await sendBrief('/astra-implement-with-tdd AB-9\nQA: walk — checkout flow\nQA plan: docs/qa/nonexistent.md')
  fs.mkdirSync(path.join(root, 'docs/qa'), { recursive: true })
  fs.writeFileSync(path.join(root, 'docs/qa/plan-ab-9.md'), '# QA plan\n')
  const briefWalkGoodPlan = await sendBrief('/astra-implement-with-tdd AB-9\nQA: walk — checkout flow\nQA plan: docs/qa/plan-ab-9.md')
  fs.unlinkSync(path.join(root, 'docs/qa/plan-ab-9.md'))
  const briefQaPlan = { briefWalkNoPlan, briefWalkBadPlan, briefWalkGoodPlan }
  // (1b) 5.0.0 — a UI brief (FLOW names astra-ui) without the ticket's three sections is not sent;
  // with them it goes; a brief whose FLOW has no astra-ui is not asked for them
  const briefUiNoSections = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)\n## Glance\n- **Orders:** the seller must see the overdue row first.\nAcceptance criteria: …')
  // 9.0.0 — FLOW names astra-ui and the brief also says UX: n/a: the n/a won and the ui pass was
  // exempted in silence (one downstream ticket, 2026-12-07; 1 of 266 FLOW-ui briefs). Refused, not resolved.
  const briefUiUxNa = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nUX: n/a — no new screen\nFLOW: 1 Skill(skill: "astra-ui") → 2 Skill(astra-review)\n## Glance\n- **Orders:** x\n## States\n- empty: y\n## Criteria\n1. z')
  const uiTail = '\n## Glance\n- **Orders:** the seller must see the overdue row first.\n## States\n- empty: a line saying no orders\n## Criteria\n1. **Overdue first** (FR-1)'
  // (1d) 5.1.0 — a UI brief goes only to a project that declared its design standard: a committed
  // design spine and an anti-slop skill that resolves, named on the FLOW line before astra-ui
  const spinePlug = path.join(root, '.astraler/project/design-spine')
  fs.mkdirSync(path.dirname(spinePlug), { recursive: true })
  const briefUiNoSpine = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)' + uiTail)
  fs.mkdirSync(path.join(root, 'docs'), { recursive: true }); fs.writeFileSync(path.join(root, 'docs/DESIGN.md'), '# DESIGN\n'); fs.writeFileSync(spinePlug, 'docs/DESIGN.md\n')
  const briefUiSpineUncommitted = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)' + uiTail)
  require('child_process').execSync('git add docs/DESIGN.md && git -c user.name=t -c user.email=t@t commit -q -m design', { cwd: root })
  const briefUiNoSlopPlug = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)' + uiTail)
  fs.writeFileSync(slopPlug, 'x-anti-slop\n')
  const briefUiSlopUnresolved = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)' + uiTail)
  fs.mkdirSync(path.join(root, '.claude/skills/x-anti-slop'), { recursive: true }); fs.writeFileSync(path.join(root, '.claude/skills/x-anti-slop/SKILL.md'), '---\nname: x-anti-slop\n---\n')
  const briefUiSlopNotInFlow = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-ui) [UI ticket] → 2 Skill(astra-review)' + uiTail)
  const briefUiSections = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(x-anti-slop) [before UI code] → 2 Skill(astra-ui) [UI ticket] → 3 Skill(astra-review)' + uiTail)
  const uiStampWritten = (JSON.parse(fs.readFileSync(recPath, 'utf8'))['AB-9']?.ui_standard ?? ['none']).join('+')
  // the first adopter's path: the skill lives only under ~/.claude/skills, as a symlink into another repo
  fs.mkdirSync(path.join(root, 'fakehome/.claude/skills'), { recursive: true }); fs.mkdirSync(path.join(root, 'elsewhere/y-anti-slop'), { recursive: true })
  fs.writeFileSync(path.join(root, 'elsewhere/y-anti-slop/SKILL.md'), '---\nname: y-anti-slop\n---\n'); fs.symlinkSync(path.join(root, 'elsewhere/y-anti-slop'), path.join(root, 'fakehome/.claude/skills/y-anti-slop'))
  fs.writeFileSync(slopPlug, 'y-anti-slop\n'); homeDir = path.join(root, 'fakehome')
  const briefUiHomeSymlink = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(y-anti-slop) [before UI code] → 2 Skill(astra-ui) [UI ticket] → 3 Skill(astra-review)' + uiTail)
  homeDir = undefined; fs.writeFileSync(slopPlug, 'x-anti-slop\n')
  const briefUiStd = { briefUiNoSpine, briefUiSpineUncommitted, briefUiNoSlopPlug, briefUiSlopUnresolved, briefUiSlopNotInFlow, uiStampWritten, briefUiHomeSymlink }
  const briefNoUi = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface\nFLOW: 1 Skill(astra-review)')
  // (1c) 5.0.9 — a Shaper brief declares the journeys astra-ux captured (or UX: n/a); the PRD
  // must exist and carry a heading for every id cited (nizzy 2026-10-30: Shaper sent with no PRD)
  const shaperNoUx = await sendBrief('/astra-grill-with-docs\nEffort: the map screen')
  const shaperUxNa = await sendBrief('/astra-grill-with-docs\nUX: n/a — a cron job, no surface')
  const shaperNoPrd = await sendBrief('/astra-grill-with-docs\nUX: docs/prd.md — UJ-1')
  fs.mkdirSync(path.join(root, 'docs'), { recursive: true })
  fs.writeFileSync(path.join(root, 'docs/prd.md'), '# PRD — x\n\n### UJ-1 · Seller uploads a design\n\n- must see: the country first\n')
  // on the dispatcher's disk and not in HEAD: the Shaper's worktree is cut from the base and will not see it
  const shaperUncommitted = await sendBrief('/astra-grill-with-docs\nUX: docs/prd.md — UJ-1')
  require('child_process').execSync('git add docs/prd.md && git -c user.name=t -c user.email=t@t commit -q -m prd', { cwd: root })
  const shaperUxMissingId = await sendBrief('/astra-grill-with-docs\nUX: docs/prd.md — UJ-1, UJ-2')
  const shaperUx = await sendBrief('/astra-grill-with-docs\nUX: docs/prd.md — UJ-1')
  const shaper = { shaperNoUx, shaperUxNa, shaperNoPrd, shaperUncommitted, shaperUxMissingId, shaperUx }
  // (2) an upgrade that stopped part-way
  fs.writeFileSync(path.join(root, '.astraler/state/apply-incomplete'), '0.0.2')
  const briefUpgrade = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface')
  fs.unlinkSync(path.join(root, '.astraler/state/apply-incomplete'))
  // (3) an orchestrator whose Active assignments table has no Advisor column
  fs.writeFileSync(orchPath, orchText.replace('| Role | Runtime | Model | Effort | Advisor |', '| Role | Runtime | Model | Effort |').replace('|---|---|---|---|---|', '|---|---|---|---|').replace('| builder | claude | m | medium | opus |', '| builder | claude | m | medium |'))
  const briefAdvisor = await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface')
  fs.writeFileSync(orchPath, orchText)
  // (4) closing the pane of a Builder that is mid-turn
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-9': { role: 'builder', pane_id: 'p9', tab_id: 't9', session_id: 's9', last_brief_received_at: Date.now() } }))
  let closeRan = false
  const closeR = await fire('tool.call', { tool: 'Bash', command: 'herdr pane close p9' }, async () => { closeRan = true; return {} })
  const closeRefusal = `${closeR?.deny ? 'deny' : 'pass'}:${closeRan ? 'ran' : 'held'}`
  // (4b) 8.1.0 — self-close guard for Herdr tab/pane: closing this session's own tab/pane is
  // refused even in a chained command, while closing a worker's pane is allowed
  selfTab = 'tab_SELF'; selfPane = 'pane_SELF'
  const selfCloseHerdrTab = await (async () => {
    let ran = false
    const r = await fire('tool.call', { tool: 'Bash', command: 'herdr tab close tab_SELF' }, async () => { ran = true; return {} })
    return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}:${/HERDR_TAB_ID/.test(String(r?.deny ?? '')) ? 'self' : '-'}`
  })()
  const selfCloseHerdrPane = await (async () => {
    let ran = false
    const r = await fire('tool.call', { tool: 'Bash', command: 'git push origin main && herdr pane close pane_SELF' }, async () => { ran = true; return {} })
    return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}:${/HERDR_PANE_ID/.test(String(r?.deny ?? '')) ? 'self' : '-'}`
  })()
  const selfCloseHerdrOther = await (async () => {
    let ran = false
    const r = await fire('tool.call', { tool: 'Bash', command: 'herdr pane close pane_WORKER' }, async () => { ran = true; return {} })
    return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}`
  })()
  selfTab = undefined; selfPane = undefined
  // 9.0.5 — keys into a recorded QA pane are refused (they answer its Held-message dialog); a Builder pane's are not
  fs.writeFileSync(recPath, JSON.stringify({ 'qa:AB-8': { role: 'qa', pane_id: 'w3:p1Y', tab_id: 'w3:t8', session_id: 'sq8' }, 'AB-8': { role: 'builder', pane_id: 'w3:p2Z', tab_id: 'w3:t9', session_id: 'sb8' } }))
  const keyTry = async (c) => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command: c }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
  const qaKeys = [await keyTry('herdr pane send-keys w3:p1Y Down Enter'), await keyTry('sleep 1 && herdr pane send-keys "w3:p1Y" Enter'), await keyTry('herdr pane send-keys w3:p2Z Enter')].join(',')
  const selfCloseHerdr = { selfCloseHerdrTab, selfCloseHerdrPane, selfCloseHerdrOther, qaKeys }
  const roleAtDispatch = (() => { fs.writeFileSync(recPath, '{}'); return null })()
  // a delivered Builder brief writes the role on the record at dispatch
  await sendBrief('/astra-implement-with-tdd AB-9\nQA: none — no surface')
  const roleWritten = JSON.parse(fs.readFileSync(recPath, 'utf8'))['AB-9']?.role === 'builder'
  // 4.1.0 — builder-target is read by the mod: two live Builders against a row of 2 refuse a third brief
  fs.writeFileSync(orchPath, orchText.replace(/\| builder-target \| `\d+` \|/, '| builder-target | `2` |'))
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-10': { role: 'builder', pane_id: 'p10' }, 'AB-11': { role: 'builder', pane_id: 'p11' } }))
  const briefOverTarget = await sendBrief('/astra-implement-with-tdd AB-12\nQA: none — no surface')
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-10': { role: 'builder', pane_id: 'p10', worktree_removed_at: 1 }, 'AB-11': { role: 'builder', pane_id: 'p11' } }))
  const briefUnderTarget = await sendBrief('/astra-implement-with-tdd AB-12\nQA: none — no surface')
  // 9.1.16 — a lane whose pane is closed is not a working Builder: by the record's tab_closed_at, or by
  // Orca's connected: false when another session closed it. One that died mid-turn still counts.
  const closedPane = async lane => { fs.writeFileSync(recPath, JSON.stringify({ 'AB-10': { role: 'builder', pane_id: 'p10', ...lane }, 'AB-11': { role: 'builder', pane_id: 'p11' } })); return String(await sendBrief('/astra-implement-with-tdd AB-12\nQA: none — no surface')).split(':')[0] }
  const dead = { host: 'orca', terminal: 'term_dead', last_message_received_at: 5 }
  const targetClosed = [await closedPane({ tab_closed_at: 9 }), await closedPane({ ...dead, last_turn_end_at: 6 }), await closedPane({ ...dead, last_turn_end_at: 4 }), await closedPane({ ...dead, terminal: 'term_x', last_turn_end_at: 6 })].join(',')
  console.log(JSON.stringify({ targetClosed }))
  // the destination registered itself first (the protocol): its own entry is not a competing lane
  fs.writeFileSync(orchPath, orchText.replace(/\| builder-target \| `\d+` \|/, '| builder-target | `1` |'))
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-13': { role: 'builder', pane_id: 'p13' } }))
  const briefToRegistered = await sendBrief('/astra-implement-with-tdd AB-13\nQA: none — no surface')
  fs.writeFileSync(orchPath, orchText); fs.writeFileSync(recPath, '{}')
  // 4.6.0 — the ticket's kind is the tracker's label, read at the send and written on the record
  // before the brief goes. The project's plug enforces (no label → not sent); the package reader
  // (a jira declaration, twg) only informs (sent, kind null when it cannot answer).
  fs.mkdirSync(path.join(root, '.astraler/project'), { recursive: true })
  const labelsPlug = path.join(root, '.astraler/project/tracker-labels.sh')
  const kindOf = key => JSON.parse(fs.readFileSync(recPath, 'utf8'))[key]?.kind ?? null
  const plugSays = t => { fs.writeFileSync(labelsPlug, `#!/bin/sh\necho "${t}"\n`); fs.chmodSync(labelsPlug, 0o755) }
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-14': { role: 'builder', pane_id: 'p14' } }))
  plugSays('bug QUICK')
  const briefQuick = await sendBrief('/astra-implement-with-tdd AB-14\nQA: none — no surface')
  const kindQuick = kindOf('AB-14')
  plugSays('bug')
  const briefUnlabelled = await sendBrief('/astra-implement-with-tdd AB-14\nQA: none — no surface')
  const kindAfterUnlabelled = kindOf('AB-14')
  plugSays('full')
  const briefFull = await sendBrief('/astra-implement-with-tdd AB-14\nQA: none — no surface')
  const kindFull = kindOf('AB-14')
  fs.unlinkSync(labelsPlug)
  // the package reader: `.astraler/project/tracker` says jira, scripts/tracker.sh is the payload's,
  // and twg on PATH is a stub that fails — informs only: the brief goes, the kind is null
  fs.mkdirSync(path.join(root, 'scripts'), { recursive: true }); fs.mkdirSync(path.join(root, 'bin'), { recursive: true })
  fs.copyFileSync(path.join(process.env.SELFTEST_SCRIPTS, 'tracker.sh'), path.join(root, 'scripts/tracker.sh'))
  fs.writeFileSync(path.join(root, 'bin/twg'), '#!/bin/sh\nexit 7\n'); fs.chmodSync(path.join(root, 'bin/twg'), 0o755)
  fs.writeFileSync(path.join(root, '.astraler/project/tracker'), 'jira AB\n')
  const savedPath = process.env.PATH; process.env.PATH = `${path.join(root, 'bin')}:${savedPath}`
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-14': { role: 'builder', pane_id: 'p14', kind: 'quick' } }))
  const briefJira = await sendBrief('/astra-implement-with-tdd AB-14\nQA: none — no surface')
  const kindJira = kindOf('AB-14')
  process.env.PATH = savedPath; fs.unlinkSync(path.join(root, '.astraler/project/tracker'))
  // the merge gate: a quick record with the built-in review alone passes, without it is refused,
  // and the same record with no kind is refused; the merge of a quick lane carries the no-marker note
  const mergeQuick = await mergeOf({ 'astra-implement-with-tdd': 1, 'code-review': 1 }, { kind: 'quick' })
  const mergeQuickNoReview = await mergeOf({ 'astra-implement-with-tdd': 1 }, { kind: 'quick' })
  const mergeUnkinded = await mergeOf({ 'astra-implement-with-tdd': 1, 'code-review': 1 })
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-6': { role: 'builder', pane_id: 'p6', tab_id: 't6', session_id: 's6', branch: 'builder/AB-6', skills_run: { 'astra-implement-with-tdd': 1, 'code-review': 1 }, kind: 'quick' } }))
  const mergeQuickRan = await fire('tool.call', { tool: 'Bash', command: 'git merge --no-ff builder/AB-6' }, async () => ({}))
  const mergeQuickNote = (mergeQuickRan?.context ?? []).some(t => /AB-6 is a quick ticket/.test(String(t)))
  // the dispatcher's prompt lists the live quick lanes; the band is a header row plus one row per lane
  fs.writeFileSync(recPath, JSON.stringify({ 'AB-15': { role: 'builder', pane_id: 'p15', kind: 'quick' } }))
  const composedQuick = await fire('prompt.compose', {}, async () => ({ sections: [] }))
  const quickLanes = (composedQuick?.sections ?? []).some(s => /QUICK LANES: AB-15/.test(String(s.text)))
  await fire('prompt.submit', { text: 'hello', origin: { kind: 'composer' } }, async () => ({}))
  const bandDisp = await band()
  const bandRows = /\d+ lanes?/.test(bandDisp) && /AB-15\s+builder\s+registered/.test(bandDisp) && /↑0\.0\.2/.test(bandDisp) && !/available/.test(bandDisp)
  fs.writeFileSync(recPath, '{}')
  const kind = { briefQuick, kindQuick, briefUnlabelled: briefUnlabelled.slice(0, 7), kindAfterUnlabelled, briefFull, kindFull, briefJira, kindJira, mergeQuick, mergeQuickNoReview, mergeUnkinded, mergeQuickNote, quickLanes, bandRows }
  // 6.1.0 — a Herdr dispatcher may not reach into Orca; a doc or path named orca is not a command
  const orcaInHerdr = await (async () => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command: 'orca terminal create --worktree active --command claude' }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` })()
  const orcaDocInHerdr = await (async () => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command: 'sed -n 1,5p docs/codex/ORCA-DESIGN.md; echo orca' }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` })()
  // 6.1.6 — a harness role is never an in-process agent: refused at the spawn, a report-only fork passes
  const agentOf = async (input) => { let ran = false; const r = await fire('tool.call', { tool: 'Agent', input }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
  const agentBuilder = await agentOf({ subagent_type: 'builder', prompt: 'build TRA-1', description: 'b' })
  const agentPlugin = await agentOf({ subagent_type: 'astragentic:shaper', prompt: 'x', description: 'b' })
  const agentExplore = await agentOf({ subagent_type: 'Explore', prompt: 'x', description: 'b' })
  const agentDev = await agentOf({ subagent_type: 'dev', prompt: 'why does X fail', description: 'b' })
  const agentPr = await agentOf({ subagent_type: 'pr-reviewer', prompt: 'review PR 12', description: 'b' })
  // 7.0.3 — a deploy command (the project's plug) is refused while the base has a merge after the
  // last arm(integration) round; no plug, or a round after the last merge, lets it run
  const deployOf = async (command) => { let ran = false; const r = await fire('tool.call', { tool: 'Bash', command }, async () => { ran = true; return {} }); return `${r?.deny ? 'deny' : 'pass'}:${ran ? 'ran' : 'held'}` }
  const gd = (...a) => require('child_process').spawnSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@t', ...a], { cwd: root, encoding: 'utf8' })
  const deployCmd = "ssh box 'cd /srv/app && git pull --ff-only && docker compose up -d'"
  const deployNoPlug = await deployOf(deployCmd)
  const deployPlug = path.join(root, '.astraler/project/deploy-command-pattern')
  fs.writeFileSync(deployPlug, '# prod box\nssh\\b.*\\bgit pull\\b\n')
  const here0 = gd('rev-parse', '--abbrev-ref', 'HEAD').stdout.trim()
  gd('checkout', '-q', '-b', 'deploy-side'); gd('commit', '-q', '--allow-empty', '-m', 'side'); gd('checkout', '-q', here0)
  gd('merge', '-q', '--no-ff', '-m', 'Merge deploy-side one', 'deploy-side')
  const deployNoRound = await deployOf(deployCmd)
  gd('commit', '-q', '--allow-empty', '-m', 'arm(integration): x..y — PASS')
  const deployAfterRound = await deployOf(deployCmd)
  const deployOther = await deployOf('ssh box uptime')
  gd('checkout', '-q', 'deploy-side'); gd('commit', '-q', '--allow-empty', '-m', 'side two'); gd('checkout', '-q', here0)
  gd('merge', '-q', '--no-ff', '-m', 'Merge deploy-side two', 'deploy-side')
  const r2d = await fire('tool.call', { tool: 'Bash', command: deployCmd }, async () => ({}))
  const deployNewMerge = r2d?.deny && /1 merge\(s\) since the last integration round/.test(String(r2d.deny)) && /Merge deploy-side two/.test(String(r2d.deny)) ? 'deny:named' : 'wrong'
  fs.unlinkSync(deployPlug); gd('branch', '-q', '-D', 'deploy-side')
  const deployGate = [deployNoPlug, deployNoRound, deployAfterRound, deployOther, deployNewMerge].join(',')
  console.log(JSON.stringify({ deployGate, owedWhen, agentBuilder, agentPlugin, agentExplore, agentDev, agentPr, orcaInHerdr, orcaDocInHerdr, deadRow, deadBell, launchDoubled, launchPlain, kind, shaper, afterSend, afterAck, afterRetire, stubBells, stubLeft, deadTurnBellHeld, deadTurnBellRerung, deadTurnNoDouble, staleBells, staleRow, ownerBells, herdrClaim, subagentHeld, heldCleared, latestChip, mergeGap, mergeFull, mergeUi, mergeEmpty, mergeTddByBranch, mergeTddNoTest, prGate, prGhFallback, armOffDispatcher, armOffIntegration, mergeByShaLiveGapped, mergeByShaLiveFull, stackedMerge, syncBase, elsewhere, briefNoQa, briefQaPlan, briefUiNoSections, briefUiUxNa, briefUiStd, briefUiSections, briefNoUi, briefUpgrade, briefAdvisor, closeRefusal, selfCloseHerdr, roleWritten, briefOverTarget, briefUnderTarget, briefToRegistered, log }))
})().catch(e => { console.error(e); process.exit(2) })
DRVEOS
  mod_drive() {  # $1 mod dir → prints {afterSend, afterAck, afterRetire}
    rm -rf "$TMP/mod-drive-repo"; mkdir -p "$TMP/mod-drive-repo/.astraler/state"
    ( cd "$TMP/mod-drive-repo" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init && git tag v0.0.2 )
    echo 0.0.1 > "$TMP/mod-drive-repo/.astraler/state/applied-version"
    mkdir -p "$TMP/mod-drive-repo/.agents"
    printf '| workspace-label | `x` |\n| builder-target | `4` |\n\n## Active assignments\n\n| Role | Runtime | Model | Effort | Advisor |\n|---|---|---|---|---|\n| builder | claude | m | medium | opus |\n\n## Cross-vendor arm\n\n| Scope | Enabled |\n|---|---|\n| ticket | no |\n| spec | yes |\n| slice | no |\n' > "$TMP/mod-drive-repo/.agents/orchestrator.md"
    echo '{"AB-1":{"role":"builder","pane_id":"p1","tab_id":"t1","session_name":"builder-ab-1-32","registered_at":1,"branch":"feat/ab-1","start_sha":"abc"}}' > "$TMP/mod-drive-repo/.astraler/state/dispatch-record.json"
    SELFTEST_SCRIPTS="$S" node "$TMP/mod-drive.cjs" "$1" "$TMP/mod-drive-repo" "$TSC_PKG" "${2:-}" 2>&1
  }
  out="$(mod_drive "$MOD" orcaask)"
  if says "$out" 'Orca OMP bell replay passed'; then
    ok 'Orca OMP: owner-only Ask, BLOCKED and fresh completions ring once, no raw text or Claude receipts'
  else
    bad 'mod Orca OMP bells' "$out"
  fi
  # 6.1.8 — the mod's refusal lines go where HARNESS_HOOK_LOG says, never to the machine's live
  # log. Counted in files: before/after this run in the suite's own log, and, planted, a mod
  # that never reads the variable writes under a temp HOME's default path instead.
  refused_in() { local n; n="$(grep -c 'astragentic-dispatch REFUSED .* key=AB-' "$1" 2>/dev/null)"; echo "${n:-0}"; }
  modlog_before="$(refused_in "$HARNESS_HOOK_LOG")"
  out="$(mod_drive "$MOD")"
  modlog_after="$(refused_in "$HARNESS_HOOK_LOG")"
  if says "$out" 'review routing mismatches: []'; then ok 'actual review path, waiver, SHA and QA order'; else bad 'double review' "$(printf '%s' "$out" | head -c 700)"; fi
  rm -rf "$TMP/mod-nolog" "$TMP/home-mod"; cp -R "$MOD" "$TMP/mod-nolog"; mkdir -p "$TMP/home-mod"
  sed -i.bak "s/env.get('HARNESS_HOOK_LOG')/env.get('HARNESS_HOOK_LOG_UNREAD')/" "$TMP/mod-nolog/hooks/register.tsx" && rm -f "$TMP/mod-nolog/hooks/register.tsx.bak"
  HOME="$TMP/home-mod" mod_drive "$TMP/mod-nolog" >/dev/null
  modlog_planted="$(refused_in "$HARNESS_HOOK_LOG")"
  modlog_home="$(refused_in "$TMP/home-mod/.local/state/astragentic/harness-hook-events.log")"
  if [ "$modlog_after" -gt "$modlog_before" ] && [ "$modlog_planted" -eq "$modlog_after" ] && [ "$modlog_home" -gt 0 ] \
     && [ "$(grep -cvE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' "$HARNESS_HOOK_LOG")" -eq 0 ]; then
    ok "the mod logs its refusals to HARNESS_HOOK_LOG, one timestamped line each; planted, a mod that ignores the variable writes to the default path under HOME instead (6.1.8)"
  else
    bad "mod hook log path" "suite log REFUSED lines before=$modlog_before after=$modlog_after after-planted=$modlog_planted; planted mod's default file=$modlog_home; untimestamped lines in the suite log=$(grep -cvE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' "$HARNESS_HOOK_LOG" 2>/dev/null)"
  fi
  if says "$out" '"afterSend":"AB-1:sent:"' && says "$out" '"afterAck":"AB-1:registered:no brief yet"' && says "$out" '"afterRetire":""' && says "$out" '"stubBells":0,"stubLeft":0,"deadTurnBellHeld":true,"deadTurnBellRerung":true,"deadTurnNoDouble":true,"staleBells":1,"staleRow":true,"ownerBells":"011","herdrClaim":"true,true,0,1,true,true","subagentHeld":false,"heldCleared":true,"latestChip":"0.0.2"'; then
    ok "the ack from the bare name clears the send keyed by \"name [ref]\"; a retired lane's send goes with its entry; a stub entry rings no bell; a hold past the ceiling rings once as held-stale, only in the session that briefed the lane unless that session is gone; a subagent's turn.start holds nothing; a bell held in the dispatcher's turn clears its status line when flushed; a newer tag at the remote reaches the band"
  else
    bad "mod send/ack keys" "$out"
  fi
  # 4.0.2 / 8.0.0 — the record refuses the merge for missing review/UI/PR-gate checks; mandatory TDD merge check removed in 8.0.0.
  if says "$out" '"mergeGap":"deny:held","mergeFull":"pass:ran","mergeUi":{"mergeUiNeither":"deny:held:ui:slop","mergeUiNoSlop":"deny:held:slop","mergeUiFull":"pass:ran","mergeUiNotOwed":"pass:ran","mergeUiPreStamp":"pass:ran","mergeUiQuick":"pass:ran"},"mergeEmpty":"pass:ran","mergeTddByBranch":"pass:ran","mergeTddNoTest":"pass:ran","prGate":{"prNoVerdict":"deny:held","prChanges":"deny:held","prApproved":"pass:ran","prPushedAfter":"deny:held","prQaBefore":"deny:held","prQaFail":"deny:held","prQaAfter":"pass:ran","prQaPending":"pass:ran","prQaPendingOld":"deny:held","prQaPendingFail":"deny:held","prEvidenceAfter":"pass:ran","prBaseMerge":"pass:ran","prSideMerge":"deny:held","prMergedOlder":"deny:held","prNoSelfCheck":"deny:held","prOldLane":"deny:held","prEmptyRecord":"deny:held"},"prGhFallback":{"approveTip":"pass:ran","approveQaBefore":"deny:held","approveQaAfter":"pass:ran","qaFileBefore":"deny:held","qaFileAfter":"pass:ran","approveShortReview":"pass:ran","commentIgnored":"deny:held","approveThenChanges":"deny:held","localApproveOverridden":"deny:held","localApproveNewer":"pass:ran","approveOlderSha":"deny:held","failClosed":"deny:held","listFallback":"pass:ran"},"armOffDispatcher":true,"armOffIntegration":true'; then
    ok "merge gate (8.0.0): a recorded pane missing astra-review is refused before the merge runs; under the PR gate only the Reviewer's approve at the branch head (local record or cross-vendor GitHub PR fallback taking ONLY the latest verdict) and QA after it admit the merge; a commit after approve or newer changes verdict is refused; merges without TDD test file or RED run pass; UI and anti-slop checks stay enforced; the dispatcher's prompt names the off arm scope and its marker"
  else
    bad "mod merge gate" "$out"
  fi
  # 8.1.0 — QA plan is optional on Builder briefs; if named, the path must exist
  if says "$out" '"briefQaPlan":{"briefWalkNoPlan":"sent","briefWalkBadPlan":"refused:' && says "$out" 'QA plan: docs/qa/nonexistent.md does not exist' && says "$out" '"briefWalkGoodPlan":"sent"}'; then
    ok "QA plan optional (8.1.0): QA: walk without QA plan is delivered; QA plan pointing at a nonexistent path is refused; QA plan pointing at an existing file is delivered"
  else
    bad "mod optional QA plan (8.1.0)" "$(printf '%s' "$out" | grep -o '"briefQaPlan":{[^}]*}')"
  fi
  # 8.1.0 — Herdr self-close guard in the mod
  if says "$out" '"selfCloseHerdr":{"selfCloseHerdrTab":"deny:held:self","selfCloseHerdrPane":"deny:held:self","selfCloseHerdrOther":"pass:ran","qaKeys":"deny:held,deny:held,pass:ran"}'; then
    ok "mod self-close guard (Herdr, 8.1.0): closing this session's own HERDR_TAB_ID or HERDR_PANE_ID is refused (including in chained commands), while closing a worker's pane is allowed"
  else
    bad "mod self-close guard (Herdr, 8.1.0)" "$(printf '%s' "$out" | grep -o '"selfCloseHerdr":{[^}]*}')"
  fi
  says "$out" '"targetClosed":"sent,sent,refused,refused"' \
    && ok "builder-target: a lane whose pane is closed is not counted, by the record or by Orca; one that died mid-turn and one still connected are (9.1.16)" || bad "mod builder-target closed pane" "$(printf '%s' "$out" | grep -o '"targetClosed":"[^"]*"')"
  # 4.1.0 — the four gates no field data had seen fire, each shown firing on its planted defect
  if says "$out" '"briefNoQa":"refused:' && says "$out" 'no \"QA:' && says "$out" '"briefUiNoSections":"refused:' && says "$out" '"briefUiUxNa":"refused:' && says "$out" 'UX: n/a exempts it' && says "$out" 'FLOW names astra-ui' && says "$out" '"briefUiNoSpine":"refused:' && says "$out" 'declares no design spine' && says "$out" '"briefUiSpineUncommitted":"refused:' && says "$out" 'not committed on the base' && says "$out" '"briefUiNoSlopPlug":"refused:' && says "$out" 'declares no anti-slop skill' && says "$out" '"briefUiSlopUnresolved":"refused:' && says "$out" 'none resolves to a SKILL.md' && says "$out" '"briefUiSlopNotInFlow":"refused:' && says "$out" 'not the project' && says "$out" '"uiStampWritten":"x-anti-slop"' && says "$out" '"briefUiHomeSymlink":"sent"' && says "$out" '"briefUiSections":"sent"' && says "$out" '"briefNoUi":"sent"' && says "$out" '"briefUpgrade":"refused:' && says "$out" '"briefAdvisor":"refused:' && says "$out" '"closeRefusal":"deny:held"' && says "$out" '"roleWritten":true' && says "$out" '"briefOverTarget":"refused:' && says "$out" '"briefUnderTarget":"sent"' && says "$out" '"briefToRegistered":"sent"' && says "$out" '"deployGate":"pass:ran,deny:held,pass:ran,pass:ran,deny:named"'; then
    ok "brief refused without a QA line, during a half-applied upgrade, without an Advisor column, and at builder-target; a UI brief refused on a project with no design spine, an uncommitted spine path, no anti-slop plug, an anti-slop name with no SKILL.md, or a FLOW that skips it (5.1.0), sent with all five and the admitted names stamped on the record, sent with the skill reachable only through a ~/.claude/skills symlink; a mid-turn pane's close is refused; a delivered brief writes the role on the record"
  else
    bad "mod merge gate" "$out"
  fi
  # 5.0.9 — a Shaper brief is not sent until it names the PRD journeys astra-ux captured with the
  # owner, or says UX: n/a (nizzy 2026-10-30: one Shaper dispatched on "no PRD, astra-ux not run")
  if says "$out" '"shaperNoUx":"refused:' && says "$out" '"shaperUxNa":"sent"' && says "$out" '"shaperNoPrd":"refused:' && says "$out" 'UX: names docs/prd.md, whic' && says "$out" '"shaperUncommitted":"refused:' && says "$out" '"shaperUxMissingId":"refused:' && says "$out" 'docs/prd.md has no heading' && says "$out" '"shaperUx":"sent"'; then
    ok "a Shaper brief is refused without a UX: line, with a PRD absent or on disk but not committed on the base, and with a journey id the PRD has no heading for; UX: n/a and a cited journey the committed PRD carries are sent (5.0.9)"
  else
    bad "mod shaper ux gate" "$out"
  fi
  # 5.0.9 — the merged ticket is the merge's argument (one project, 2026-10-31: a merge by sha
  # whose message routed a finding to a live lane noted that lane "merged owing a QA walk")
  if says "$out" '"elsewhere":"quiet,quiet,quiet,note"'; then
    ok "a merge into another checkout (cd <gate> && git merge, git -C <gate> merge) and git merge-tree carry no merged-owing note; a base merge still does (7.0.5)"
  else
    bad "merge outside the base (7.0.5)" "$(printf '%s' "$out" | grep -o '"elsewhere":"[^"]*"' | head -1)"
  fi
  if says "$out" '"stackedMerge":"pass:ran,pass:ran,deny:held"'; then
    ok "stacked lanes: merging a reviewed lane by branch or sha is judged on that lane, not on a gapped live lane whose branch carries it; the gapped lane's own merge is still refused (9.0.10)"
  else
    bad "stacked lane merge (9.0.10)" "$(printf '%s' "$out" | grep -o '"stackedMerge":"[^"]*"' | head -1)"
  fi
  if says "$out" '"syncBase":"pass:ran,pass:ran,pass:ran,deny:held"'; then
    ok "fast-forwarding the base to its upstream is judged on no lane, though a gapped lane starts at that commit or carries it; that lane's own merge is still refused (9.0.11)"
  else
    bad "base sync (9.0.11)" "$(printf '%s' "$out" | grep -o '"syncBase":"[^"]*"' | head -1)"
  fi
  if says "$out" '"mergeByShaLiveGapped":"pass:ran:AB-6:-"' && says "$out" '"mergeByShaLiveFull":"pass:ran:AB-6:-"'; then
    ok "a merge by sha names the lane whose branch carries that commit: the live lane its message cites is neither noted as merged nor, with a gapped record, able to refuse the merge (5.0.9)"
  else
    bad "mod merge by sha" "$out"
  fi
  # 5.0.9 — a dead lane (one project, 2026-10-30: three panes lost auth together, the owner found
  # out 36 h later) reads red on the board; the launch guard refuses
  # an argv that repeats the executable --kind supplies (same project, 2026-11-01, one launch)
  if says "$out" '"owedWhen":{"localNote":false,"localBriefRefused":false,"mergeResult":false,"laterMerge":true,"pushedNote":true,"pushedBriefRefused":true}'; then
    ok "the tracker write-back is owed once the work is on origin's base (6.1.13): a local merge waiting on its gate puts no note on the prompt and refuses no brief, its own result does not name the ticket it brought in (7.0.5) while a later merge does, and on origin both refuse"
  else
    bad "mod owed write-back" "$(printf '%s' "$out" | grep -o '"owedWhen":{[^}]*}')"
  fi
  if says "$out" '"agentBuilder":"deny:held","agentPlugin":"deny:held","agentExplore":"pass:ran","agentDev":"deny:held","agentPr":"deny:held"'; then
    ok "mod (6.1.6): Agent(subagent_type: builder) and a plugin-namespaced role are refused at the spawn; an Explore fork passes"
  else
    bad "mod role-as-agent refusal" "$(printf '%s' "$out" | grep -o '"agentBuilder":"[^"]*","agentPlugin":"[^"]*","agentExplore":"[^"]*","agentDev":"[^"]*"')"
  fi
  if says "$out" '"orcaInHerdr":"deny:held","orcaDocInHerdr":"pass:ran"'; then
    ok "a Herdr dispatcher (HERDR_ENV=1) is refused an orca command and keeps a command that only names orca in a path (6.1.0)"
  else
    bad "mod one host per session" "$(printf '%s' "$out" | grep -o '"orcaInHerdr":"[^"]*","orcaDocInHerdr":"[^"]*"')"
  fi
  if says "$out" '"deadRow":"AB-9:cut:error: Your organization has disabled Claude subscription access — pane open, steer it to continue"' && says "$out" '"deadBell":true,"launchDoubled":"deny:held","launchPlain":"pass:ran"'; then
    ok "a lane whose last turn was cut reads cut with the error's first line; its bell says the pane is open and to steer it, not redispatch (9.0.13); a launch argv that repeats the --kind executable is refused and the plain one passes (5.0.9)"
  else
    bad "mod dead lane / launch argv" "$out"
  fi
  # 4.6.0 — the ticket's kind is the tracker's label (one project measured 15–32% quick-shaped
  # tickets, each paid as a full loop, 2026-10-25); the plug enforces, the package reader informs
  if says "$out" '"kind":{"briefQuick":"sent","kindQuick":"quick","briefUnlabelled":"refused","kindAfterUnlabelled":"quick","briefFull":"sent","kindFull":"full","briefJira":"sent","kindJira":null,"mergeQuick":"pass:ran","mergeQuickNoReview":"deny:held","mergeUnkinded":"deny:held","mergeQuickNote":true,"quickLanes":true,"bandRows":true}'; then
    ok "kind (4.6.0): a quick label sets kind before the brief goes; an unlabelled ticket is refused where the plug exists and keeps the last kind; the jira reader informs only; a quick record merges on the built-in review alone and not without it; an unkinded record is refused; the merge note and the dispatcher's prompt name the quick lane; the band is a header and one row per lane"
  else
    bad "kind (4.6.0)" "$(printf '%s' "$out" | grep -o '"kind":{[^}]*}' | head -1)"
  fi
  # 9.0.12 — the dispatch record under many writers, torn, and unreadable
  out="$(mod_drive "$MOD" record; mod_drive "$MOD" recordpane)"
  if says "$out" '"recordRace":"12:0:0","recordTorn":"1:true","recordGarbage":"true:true:1:true"' && says "$out" '"paneUnreadable":1'; then
    ok "12 overlapping record writes all land and no read sees a torn file; a torn record still rings and is repaired by the next write; an unreadable one drops no turn end, refuses merges and rings once (9.0.12)"
  else
    bad "dispatch record (9.0.12)" "$out"
  fi
  # 4.4.0 — the tracker on events only. The band ticks every 30 s; a Jira count through twg took
  # 5.4 s (measured 2026-10-24), and on the clock that is ≈2,880 calls a day per dispatcher.
  tracker_drive() {  # $1 mod dir → prints {atStart, afterTicks, afterMerge, afterCommand, band}
    rm -rf "$TMP/mod-drive-repo"; mkdir -p "$TMP/mod-drive-repo/.astraler/state" "$TMP/mod-drive-repo/.astraler/project" "$TMP/mod-drive-repo/scripts"
    ( cd "$TMP/mod-drive-repo" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m init )
    echo '{}' > "$TMP/mod-drive-repo/.astraler/state/dispatch-record.json"
    cp "$S/tracker.sh" "$TMP/mod-drive-repo/scripts/tracker.sh"
    printf '#!/bin/sh\nprintf x >> "$(git rev-parse --show-toplevel)/tracker-calls"\nprintf "| open | todo |\\n|---|---|\\n| 3 | 2 |\\n"\n' > "$TMP/mod-drive-repo/.astraler/project/tracker-status.sh"
    chmod +x "$TMP/mod-drive-repo/.astraler/project/tracker-status.sh"
    node "$TMP/mod-drive.cjs" "$1" "$TMP/mod-drive-repo" "$TSC_PKG" tracker 2>&1
  }
  out="$(tracker_drive "$MOD")"
  if says "$out" '"atStart":1,"afterTicks":1,"afterMerge":2,"afterCommand":3,"band":true'; then
    ok "the tracker is read at dispatcher start, after a merge and on /tracker-refresh, never on the band's tick; the band shows the counts"
  else
    bad "mod tracker on events" "$out"
  fi
  rm -rf "$TMP/mod-ticktracker"; cp -R "$MOD" "$TMP/mod-ticktracker"
  python3 - "$TMP/mod-ticktracker/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
old = "await refreshBoard($, at, sends)"
assert s.count(old) == 1, "expected one band tick"
s = s.replace(old, old + "\n        await refreshTracker($, at)", 1)
open(p, "w").write(s)
EOS
  out="$(tracker_drive "$TMP/mod-ticktracker")"
  if says "$out" '"afterTicks":1,'; then
    bad "planted tick tracker" "a mod that reads the tracker on every tick still counted one call: $out"
  else
    ok "planted: a mod that reads the tracker on the tick is caught by the count"
  fi
  out="$(mod_drive "$MOD" pane)"
  if says "$out" '"quick":{"band":true,"commit":"pass:ran","section":true,"rebriefNoTdd":true}'; then
    ok "quick ticket in the pane (4.6.0/8.0.0): the band's first row says quick and the steps row keeps implement + review with no tdd chip; a content commit with no test file passes; the prompt carries KIND: quick"
  else
    bad "quick ticket in the pane (4.6.0)" "$(printf '%s' "$out" | grep -o '"quick":{[^}]*}' | head -1)"
  fi
  if says "$out" '"tddRemoved":{"commitNoRed":true,"noTddChip":true,"steer":true}'; then
    ok "thin harness (8.0.0): content commits without a test file or RED run pass; the Builder band carries no tdd chip; a steering message advances last_message_received_at without moving last_brief_received_at"
  else
    bad "tdd removed (8.0.0)" "$(printf '%s' "$out" | grep -o '"tddRemoved":{[^}]*}' | head -1)"
  fi
  if says "$out" '"sendToBareRef":"code-review","sendToDoneRef":"refused","sendToDoneName":"refused","sendToDoneId":"refused","sendToUnknownRef":"refused"'; then
    ok "agent sends (5.0.7/5.0.8): a bare ref of the pane's own LIVE fork goes to it by name; a finished own agent takes no message by ref, name or id; a bare ref no agent carries is refused; none is readdressed to the dispatcher"
  else
    bad "agent sends (5.0.8)" "$(printf '%s' "$out" | grep -o '"sendToBareRef":"[^"]*","sendToDoneRef":"[^"]*","sendToDoneName":"[^"]*","sendToDoneId":"[^"]*","sendToUnknownRef":"[^"]*"' | head -1)"
  fi
  if says "$out" '"heldWake":"0:0:true:true"'; then
    ok "a held TURN-END wakes its pane once every agent it waited on has finished, after two ticks at 0, once (7.0.5)"
  else
    bad "held TURN-END wake (7.0.5)" "$(printf '%s' "$out" | grep -o '"heldWake":"[^"]*"' | head -1)"
  fi
  if says "$out" '"busyBrief":"false:true:true:true:true"'; then
    ok "a slash brief to a busy pane goes back to its sender as BUSY, unrecorded; a steer still reaches the turn (9.0.3)"
  else
    bad "busy slash brief (9.0.3)" "$(printf '%s' "$out" | grep -o '"busyBrief":"[^"]*"' | head -1)"
  fi
  if says "$out" '"steerSender":"1:true"'; then
    ok "a steer to an idle pane names the session that sent it (9.0.12)"
  else
    bad "steer sender (9.0.12)" "$(printf '%s' "$out" | grep -o '"steerSender":"[^"]*"' | head -1)"
  fi
  if says "$out" '"skillByTool":"true:1:false"'; then
    ok "a Skill call is recorded from the tool call when the engine withholds skill.prompt, once when both fire, not when refused (7.0.4, 9.0.3)"
  else
    bad "skill recorded without skill.prompt (7.0.4)" "$(printf '%s' "$out" | grep -o '"skillByTool":"[^"]*"' | head -1)"
  fi
  if says "$out" '"reviewInBuilder":"deny:held:builtin-pass"'; then
    ok "a Builder briefed under the PR gate is refused astra-review: the review is the PR Reviewer's (7.0.0)"
  else
    bad "review in a PR-gate Builder (7.0.0)" "$(printf '%s' "$out" | grep -o '"reviewInBuilder":"[^"]*"' | head -1)"
  fi
  if says "$out" '"gateSwitch":"pr:true|null:false:pass:ran|pr"'; then
    ok "the PR gate is the project's plug: on, a brief stamps it and the prompt says REVIEW: pr; off, the next brief clears it and the Builder's astra-review runs (7.0.0 option B)"
  else
    bad "review-gate plug switch (7.0.0 option B)" "$(printf '%s' "$out" | grep -o '"gateSwitch":"[^"]*"' | head -1)"
  fi
  if says "$out" '"bgShell":"true:true:true:true"'; then
    ok "a backgrounded shell job holds the pane's TURN-END like a live agent; its task-notification turn releases it; a persistent Monitor is not a hold (6.1.24)"
  else
    bad "background shell hold (6.1.24)" "$(printf '%s' "$out" | grep -o '"bgShell":"[^"]*"' | head -1)"
  fi
  if says "$out" '"subSend":"refused,refused,seen=team-lead"'; then
    ok "a pane's subagent cannot reply to the dispatcher; it is sent back to its parent (6.1.24)"
  else
    bad "subagent send to the dispatcher (6.1.24)" "$(printf '%s' "$out" | grep -o '"subSend":"[^"]*"' | head -1)"
  fi
  if says "$out" '"deadRecorded":true,"deadNotified":true,"deadCleared":true,"cutNamed":true'; then
    ok "a turn that ends on an API error writes the session's last message on the record and in the turn end, not the event's answer, and shows a desktop notification; the next answered turn clears it (5.0.9, 9.0.13)"
  else
    bad "mod dead turn" "$out"
  fi
  if says "$out" '"parkedHeld":true,"parkedWakeDropped":true,"parkedSent":true,"parkedLine":true,"parkedUnavailable":true' && says "$out" '"registered":true,"paneHeld":true,"paneCleared":true,"sendToFork":"code-review [ce2df1]","sendToForkById":"a-7f3-ce2df1","sendToRole":"uds:/tmp/d.sock","bandRead":{"noFlow":true,"uxOff":true,"uxNa":true,"next":true,"held":true,"done":true,"afterAgent":true,"tie":true},"armOffSection":true,"refusedListed":"deny:held","refusedOther":"pass:ran","refusedWhy":true,"compacted":1,"commitNoTest":"pass:ran","commitWithTest":"pass:ran","wakeup":"deny:held","wakeupStop":"pass:ran","armOpenNamed":true,"bypassHint":true' && says "$out" '"tabsNamed":"1:gone"'; then
    ok "pane side: a turn end with a live agent is held, the next turn start ends the hold, the band reads the latest step as … with the pane's agent count until a later step or a clean turn end and the step after it as ○, an arm row at no reaches the Builder's prompt, a command on the project's refused list is refused, a turn over the context ceiling is compacted, ScheduleWakeup is refused except stop, and a bypass-launched pane whose send lost its verdict is told to return to bypass"
  else
    bad "mod pane hold" "$out"
  fi
  out="$(mod_drive "$MOD" orcapane)"
  if says "$out" '"orcaRegistered":"builder:tab5:tab5:leaf5:orca:term_5","herdrInOrca":"deny:held","herdrWhy":"astragentic-dispatch: this session runs in Orca (ORCA_PANE_K","orcaInOrca":"pass:ran","docNamedOrca":"pass:ran","herdrCallsAtStart":0'; then
    ok "an Orca pane (6.1.0) records itself from ORCA_* and ASTRA_DISPATCH without one herdr call, refuses herdr commands, runs orca ones, and a doc or path named orca is not a command"
  else
    bad "mod orca pane" "$out"
  fi
  says "$out" '"handPane":true,"reclaimed":"true,true,true,true,true,true","retiredGone":"false:false","retiredOther":"false:tab9:leaf9"' \
    && ok "a pane whose entry was written over puts its half back and still rings its TURN-END; a removed key or another pane's stays retired (9.1.14)" || bad "mod entry reclaim" "$out"
  says "$out" '"earlierSeen":"true:true","earlierCleared":true' \
    && ok "skills an earlier session of the ticket ran are told apart until this one runs them (9.1.14)" || bad "mod earlier session" "$out"
  out="$(mod_drive "$MOD" orcadisp)"
  says "$out" '"goneCleared":true,"goneBell":"0:1:1:AB-40=gone AB-41=working AB-42=ended"' \
    && ok "a pane that exits mid-turn rings its dispatcher once, on the second poll (9.1.14)" || bad "mod dead pane" "$out"
  says "$out" '"noPlug":"true,false","twoAdds":"true,true","varAdd":true' \
    && ok "worktree seeding: a missing plug is said once, every literal add is seeded, an unexpanded path is named (9.1.14)" || bad "mod worktree seeding" "$out"
  says "$out" '"gatePanes":"deny:held,deny:held,pass:ran,pass:ran,pass:ran,pass:ran"' \
    && ok "Orca: a second review:/qa: pane for a ticket is refused while one is open; another ticket's, another project's, and one closed in the same command are not (9.1.16)" || bad "mod one gate pane per ticket" "$out"
  if says "$out" '"closeFlow":["deny:held:literal","deny:held:literal","deny:held:literal","pass:ran:-","pass:ran:-"],"closeUntouched":true,"closeThen":"pass:ran:-","closeTracked":true,"closeSelfLoop":"deny:held:-"'; then
    ok "Orca close: refuse expanded loop and branch targets before execution, track confirmed literal closes only, preserve self-close and ignore quoted text and heredocs"
  else
    bad "mod Orca close in control flow" "$out"
  fi
  if says "$out" '"closeSubst":"deny:held:literal","closeBacktick":"deny:held:literal","closeLiteral":"pass:ran:-","closeLiteralReaped":true,"orphanLiveKept":true,"disconnectedReaped":true,"removedThenErrReaped":true,"closedGoneReaped":"true:true:true","createClaim":"true,true,true","claimLoop":"deny:held","claimLoopNoEntry":true,"bareKey":"deny:held,deny:held,pass:ran","paneHome":"deny:held,deny:held,deny:held,pass:ran","paneHomeNoClaim":true,"restartBell":"1:true:true","goneMidTurn":"pass,deny,pass:removed,deny:kept","selfCloseOrcaChained":"deny:held:self","selfCloseOrcaWorker":"pass:ran"'; then
    ok "orca dispatcher (6.1.1 / 8.1.0): a terminal close with a substituted --terminal is refused and told to pass the literal handle; a literal close on an entry whose worktree is gone removes the entry; at git worktree remove an orphaned-but-connected terminal keeps its entry and a disconnected one goes; the session that creates a pane claims its entry as dispatcher; a create or a worktree activate that names a ticket checkout is refused and claims nothing, the base form runs (6.1.12); a pending turn end whose dispatcher socket is gone (both restarted, 6.1.9) rings once here and the entry stays; a mid-turn entry whose terminal shows connected: false is closed and its worktree removed, a connected one is refused; closing this session's own ORCA_TERMINAL_HANDLE (including in a chained command) is refused while closing a worker's handle is allowed (8.1.0)"
  else
    bad "mod orca close" "$out"
  fi
  # 6.1.9 — a pane Orca restored after its own restart (bare `claude --resume`, no ASTRA_DISPATCH)
  rm -rf "$TMP/mod-anysid"; cp -R "$MOD" "$TMP/mod-anysid"
  sed -i.bak 's/entry?.session_id !== sid || //' "$TMP/mod-anysid/hooks/register.tsx" && rm -f "$TMP/mod-anysid/hooks/register.tsx.bak"
  out="$(mod_drive "$MOD" orcaresume)"; out_sid="$(mod_drive "$MOD" orcaresume-sid)"; out_none="$(mod_drive "$MOD" orcaresume-none)"; out_planted="$(mod_drive "$TMP/mod-anysid" orcaresume-sid)"
  out_cross="$(mod_drive "$MOD" orcaresume-cross)"; out_stray="$(mod_drive "$MOD" orcaresume-stray)"
  if says "$out" '"resumeGate":"deny:held","resumeTerminal":"term_5","resumeTurnEnd":true,"resumePending":true,"resumeWhy":true' \
     && says "$out_cross" '"strayTold":false,"resumeHost":"orca","resumeBranchKept":true,"resumeGate":"deny:held","resumeTerminal":"term_5","resumeTurnEnd":true' \
     && says "$out_stray" '"strayTold":true,"resumeHost":"herdr","resumeBranchKept":true,"resumeGate":"pass:ran","resumeTerminal":null,"resumeTurnEnd":false' \
     && says "$out_sid" '"resumeGate":"pass:ran","resumeTerminal":"term_old","resumeTurnEnd":false,"resumePending":false' \
     && says "$out_none" '"resumeGate":"pass:ran","resumeTerminal":null,"resumeTurnEnd":false' \
     && says "$out_planted" '"resumeGate":"deny:held"'; then
    ok "orca resume (6.1.9): a pane Orca restored without ASTRA_DISPATCH takes its role and key from its own record entry (same pane key and session id) — a pane gate refuses, the new terminal handle is recorded, the turn end goes on the record for the dispatcher's poll; another session in that pane and a pane with no entry stay root sessions; planted, a mod that matches on the pane key alone gives the other session the Builder's role; 6.1.24: a session dispatched on Herdr and resumed in Orca is re-keyed to Orca by its session id alone, and one resumed on another branch gets no identity, keeps the entry as it was, and is told to stop and resume from its own checkout"
  else
    bad "mod orca resume" "resumed=$out other-session=$out_sid no-entry=$out_none planted=$out_planted cross=$out_cross stray=$out_stray"
  fi
  out="$(mod_drive "$MOD" lensoff)"
  if says "$out" '"lensNotTold":true,"lensOffSaid":true,"noLensChip":true'; then
    ok "claude lens column (6.1.23): spec \`no | no\` — the Shaper is told the lens is off, not to run it, and its band shows no arm or lens step"
  else
    bad "claude lens column" "$out"
  fi
  out="$(mod_drive "$MOD" shaperpane)"
  if says "$out" '"specLensTold":true,"lensPending":true,"lensRecorded":true,"lensLit":true'; then
    ok "shaper pane (6.1.22): spec arm off — the Shaper is told to run the adversarial lens over its spec, and the band shows lens:spec in the arm's place, lit by the Agent call"
  else
    bad "shaper spec lens" "$out"
  fi
  out="$(mod_drive "$MOD" reviewpane)"
  if says "$out" '"reviewWrongSha":"deny:held","reviewAfterWrong":null,"reviewPlain":"pass:ran","reviewNoNumber":"deny:held","reviewNotShown":null,"reviewApprove":"pass:ran","reviewRecorded":true,"reviewFourth":"pass:ran"'; then
    ok "a PR Reviewer pane records its verdict only when the PR shows it, bound to its HEAD, on its own entry and the ticket's; a verdict naming another SHA or no PR number is refused; a plain comment records nothing; a fourth recorded round posts (7.0.0, 9.0.11)"
  else
    bad "PR Reviewer verdict record" "$out"
  fi
  out="$(mod_drive "$MOD" qapane)"
  if says "$out" '"qaRecordPath":true,"qaNoBypassHint":true,"qaNotRed":true,"wakeupQa":"deny:held","qaVerdictRecorded":true,"qaSendRefused":"refused,refused,refused"'; then
    ok "qa pane (4.6.1): a QA pane runs under permissions, so its TURN-END goes by the record every turn — the band says so, never advises bypass, is not red; ScheduleWakeup is refused there too"
  else
    bad "qa pane record path" "$out"
  fi
  out="$(mod_drive "$MOD" qagate)"
  if says "$out" '"gatePending":true,"gateVerdict":"PASS"'; then
    ok "qa gate pane (7.0.2): a QA pane briefed by herdr agent prompt (no dispatcher address) still writes its verdict, bold form included, onto the ticket's entry"
  else
    bad "qa gate pane verdict" "$out"
  fi
  rm -rf "$TMP/mod-stuck"; cp -R "$MOD" "$TMP/mod-stuck"
  python3 - "$TMP/mod-stuck/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
old = "return to.replace(/\\s*\\[[0-9a-f]{4,}\\]\\s*$/i, '').trim()"
assert old in s, "addressName body not found"
s = s.replace(old, "return to", 1)
old2 = "if (!isLive(entry)) { await deleteRecordKey($, root, key); continue }"
assert old2 in s, "wakeFromRecord stub guard not found"
s = s.replace(old2, "", 1)
old3 = "if (w && isLive(entry) && !w.stale_rung_at && now - (w.at ?? now) > HOLD_STALE_MS) {"
assert old3 in s, "hold ceiling not found"
s = s.replace(old3, "if (false) {", 1)
old4 = "if ((e as any).agentId !== undefined) return next(e)\n    isBusy = true"
assert old4 in s, "turn.start agentId guard not found"
s = s.replace(old4, "isBusy = true", 1)
old5 = "if (own?.pane_id === me!.pane && own.waiting_on) {\n          await patchRecord($, root!, me!.key, { waiting_on: null })\n          $.ui.status(undefined)\n          await refreshFlow($, root!, me!.key)\n        }"
assert old5 in s, "turn.start hold clear not found"
s = s.replace(old5, "", 1)
old6 = "if (entry?.role !== 'builder' || !entry.session_id) continue"
assert old6 in s, "merge gate guard not found"
s = s.replace(old6, "continue", 1)
old6c = "return id === to || a.name === to || a.teammateId === to"
assert old6c in s, "fork name match not found"
s = s.replace(old6c, "return id === to || a.teammateId === to", 1)
old6d = "|| (ref !== '' && id.toLowerCase().includes(ref))"
assert old6d in s, "fork ref match not found"
s = s.replace(old6d, "", 1)
old6f = "if (at > 0 && (!best || at >= best.at)) best = { name: k === SPEC_LENS ? SPEC_LENS : name, at }"
assert old6f in s, "tie-break not found"
s = s.replace(old6f, "if (at > 0 && (!best || at > best.at)) best = { name: k === SPEC_LENS ? SPEC_LENS : name, at }", 1)
old7 = "if (!me || me.role === 'resident') return next(e)\n    const ev: any = e"
assert old7 in s, "ScheduleWakeup guard not found"
s = s.replace(old7, "return next(e)\n    const ev: any = e", 1)
old8 = "const isQa = me.role === 'qa'"
assert old8 in s, "qa band guard not found"
s = s.replace(old8, "const isQa = false", 1)
old6e = "if (name === running) return <Chip"
assert old6e in s, "running chip not found"
s = s.replace(old6e, "if (false) return <Chip", 1)
old7 = "if (m[2].toLowerCase() === 'no') off.add(scope)"
assert old7 in s, "arm row parser not found"
s = s.replace(old7, "", 1)
old8 = "      if (re.test(e.command)) {"
assert old8 in s, "refused-list test not found"
s = s.replace(old8, "      if (false) {", 1)
old9 = "if ((usage?.context?.tokens ?? 0) >= contextCeiling) compactDue = true"
assert old9 in s, "context ceiling check not found"
s = s.replace(old9, "", 1)
old10 = "  $.ui.status(undefined)\n  const text"
assert old10 in s, "held-bell status clear not found"
s = s.replace(old10, "  const text", 1)
old11 = "; patch.ux_owed = uxOwed"
assert old11 in s, "ux_owed write not found"
s = s.replace(old11, "", 1)
old12 = "last_message_received_at: now }"
assert old12 in s, "message mark not found"
open(p, 'w').write(s.replace(old12, "last_message_received_at: now, last_brief_received_at: now }", 1))
EOS
  out="$(mod_drive "$TMP/mod-stuck")"
  if says "$out" 'builder-ab-1-32 [1c2d95]:sent:' && says "$out" '"afterRetire":"builder-ab-1-32' && says "$out" '"stubBells":1' && says "$out" '"staleBells":0' && says "$out" '"subagentHeld":true,"heldCleared":false' && says "$out" '"mergeGap":"pass:ran"' && says "$out" '"armOffDispatcher":false'; then
    ok "planted: a send keyed by the typed string stays \"sent\" through the ack and past the lane's retirement; a stub entry rings; a hold never times out; a subagent's turn.start holds the bell; a flushed bell leaves its held status standing; a merge with a gapped record goes through"
  else
    bad "mod send/ack planted defect" "the driver did not show the stuck chip: $out"
  fi
  # 8.1.0 — planted defect on self-close guard in register.tsx: removing the handle/id check
  # admits closing this session's own Orca terminal and Herdr tab/pane
  rm -rf "$TMP/mod-no-self-close"; cp -R "$MOD" "$TMP/mod-no-self-close"
  python3 - "$TMP/mod-no-self-close/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
old1 = "if (handle === myOrca) {"
assert old1 in s, "orca self-close check not found"
s = s.replace(old1, "if (false) {", 1)
old2 = "if (kind === 'pane' && myHerdrPane && id === myHerdrPane) {"
assert old2 in s, "herdr pane self-close check not found"
s = s.replace(old2, "if (false) {", 1)
old3 = "if (kind === 'tab' && myHerdrTab && id === myHerdrTab) {"
assert old3 in s, "herdr tab self-close check not found"
open(p, 'w').write(s.replace(old3, "if (false) {", 1))
EOS
  out_sc_orca="$(mod_drive "$TMP/mod-no-self-close" orcadisp)"
  out_sc_herdr="$(mod_drive "$TMP/mod-no-self-close")"
  if says "$out_sc_orca" '"selfCloseOrcaChained":"pass:ran:-"' && says "$out_sc_herdr" '"selfCloseHerdrTab":"pass:ran:-","selfCloseHerdrPane":"pass:ran:-"'; then
    ok "planted: removing the mod's self-close guard admits closing this session's own Orca terminal and Herdr tab/pane (8.1.0)"
  else
    bad "mod self-close planted defect" "orca=$out_sc_orca herdr=$(printf '%s' "$out_sc_herdr" | grep -o '"selfCloseHerdr":{[^}]*}')"
  fi
  # 8.0.0 — planted defect on GitHub PR fallback: reading the earliest verdict instead of the latest
  # lets an older approve pass even after a newer changes verdict
  rm -rf "$TMP/mod-stuck-gh"; cp -R "$MOD" "$TMP/mod-stuck-gh"
  python3 - "$TMP/mod-stuck-gh/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
old = "return events[events.length - 1] ?? null"
assert old in s, "ghLatestVerdict latest return not found"
open(p, 'w').write(s.replace(old, "return events[0] ?? null", 1))
EOS
  out="$(mod_drive "$TMP/mod-stuck-gh")"
  if says "$out" '"approveThenChanges":"pass:ran"'; then
    ok "planted: a GitHub fallback that reads the oldest verdict instead of the latest admits an older approve past a newer changes verdict (8.0.0)"
  else
    bad "mod merge gate planted gh fallback" "the oldest-verdict bug did not flip approveThenChanges: $out"
  fi
  # 4.6.0 — the kind nobody writes or reads: a send that never puts the label on the record, and a
  # merge gate that never looks at it
  rm -rf "$TMP/mod-stuck-kind"; cp -R "$MOD" "$TMP/mod-stuck-kind"
  python3 - "$TMP/mod-stuck-kind/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
old14 = "const quick = entry.kind === 'quick'"
assert old14 in s, "merge gate kind read not found"
s = s.replace(old14, "const quick = false", 1)
old15 = "await patchRecord($, root, id, { kind })"
assert old15 in s, "kind write at the send not found"
open(p, 'w').write(s.replace(old15, "", 1))
EOS
  out="$(mod_drive "$TMP/mod-stuck-kind")"
  if says "$out" '"kindQuick":null' && says "$out" '"mergeQuick":"deny:held"'; then
    ok "planted: a send that never writes the kind leaves it null; a merge gate that ignores it refuses the quick record"
  else
    bad "mod planted kind (dispatcher)" "$(printf '%s' "$out" | grep -o '"kind":{[^}]*}' | head -1)"
  fi
  # 4.3.4 — a refusal that ignores the pattern's own `# reason:` line says "the owner runs it" to a
  # Builder whose whole-suite run the station owns
  rm -rf "$TMP/mod-stuck-why"; cp -R "$MOD" "$TMP/mod-stuck-why"
  python3 - "$TMP/mod-stuck-why/hooks/register.tsx" <<'EOS'
import sys
p = sys.argv[1]; s = open(p).read()
old = "reason = line.match(/^#+\\s*reason:\\s*(.+)$/i)?.[1] ?? ''"
assert old in s, "refusal reason read not found"
open(p, 'w').write(s.replace(old, "reason = ''", 1))
EOS
  out="$(mod_drive "$TMP/mod-stuck-why" pane)"
  if says "$out" '"refusedListed":"deny:held","refusedOther":"pass:ran","refusedWhy":false'; then
    ok "planted: a refusal that drops the pattern's reason tells a Builder the owner runs the station's suite (one downstream ask, 2026-10-22)"
  else
    bad "mod refusal planted reason" "the reasonless refusal was not caught: $out"
  fi
  out="$(mod_drive "$TMP/mod-stuck" pane)"
  if says "$out" '"tddRemoved":{"commitNoRed":true,"noTddChip":true,"steer":false}' && says "$out" '"paneHeld":true,"paneCleared":false,"sendToFork":"uds:/tmp/d.sock","sendToForkById":"a-7f3-ce2df1","sendToRole":"uds:/tmp/d.sock","bandRead":{"noFlow":true,"uxOff":false,"uxNa":false,"next":false,"held":false,"done":true,"afterAgent":true,"tie":false},"armOffSection":false,"refusedListed":"pass:ran","refusedOther":"pass:ran","refusedWhy":false,"compacted":0' && says "$out" '"wakeup":"pass:ran"' && { qaout="$(mod_drive "$TMP/mod-stuck" qapane)"; says "$qaout" '"qaNoBypassHint":false,"qaNotRed":false'; }; then
    ok "planted: a step invoked reads ✓ while the pane's four agents still run; a ScheduleWakeup hook that passes everything is caught; a QA band that still advises bypass is caught; a same-millisecond tie lights the earlier step; a brief nobody reads for ux leaves no ux chip; a steer that stamps the brief mark is caught; a pane that starts a turn leaves its hold standing; an arm row nobody parses reaches no prompt; a refused list nobody tests refuses nothing; a ceiling nobody reads compacts nothing"
  else
    bad "mod send/ack planted defect" "the driver did not show the stuck chip: $out"
  fi
fi

# ---------------------------------------------------------------------------------------------
echo "orchestrator template — Codex arm off by default, Claude reads every scope (6.1.23)"
if pkg_only "orchestrator template default"; then
  armRows="$(awk -F'|' '/^## Cross-vendor arm/{t=1;next} t&&/^## /{t=0} t&&$2~/^ *(ticket|spec|integration) *$/{gsub(/ /,"",$2);gsub(/ /,"",$3);printf "%s=%s,",$2,$3}' "$ROOT/harness/.agents/orchestrator.md")"
  if [ "$armRows" = "ticket=no,spec=no,integration=no," ]; then
    ok "a new project's orchestrator.md ships with the Codex arm off at ticket, spec and integration; the Claude lenses read each scope"
  else
    bad "orchestrator arm default" "template rows: $armRows (want ticket=no,spec=no,integration=no,)"
  fi
fi

echo "check-requirements — Orca alone is a host (6.1.21)"
# An Orca-only machine read [MISS] herdr twice and exited 1, though Orca is a host since 6.1.0.
if [ -f "$ROOT/check-requirements.sh" ]; then
  CRB="$TMP/cr-bin"; CRH="$TMP/cr-home"; mkdir -p "$CRB" "$CRH"
  printf '#!/bin/sh\necho 1.4.269\n' > "$CRB/orca"; chmod +x "$CRB/orca"
  orcaOnly="$(cd "$TMP" && REX_BLOCK= HOME="$CRH" PATH="$CRB:/usr/bin:/bin" bash "$ROOT/check-requirements.sh" --runtime "${ASTRALER_SELFTEST_RUNTIME:-claude}" 2>&1 || true)"
  noHost="$(cd "$TMP" && REX_BLOCK= HOME="$CRH" PATH="/usr/bin:/bin" bash "$ROOT/check-requirements.sh" --runtime "${ASTRALER_SELFTEST_RUNTIME:-claude}" 2>&1 || true)"
  if says "$orcaOnly" "as the terminal host" && ! says "$orcaOnly" "[MISS] herdr" && says "$noHost" "[MISS] no terminal host"; then
    ok "an Orca-only machine passes the host check with no herdr MISS; a machine with neither host is a MISS"
  else
    bad "check-requirements host" "orca-only: $(printf '%s' "$orcaOnly" | grep -iE 'herdr|orca|host' | head -3) / no host: $(printf '%s' "$noHost" | grep -i host | head -1)"
  fi
fi

# ---------------------------------------------------------------------------------------------
echo
if [ "$FAIL" -eq 0 ]; then
  echo "selftest: $PASS passed, 0 failed ($LAYOUT layout, $SKIPPED package-only section(s) skipped)."
  exit 0
fi
echo "selftest: $PASS passed, $FAIL FAILED ($LAYOUT layout, $SKIPPED package-only section(s) skipped)"
printf '%b' "$FAILED"
echo
echo "Each case above is an invocation shape this package has shipped a defect in. A failure"
echo "here is a regression of a real one, not a hypothetical."
exit 1
