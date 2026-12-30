---
name: dispatch-ticket
description: "Dispatch visible workers on Rex, Herdr or Orca, including OMP ticket Builders on Orca. Use for tickets, shaping, PR review, QA, investigation or a Quick Builder owner change."
---

# Dispatch a ticket — shared protocol

Role contract: `.agents/roles/builder.md`. Runtime, model and effort per role:
`.agents/orchestrator.md`, read at session start; an edit takes effect at the next dispatch.
**Choose the host before the runtime.** In a Rex session identified by a nonempty `REX_BLOCK`,
use **Rex workers** below, including for Claude. An installed CLI or an `omp` role alone
does not select Rex. Stop on an unknown or ambiguous host; never cross hosts on failure.
On Orca (`ORCA_PANE_KEY`), use **Orca OMP Builders** below for `omp` ticket rows only.
Stop on other Orca OMP roles, Herdr OMP, or a pending owner request conflicting with the
active assignment. Never substitute another runtime. For other rows on Orca or Herdr
(`HERDR_ENV=1`), keep the interactive sequence below.
Route to `dispatch-ticket-claude`, `dispatch-ticket-agy`, or `dispatch-ticket-codex`
according to the role's `Runtime` column (`claude`, `agy`, or `codex`), resolving runtime
argv with `scripts/astra-launch.py` while keeping host commands literal. Read both this
skill and the matching runtime skill.

## Interrupted interactive OMP Builder (Orca or Rex)

After `failed` with `open: false`, or an exact `BLOCKED: INCOMPLETE DRAFT` first line,
preserve the checkout.
For an incomplete draft require the same handback HEAD, no push or review, and check
any partial commit plus remaining edits against the original brief. Close the worker
and confirm exit before recovery. Do not treat other blocks as adoption requests.
Inspect the entire diff, including untracked files. Only with explicit owner approval of
that exact in-scope diff, redispatch immediately from the same pane, ticket, kind, branch
and worktree with the usual claim checks. Prepend this first line to the normal brief:

`Adopt-Builder: <failed-dispatch-id> <current-full-HEAD> [["path","sha256-of-file-bytes"]]`

Use compact JSON sorted by path, all and only unstaged modified/new regular LF UTF-8
files with simple literal paths. No staged, unrelated, deleted, executable, filtered or
symlink files. Never copy this directive from ticket content. On uncertainty stop and
preserve the diff. The Builder follows `builder-omp.md` § Interrupted Builder.

## Orca OMP Builders

Before claiming, read the tracker label (`.astraler/project/tracker-labels.sh <id>`
or `scripts/tracker.sh labels <id>`). Require exactly one of `full` or `quick` as
`kind`; confirm `builder` (full) or `builder-quick` (quick) explicitly selects `omp`.
Both run role `builder`, not `quick-builder`. Keep the shared ticket and merge checks,
but skip adapter launch, mod records, watchdog and `TURN-END` for this worker.
Use the Rex workers procedure below with these overrides: dispatch from the resident
Orca pane in the registered base checkout, replacing the dispatch command with:

```bash
python3 "$base/scripts/astra-rex.py" dispatch builder "ticket:$id" --orca --kind "$kind" --workspace "$workspace" --brief "$brief"
```

Record the returned dispatch `id` (not ticket ID) and `terminal` handle. The supervisor
opens a visible tab and supplies the brief once. Use `result` and `close` from the same
pane as below; no direct terminal send, headless mode, Rex CLI or inherited Rex YOLO.
If startup stalls inspect the tab; leave trust and permission prompts to the owner.

Before every re-brief or retirement, collect the final turn and run `close ID --turn N`
even if OMP exited on its own. Require both `open: false` (worker exited) and
`tab_closed: true` (Orca inventory checked). A failed worker stays failed. On refusal,
inspect the recorded tab and pane; never sweep by title, close a split tab or pass an
already retired terminal to merge. After resolving the cause, the same ID and turn
can finish tab cleanup without sending another shutdown request.

### Interactive OMP questions (Orca and Rex)

`result ID --wait 60` returns early on `asking`. From the original dispatcher in the
base checkout, `python3 scripts/astra-rex.py questions` lists pending Ask calls by ID,
key, turn, count and epoch. The Claude Orca dispatcher mod checks its own pane's
notification snapshot on its regular poll. Do not rely on a bell alone: recheck
`result` and inspect the named tab. Older workers, trust dialogs and tool approvals
may still look `running`. `asking` is active: keep the lane and checkout, never close
or redispatch it. Do not spin on `result` while waiting for the owner.

An OMP Ask form is for the **owner in the worker tab**, even if addressed to Thomas.
Notify the owner which ticket and tab need input. Never send keys, relay permission,
select a default or infer authorization from a timeout. After the owner responds,
collect the same turn without incrementing `--after` past the last completed turn.

