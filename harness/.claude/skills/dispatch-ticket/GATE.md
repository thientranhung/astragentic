# Gate mechanics — a QA gate in an observable pane

Thomas-only. A gate is a reviewer that reads or walks an artifact it did not write, in a pane the owner can watch. These are the mechanics every gate pane shares. `dispatch-qa-walk` adds what a walk needs on top. The method document (`.agents/roles/qa.md`) owns the report schema.

## 1. The brief — QA knows only what you send

A context-starved reviewer judges "clean", never "right". The prompt carries:

- **Artifact** — the base ref and branch, or the reviewed SHA. A verdict is valid only for its SHA.
- **Ticket or spec path** and its acceptance criteria.
- **Owner intent, one paragraph** — what the milestone is for, plus the must-not-break floors. Intent left out of the brief is invisible to the reviewer.
- **UI work** — the design-guidelines pointer and the Builder's browser-verify evidence.
- **`$GATE_FILE`** as an absolute path, and an explicit "stay inside this worktree" line.

## 2. Dispatch

**Resolve `<artifact-key>` first.** It names the tab, the worktree directory, the pane, the agent and the report filename. It is the ticket ID, or the spec or integration-round slug when no ticket is the subject.

**A gate always runs as a pane of this session's host** (Orca: `ORCA.md`, the same block with `orca terminal create --command`). If you cannot create one (herdr unreachable, the workspace not nameable, no launcher for the `qa` row's runtime), STOP and tell the owner. A subagent shares your session, so it is not an independent review. A gate nobody can observe is trusted on your word, which is the thing the gate exists to remove.

**The only question is whether you can name the workspace this gate belongs to.** An ambiguous workspace is a STOP. `herdr tab list` answers a different question: a daemon answering proves the daemon is up, not that a workspace is nameable.

**Pane mechanics.** QA gets its own tab `qa:<artifact-key>` and its own **detached** worktree at the reviewed SHA, in the same workspace. Sharing the Builder's worktree destroys independence.