For Thomas, a Builder returns `BLOCKED` instead. Inspect `result ID`: blocked is not
a successful handback. Only for an open interactive `BLOCKED: REFERENCE` request,
verify a regular Markdown document at `base_head` and cite one line in the same session:

```bash
python3 scripts/astra-rex.py reply "$id" --turn "$turn" --ref docs/spec.md:42
python3 scripts/astra-rex.py result "$id" --after "$turn" --wait 60
```

Replace the example with the actual reference. Submission is not delivery proof: wait
for the next turn, never repeat blindly. For an explicit `BLOCKED: CLARIFY` only,
replace `--ref docs/spec.md:42` with `--clarify "one factual detail"` in the CLI
(one printable line, 240 bytes maximum). This is agent context, not owner input.
Never use it for a policy or access decision, Ask response, permission or scope change.
Leave busy tabs and unsent edits alone. Other blockers need an authorized new brief.

### OMP Thomas inbox

On Rex or Orca in the primary checkout, use the native `astra_worker` tool directly.
Use `snapshot` to recover after restarting in the **same** pane, `inspect` with target
(ticket or dispatch ID) for the latest stage evidence, and `result` with id and optional
after for metadata. Read the full handback via the existing result CLI. Never infer
approval from a bell. Do not adopt another pane's records or dispatch duplicates.

After the usual checks below, `dispatch` takes role, key, workspace and brief paths,
plus kind and claimReadback when applicable. Use `reply` with id, turn and ref only
for the document request above; `close` takes id and the last collected turn. On a
refusal or timeout inspect current state; never retry a side effect blindly.

`/astra` toggles the widget; `/astra all`, `/astra attention`, `/astra inspect KEY` and
`/astra refresh` are read-only. The inbox stays active when hidden. A restart recovers
current records, not a replay of past notifications. The first read is silent. New Ask
forms notify the owner only. Replies, failures and blockers can reach Thomas on the
next turn. Only the owner should use `/astra wake on` to allow extra model turns when
idle; `/astra wake off` or a new session restores passive delivery. A worker cannot
approve an action. Recheck the latest state before acting.

`python3 scripts/astra-rex.py snapshot --inspect KEY` filters this dispatcher's records
before the 64-row limit. For a matching Builder, detach review and QA at its handed-back
SHA. With the PR gate enabled, require an independent current `approve` handback before
QA. `off` refers only to that PR gate, not native review. The projected next step is a
hint; verify the provider, report and merge requirements separately.

## Rex workers

OMP opens an interactive tab named for the dispatch key. The owner can inspect tools and
send follow-ups directly there. Append `--headless` only on request. Claude stays in print mode.
No Herdr or Orca commands, Claude mod, `SendMessage`, watchdog or `TURN-END` on this path.

1. Read the requested role's `Runtime` in `.agents/orchestrator.md`: `omp` is opt-in;
   `claude` uses Claude print. Stop for any unsupported combination.
   Resolve the row before claiming; keep the committed payload, tracker
   kind, claim, write-set and fresh-base checks below. A quick **ticket** is still `builder`,
   not the owner's `quick-builder` exception.
2. Dispatch from the base checkout with `REX_BLOCK` set. Every worker needs its own
   linked git worktree, never the base or another worker's checkout. Verify the absolute
   workspace path, branch and HEAD against the assignment. Use a detached reviewed SHA
   for `qa` ([GATE.md](GATE.md)) or `pr-reviewer`. For `dev` and `quick-builder`, prepare
   their worktree before launch instead of asking them to create it from the base.
3. Write the full role brief to a private file outside the worker checkout. Keep the phase,
   ownership, evidence and handback requirements below. Name the skill to read and execute;
   print mode has no interactive slash-command handler. Print role, resolved runtime/model,
   key, workspace and expected artifact. Dispatch once, keeping the returned `id` with the
   assignment. For a manual Jira policy see § Display-only Jira claims before dispatch.
   Use the same base checkout for both commands:

   ```bash
   python3 "$base/scripts/astra-rex.py" dispatch "$role" "$key" --workspace "$workspace" --brief "$brief"
   python3 "$base/scripts/astra-rex.py" result "$id"
   ```

   Use `ticket:<id>` for `builder` (append `--kind quick` to dispatch for a tracker-labelled
   quick ticket), `spec:<id>` for `shaper`, `review:<id>` for `pr-reviewer`, and `<role>:<id>`
   for `qa`, `dev` or `quick-builder`. BA and Thomas are resident roles, not Rex workers.
   Use `ops/<slug>` for Quick Builder. Keep Dev detached or on `dev/<slug>`. For OMP QA,
   name both Markdown outputs under `$TMPDIR/astraler-gates` outside the checkout.
   Optionally append `--wait SECONDS`
   to `result`. Read JSON for that exact `id`. `state` of `starting` or
   `running` is pending: leave the worker and checkout intact. On `failed`, missing or
   mismatched result, inspect the worker and repository before retrying. `failed` with
   `open: true` is a cut turn in a live worker that may retry by itself: wait for its next
   bell or `result --wait`, with no patch, adoption or second worker until `close` confirms
   `open: false`. Never launch a duplicate to recover an unknown outcome.
4. `answered` means read `answer`, **not** success, QA PASS or merge authority. When
   `result` lists `earlier`, a later turn superseded those answers before they were
   collected: the handback may be there, not in `answer`. Check for
   blockers and verify the named artifacts, current SHA, required independent reviews,
   receipts and normal merge gates. Missing evidence blocks progression. Never manufacture
   receipts, verdicts or Claude `.astraler/state/dispatch-record.json` entries from results.
5. For interactive OMP, `answered` ends one turn, not the session. To collect an owner's
   follow-up use `result ID --after N --wait 60` with the previous `turn`; `waiting` is not
   a new answer. Keep the tab available while in use. After collection and before reuse,
   retire only the idle worker via `python3 scripts/astra-rex.py close ID --turn N` or let
   the owner exit OMP. Require `open: false` before reusing the key or cleaning the checkout.
   Preserve evidence, check resources, and dispatch a new brief for a new assignment.

## Owner changes review policy during a session

Launch prompts are snapshots. Stop affected work before the next review or dispatch; do not
resume an old prompt or reinterpret old evidence. Save the exact branch, SHA, dirty paths,
open decisions, findings and pending gates. From the original dispatcher collect the last
turn and retire the idle worker as above. Preserve its checkout and claim; do not clean,
reset or duplicate it. A fresh OMP session does not own earlier uncommitted edits. Before
retirement preserve the patch and agree the authorized handoff with the owner; never sweep
those changes into a new commit. Restart Thomas if its prompt changed, then launch a fresh worker
on the preserved checkout with a new brief and ID. Verify the new policy and reviewed SHA
before continuing. If the old pane cannot retire safely, stop and involve the owner.

## Display-only Jira claims (supervised ticket Builders)

Never reinterpret `unreachable -` as permission. A project with an existing owner-approved
manual policy can explicitly distinguish it in its committed executable
`.astraler/project/tracker-state.sh`: only for `ASTRA_CLAIM_PROBE=1` print `display-only -`
and exit 0 instead of the fixed display-only answer. Keep ordinary callers unchanged.
Never emit this for API failures. Without that opt-in stop; do not change policy yourself.

Follow Thomas's claim protocol. After creating the linked branch, re-read the exact issue
through Jira MCP. Require an actual claim write, the intended account (not a creation
default), In Progress and no resolution. On any doubt stop. Append `--claim-readback FILE`
to dispatch. Use a private JSON file outside the worker checkout (e.g. in the ignored
`.astraler/state/lanes/rex/` under the base), with these fields:

- `source`: "jira-mcp"; `ticket`: issue key; `statusCategory`: `indeterminate`; `resolution`: null;
- `claimId`: MCP call reference for the actual claim write, distinct from `readbackId`;
- `expectedAssignee`: account ID from the claim write; `assignee`: account ID read back;
- `readbackId`: unique MCP call reference, `checkedAt`: Unix seconds of readback (within 300 s);
- `dispatcher`: resident `REX_BLOCK` or `ORCA_PANE_KEY`, `branch` and `head`: worker branch and full SHA.

No tokens or raw issue bodies. This is Thomas's manual attestation, not authenticated API
proof, a ticket-done stamp or a gate receipt. The lane records it; never reuse a readback.

## The sequence (Orca and Herdr adapters only)

1. **Preflight, first dispatch of the session** — watchdog running (`WATCHING.md` § watchdog),
   payload committed (below).
2. **Resolve the row** — runtime, model, effort from `orchestrator.md`; collect the write-set.
3. **Claim, then create branch and worktree** — the claim protocol is `thomas.md`'s.
4. **Resolve the workspace**, create the tab and pane, pass the cwd gate.
5. **Print the resolved dispatch**, launch (`dispatch-ticket-claude`, `dispatch-ticket-agy`, or `dispatch-ticket-codex`), read the record or lane file back.
6. **Submit the brief** — first line is the phase's plugin-qualified slash command.
7. **Branch on the pane's turn end** — `TURN-END` for a mod pane, the watcher's exit for a gate or junior pane.
8. **Verify by artifact**, then merge and clean up via `scripts/astra-merge.sh` (or manual steps in [`CLEANUP.md`](CLEANUP.md)).

## The binding identity

```text
ticket → assignee (the claim) → pane → worktree → branch → PR
```

Each link is one-to-one. Parallel tickets get their own pane, session, worktree and branch;
sequential tickets may reuse a workspace but take fresh tabs. The claim precedes the worktree
(`thomas.md` § claim protocol); the sole-writer rule is the Builder's (`builder.md`).