**Rex (`REX_BLOCK`):** keep all gate-file and detached checkout setup through the HEAD
check below. Use [Rex workers](SKILL.md#rex-workers)
using `qa`, `qa:<artifact-key>`, the detached path and a plain-text brief containing `Mode:`
and the unique absolute `$GATE_FILE`. OMP is interactive by default; Claude uses print.
For a ticket, use the exact ticket ID as artifact key. Require `Mode: walk|probe|verify`,
`Reviewed: <full SHA>` and one `Verdict:` line in the report. Dispatch after approval.
On `answered`, collect and verify the actual file per §3; `answer` cannot replace it.
Skip mod bells and interactive follow-ups. Re-dispatch corrections with a fresh token.
After collection stop any app you started, confirm the Rex worker has exited instead of
closing a Herdr tab, then apply §4's worktree checks.

```bash
# --- gate-file setup: FAIL-CLOSED, and the path is unique to THIS dispatch ---
set -euo pipefail            # pipefail is REQUIRED: without it a failed od leaves the token empty
GATE_ROOT="${TMPDIR:-/tmp}/astraler-gates"
case "$GATE_ROOT" in /*) ;; *) echo "STOP: TMPDIR is not absolute"; exit 1 ;; esac
REPO_ROOT="$(git rev-parse --show-toplevel)"
case "$GATE_ROOT/" in "$REPO_ROOT"/*)
  echo "STOP: TMPDIR lies under the repo, cleanup would delete the report"; exit 1 ;;
esac
mkdir -p "$GATE_ROOT"
chmod 700 "$GATE_ROOT"                             # explicit, not inherited
GATE_TOKEN="$(od -An -tx1 -N8 /dev/urandom | tr -d ' \n')"   # unique per dispatch
[ ${#GATE_TOKEN} -eq 16 ] || { echo "STOP: bad gate token"; exit 1; }
GATE_FILE="$GATE_ROOT/<artifact-key>-<short-sha>-$GATE_TOKEN.md"

git worktree prune                         # clear stale registrations
git worktree add --detach \
  <repo-root>/.claude/worktrees/gate-<artifact-key> <reviewed-sha>
git worktree list          # verify the exact path before anything uses it
git -C <gate-worktree> rev-parse HEAD      # must equal <reviewed-sha>, a mismatch is STOP
# Herdr only from here; Rex and Orca use their host adapters instead.
herdr tab create --workspace <workspace-id> --label "qa:<artifact-key>" \
  --cwd <gate-worktree> --no-focus
herdr pane rename <returned-root-pane-id> "qa:<artifact-key>"
herdr pane get <returned-root-pane-id>    # foreground_cwd gate, a mismatch is STOP
herdr agent start "qa-<artifact-key, lowercased>" --pane <returned-root-pane-id> --timeout 60000 \   # agent names take no uppercase and no ":" (dispatch-ticket § Agent names)
  --kind <qa row: Runtime> -- <flags after executable from scripts/astra-launch.py qa --argv-only>
```

**On Herdr and Orca, QA runs on `claude`, `agy`, or `codex` per the `qa` row in `.agents/orchestrator.md`.** Resolve the runtime argv with `python3 scripts/astra-launch.py qa --argv-only` and follow the matching adapter (`dispatch-ticket-claude`, `dispatch-ticket-agy`, or `dispatch-ticket-codex`); any runtime outside `claude`, `agy`, or `codex` (or a missing adapter) is a STOP. On Herdr, `--kind <claude|agy|codex>` supplies the executable, so the argv after `--` omits it — pasting the executable after `--` launches `claude claude …` and runs the first turn on the prompt "claude" with no brief (measured once, 2026-11-01); confirm `herdr agent wait` landed in `idle` or `ready` (not `blocked`) before briefing. On Orca (`ORCA.md`), launch with `orca terminal create --worktree "path:<base-checkout>" --title "qa:<artifact-key>" --json --command "cd <gate-worktree> && <runtime-argv>"` (adding `ASTRA_DISPATCH=qa:<artifact-key>` on Claude) and wait for `--for tui-idle` (STOP on `blockedReason: "agent-trust-workspace"`).

Every check in that block is fail-closed:

- **Absolute, and not under the repo.** A repo-internal `TMPDIR` puts the report inside a checkout that cleanup deletes, and the report dies with it silently.
- **`mkdir`, `chmod` and the token are STOPs**, not best-effort. A tolerated failure is setup that "ran" without landing.
- **`pipefail` and the length check keep the token from becoming empty.** An empty token collapses the path back to the deterministic form the token exists to prevent.
- **The token is the whole freshness mechanism.** The path cannot pre-exist, so a file at it proves this dispatch wrote it. No mtime comparison, no BSD versus GNU `stat`. Two dispatchers gating the same SHA get different paths.

The pane form needs QA to write exactly one file outside every checkout, so a runtime that denies all writes cannot serve a gate pane. That is a misconfigured row to raise with the owner. A gate runs without `--dangerously-skip-permissions`.

**Deliver the brief according to runtime and host.** On a Claude root + Claude QA pane, send one `SendMessage` with the brief as plain text: QA has no slash command, so no line opens with `/` (a `/astra-qa-walk` first line fails `command-failed`, nizzy 2026-11-28, 2 of 2); the pane answers `RECEIVED` and records the brief's `Mode:` line. On **Agy or Codex QA panes** (and any Orca gate pane without the mod), use **brief-by-file**: write the full brief outside the gate worktree (e.g. `<repo-root>/.astraler/state/briefs/qa-<artifact-key>.md`, naming `.agents/roles/qa.md`, `.astraler/project/overlays/qa.md`, and `$GATE_FILE`), then deliver the one-line pointer (`dispatch-ticket-agy`, `dispatch-ticket-codex`):

```bash
# Herdr (Agy, Codex, or a Claude gate pane without the mod):
herdr agent prompt qa-<artifact-key> "Read <brief-path> completely and carry it out."
# Orca (Agy, Codex, or any non-mod gate pane — two calls to avoid >1,260-char drop):
orca terminal send --terminal <handle> --text "Read <brief-path> completely and carry it out." --json
orca terminal send --terminal <handle> --enter --json
```

Agy and Codex QA panes never write to `.astraler/state/dispatch-record.json` (track lane metadata in `.astraler/state/lanes/qa-<artifact-key>.md`). On Claude, a peer message to a session that runs under permissions is held for approval on its side, and the sender gets `success: true`. The pane sits idle, which reads exactly like a gate that started and found nothing. `herdr agent prompt` (or Orca `terminal send`) is typed input and crosses no permission boundary. On Herdr it addresses the pane by agent name, so the launch must register one.

## 3. Collect the report

**The pane cannot carry the report.** A pane read returns only the visible row count and still reports success. Gate reports routinely run past 300 lines.

- **QA writes the full report to `$GATE_FILE`**, the absolute path you created and named.
- **QA prints to the pane only** the verdict line, the blocking and non-blocking counts, and one line per blocking finding. That keeps the gate observable.
- **You copy `$GATE_FILE` into the gate history and verify it before cleanup.**

The report lives outside every checkout because you delete the gate worktree at cleanup. It lives under `${TMPDIR:-/tmp}` rather than bare `/tmp` because `$TMPDIR` is per-user `0700` on macOS and `/tmp` is world-readable. Reports quote code and production measurements, so `no-secrets-in-exports` binds them.

```bash
# after the pane reports, BEFORE any cleanup, all fail-closed
set -euo pipefail
test -s "$GATE_FILE"                                          # exists and non-empty
GATE_HISTORY="$(git rev-parse --show-toplevel)/.astraler/state/gate-history"
mkdir -p "$GATE_HISTORY"
DEST="$GATE_HISTORY/<artifact-key>-<mode>-<short-sha>.md"   # mode: walk | probe | verify | arm — two QA modes on one SHA are two runs
# Rex OMP QA uses the first nine characters of the full Reviewed SHA here.
[ -e "$DEST" ] && { echo "STOP: $DEST exists, a concurrent gate on the same artifact, mode AND SHA; take it to the owner"; exit 1; }
cp "$GATE_FILE" "$DEST"
test -s "$DEST"                                               # MUST pass before cleanup
cmp "$GATE_FILE" "$DEST"
# For Rex, Agy or Codex, also publish the report where the merge gate reads it:
mkdir -p "$(git rev-parse --show-toplevel)/.astraler/state/lanes"
cp "$GATE_FILE" "$(git rev-parse --show-toplevel)/.astraler/state/lanes/qa-<artifact-key>.md"
cmp "$DEST" "$(git rev-parse --show-toplevel)/.astraler/state/lanes/qa-<artifact-key>.md"
rm -f "$GATE_FILE"                                            # only what THIS dispatch made
```

**The destination is deliberately not tokenized, so it refuses to overwrite.** The gate history answers "why did we merge this SHA" months later, and a hex blob per filename would damage that. An existing destination means two gates converged on one artifact and SHA, which is the owner's call.

**A missing or empty file is a failed gate: re-dispatch.** A fresh dispatch takes a fresh token. A verdict you cannot read in full is not a verdict, and there is no subagent to fall back to. A gate pane's `idle` is a bell, so collecting the file is what ends the gate.

**The turn end arrives by the record, not by message.** A gate pane is briefed by `herdr agent
prompt` and runs under permissions, so its mod has no dispatcher address and a direct message
would be held on the mode boundary. At each turn end the pane writes `turn_end_pending` on its
`qa:<artifact-key>` entry and your mod rings it within the 30-second poll, worded as a gate
pane's turn end. That bell says the pane stopped; the verdict is `$GATE_FILE`. Reading the pane
with `herdr-watch-terminal.sh` is a second path, not a requirement.

**A follow-up to a gate pane is typed input, never a message or a keystroke** (9.0.5). A Claude QA
pane runs under permissions: a `SendMessage` that reaches it mid-turn waits on a "Held message"
dialog, and one it sends waits in your session for the owner's approval. Send a correction or a
steer with `herdr agent prompt <its agent name> "…"` (Orca: `terminal send`). Do not
`herdr pane send-keys` into the pane: Down Enter on that dialog approves a permission prompt that
is the owner's, and the mod refuses it on a recorded QA pane. The pane sends you nothing either:
its mod refuses the model's sends, and its last words come with the record's bell. Measured,
inception 2026-12-09, 9 QA runs: 16 send-keys approvals by the dispatcher, 12 QA sends to
Thomas held for the owner.

**Evidence goes to files. Panes and replies carry pointers and headlines.** A verdict held only in your context dies at the next compaction.

## 4. Cleanup

Thomas's, after the report. Collect and verify `$GATE_FILE` first, then `herdr tab close <gate-tab-id>`, confirm the pane is gone, then `git worktree remove <gate-worktree>`, plain and never `--force`. A read-only reviewer writes nothing inside the tree, so the remove succeeds. A refusal is a signal: git refuses only on modified or untracked files, so inspect what was written before anything else. A gate that starts an app (`dispatch-qa-walk`) is the exception and has its own ordered cleanup.