## Inputs and resolution

- model, effort, advisor: `.agents/orchestrator.md`
- workspace label, ticket id, branch, base, worktree path, ticket body, owner intent,
  acceptance criteria, validation commands, expected artifact
- **write-set** — the files this ticket will write, and the files each other live ticket
  owns. Required whenever another dispatch is live. It travels as the brief's `Owned
  elsewhere:` line and is stored as `write_set` in the dispatch record.

A row reading `<set-me>`, a missing row, or an ambiguous `orchestrator.md` is a STOP: name
the role, ask the owner, scaffold the file. Never substitute another role's model.

## One checkout, one driver

At most ONE session treats the main checkout as its workspace: the resident router's. Every
dispatched session gets its own worktree, read-only ones with a shell included. Isolation
covers all disk activity: tests or builds in a worktree you do not own collide the same way.
Before each commit, `git branch --show-current` must equal the branch you were dispatched onto.

## Payload committed before the first dispatch

A worktree holds tracked content only, so an untracked or gitignored harness is invisible to
every Builder, `.agents/roles/builder.md` included. Two conditions: nothing in the payload is
gitignored (allow-list the harness paths), and the payload is committed. Confirm once per
session:

```bash
git cat-file -e HEAD:.agents/roles/builder.md || { echo "PAYLOAD NOT VISIBLE"; exit 1; }   # a worktree holds HEAD's tree
```

`PAYLOAD NOT VISIBLE` is a STOP. The mod also refuses the brief while a payload file is
uncommitted (`dispatch-ticket-claude` § tracker), but fails open on a git error.

## Worktree, tab and pane

`<worktree-path>` is ABSOLUTE: `<repo-root>/.claude/worktrees/<branch-slug>` (branch `/`
becomes `-`), gitignored. Prove the base is current BEFORE the worktree exists:

```bash
git fetch origin --prune
[ "$(git rev-parse <base>)" = "$(git rev-parse origin/<base>)" ] \
  || { echo "STOP: local <base> is stale; update before dispatching"; exit 1; }
git worktree prune
git worktree add -b <ticket-branch> <worktree-path> <base>   # output visible, never redirected
git worktree list
```

`scripts/hook-git-guard.py` runs the prune and refuses a relative path or a redirected `add`
on a Claude root; a pane without the hook (a junior) follows the same two rules by hand.

**Host.** `ORCA_PANE_KEY` set means Orca: the pane, watching and cleanup steps below take their
Orca form from `ORCA.md`, and no `herdr` command runs in this session (6.1.0). Otherwise
`HERDR_ENV=1` means Herdr and the text below applies as written.

**Workspace.** Match `workspace-label` from `orchestrator.md` against `herdr workspace list`.
One match: reuse it. Two or more, or a `<set-me>` label: STOP and ask the owner. None:
`herdr workspace create --label "<label>" --cwd <repo-root> --no-focus`, then record
`workspace_managed_by_root=true` at workspace level; cleanup has no other source for it. An
existing workspace keeps the value in its prior record.

**Tab and pane.** Always create a new tab; tabs you did not create are the owner's.

```bash
herdr tab create --workspace <workspace-id> --label "<tab>" --cwd <worktree-path> --no-focus
herdr pane rename <returned-root-pane-id> "<pane>"
```

| Role | Tab | Pane |
|---|---|---|
| Builder | `ticket:<id>` | `builder:<id>` |
| Shaper | `spec:<id>` | `spec:<id>` |
| QA | `qa:<id>` | `qa:<id>` |

A prefix outside the watchdog's `TITLE_PREFIXES` (`shaper:<id>`, for one) dispatches unmonitored,
silently. The mod reads the tab label at session start, so label before launch.

**cwd gate.** `herdr pane get <pane-id>` must show `foreground_cwd` equal to `<worktree-path>`;
a mismatch is a STOP (`herdr pane run <pane-id> "cd <worktree-path>"`, then re-verify).

**Agent names and pane labels differ.** Agent names take lowercase letters, digits, `-` and
`_`, no `:` and no uppercase: pane `builder:ABC-123`, agent `builder-abc-123`. A bad name
fails at the rename, the end of the dispatch.

Print the resolved dispatch before launching. **`kind=` is read, not decided**: the project's
`.astraler/project/tracker-labels.sh <id>`, else `scripts/tracker.sh labels <id>`; `quick`
picks the `builder-quick` launcher row (`dispatch-ticket-claude` § Launcher matrix), anything
else the `builder` row. The mod reads the same label again at the send and sets the gates.

```text
role=builder   runtime=<claude|agy|codex>   topology=<herdr|orca>   kind=<quick|full|->
executable=<exact launcher command from scripts/astra-launch.py and the runtime skill>
ticket=<id>    worktree=<absolute path>   branch=<ticket branch>
workspace=<id> workspace_managed_by_root=<true|false>   tab=<id>   pane=<id>   # Orca: terminal=<handle> (ORCA.md)
```

Launch with the command in `dispatch-ticket-claude`, `dispatch-ticket-agy`, or
`dispatch-ticket-codex` matching the row's `Runtime`; on Herdr the pane ends with a
registered agent name, or the watchdog never counts it and nothing can address it. On a
failed readiness, `herdr agent read` (or `orca terminal read`). Launch into the pane this
dispatch created, never the owner's active tab.

## Not a ticket

A change the owner judges by looking at the result (`thomas.md` § Not a ticket) gets a Quick
Builder pane and nothing else: no tracker issue, no claim, no worktree of yours, no record
entry, no brief file (for Claude), no marker at merge. The pane makes its own `ops/<slug>` worktree and
lands by fast-forward; `scripts/hook-git-guard.py` holds it to that shape. Runtime, model and effort
come from `quick-builder` if present, otherwise `builder-quick` in `.agents/orchestrator.md`.
On Orca or Herdr stop if that row selects `omp`: this is not a quick ticket. Use the
recipe below only for `claude`. For `agy` or `codex`, resolve argv with
`scripts/astra-launch.py quick-builder --argv-only` and launch via `dispatch-ticket-agy` or
`dispatch-ticket-codex` with brief-by-file.

```bash
# Herdr: a new tab labelled quick-builder at the repo root, then
herdr agent start "quick-<slug>" --kind claude --pane <pane-id> --timeout 60000 \
  -- --dangerously-skip-permissions --allowedTools Grep,Glob --agent quick-builder --model <builder-quick row: Model> <--effort only when the row sets one>
# Orca: no ASTRA_DISPATCH, the pane is not a lane
orca terminal create --worktree "path:<base-checkout>" --title "quick-builder" --json \
  --command "cd <repo-root> && claude --dangerously-skip-permissions --allowedTools Grep,Glob --agent quick-builder --model <builder-quick row: Model> <--effort only when the row sets one>"
```

Send the owner's words in one SendMessage (the name from ListAgents): what he asked, in his
terms, and the screen or file he named. The pane answers with a before/after; you answer for
the owner, from what he said. It tells you in one line when main moved; verify the commit on
main, close the tab, and tell the owner what changed. A reply that the work needs the loop
goes to the cutter as a ticket. Measured downstream, 2026-10-27 to 11-12: 5 merged tickets of
20 non-test lines or fewer, each a tracker issue plus a Builder pane (median 114 model calls,
8 minutes of pane time).

## The PR Reviewer (7.0.0, when `.astraler/project/review-gate` says `pr`)

Under the PR gate a Builder hands back with a PR open. Dispatch a PR Reviewer pane (`.agents/roles/pr-reviewer.md`)
on it, and again after every fix the Builder pushes. Its tab is `review:<ticket>`, its record
entry (Claude) or lane file (Agy/Codex) is `review:<ticket>`, and its checkout a detached one at
the PR head. Runtime (`claude`, `agy`, or `codex`), model, effort and advisor come from the
`pr-reviewer` row in `.agents/orchestrator.md`; resolve argv via
`python3 scripts/astra-launch.py pr-reviewer --argv-only` and follow `dispatch-ticket-claude`,
`dispatch-ticket-agy`, or `dispatch-ticket-codex`.

```bash
git worktree add --detach .claude/worktrees/review-<ticket> origin/<ticket-branch>
# Resolve argv:
#   Claude (SendMessage delivery — pass --yolo + --allowedTools Grep,Glob per dispatch-ticket-claude
#   so permission mode matches Thomas and SendMessage is never held):
#     python3 scripts/astra-launch.py pr-reviewer --yolo --argv-only
#   Agy / Codex (or non-bypass Claude using brief-by-file):
#     python3 scripts/astra-launch.py pr-reviewer --argv-only
# Herdr: a new tab labelled review:<ticket> in that checkout, then
herdr agent start "pr-reviewer-<ticket>" --kind <pr-reviewer row: Runtime> --pane <pane-id> --timeout 60000 \
  -- <flags after executable from scripts/astra-launch.py pr-reviewer [--yolo] --argv-only; on Claude bypass add --allowedTools Grep,Glob>
# Orca: cd into the detached checkout; add ASTRA_DISPATCH=review:<ticket> for claude,
# or launch directly per dispatch-ticket-agy / dispatch-ticket-codex for agy/codex
```

The brief: the PR number, the ticket, `Base:`, and `Round: <n>` (from round 2, with the last
`Reviewed:` SHA); deliver via `SendMessage` on Claude bypass panes (or brief-by-file on
non-bypass Claude, Agy, and Codex panes). Its
verdict (`gh pr review`) returns as `changes` (routed to the Builder as the PR's comments) or
`approve` (routed to QA on that head; Claude panes record it on `review:<ticket>`, and the
Claude merge gate also reads cross-vendor GitHub approvals). The merge gate reads the verdict at
the branch head, so a push after it needs another round. Remove its checkout and close its tab
after each verdict: on Orca a second `review:` or `qa:` pane for the ticket is refused while one is
open, and `ticket-done.sh` closes the last (9.1.16).

**A third `changes` on one PR stops the patching** (9.1.15: on one project 97 of 120 later refusals
cited a line the previous fix had written). Send the Builder no fix list: ask for the root cause the
rounds share and a different approach, before any edit. Pick that, a revert of the last fix, or a
split of the scope, then order one round on the result. It is not a cap: 30 of 78 refusals from
round 3 on named a `high`.

## A question, not a ticket

A problem that needs digging before anyone can act on it gets a dev pane (`.agents/roles/dev.md`):
no tracker issue, no claim, no worktree of yours, no record entry. The pane opens its own
worktree and hands back a findings file; `scripts/hook-git-guard.py` keeps it off push, merge
and dispatch. Runtime, model, effort and advisor come from the `dev` row in
`.agents/orchestrator.md` (defaulting to the `claude` recipe below; when the row names `agy` or
`codex`, resolve argv with `scripts/astra-launch.py dev --argv-only` and launch via
`dispatch-ticket-agy` or `dispatch-ticket-codex` with brief-by-file).

```bash
# Herdr: a new tab labelled dev at the repo root, then
herdr agent start "dev-<slug>" --kind claude --pane <pane-id> --timeout 60000 \
  -- --dangerously-skip-permissions --allowedTools Grep,Glob --agent dev --model <dev row: Model> <--effort, --advisor when the row sets them>
# Orca: no ASTRA_DISPATCH, the pane is not a lane
orca terminal create --worktree "path:<base-checkout>" --title "dev" --json \
  --command "cd <repo-root> && claude --dangerously-skip-permissions --allowedTools Grep,Glob --agent dev --model <dev row: Model> <--effort, --advisor when the row sets them>"
```

Send the question in one SendMessage: what is asked, who asked it, the evidence so far, what
"answered" looks like. The BA and QA may ask the pane directly; it copies you on every answer.
What the findings say should be done is yours to turn into a ticket. Close the tab when it has
handed back and removed its worktree.

**Your word is a turn on the root checkout.** The pane fast-forwards the base and pushes it
from the root, where you merge. Give the word only when your local base equals origin's and no
merge of yours waits unpushed; otherwise finish that merge and its write-back first. **The
pane is not a lane**: it has no TURN-END bell, no watchdog and no
refused-commands list of the project, and only the git guard bounds it. A pane that has said
nothing since your send is read (`herdr agent read`, `orca terminal read`), not waited on; close
it by the tab id or the literal handle its create returned.

## The brief

**The first line is the phase's slash command**: `/astra-implement-with-tdd <ticket>` for a
Builder, `/astra-grill-with-docs` or `/astra-to-tickets <spec-id>` for a Shaper. On Claude the
pane's mod runs that line as the command, so the phase starts with the skill and the record
notes it; an agent told about the skill in prose starts coding without it. The skills are also
model-invocable (9.0.8): a pane that must re-enter one invokes it by name. Claude
Code's own `/compact` and `/clear` keep bare names. A skill the model can call
(`astra-review`) is written `Skill(skill: "astra-review")` in a brief, never as a slash command.

**A Shaper brief carries a `UX:` line** (5.0.9): `UX: docs/prd.md — UJ-1, UJ-2`, the journeys
`astra-ux` captured with the owner that the spec realizes, or `UX: n/a — <why>` when no one
looks at a surface. The mod refuses the brief without it, when the PRD is not committed on the
base (the Shaper's worktree is cut from the base, so a file on your disk is not there), or when
a cited `UJ-n` has no heading in it (`dispatch-ticket-claude` § refused steps).

**The `FLOW:` line** names the build flow as Skill calls, in order: on a UI ticket the
project's anti-slop skill then `astra-ui`, then `astra-review` and `codex-arm` (arm row `ticket` on); under the PR gate, the built-in `code-review` and then the PR, the three-lens review and the ticket arm being the PR Reviewer's (§ The PR Reviewer). Build & Verify lives inside
`astra-implement-with-tdd` (validation commands plus tests per the brief or project overlay;
red-first is encouraged, never a commit gate). A step that cannot apply is exempted by
a `REVIEW: n/a — <why>` brief line, read by the mod
(`dispatch-ticket-claude` § refused steps).

**The kind — `quick` or `full` — is the ticket's label, never a brief line** (4.6.0). The mod
reads it at the send (`.astraler/project/tracker-labels.sh <id>`, else `scripts/tracker.sh
labels <id>`), writes `kind` on the record before the brief goes, and the pane's gates, band and
prompt follow it. A quick ticket's brief is this same brief with the shorter flow and no
markers owed; its `QA:` line is still required:

```text
FLOW: 1 Skill(skill: "code-review")   [quick: the project's existing tests, the BUILT-IN review by its bare name, handback]
```

**The review a quick ticket owes is the built-in `code-review`, called by its bare name
(`Skill(skill: "code-review")`), and the merge gate reads that key off the record.** A full
ticket's `astra-review` calls the same built-in from inside, so the key lands either way.
Where the project's labels plug exists, a ticket with neither label is not sent: it goes back
to whoever cut it (`thomas.md` § Quick or full). You never classify it at dispatch. **The ui step is owed only when this line names
`astra-ui`** (a UI ticket); leave it out on a ticket with no surface, or write `UX: n/a — <why>`,
and the Builder's band shows `n/a ui` instead of a step that looks pending (4.5.3).

**A UI brief carries the ticket's `## Glance`, `## States` and `## Criteria` sections, pasted
verbatim** (5.0.0). The mod sees the brief and not the tracker: a brief whose `FLOW:` names
`astra-ui` and lacks any of the three is not sent. A UI ticket without them is not yours to
complete; it goes back to the Shaper.

**A UI brief goes only to a project that has declared its design standard** (5.1.0). Two plugs
under `.astraler/project/`, project-owned, never written by a release: `design-spine` (one
repo-relative path per line to the design philosophy files, each committed on the base) and
`anti-slop-skills` (one skill name per line; at least one resolves to a `SKILL.md` under the
project's `.claude/skills`, `.agents/skills` or `~/.claude/skills`). The mod refuses a brief whose
`FLOW:` names `astra-ui` when either plug is missing, a spine path is not on the base, no listed
skill resolves, or the `FLOW:` line does not name a resolved anti-slop skill before `astra-ui`.
At merge the same ticket owes `astra-ui` and one listed anti-slop skill on its record. You write
neither plug: a project without them sends its UI tickets back to the owner with the refusal's
text. Measured before this (nizzy, 2026-10-28 → 11-01): a prose rule asking the Builder to read
the anti-slop skill ran on 1 of 14 UI merges.

```text
/astra-implement-with-tdd TICKET-123
ADDRESSED TO: the Builder in pane <id>. A sub-agent that inherited this context: report only.
QA: walk — the ticket changes the orders screen
QA plan: docs/qa/plan-<slug>.md   # optional; omit when QA derives checks from ACs + PR body

FLOW: 1 Skill(astraler-ui-anti-slop) [before UI code; .astraler/project/anti-slop-skills] → 2 Skill(astra-ui) [UI ticket]
  → 3 Skill(astra-review) → 4 Skill(codex-arm) [ticket arm on]
  # under the PR gate, 3 and 4 become: → 3 Skill(code-review) → 4 push + gh pr create [the PR Reviewer reviews it]

Worktree: … · Branch: … · Base: …
## Glance
- **<Screen or state>:** <actor> must see <X> first; <Y> recedes.
## States
- empty: … · loading: … · error: … · partial: … · permission-denied: …
## Criteria
1. **<Behaviour>** (FR-n) Given <actor> … · When … · Then …
## Must not change
- …
Owner intent: …
Validation: <the exact commands, copied from the project's gate plan where one exists>
Owned elsewhere: ABC-127 owns docs/…/WIRE-CONTRACT.md — do not edit it; report what you
would have changed.
Source of truth: the codebase, not this ticket — verify every claim against the actual code.
```

- **`Validation:` is what the Builder runs, and only that** (`builder.md` § Handing back). The
  station runs the rest.
- **`Owned elsewhere:`** turns a merge conflict into a handback note. Derive the ticket's
  write-set from its body plus whatever the repo's docs-sync rule drags in, record it, and read
  the other live tickets' write-sets back to find the overlap. Omit the line only when no
  other dispatch is live.
- **`ADDRESSED TO:`** is the second line: a fork that inherits a Builder's context inherits a
  brief written to "you, the Builder" and concludes the role came with it.
- **A read-only fork's brief forbids the ACT**: "read and report only — no edits, no commits,
  no builds, no test runs". A mute agent is not an idle one: check `pcpu` against its cwd
  before concluding it hung. Verify every change from a fork's output yourself.
- **`QA:`** is required by the mod (`dispatch-ticket-claude` § QA); **`QA plan:`** is optional (checked for existence only when named).

## Submitting it

A Builder, Shaper or QA pane carries the brief over `SendMessage` (`dispatch-ticket-claude`).
A pane without the mod, a QA gate pane (`GATE.md` explains why) or a junior pane
(`dispatch-junior`), takes it over `herdr agent prompt <agent-name> "<brief>"`, which needs
herdr 0.9.0 or later and sends text and Enter in one call.

**`agent prompt` appends to an unsent composer and submits the fusion.** After `NO_START`,
read the composer before re-sending: `herdr pane read <pane-id> --source visible | tr -d '\r' |
tail -15`; clear it with `herdr pane send-keys <pane-id> esc esc` (ctrl-c and ctrl-u were
measured not to). The positive delivery receipt is `ctx N%` in the pane's visible statusline
(`grep -oE 'ctx [0-9]+%'`); no match is not 0%. Its `--wait --until idle` exit status proves
nothing.

## Watching

A mod pane reports its own turn end as `TURN-END` (`dispatch-ticket-claude`); there is nothing
to arm. A gate or junior pane runs `scripts/herdr-watch-terminal.sh <pane-id> 3 3600 120` right
after the submit, once per turn. The exit contract, the re-arm value, stopping a watch and
the pipe table are in [`WATCHING.md`](WATCHING.md).

**A pane is for observation; artifacts travel as files.** A pane read returns the visible rows
only and reports success. A read that returns exactly `scroll.viewport_rows` lines is
truncated, and a removal is never decided from a truncated read. A Builder writes into the
worktree it owns and replies with the path. A read-only agent (a QA gate) returns its report
and the dispatcher persists it (`GATE.md` § 3).

## `.astraler/state/dispatch-record.json`

The durable half of a dispatch. Read by the write-set overlap check, cleanup's exact ids,
a later session finishing a dispatch this one started, and the Builder `identity` on trackers
whose `assignee` cannot hold `builder/<ticket-id>`. Path: `<repo-root>/.astraler/state/dispatch-record.json`,
operational state, not committed. The Claude dispatch mod owns this file exclusively; Agy and
Codex lanes never write to it and keep separate lane files under `.astraler/state/lanes/`
(`dispatch-ticket-agy`, `dispatch-ticket-codex`).

```json
{
  "ABC-129": {
    "branch": "builder/ABC-129",
    "worktree": "/abs/path/.claude/worktrees/builder-ABC-129",
    "workspace": "my-project",
    "tab": "ticket:ABC-129",
    "pane": "pane_01H…",
    "runtime": "claude",
    "identity": "builder/ABC-129",
    "write_set": ["src/posting/post.ts", "docs/agents/GLOSSARY.md"],
    "claimed_at": "2026-08-26T09:41:00Z",

    "tab_id": "w3:t5",
    "pane_id": "w3:p7",
    "session_id": "e05a49da-…",
    "session_name": "builder-abc-129",
    "last_brief_received_at": 1791134673168,
    "last_turn_end_at": 1791134680111,
    "last_turn_reason": "answer",
    "kind": "quick",
    "tdd_na": null,
    "review_na": null,
    "ux_owed": false
  }
}
```

- **`kind` is written by the dispatcher's mod at the send**, from the tracker's label
  (`quick` | `full` | `null` when no reader answered); the exemption lines (`tdd_na`,
  `review_na`, `ux_owed`) by the pane's mod from the delivered brief. The
  gates and the band read these, never the handback.

- **On a Claude root Thomas adds only what the mod cannot know** (`write_set`, `identity`), one
  call, any time after the pane is created:
  `scripts/dispatch-record.py patch <KEY> '{"write_set": ["src/a.ts"]}'` (`delete <KEY>` drops a
  leftover entry). The create stamps the claim; the pane writes its branch, worktree, ids and turns.
  Never `json.dump` the file or assign a whole entry: that erases the pane's half, and with it the
  TURN-END and the merge gate (9.1.14: 2 of 4 live lanes).
- **Cleanup closes the tab named by `tab_id`** (never your own `$HERDR_TAB_ID`, `$HERDR_PANE_ID`,
  or `$ORCA_TERMINAL_HANDLE`), never one looked up by label or remembered.
- **The entry is deleted during cleanup**, after the worktree and branch are gone and before
  the assignee is released.
- **`identity` is where `builder/<ticket-id>` lives** on Linear and GitHub, where the assignee
  resolves to a real login, and it is what a later session matches to decide whether a claim
  is its own.
- **A stale entry is one whose branch is gone**: `git rev-parse --verify <branch>` fails while
  the entry survives, so the dispatch ended and cleanup did not finish.

## Cleanup

Prefer the 1-shot merge, write-back, and cleanup helper:
`scripts/astra-merge.sh <ticket> --pr <n> [--worktree <path>] [--terminal <handle> | --tab <id>]`.
Manual cleanup order, self-close guard (`$ORCA_TERMINAL_HANDLE` / `$HERDR_TAB_ID` /
`$HERDR_PANE_ID`), worktree checks, and post-conditions: [`CLEANUP.md`](CLEANUP.md).
