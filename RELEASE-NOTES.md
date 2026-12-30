# Astragentic 9.1.16

**A recursive `rm` can no longer reach the folder a project lives in, finished review panes get closed, and a closed Builder pane frees its place.**

| change | số đo | nguồn |
|---|---|---|
| The git guard refuses a recursive `rm` on a checkout of the project, its git directory, the home directory and every folder above them. It compares the folder itself, not its spelling, because macOS ignores case | nizzy TRA-2445: 1 `rm -rf` on a mistyped spelling of the folder holding every private project; Claude Code's own prompt held it, the guard passed it. 0 files lost. Planted: 9 of 9 refused (0 of 9 on 9.1.15). Replay of 760 delete calls on 3 projects: 1 refused, this one | `docs/audit/2026-12-29-9116-field-incidents.md` #1 |
| On Orca, a second `review:<ticket>` or `qa:<ticket>` pane is refused while an earlier one is open; the refusal prints the close command | nizzy: 13 finished review panes open on 5 tickets in one night, 8 of them from an earlier round | same audit #3 |
| On Orca, `ticket-done.sh` closes the ticket's review and QA panes that have been quiet for a minute, and names one that has not | same night: 6 of the 13 belonged to tickets already done; the two rows together cover 11 of 13 | same audit #3 |
| `builder-target` no longer counts a Builder whose pane is closed. One that died mid-turn still counts | nizzy TRA-2449: approved and waiting, pane closed, and 2 briefs for the ticket that would unblock it were refused | same audit #4 |

By hand:

- Finish active workers, update, review the diff, adapt and restart Thomas and the panes: a running session keeps the old mod.
- Close review and QA panes that are already open for finished tickets; `ticket-done.sh` only closes the panes of the ticket it is run for.
- A script of the project's own that opens review or QA panes is covered only if it titles them `review:<ticket>` or `qa:<ticket>`. The refusal reads the dispatcher's own command line: a script that calls `orca terminal create` inside itself is not refused, and should close the earlier pane itself.
- Do not remove an unmerged worktree to free a Builder's place. Close its pane.
- Coming from 9.1.14 or earlier, read "By hand" in every note in between.

Not covered: the pane of the last review round while its ticket is still open; Herdr and Rex, for both pane rows. A dispatcher that is not Claude has no mod, so only `ticket-done.sh` covers it. The `rm` rule does not judge a line the guard cannot read (heredoc, substitution, wrapper), a target in a variable other than `$HOME`, `find -delete` or `mv`. The Codex payload does not run this guard or the mod. A pane that stands on a permission prompt still rings nobody (same audit #2, open).

Evidence: the guard cases run the hook. The pane step of `ticket-done.sh` ran once on a live Orca pane. The pane refusal and the Builder count run under a stub driver; those two and the guard are chưa đo in a live session.

---

# Astragentic 9.1.15

**Reviews get a stopping rule: what blocks a PR, what becomes a ticket, and when patching stops.** The rules hold for every reviewer runtime, Claude, Codex, Agy or OMP.

| change | số đo | nguồn |
|---|---|---|
| A finding on code already on the base becomes a ticket only when it is `high` or has happened (production row, log line, user report), or the owner asks. The rest are one line each in a single `Findings waitlist` issue, shown to the owner at each integration review | nizzy: 310 of 429 new issues in two weeks came from reviews, 2 from the owner | `docs/audit/2026-12-26-9115-review-stop-rules.md` #1 |
| The PR Reviewer's `changes` needs a `high`, an unmet criterion, a broken Must not change, or a `medium` on money, permissions, tenant isolation or stored data. Other findings are posted as non-blocking | nizzy: 87 of 191 refused PRs had no finding named high; verdict probe 12 of 12 as wanted, the old text refused a cosmetic finding 2 of 2 | same audit #2 |
| A third `changes` on one PR stops the patching: the Builder hands back the shared root cause and another approach before any edit | nizzy: 97 of 120 later refusals cited a line the previous fix had written | same audit #3 |

By hand:

- Remove project text that says the opposite: "every finding becomes a ticket", "any finding blocks", a hard round cap. Read overlays, ledgers and the code blocks in them.
- Open one tracker issue named `Findings waitlist` in a state the frontier does not pick up, or name the list the project already keeps.
- Sorting tickets that are already open is the owner's decision; nothing here closes one.
- Coming from 9.1.13 or earlier, do 9.1.14's "By hand" too.

The trade: a `medium` outside money, permissions, tenants and stored data can now reach the base. It is on the PR and in the waitlist, not fixed.

Not covered: these are role and skill sentences; no hook enforces them. The Codex runtime has no PR Reviewer role, so its payload carries the first and third rules only. The Codex arm stays off by default (`orchestrator.md`). The effect on issues per week and rounds per PR is chưa đo.

---

# Astragentic 9.1.14

**The worktree reaper no longer kills processes outside the worktree. Update before the next cleanup: on 9.1.13 and earlier, never run `release-worktree-resources.sh` from inside a worktree.**

| change | số đo | nguồn |
|---|---|---|
| `reap-worktree-processes.sh` reads each process's whole working directory, spaces included; it and `release-worktree-resources.sh` refuse a caller standing inside the worktree (exit 4, nothing released) | calendar-studio 2026-12-25: 1 run killed Orca's terminal host, which serves every workspace on the machine: 3 Builder panes died in the same second, 2 with uncommitted work, and nizzy's Thomas stayed down overnight | `docs/audit/2026-12-19-9114-field-incidents.md` #7 |
| A pane puts its own fields back when its dispatch-record entry was written over; `scripts/dispatch-record.py patch\|delete` is the dispatcher's safe way to write one | calendar-studio: 2 of 4 live lanes had no pane and no session on record, so no TURN-END and no merge-gate verdict | same audit #8 |
| An Orca pane that exits mid-turn rings its dispatcher (`reason=pane-gone`, two 30 s polls) and its board row reads `gone` | calendar-studio: 2 dead Builders found about 24 min later | same audit #9 |
| The band and the TURN-END line name a step that only an earlier session of the ticket ran | 4 of 256 tickets since 2026-12-01 on 3 projects | same audit #10 |
| `git worktree add`: every literal path in the call is seeded; a missing `.astraler/project/setup-worktree.sh` or a path the shell must expand is said; the adaptation prompt asks for the plug | calendar-studio CS-56: a Builder's workspace imports resolved to the base checkout's packages | same audit #11 |
| A Builder's push of its own branch passes with a redirect or a quiet flag (`2>&1 \| tail`, `-q`); the refusal names the accepted form | 23 refusals in 15 sessions on 3 projects, 2026-12-16 to 25 | same audit #13 |
| `check-simplify-markers.sh` says that `simplify(increment)` was retired in 7.0.0 and which caller to edit | calendar-studio: 7 sessions met the line in one day | same audit #12 |
| `astra-review` lenses have no 400-word limit | Replay of 8 tickets, 64 runs: 2.47 real medium root causes per run against 1.50; lens cost +63% | `docs/audit/2026-12-24-lens-word-cap-replay.md` |
| A mock, fixture or seed holds only what the real writer produces (both runtimes) | 28 cases of drift on nizzy and inception since 2026-11-01, 8 of them hid a real defect | same audit #5 |
| The OMP shell-write rule reads quoted data as data when the line also holds a substitution | 13 refusals over 461 QA bash calls after 9.1.13, 12 of them not writes; replay: 2 refused, 1 of them the real write | same audit #4 |

By hand:

- Finish active workers, update, review the diff, adapt and restart Thomas and the panes.
- Write `.astraler/project/setup-worktree.sh <path>` if the project has none and a fresh worktree
  needs installed dependencies or generated files. Prove once that an internal package resolves
  inside the new worktree. Exit non-zero on a partial install.
- Remove any project text that tells a Builder to run `release-worktree-resources.sh`; the
  dispatcher runs it from the base checkout once the pane is done.
- Replace hand-written `json.dump` of the dispatch record with `scripts/dispatch-record.py`.
- When updating across several versions, read "By hand" in every note in between (#12).

Every Orca project on the machine needs this update: one project on an older version can take down
the panes of all the others.

Not covered: a dead dispatcher pane rings nobody. A dead pane on Herdr, on Codex, or in any lane without the Claude mod rings nothing.
The merge gate still accepts a review that an earlier session of the ticket ran. ✓ means a step was
called, not finished; the receipt on the branch is the proof. `git push origin HEAD:<branch>`,
`X:X` and a bare `git push` stay refused for a Builder. Codex payload: the mock and fixture
sentence only.

Evidence: the reaper cases use real processes; the guard cases run the hook; the mod cases run under
a stub driver, so the record reclaim, the dead-pane bell and the seeding notes are chưa đo in a live
session. The review cost and the drift rule are chưa đo in the field.

---

# Astragentic 9.1.13

**Orca OMP workers: a self-continued turn keeps its handback, stale bells are dropped, and the guard stops refusing what the role files ask for.**

| change | số đo | nguồn |
|---|---|---|
| The end of a turn OMP continued by itself after a cut is recorded as the next turn's handback and rings its bell, instead of failing as "no active turn" | Nizzy TRA-2023: 44.8 min of work after a 502, answer lost, 0 bells | `docs/audit/2026-12-17-9113-field-incidents.md` #6 |
| A bell held through the dispatcher's turn is dropped when the worker has already moved past that turn | Inception: 10 bells in one flush (that flush would carry 4); 1 bell 59.9 min after the close | same audit #7 |
| An OMP Builder may run `git merge --abort`; its role file says how to hand back a conflicted base sync | Inception: 1 lane stuck mid-merge, aborted by the dispatcher in the worker's checkout | same audit #8 |
| `Adopt-Builder` accepts a draft path under a dotted directory (`.agents/`, `.claude/`, `.astraler/`); `.`, `..` and `.git` segments stay refused | Inception IN-711: 1 adoption refused, recovered 152.8 min later by a patch and a fresh Builder | same audit #5 |
| The OMP shell-write rule for read-only roles and Shaper reads shell syntax, not quoted data; `/dev/stdout` and `/dev/stderr` are not writes | 11 refusals in 3 QA sessions over 109 bash calls, 9 of them not writes; replay after the fix: 0 refused | same audit #1 |
| OMP QA may `cp` into `$TMPDIR` for the upload copy its role file asks for | Nizzy: 2 refusals in one session | same audit #2 |
| A Builder that blocks with uncommitted edits uses the first line `BLOCKED: INCOMPLETE DRAFT`, so Thomas can adopt the draft | Inception IN-708: 1 extra Builder dispatched only to restate the block | same audit #4 |

By hand: finish active workers, update, review the diff, adapt and restart Thomas (the Claude
plugin reloads at session start). A project wrapper that works around a refused QA `cp` into
`$TMPDIR`, or that aborts a Builder's merge from the dispatcher, can retire it after the first
field run confirms the change. A dispatch refused as "active dispatch" for a worker whose turn
was cut is still correct: read `result` first, the worker may have finished by itself.

Not covered: no `resume` of a cut worker (third request, the owner's ruling), so the 10-minute
bell still names `close` during a provider outage (#9). QA and PR Reviewer on OMP are not
supervised by `astra-rex.py`, so a cut turn there rings nothing (#3). An `ask` inside a
self-continued turn rings no question bell. QA gets no scratch directory, no redirect into
`$TMPDIR` and no `.md.tmp` beside its report. The stale-bell drop is in the Claude plugin
only; the OMP-resident Thomas does not hold bells. Codex runtime payload: no change in this
release, none of the changed files ships there.

Evidence is stub-level: 101 unit and 75 Codex tests; 4 unit tests and the Orca OMP bell replay
are red on v9.1.12 and green here. The `BLOCKED: INCOMPLETE DRAFT` line is a role sentence
with no test. Nothing here has run in a live OMP session; the selective commit of a dotted
path in live OMP is chưa đo.

---

# Astragentic 9.1.12

**Orca OMP workers: honest bells for cut turns, handbacks that survive a later turn, a close that exits 0.**

| change | số đo | nguồn |
|---|---|---|
| A turn cut in a worker that is still open rings as "failed, worker still open", not as a dead worker; a worker that then exits without retrying rings once more | Nizzy TRA-2006: bell "failed", next turn answered by itself 6 min 58 s later | `docs/audit/2026-12-17-9112-field-incidents.md` #1 |
| One reminder after 10 min when a cut turn's worker stays open with no new turn; the worker's error text (240 chars) is kept in the record as `error_detail` | Nizzy TRA-2013: open and idle 18 min by its report; OMP turns stopped by `error`: Nizzy 4 (1 retried by itself), Inception 2 | same audit #1b, #7 |
| A later turn no longer erases a handback nobody collected: it moves to `earlier` in the record (last 8 turns) and `result` prints it | Inception: 2 of 25 lane records (IN-700, IN-703) | same audit #4 |
| `close --turn N` marks the turn collected; a completion bell held through the dispatcher's own turn is dropped when that turn closed the worker | Inception: 10 of 12 completion bells arrived after the close | same audit #5 |
| `close` of a worker whose last turn failed exits 0 once the close is confirmed | Inception: 2 dispatches closed with exit 1 and `tab_closed: true` | same audit #6 |
| A tracker that does not answer within 30 s at Builder dispatch says so, and that nothing was dispatched | 1 outage by Nizzy's report; raised before any lane folder or record exists | same audit #9 |

By hand: finish active workers, update, review the diff, adapt and restart Thomas (the Claude
plugin reloads at session start). A script that treated exit 1 from `close` as "the turn had
failed" must read `state` from the output instead; `result` keeps its non-zero exit for a
failed turn. After a "failed, worker still open" bell leave the worker and its checkout alone
until `result` shows `open: false` or the 10-minute reminder names `close`. When `result` lists
`earlier`, the handback may be there.

Not covered: the OMP-resident Thomas (the `hook-omp.mjs` panel and tool) gets neither the
open/idle distinction nor `earlier`; the bell changes are in the Claude plugin. A turn read with
`result` but not closed still rings. There is no automatic provider retry and no `resume` of a
cut turn. Codex gate panes that stall on approval prompts (#3), Orca restoring tabs for removed
worktrees (#8), OMP for QA and PR Reviewer on Orca (#11) and code-review flags (#12) are
recorded and unchanged. Codex runtime payload: no change in this release.

Evidence is stub-level: 99 unit and 75 Codex tests; 5 unit tests and the Orca OMP bell replay
are red on v9.1.11 and green here. No live session has rung these bells yet; whether OMP
19.7.0 fills the error text on a cut turn is chưa đo. The 10-minute reminder and
`error_detail` have no separate red run on the old code.

---

# Astragentic 9.1.11

**Orca Builder cleanup, reviewed OMP recovery and multi-runtime usage.**

| change | số đo | nguồn |
|---|---|---|
| Close the exact exited Orca Builder tab and verify its disappearance | 9 tabs reported by Nizzy; 4/4 same-title isolated Orca probes removed | `docs/audit/2026-12-17-9111-field-incidents.md` #1 and upstream Orca probes |
| Recover explicitly reviewed edits after a failed OMP Builder, without restoring the worktree | TRA-2002: 1 test file, +15/-9 | same audit #2 |
| Count Codex rollouts and OMP journals; keep usage metadata at worker exit, flag missing history and unknown prices | 25 historical Nizzy OMP dispatches without usage | same audit #3 |
| Preview OMP selection before commit and recover incomplete drafts | TRA-2006: 9 Go paths in the follow-up commit; 1 live gofmt probe selected nothing | same audit #4 and OMP 19.7.0 draft preview |

By hand: finish active workers, update, review the diff, adapt and restart Thomas.
Check `tab_closed: true` on Orca before retiring any local cleanup workaround.
For interrupted work preserve the checkout; follow `dispatch-ticket` § Interrupted
interactive OMP Builder only with owner approval of the exact diff. Preview is a
Builder instruction, not an enforced completeness check. No automatic provider retry.
Deleted OMP journals cannot be reconstructed from dispatch counts.

OMP compatibility (Nizzy): tested on `omp/19.7.0`, not a minimum version.
The TRA-2002 recovery fixture committed 1 pre-existing file with `commit.draft()`,
`only()` and `take()` in a live OMP session. Usage capture read the same CLI's
journal with a loopback provider. Earlier versions are untested; the installer
checks `omp --version` without enforcing a version floor (`install.sh:420`).

---

# Astragentic 9.1.10

**Faster Claude and OMP updates for verified releases.** Native Codex staging is unchanged.

| change | số đo | nguồn |
|---|---|---|
| Avoid replaying the upstream suite on every plan, stage and apply when the official release and tested tree match | Nizzy spent 8 minutes in a single active apply selftest; 343 staging cases on 9.1.9 | `docs/audit/2026-12-16-9110-field-incidents.md` #1 |
| Keep local reachability, docs, ledger index and rules checks plus runtime smoke and project arbitration | 4 staging checks | `install.sh` run_selfcheck |

By hand: use current `get.sh` normally. On cache mismatch use a fresh empty cache outside the project.
Do not set selftest recursion variables. Adapt, review the complete diff and restart as before.
Offline or unverified direct installs run the full regression gate. A verified release is not project approval.

---

# Astragentic 9.1.9

**Nizzy: cross-runtime handbacks on Orca.** Source: `docs/audit/2026-12-16-919-field-incidents.md`.

| change | số đo | nguồn |
|---|---|---|
| Claude Thomas checks for OMP answers and failures, and fresh registered Codex/Agy handback files | TRA-1998 answered at 21:27:02 without a bell; 30 s dispatcher poll | #1, `selftest.sh` orcaask |
| Orca OMP Builder with explicitly assigned Codex QA can use the published report after approval when no QA ledger attempt exists | TRA-1999 PR 2140, 0 QA rows; PASS and CONCERNS fixtures | #2 |
| Interactive OMP Builder can request one factual clarification per blocked turn | 3 blocked turns across TRA-1984 and TRA-1998; 240 bytes maximum | #3, `test_astra_rex.py` |

By hand: review and apply the update, commit the complete payload, restart Thomas and use fresh workers.
Register each new Codex/Agy Orca lane with the dispatcher pane and a unique round handback per adapter skill.
Old lanes are not backfilled. Verify evidence after a bell. Owner Ask, scope changes and permissions
are not dispatcher clarifications. Keep the project QA report separate from the turn handback.
No change to native Codex permissions or account plugins.

---

# Astragentic 9.1.8

**OMP Thomas: worker inbox, same-pane recovery and structured dispatch.** Source: `docs/audit/2026-12-16-916-omp-native-design.md` § Post-9.1.7. Native Codex permissions unchanged.

| change | số đo | nguồn |
|---|---|---|
| Inbox stays active with the board hidden; `/astra attention` and `/astra inspect KEY` show evidence and next steps | 0 automatic turns before opt-in, 1 after wake in a PTY | Thomas PTY experiment |
| `astra_worker` handles supervised dispatch, readback, citation and close across Thomas restarts | 6 actions, 2 Builder turns, 1 linked checkout | paired OMP experiment with simulated Rex host |
| Guard review and QA against stale Builder handbacks, respecting the project PR gate | 75 targeted tests including both gate settings | same audit, targeted suites |

By hand: preserve pending work and review the entire upgrade diff. Apply normally, restart Thomas in the same pane using the usual project launcher, and rerun `--adapted` after committing. Recover with `astra_worker` snapshot before dispatch. `/astra wake on` opts into additional model turns for this session only; `/astra wake off` disables them. Ask remains owner-only. Workflow hints do not replace provider or merge checks. No new bootstrap or global settings.

---
# Astragentic 9.1.7

**OMP worker visibility and scoped handoffs.** Sources: `docs/audit/2026-12-16-917-field-incidents.md` and `docs/audit/2026-12-16-916-omp-native-design.md`. Native Codex permissions unchanged.

| change | số đo | nguồn |
|---|---|---|
| Nizzy: OMP Thomas `/astra`, dispatcher snapshot and Claude Orca alerts distinguish Ask from work. Only explicit reference requests accept a pinned document citation. | 8 observed records; 1 live PTY form; 2 turns in one Builder session | #1–2 and design field snapshot |
| Reject expanded Orca close handles in shell control flow | 2 orphaned rows; 3 missed cases replayed on 9.1.6 | #3 |
| Inception: Rex OMP QA collection and empty marker preserve the original verdict; Shaper can adopt approved drafts | 2 QA scenarios with identical marker/parent trees; 2/2 draft files | #4–6 |

By hand: finish active lanes and preserve pending evidence. **If QA collection is pending, before staging an upgrade** fetch with `get.sh 9.1.7 --runtime omp --plan` into a fresh external cache, verify the tag and follow the package’s `dispatch-qa-walk` § OMP evidence cells on the original Rex block. Review and authorize each commit in the project. For normal upgrades, review the plan, preserve settings, restart Thomas and reload the Claude mod after applying. Verify `--adapted` before dispatch. Relaunch workers; old tabs do not gain events. For Shaper handover follow `shaper-omp.md` with the original approved hashes.

Ask forms remain owner-only. Claude alerts use the existing poll and can miss short forms. Check the worker tab when unsure. Live paired Claude/Orca bell delivery remains unmeasured.

---
# Astragentic 9.1.6

**Inception: OMP Thomas can include tracked role adapters in an upgrade commit.** Only modified `.agents/agents/<role>/agent.md` files matching the staged release byte for byte qualify. Native Codex permissions are unchanged.

| change | số đo | nguồn |
|---|---|---|
| Include the Thomas adapter without dropping earlier changes | 29/29 paths committed in the direct fixture; 30/30 including the report after an uncommitted 9.1.5 apply | `docs/audit/2026-12-16-916-field-incidents.md` #1 |

By hand: pause dispatch. If 9.1.5 is applied but uncommitted, review the entire diff against HEAD and stop on unrelated work or conflicts. Plan and apply 9.1.6 with project approval. Update the adaptation report and restart Thomas with the newly installed launcher. Follow `astragentic-update-install` § OMP Thomas: upgrade commit with separate approval for the full cumulative diff, not just the last installer’s UPDATED list. Verify the commit and rerun `--adapted` before dispatch.

---
# Astragentic 9.1.5

**Inception: OMP policy-only Thomas can use the required session checklist.** No new Git or file permissions. Native Codex permissions unchanged.

| change | số đo | nguồn |
|---|---|---|
| Allow `todo` for the main policy session | 1 initialization before Git, 4 completions, 1 selective commit and local push with remote SHA readback; 2/2 out-of-policy commands refused | `docs/audit/2026-12-16-915-field-incidents.md` #1 |

By hand: if 9.1.4 stopped before Git, do not resume it. Before staging or applying anything, fetch 9.1.5 with `get.sh 9.1.5 --runtime omp --plan` in a fresh cache. Verify the tag, original owner approval, unchanged base, unstaged diff and blob. Start a fresh Thomas from the verified package per `astragentic-update-install` § OMP Thomas: Full OMP policy. Keep the policy commit separate from the upgrade.

---
# Astragentic 9.1.4

**Orca OMP Builders and Full OMP reviews — shared harness, not native Codex.** Measurements and sources: `docs/audit/2026-12-16-914-field-incidents.md`.

| change | số đo | nguồn |
|---|---|---|
| Nizzy: interactive OMP ticket Builders on Orca | 2 kinds under stubs; 1 live Agy dispatch with isolated selector and selective commit | #1 |
| Inception: explicit Jira display-only verification, not an outage fallback | 2/2 tickets blocked before launch with the old plug | #2 |
| Inception: full OMP keeps native review, integration fan-out and QA, without external fallback | 3 scopes × 2 disabled switches; 1 missing PR Reviewer mapping | #3 |
| Inception: split source and site work without expanding Shaper access | 65 → 66 translation errors | #4 |
| Adaptation checks shared supervisor state stays out of Git | 7 local session files across 2 workers | #5 |
| Inception: pinned policy-only Thomas bootstrap before a file upgrade | 1 changed file, 3 lens switches; 9.1.3 refused the policy cell | #6 |

Pending approved Full OMP diff on 9.1.3: **before staging**, use the published package's `astragentic-update-install` § OMP Thomas: Full OMP policy. The policy commit and authorized push are separate from applying the upgrade. No change to native Codex permissions.

By hand: finish active lanes, review the plan and preserve settings. Exclude `/.astraler/state/lanes/rex/` locally and review any tracked files before `--adapted`. Restart Thomas after adaptation. For Orca OMP tickets only, reconcile pending requests, set `builder` and `builder-quick` to `omp` with owner-selected model and effort and clear Advisor. Existing tabs do not migrate.

Inception: the owner-approved display-only plug must opt in per `dispatch-ticket` § Display-only Jira claims. Keep API failures blocking. Arrange separately authorized site integration and a green doc gate. For changed review policy follow § Owner changes review policy during a session: preserve work, retire idle workers under their original dispatcher, restart Thomas and launch fresh prompts. No external fallback or arm receipts for `no/no`.

---
# Astragentic 9.1.3

**Role permissions and selective OMP upgrades.**

| change | số đo | nguồn |
|---|---|---|
| Inception: Thomas can commit an approved, applied upgrade without general eval. | 15 paths accepted on an isolated copy; 5/5 synthetic files committed by live OMP | `docs/audit/2026-12-16-913-field-incidents.md` #1 |
| OMP scopes writes and selective commits by role; shared Git guard restricts QA and worker integration. BA and Thomas launch directly, not as Rex workers. | 96 hook decisions across 8 roles and 2 checkouts; Rex worker roles 8 → 6 | same audit #2, `tests/test_astra_rex.py` |

By hand: review the plan and preserve local settings. After apply, restart Thomas with the new launcher.
Review the complete diff and authorize the commit separately. Follow `astragentic-update-install`, then rerun `--adapted` before dispatch.
Use linked worker checkouts, `ops/<slug>` for Quick Builder, and Markdown reports in `$TMPDIR/astraler-gates` for OMP QA.
Guard checks are not an OS sandbox. Native Codex has a separate runtime contract; only its shared upgrade instructions changed.

---

# Astragentic 9.1.2

**Interactive OMP workers on Rex.**

| change | số đo | nguồn |
|---|---|---|
| OMP opens a named tab by default. Watch tools, type a follow-up and collect each answer without exiting. | 2 turns in one tab, 1 more after checkout reuse; both workers exited 0 | Rex 1.0.1 + OMP 19.6.1 scratch dispatches `fc5b3112649f4eba83b38a26b13f83e4`, `143ea198ad3249bfb323921a1773e72a` |
| Reject stale close requests and duplicate dispatches while the tab is open. | 2 turns tested with a PTY and stub CLIs | `tests/test_astra_rex.py` |

By hand: upgrade the payload and restart Thomas. Existing print workers do not switch modes.
Use `--headless` for one-shot OMP jobs. Collect follow-ups with `result ID --after N --wait 60`.
Exit OMP or use `close ID --turn N` after collecting the final turn, before checkout reuse.
An answer is not gate approval. Claude on Rex stays in print mode; Orca and Herdr are unchanged.

---

# Astragentic 9.1.1

**Session-scoped OMP approvals and one review path per ticket.**

| change | số đo | nguồn |
|---|---|---|
| Inception: explicit `--yolo` selects `--approval-mode yolo` for OMP Thomas and his OMP Rex workers in this checkout. No global settings change. | 1/1 live QA handback, exit 0, unchanged HEAD; cross-block, cross-checkout and Claude isolation tested with stubs | OMP 19.6.1 Rex probe `7676fe091fc844859c6dff56ce35046e`, `tests/test_astra_rex.py` |
| Nizzy: Claude dispatch recognizes independent review even without a PR stamp. A pane requires approval, never supplies it. A dispatcher `REVIEW: n/a` exempts both Builder review steps, not independent approval or QA. | 2 merge refusals after the seventh submitted verdict approved HEAD | TRA-1988, PR #2122, `docs/audit/2026-12-15-911-field-incidents.md` #1 |

By hand: upgrade the payload and restart existing sessions. In Rex, check that Thomas is
assigned to OMP before running `python3 scripts/astra-launch.py thomas --yolo` directly.
This reduces approval prompts; it does not grant deployment permission. Restart without the
flag to restore the default. If using independent PR review routinely, set the project plug
`.astraler/project/review-gate` to `pr` before briefing new Builders. A reviewer assignment
alone does not enable the plug. Claude's merge hook is not a Codex or OMP runtime gate.

---

# Astragentic 9.1.0

**Rex print workers and opt-in OMP role assignments.**

| change | số đo | nguồn |
|---|---|---|
| Dispatch from a resident Rex block and collect an answer by ID, not terminal text. | 2/2 detached QA transport probes returned the requested nonce, exit 0 and unchanged HEAD. No product QA verdict measured. | Rex 1.0.1 + OMP 19.6.1, upstream scratch `ASTRA_REX_LIVE_OK` and Inception temporary clone `INCEPTION_REX_ACK`, 2026-12-15 |
| A worker needs its own worktree. | 2/2 invalid checkouts refused (QA in base, Builder detached), exit 1 | Inception scratch probe, 2026-12-15 |
| The residency selftest owns the OS child instead of killing a shell job ID. The production guard stays fail-closed. | 2 failed Inception install plans; upstream saw the same broker PID in both denials. | Inception `report2` and upstream `lsof` reproduction, 2026-12-15 |
| Reap the test watchdog; exclude Python bytecode even from Gitless snapshots. | 0 new scratch processes after the fix; 4 ignored `.pyc` files in the prior plan. | Inception 9.0.6 scratch retest, 2026-12-15, incidents 2–3 |
| OMP loads the shared git guard. General eval is denied; only Builder's literal selective commit call is admitted. | 1 direct `eval` shell route bypassed the Bash hook; blocking all eval left 1 Builder correction uncommitted. | OMP 19.6.1 local-provider probe, LAB-1 scratch round 2; `tests/test_astra_launch.py` |

By hand: stage with `--runtime omp`, follow `ADAPT-RUNTIME.md`, reconcile conflicts and
commit the shared payload before creating worker checkouts. Existing assignments and Junior
stay owner-controlled. To opt in, change only the desired Active assignments to `omp`, choose
an OMP model and effort, clear Advisor, then restart Thomas with `python3 scripts/astra-launch.py thomas`.
In Rex follow `dispatch-ticket` § Rex print workers. Keep interactive Claude on Orca/Herdr
for workflows requiring Claude mod receipts. A Rex answer cannot satisfy those gates.

---
# Astragentic 9.0.13

**A turn cut by an API error no longer rings "The pane is DEAD … redispatch": the bell says the pane is
open and names the error.** From nizzy (cross-session report, 2026-12-14).

| change | số đo | nguồn |
|---|---|---|
| **The bell for a turn that ended on `error` says the turn was cut and the pane is open, and says what to do for each cause**: a lost connection or a sleeping computer → steer the same pane to continue; a usage limit → steer it after the reset; a login or billing error → tell the owner. The board reads `cut`, still red | 88 DEAD bells on nizzy and inception since 2026-11-12; of 86 turns cut by an API error, 83 went on in the same session (68 of 68 network drops and sleeps) | dispatcher and pane transcripts |
| **The turn end carries `Stopped on: <error>`**, read from the session's last message; the record and the desktop notification carry the same line | 0 of 88 bells named the cause: `turn.complete` gives `answer: ""` on an API error (live probe, Claude Code 2.1.346, 2 of 2) | probe, `selftest.sh` (`cutNamed`, `deadRow`, `deadBell`) |

Claude lane only: the bell is the Claude dispatch mod's. Live pane to dispatcher: chưa đo.

By hand downstream: upgrade; restart Claude Thomas. A pane opened before the upgrade still sends the old
bell until it closes.

---

# Astragentic 9.0.12

**Two panes writing the dispatch record together no longer tear it, and an unreadable record no longer
swallows a Builder's handback; a relayed steer names its sender.** From nizzy (cross-session reports,
2026-12-13 and 2026-12-14).

| change | số đo | nguồn |
|---|---|---|
| **The dispatch record is changed by one writer at a time and replaced by rename.** A file torn by an older mod is read as its first whole object and repaired by the next write | a torn record hid four finished Builders for up to 3 h 28 min. 12 overlapping writes: the old mod kept 1, this one keeps 12 | four Builder transcripts, `selftest.sh` (`recordRace`, `recordTorn`) |
| **Unreadable is not "lane retired".** The Builder still sends its turn end, the dispatcher still receives it, merges are refused with the reason, and one bell says the record needs repair | both sides dropped the turn end without a word; 0 merges happened while the gate was blind | hook code, git log, `selftest.sh` (`recordGarbage`, `paneUnreadable`) |
| **A steer to an idle pane opens `From the session <name> (<address>)`**, and the pane is told its dispatcher's messages arrive that way | 2 refusals on 1 ticket in 1,013 relayed turns: the Builder took its dispatcher for an injected prompt | transcripts, `selftest.sh` (`steerSender`) |

Claude lane only: the record and the relay belong to the Claude dispatch mod. Codex and Agy panes never
write the record. The writer needs `python3`, which the harness's hooks already require.

By hand downstream: upgrade; restart Claude Thomas; let running panes finish or reopen them. A pane
opened before the upgrade still writes the record the old way until it closes.

---

# Astragentic 9.0.11

**Thomas orders every review round after the second himself; syncing the base is judged on no lane; a
Builder edits nothing outside its worktree.** From nizzy (cross-session reports, 2026-12-12 and
2026-12-13).

| change | số đo | nguồn |
|---|---|---|
| **No round goes to the owner, and the Claude mod's refusal of a fourth round is removed.** Thomas orders each round after the second on the fix delta, or moves the rest to its own ticket, and tells the owner after. `thomas.md`, `pr-reviewer.md`, the Agy adapter, `dispatch-ticket` | two PRs waited 14 h 13 min and 14 h 21 min for a round 4 that approved both. The refusal fired 3 times, all wrong: twice on a round 3 (round 2 had been posted twice), once on an ordered round that held a money defect | GitHub reviews, hook log, transcripts, `selftest.sh` |
| **The merge gate judges no lane when the merged commit is already in HEAD or its upstream** | `git merge --ff-only origin/main` refused twice with the gaps of a Builder that had not committed. A lane the merge names is still refused | hook log, `selftest.sh` (`syncBase`) |
| **`builder.md` (both runtimes): a change owed outside the worktree is written out in the handback, not made** | 2 cases in 761 Builder-worktree sessions; one put an unmerged change into a live deploy runbook as shipped | transcripts |
| **The Codex suite runs the installed Codex on every `-c` key the launchers pass** | Codex 0.175.0 rejects keys off a legacy list; 0.177.1 accepts all of ours; a planted unknown key fails | `tests/codex/test_launcher.py` |

The merge gate is the Claude mod's; Agy and Codex have none. The approve at the merged head is still
required on every runtime. A PR that GitHub calls CONFLICTING because only a local merge driver
resolves it is still merged by hand (`git merge --no-ff <approved head>`): 1 case, no script change.

By hand downstream: upgrade; restart Claude Thomas and open new Reviewer and Builder panes.

---

# Astragentic 9.0.10

**A reviewed ticket merges while a dependent ticket that already merged its branch is still in
flight.** From inception (cross-session report, 2026-12-10). Claude lane only: the merge gate is the
Claude dispatch mod; an Agy or Codex Thomas has no merge gate.

| change | số đo | nguồn |
|---|---|---|
| **The merge gate judges the lane the merge names** (its key or branch as the ref, `origin/<branch>`, the PR head, or a branch whose tip is the merged commit); a lane whose branch merely carries the merged commit is judged only when no lane is named | inception: lane A reviewed and walked; lane B's brief merged A's branch first. `git merge --no-ff origin/<A's branch>` and the merge by A's sha were both refused with **B's** gaps ("B has no record of: astra-review, built-in code-review"), so stacked tickets deadlocked. Selftest `stacked lane merge`: by branch and by sha → pass, B's own merge → refused; planted (carriers judged too) → "stackedMerge":"deny:held,deny:held,deny:held" | inception report, `selftest.sh` |

By hand downstream: upgrade; restart Claude Thomas so the mod reloads.

---

# Astragentic 9.0.9

**An Agy pane opened in a worktree of a trusted repository no longer asks to trust the folder.**
From nizzy (owner, 2026-12-10: «mỗi lần agy dispatch builder là cứ hỏi trusted folder hoài»).

| change | số đo | nguồn |
|---|---|---|
| **`astra-launch.py --workspace <worktree>`**: on Agy, when that worktree's main checkout is in Agy's `trustedWorkspaces`, the argv gains `--settings <file>` trusting the worktree for that session only; the file lives under the git dir (`astraler-agy-trust/`), so `git status` stays clean. An untrusted repository's worktree gets nothing and still asks. `dispatch-ticket-agy` passes `--workspace` | Agy 1.5.28 trusts by exact path: nizzy's main checkout was trusted, and every Builder worktree asked again (3 worktree entries saved by hand on 2026-12-10). `--dangerously-skip-permissions` does not skip the dialog. Probe: `--settings` file in a fresh worktree pane → no dialog, Agy's settings.json unchanged; without it → dialog. Unittest + planted (no main-checkout check → untrusted repo trusted → FAIL) | herdr pane probes, `tests/test_astra_launch.py` |

`chưa đo`: the same in an Orca pane (only Herdr probed); Codex trust (not reported).

By hand downstream: upgrade. Nothing else; a Thomas following `dispatch-ticket-agy` passes
`--workspace` on its next dispatch.

---

# Astragentic 9.0.8

**An Agy pane runs the git guard and gets its project overlay; the flow skills can be invoked by
name, so Agy and Codex see them.** From nizzy (owner, 2026-12-10: Thomas and Builders on Agy, «tại
sao bên Agy builder mất hết tất cả khả năng làm việc chính xác»).

| change | số đo | nguồn |
|---|---|---|
| **Each role adapter `.agents/agents/<role>/agent.md` lists `hooks: [hooks.json]`; its hooks run `scripts/hook-agy.py --role <role>`**: PreToolUse `run_command` → `hook-git-guard.py` (Claude payload shape, `agent_type` = role); SessionStart → `hook-role-overlay.py`, its context injected as a systemMessage; a PR Reviewer's `write_file`/`edit_file` refused | Probes on Agy 1.5.28: agent-scoped hooks fire (SessionStart, PreToolUse, PostToolUse, Stop), `HERDR_PANE_ID` reaches the hook, `{"decision":"deny"}` blocks, a crash lets the call run, and **any other stdout, `{}` included, blocks** (so an allow prints nothing). Live: an Agy Builder's `git add -A` refused by the guard, nothing staged; the Builder read its overlay canary. On Claude the guard refused 35 lines on nizzy in 7 days; on Agy, 0 ran. Selftest `agy hooks` + planted overlay | scratch probes, hook log, `selftest.sh` |
| **`hook-role-overlay.py` takes the role from `agent_type` when no lane names it** (before: thomas) | an Agy pane has no ASTRA_DISPATCH and no record entry: it read as Thomas. Planted overlay without the fallback hands a qa pane thomas.md | `selftest.sh` |
| **`astra-implement-with-tdd`, `astra-to-spec`, `astra-to-tickets`, `astra-grill-with-docs` drop `disable-model-invocation: true`** (kept from Matt Pocock's frontmatter at 5.0.0, commit 3334f50). The brief's slash first line is unchanged; `check-reachability` check 6 accepts both forms for these four only (planted: `/astra-review` still fails) | 37 Skill calls refused for this flag in 30 days (inception 22, nizzy 15), mostly a Shaper calling `astra-to-spec`. Agy: a flagged skill is absent from its skill list, the same skill unflagged loads and runs (probe) | transcripts, Agy probe, check-reachability |
| **`builder-agy.md`: invoke `astra-implement-with-tdd` and `astra-review` by name**; each review axis runs as a `research` subagent (Agy has no built-in code-review and no Agent tool); the handback names the axes run | before: one diff-reading subagent instead of the three-axis review; the 2 Agy commits of 2026-12-10 name no review pass | nizzy git log (read-only) |
| **`tests/test_astra_launch.py` runs in selftest** | ran in no suite through 9.0.7 | `selftest.sh` |

Not built yet, `chưa đo`: an Agy lane writes nothing to `dispatch-record.json` and rings no turn
end; with Thomas on Agy nothing reads the record either, so a writer there has no caller. The
merge gate is the Claude mod's; on an Agy Thomas, merges are verified by artifact (PR Reviewer
`approve` at the head SHA, CI green, handback file). A Codex PR Reviewer under `--yolo` has no
write denial (Codex runs no harness hook here). Hooks in a pane started without
`--dangerously-skip-permissions` (workspace trust): probed only with it.

By hand downstream: upgrade, then relaunch every Agy pane (`python3 scripts/astra-launch.py <role> --yolo`);
hooks load at session start. A project that edited `.agents/agents/<role>/agent.md` keeps its
copy: add `hooks:\n  - hooks.json` to its frontmatter.

---

# Astragentic 9.0.7

**`astra-launch.py` no longer passes `--effort` to an Agy model that refuses it, and `--yolo` reaches a read-only role.** From nizzy
(owner, 2026-12-10): Thomas set to `agy | gemini-pro-orchestrator | medium` started as another model.

| change | số đo | nguồn |
|---|---|---|
| **An Agy model id that names its effort (`gemini-4-neon-high`) or takes none (`gemini-pro-orchestrator`) gets no `--effort`**; other Agy ids keep it (`orchestrator.md` § Effort says so) | Agy 1.5.28, print mode: `--model gemini-pro-orchestrator --effort medium` → `--effort is not supported`; `--model gemini-4-neon-high --effort medium` → `conflicts with --effort=medium`; without `--effort` → SUCCESS. In a pane the first one started "Gemini 4 Neon (Medium)" instead. `agy models`: 20 ids, 17 effort-suffixed, 3 orchestrator. `tests/test_astra_launch.py` new case: fails on 9.0.6, passes now | owner's pane, `agy` probes, unittest |
| **`--yolo` now reaches a read-only role (PR Reviewer, BA) on Codex and Agy**: `--dangerously-bypass-approvals-and-sandbox` / `--dangerously-skip-permissions` instead of `-s read-only` / `--mode plan --sandbox`. Without `--yolo` nothing changes. On Claude a read-only role already got the bypass and kept only its tool denials; its contract is the limit there and now here | nizzy 2026-12-10: a Codex PR Reviewer launched `--yolo` as `dispatch-ticket` § PR gate says sat on "Would you like to run … git fetch origin" for the owner; the launcher dropped `--yolo` for read-only roles. Two unittest cases: fail on 9.0.6, pass now | owner's pane, unittest |

Claude argv is unchanged. Still not built for Agy: the git guard, the role overlay and
the dispatch mod (record, bells, merge gate) are Claude Code hooks and mod; an Agy Thomas or Builder
runs without them (nizzy, last 7 days on Claude: 35 git-guard denials, 21 refused commands, 23 TDD
gate refusals, 9 merge-gate refusals). Measuring Agy's `hooks.json` comes first.

By hand downstream: upgrade, then relaunch the Agy panes with `python3 scripts/astra-launch.py <role>`.

---

# Astragentic 9.0.6

**A pane that says it waits, with nothing running, is steered instead of parked; a worktree path
written half-quoted reaps its lane.** From nizzy (2026-12-10, on 9.0.4), measured here from the
pane's transcript, the dispatcher's transcript and the hook log.

| change | số đo | nguồn |
|---|---|---|
| **A Builder (any dispatched pane) whose turn ends with 0 agents running, a finished one idle, and words that say it waits is steered once by its own mod after the 5 s grace, instead of ringing.** The steer is the one the 15 s tick already sends a hold whose agents all finished ("read their results … then hand back or end your turn"); that tick covered only a hold with agents running at the Stop. A pane that parks again right after the steer rings as before | TRA-1938, 2026-12-09: code-review fork finished 20:08:15Z; three turns asked it for "final findings" and ended "wait for the actual completion notification"; the TURN-END reached Thomas at 20:08:53Z with "Agents: 0 running, 3 idle — nothing woke it", and Thomas answered "Builder đợi test chạy xong". Parked 7 h 08 min until the owner asked. Same shape as TRA-1321 (374 min, 5.1.2). Selftest `parkedSent` now needs the one steer first: fails on 9.0.5, passes now | builder and Thomas transcripts (read-only), `selftest.sh` |
| **`git worktree remove '<dir>'/<name>` is read as one shell word.** The parse took the quoted half alone, resolved it to the main checkout, matched no record entry, and left the lane on the board. A lane whose tab was closed (`tab_closed_at`) and whose worktree is gone is also dropped by the dispatcher's 30 s poll | 31 removals in this form in the hook log; 8 `review:<ticket>` rows left 3–23 h (one read "working 23h"), deleted by hand. Selftest `closedGoneReaped`: fails on 9.0.5, passes now | hook log, nizzy report, `selftest.sh` |

Not changed: nizzy's report read the 7 h as "no TURN-END reached the dispatcher"; it did, and was
misread. The bell text is unchanged; the pane no longer depends on the dispatcher reading it.
Claude lane only: the Codex runtime has no dispatch mod.

By hand downstream:
- Restart dispatched panes and the dispatcher after the upgrade (the mod loads at session start).
- Nothing else. Removing a worktree as one literal command remains the safest form.

---

# Astragentic 9.0.5

**A QA pane's messages no longer land on the owner.** From inception (2026-12-09, 9 QA runs on
9.0.4). A Claude QA pane runs under permissions on purpose; the friction was the message path.

| change | số đo | nguồn |
|---|---|---|
| **The mod refuses a QA pane's own SendMessage** (to its dispatcher by name, by address, or any name the mod would readdress there; its own agents still take messages). The reason tells it: the report is `$GATE_FILE`, the turn end and its last words reach the dispatcher from the record. QA's dispatcher line (overlay hook and lane-state footer) now says "send it no message" instead of "a written reply goes there" | 12 sends from gate panes to Thomas in 9 runs, held in the owner's pane; 1 appears delivered. Selftest `qaSendRefused`: fails on 9.0.4, passes now | inception report, transcripts, `selftest.sh` |
| **`herdr pane send-keys` into a recorded, live QA pane is refused on the dispatcher side**; a follow-up to a gate pane is typed input, `herdr agent prompt <agent> "…"` (`dispatch-ticket/GATE.md` § 3, both mirrors) | 16 `send-keys … Down Enter` calls by inception's Thomas that day, each approving a "Held message" dialog in a QA pane. Selftest `qaKeys` (QA pane refused twice, a Builder pane allowed): fails on 9.0.4, passes now | Thomas transcript, `selftest.sh` |

Not changed: QA still runs without `--dangerously-skip-permissions`. A dispatcher-side mod that
consumed a QA pane's free text was declined: that hold is the only check between a pane that reads
the live product and a bypass session. Claude lane only: Codex QA has no SendMessage.

By hand downstream:
- Restart QA panes after the upgrade (the mod and the overlay line load at session start).
- A dispatch helper that steers a QA pane with SendMessage or `send-keys` switches to
  `herdr agent prompt`. inception: the QA brief helper also printed the two file paths with stray
  quotes in 9 of 9 runs; that helper is the project's, fix it there.

---

# Astragentic 9.0.4

**`astra-retro` runs when a unit of work closes, not on a guess.** Owner, 2026-12-09: «gọi sau khi
xong epic», and proactively by hand. Matt Pocock's `retro` is owner-invoked only
(`disable-model-invocation: true`, one session); BMAD's retrospective runs after an epic.

| change | số đo | nguồn |
|---|---|---|
| **Thomas runs `astra-retro` right after the integration review, over the same merged range**, puts the ranked candidates to the owner and applies only what he approves (`thomas.md` Load row and § Integration review, `astra-retro` § When to run, both mirrors). The owner still calls it whenever he wants. The trigger "after friction, refusal/retry, or ~1 in 5 lanes" is gone | old trigger: 0 Skill calls, 0 slash runs, 0 `skills_run.astra-retro` in nizzy and inception since 9.0.0, over 22 tickets (inception 16, nizzy 6) and 2 refusals. Per merge would mean 542 (nizzy) / 340 (inception) runs in 30 days; integration reviews in the same 30 days: 28 / 11 | transcripts, dispatch-record.json, git log (read-only); `docs/audit/2026-12-09-904-field-incidents.md` row 1 |

Claude lane only: the Codex runtime ships no retro counterpart (`runtimes/codex/skill-map.json`).
Owed: retro runs per integration review, counted downstream after the upgrade.

By hand downstream: nothing. A project overlay that repeats the "1 in 5 lanes" rule can drop it.

---

# Astragentic 9.0.3

**A fresh 9.x project passes its own checks; `domain.md` is no longer required; per-ticket review
also judges the module a change lands in.** Found reviewing what 9.x needs of a project
(2026-12-08): `get.sh`/`install.sh --apply` into an empty repository, then the checks the
adaptation prompt tells the project to run.

| change | số đo | nguồn |
|---|---|---|
| **`check-reachability.py` check 10 resolves the ledger archive on a fresh project.** The walk skipped every directory below `.astraler/releases/`, the applied release included, so the archive's own `Bound: .agents/memory/recurring-failure-modes.md` read as a dead binding once 9.0.0 stopped copying the ledger into the project | scratch install of 9.0.2 into an empty repo: `FAIL 10`, exit 1; copying the archived ledger back in: 10/10, exit 0. nizzy and inception passed only because they still carry the 152 KB 8.x copy that the 9.0.0 note said could be deleted. New selftest case `check 10 fresh project`: fails on 9.0.2 (330 passed, 2 failed), passes on 9.0.3 (343/0) | scratch run, `selftest.sh` |
| **`check-requirements.sh --adapted` no longer reports the archive-only ledger as unrecorded drift** (a local copy that is present is still compared) | the same scratch install: `[MISS] payload files differ … recurring-failure-modes.md (absent)` | scratch run |
| **`docs/agents/domain.md` leaves the required list** (`check-requirements.sh`, `ADAPT-HARNESS.md` § 2). The domain language is `GLOSSARY.md`, read directly | 0 readers in `harness/` and `runtimes/`; 0 Reads in 7 days of nizzy and inception transcripts; the checker's message claimed `thomas.md` reads it, and `thomas.md`'s Load table does not | grep, transcripts |
| **Codex suite green again: the bundled `runtimes/codex/.agents/skills/astragentic-update-install/SKILL.md` re-synced with the harness copy** (9.0.1 edited the harness copy only, so a Codex install shipped the older text) | `tests/codex` on 9.0.2: 74 run, 2 failed (`test_shared_skill_reuses_legacy_copy…`, `test_common_stage_routes…`); on 9.0.3: 74 OK | `python3 -m unittest discover -s tests/codex` |
| **`check-requirements.sh` counts 8 `astra-*` skills** (`astra-retro` was missing; the doctor already counted 8) | 7 vs 8 | `check-requirements.sh:271`, `astragentic.sh:108` |
| **A Herdr lane gets its own role's overlay at its first SessionStart.** `hook-role-overlay.py` read `ASTRA_DISPATCH` (Orca only) and the record by session id (written by the mod during that same session start), so every fresh Herdr pane fell through to `thomas` and was handed `overlays/thomas.md`. It now reads the tab label with `herdr tab get $HERDR_TAB_ID`, as the mod's `whoAmI` does. Claude lane only: the Codex lane has no overlay hook | inception gate-IN-649 (QA, 2026-12-08 13:03Z) started with the thomas overlay; in lane-worktree transcripts, first SessionStart handed the thomas overlay in 324 sessions (inception 154, nizzy 170). New selftest case: stub `herdr` labelled `qa:IN-649` gets the QA overlay; planted copy without the label read gets thomas (344/0) | inception report, transcripts, `selftest.sh` |
| **A refused Skill call is no longer recorded as run** (dispatch mod, `tool.call` Skill: the result's `isError` is now read beside `deny`) | inception shaper-arch-1208, 2026-12-08T10:27:16Z: `Skill(astra-to-spec)` → tool_use_error (disable-model-invocation), yet `skills_run.astra-to-spec` written from `tool.call`. New selftest assertion fails on the previous commit, passes now (345/0). Whether a live Skill tool_use_error sets `isError` in the mod's result: chưa đo (the mod reads it the same way for Bash) | inception transcript + dispatch record, `selftest.sh` |
| **A slash brief sent to a busy pane goes back to its sender as `[astragentic-dispatch] BUSY …`** instead of reaching the running turn as prose with its brief mark and exemptions stamped. Steering without a leading slash still reaches the turn | the same lane: the brief arrived mid-turn, the command never ran, the model then called the skill and was refused (row 8). New selftest case fails on the previous commit, passes now | inception report, `register.tsx` session.receive, `selftest.sh` |
| **`astra-review` Standards lens (and `codex-astra-review`) also reads the module the change lands in**: a responsibility added to a file that already holds several, a helper re-implemented, coupling across a boundary. Caused by the change → a finding; pre-existing debt → a `refactor candidate` line, deferred, listed in the handback. Never blocks | inception: `postgres.go` 9,173 lines, `storage.go` 7,084, hand-written fake 7,675; nizzy `main.go` 6,801. In 30 days 91% of commits that touched a file of 2,000+ lines made it longer (nizzy 319/352, inception 158/174). Effect on findings: chưa đo | `wc -l`, `git log --first-parent --since=30.days`, owner 2026-12-08 |

Whole-codebase quality review is not in the harness: it goes to the `astra-crew` plugin so a
project without Astragentic can use it (owner, 2026-12-08).

By hand downstream:
- Upgrade, then restart dispatched panes. Keep or delete `docs/agents/domain.md` as you like;
  nothing reads it.
- A dispatcher that gets `BUSY key=… pane=…` back waits for that pane's TURN-END and sends the
  brief again. The two mod fixes and the overlay fix are Claude lane only; Codex has no dispatch mod
  and no overlay hook.
- Deleting `.agents/memory/recurring-failure-modes.md` (151 KB) is now safe: check 10 and
  `check-requirements.sh` read the archive.

---

# Astragentic 9.0.2

**Selftest gate fix for 9.0.x (`330/330` green on `install.sh --apply`).**
Updates `selftest.sh` doctor fixture from `7/7` to `8/8 astra-* skills` (matching the `astra-retro`
skill added in 9.0.0) and keeps Check 10 in `check-reachability.py` scanning any local project
memory ledger alongside the applied-version archive.

| change | số đo | nguồn |
|---|---|---|
| **`selftest.sh` doctor fixture updated to `8/8 astra-* skills`:** aligns the doctor assertion with `astragentic.sh`'s 8-skill list (`astra-retro` added in 9.0.0) | `install.sh` staging gate on `nizzy` failed `astragentic.sh doctor` (`7/7` vs `8/8`); fixed to `8/8` | `nizzy` 9.0.1 apply run |
| **`check-reachability.py` Check 10 project layout:** continues scanning any local `.agents/memory/*.md` alongside the applied-version archive so project-local ledger bindings are never skipped | `install.sh` staging gate failed `check 10 project layout`; restored 0-failure pass | `nizzy` 9.0.1 apply run |

No manual migration required from 9.0.0/9.0.1.

---

# Astragentic 9.0.1

**Patch release hardening v9.0.0 — Codex Gate Review & Downstream Field Fixes.**
Fixes 11 defects caught by the post-9.0.0 `codex-arm` (`gpt-6.2-astra`) review and downstream
adoption: restores autonomous `astra-retro` invocation and existing coding-standards/glossary home
discovery, closes Team/Enterprise `hook-role-overlay.py` edge cases, hardens `register.tsx`
overlay-combined brief validation / busy re-brief footers / post-call companion tracking /
confirmed-absence worktree reaping, and fixes archive-first ledger resolution on downstream 9.x
projects.

| change | số đo | nguồn |
|---|---|---|
| **Model-invocable `astra-retro` & existing standards/glossary home discovery (`astra-retro`, `astra-review`, `pr-reviewer.md`, `astra-grill-with-docs`, `astragentic-update-install`):** removes `disable-model-invocation: true` from `astra-retro` so Thomas can invoke it at its documented trigger while preserving approval-before-apply; routes judgement-call rules to existing project coding-standards homes (e.g. `CODING_STANDARDS.md` or stack playbooks like `*-implement`) instead of forcing duplicate files; reuses existing glossary files before creating `GLOSSARY.md`; clarifies post-`--apply` commit authorization before worktree dispatch | Downstream `inception` field report + `codex-arm` pass 1 (#11); paired `.agents/skills` ↔ `.claude/skills` 100% byte-identical; `check-reachability.py` 10/10 OK | `inception` 2026-12-08 feedback, `codex-arm` pass 1 & 2 |
| **Team/Enterprise `hook-role-overlay.py` edge-case hardening:** validates recorded session branch on `source=resume` (even when `ASTRA_DISPATCH` is set or branch lookup is inconclusive, emitting `STOP` on mismatch while keeping same-branch resume quiet); adds dispatcher `ARM: off` / `CLAUDE LENS: off` notices; honors a briefed Builder's recorded `review_gate` (`"review_gate" in entry` or `last_brief_received_at`) instead of flipping on live plug edits | 6/6 targeted regression cases pass (`stray resume`, `same-branch resume`, `dispatcher ARM:off + lens:off`, `briefed review_gate=null`, `ASTRA_DISPATCH stray resume`, `legacy last_brief_received_at`) | `codex-arm` pass 1 (#1–3) & pass 2 (#3–4) |
| **Claude Mod `register.tsx` safety hardening:** builds the final brief (`dispatch-brief` overlay included) once before validation and scans all `FLOW:` blocks so split `FLOW: astra-ui` + `UX: n/a` conflicts cannot slip through; attaches `stateFooter` on busy re-briefs while keeping normal steering untouched; updates `armJobOpen` only after successful companion calls; uses `confirmedAbsent()` (`test -e` exit 1) and preserves the record on inconclusive Orca probe | Static parity + `codex-arm` pass 1 (#4, #8–10) & pass 2 (#5, #7) | `codex-arm` pass 1 & 2 |
| **Archive-first ledger resolution on downstream 9.x repos (`ledger-rules.py`, `ledger-index.sh`, `docs-staleness-audit.sh`, `check-reachability.py`):** resolves `.astraler/releases/<applied>/harness/.agents/memory/recurring-failure-modes.md` ahead of any retained 8.x local copy while targeting `.agents/memory/{RULES,INDEX}.md`, and fails Check 10 explicitly when an applied 9.x archive is missing | `ledger-rules.py --check`, `ledger-index.sh --check`, `check-reachability.py .` (10/10 OK, 70 assertions), `docs-staleness-audit.sh .` (clean) | `codex-arm` pass 1 (#5–7) & pass 2 (#8) |

No manual migration required from 9.0.0. Upgrade via `.astraler/astragentic.sh update --apply`,
commit the applied harness files on `main` (with owner go), and restart live Claude panes to load
the updated mod.

---

# Astragentic 9.0.0

**Zero-Sediment Factory — Hardened Mod/Hooks, Dated Memory, PR Merge Danger & Environment Retro.**
Eliminates Team-account `prompt.compose` blind spots, retires the dead per-Bash `hook-test-run.py`
hook, consolidates 7 Bash mod handlers into one ordered safety pipeline, stops shipping the 151 KB
narrative archive to downstream project git trees, introduces `astra-retro` + `GLOSSARY.md` +
structured PR `Merge Danger` / `Evidence` + Builder pre-merge base sync, and folds the 2026-12-07
`nizzy` field fixes (`TRA-1895`, `TRA-1887`) plus Claude `2.1.337` launcher flags.

| change | số đo | nguồn |
|---|---|---|
| **Team-safe dynamic lane context (`hook-role-overlay.py` + `register.tsx` `session.receive`):** moves `REVIEW: pr`, `KIND: quick`, `QUICK LANES`, `REVIEW GATE: pr`, `ARM: off`, `CLAUDE LENS: off`, dispatcher identity, and stray-branch warnings into `SessionStart` (`hook-role-overlay.py`) and Turn-1 brief footers (`session.receive`), eliminating silent drops on Team/Enterprise accounts where `cc-plugin-sec-default` skips `prompt.compose` | 23 Team sessions skipped `prompt.compose` in `nizzy` (11 QA, 10 Builder); `hook-role-overlay.py` verified on startup/compact + dynamic-only repos without static overlay files | `nizzy` 7.0.6 audit, `selftest.sh` |
| **Retire dead `hook-test-run.py` from `settings.json` (`PostToolUse` + `PostToolUseFailure`):** removes per-Bash shell + Python spawning that logged to `/tmp/harness-test-runs/` with 0 readers since 8.0.0 | 0 callers in `register.tsx` or `scripts/`; 2 settings hooks removed | Repo grep audit + `selftest.sh` |
| **Consolidated Bash safety pipeline & 2 field fixes in `register.tsx`:** merges 7 standalone `tool.call(Bash)` handlers into 1 explicit priority pipeline (`self-close → cross-host → refused-in-dispatched → wait-gate → deploy-gate → companion/tabs → pr-reviewer`), refuses contradicting `FLOW: astra-ui` + `UX: n/a` (`TRA-1895`), and reaps removed worktrees by absence rather than exit code (`TRA-1887`) | `nizzy TRA-1895` (1/266 FLOW-ui briefs skipped `astra-ui`); `nizzy TRA-1887` (exit-1 chained command left ghost live Builder blocking `builder-target`); planted tests fail on 8.1.0, pass on 9.0.0 | `docs/audit/2026-12-07-811-field-incidents.md`, `selftest.sh` |
| **Claude `2.1.337` launcher hardening (`scripts/astra-launch.py`):** appends `--allowedTools Grep,Glob` alongside `--dangerously-skip-permissions` (`--yolo`) and `--disallowedTools Edit,Write,NotebookEdit` for `pr-reviewer` on Claude (tool-level read-only parity with Agy & Codex) | 28/28 unit tests pass on `/usr/bin/python3` (Python 3.9.6) | `tests/test_astra_launch.py` |
| **Zero-Sediment Memory (`ledger-rules.py`, `RULES.md`, `install.sh`, `astragentic.sh doctor`, `thomas.md`):** `ledger-rules.py` extracts concise rule takeaways (truncated lines reduced `61/67 → 13/65`) and omits superseded entries; `install.sh --apply` keeps the 151 KB `recurring-failure-modes.md` in `.astraler/releases/<v>/` instead of copying it into downstream git trees; `astragentic.sh doctor` warns (non-blocking) when `.astraler/project/overlays/*.md` exceeds 1,500 words; `thomas.md` mandates dated + commit-cited (`as of <sha>`) memory entries | `nizzy` overlays measured 7,178 words before trim; `RULES.md` reduced 4,097 → ~3,500 words with 5× fewer truncated lines; 151 KB saved per downstream git tree | `nizzy` rule audit, `ledger-rules.py --check`, `astragentic.sh doctor` |
| **Structured PR `Merge Danger` + `Evidence`, Builder pre-merge sync & fresh-context subagents (`builder.md`, `pr-reviewer.md`, `astra-review`, `astra-implement-with-tdd`):** standardizes PR body into `## Summary` / `## Evidence` (`Before:`/`After:`) / `## Merge Danger` (`Door: one-way|two-way`, `Blast Radius:`); Builders sync `origin/<base>` before final push for clean `astra-merge.sh` merges; all subagent lenses explicitly run in fresh context windows; `GLOSSARY.md` (with `CONTEXT.md` fallback) added across roles & mod subagents | Paired skill trees `.agents/skills/` ↔ `.claude/skills/` 100% byte-identical | `builder.md`, `pr-reviewer.md`, `astra-review`, `astra-implement-with-tdd` |
| **New paired skill `astra-retro`:** environment retrospective (~1 in 5 lanes or after friction/refusals) enforcing *mechanical violation → deterministic check (linter/hook/CI); judgement call → `CODING_STANDARDS.md` for Reviewer; keep Builder/overlays lean* | 1 new paired skill (`astra-retro`) wired in `thomas.md` Load table | `harness/.agents/skills/astra-retro/SKILL.md` |

## Migration from 8.x

- Upgrade via `.astraler/astragentic.sh update --apply` (or `bash install.sh <target> --apply`).
- Remove the retired `PostToolUse` and `PostToolUseFailure` `hook-test-run.py` blocks from your
  project's `.claude/settings.json` (and delete `scripts/hook-test-run.py` if present).
- Optionally delete your project's local `.agents/memory/recurring-failure-modes.md` (151 KB) —
  `RULES.md` + `INDEX.md` stay in git and the full archive remains under `.astraler/releases/9.0.0/`.

---

# Astragentic 8.1.0

**Thin Thomas — Zero-Bottleneck Merge & Self-Close Guard.** Eliminates Thomas's merge-path friction,
removes the mandatory hand-written QA plan dispatch blocker, guards against self-closing Thomas's own
terminal/tab/pane, and fixes `usage-report.py` root-session misattribution. Measured on `nizzy`
(2026-12-06).

| change | số đo | nguồn |
|---|---|---|
| **Self-close guard in Claude mod, `scripts/hook-git-guard.py`, and `scripts/astra-merge.sh`:** refuses passing the caller's own `$ORCA_TERMINAL_HANDLE`, `$HERDR_TAB_ID`, or `$HERDR_PANE_ID` to `orca terminal close` or `herdr tab\|pane close` | `2026-12-06T11:47:10Z` (TRA-1892): `orca terminal close --terminal term_35c8e9cf-...` killed Thomas's own tab mid-cleanup (`ptyKilled: true, cause: operator_close`) | `nizzy` 2026-12-06 incident log |
| **1-shot `scripts/astra-merge.sh` merge, write-back & cleanup helper:** merges the approved PR, runs `scripts/ticket-done.sh`, releases/removes the worktree, deletes the branch, and closes the dispatched terminal/tab (with self-close check) in one command | Thomas session `5dbeec7a`: 430 model calls / 364 Bash calls (91%) in 5 h; 25–40 piecemeal Bash calls per merge | `nizzy` 2026-12-06 session `5dbeec7a` |
| **Optional `QA plan:` (retired "No QA plan, no dispatch" refusal):** mod verifies `QA plan: <path>` only when named; `qa.md` derives its trace matrix directly from the ticket's Acceptance Criteria + PR body when omitted, and runs its own stack/env check inside the QA pane | Thomas session `5dbeec7a`: 220 min between TRA-1885 → TRA-1886 for a 5-line patch (gate ~3 min) due to hand-writing a 24-case QA plan, chasing 2 pre-existing failing selftests, and pre-building the QA env | `nizzy` 2026-12-06 session `5dbeec7a` |
| **Thin Thomas contract (`thomas.md`) & synced dispatch skills (`dispatch-ticket/{SKILL,CLEANUP,ORCA}.md`, `dispatch-ticket-claude/SKILL.md`):** defines Thomas strictly as a router & merge button — no hand-written QA plans, 3-command cap on pre-existing/env failures (bounce to Builder / `dev` / QA), trust independent `pr-reviewer` approval at `HEAD` without re-grepping the diff, and never self-close | `thomas.md` & `qa.md` stay inside always-on word budgets (`docs-staleness-audit.sh` clean); `.agents/skills/` ↔ `.claude/skills/` 100% byte-identical | `docs-staleness-audit.sh`, `diff -q` |
| **Accurate `scripts/usage-report.py` role attribution:** excludes non-Thomas root-directory Q&A sessions from the `thomas` bucket so per-role turn and cost metrics measure real orchestration load | Root-dir Q&A session `f1f46f21` (3,232 turns / 3,060 `Read` calls) was misclassified into `thomas` | `nizzy` 2026-12-06 `usage-report.py` audit |

No manual migration required from 8.0.x.

---

# Astragentic 8.0.1

Patch release closing role and dispatch-skill wording leftovers from 8.0.0 so every role contract and Claude dispatch doc matches 8.0.0 behavior.

| change | số đo | nguồn |
|---|---|---|
| `dispatch-ticket/GATE.md` publishes non-Claude QA verdict to `.astraler/state/lanes/qa-<artifact-key>.md` beside gate history | 1 step wired to match `register.tsx` `qaLaneFileVerdict` | `GATE.md` § 3, `register.tsx:381` |
| `dispatch-ticket-claude/SKILL.md` & `dispatch-ticket/SKILL.md` synced to 8.0.0 (removed retired TDD RED-run / test-file gate & `TDD: n/a` references; documented cross-vendor PR/QA fallbacks) | 0 remaining RED-run/test-file-gate contradictions in `dispatch-ticket*` | `grep` sweep + `docs-staleness-audit.sh` |
| `thomas-claude.md`, `ba.md`, `quick-builder.md`, `dev.md`, `shaper.md` aligned to 3-runtime routing (`scripts/astra-launch.py`, `dispatch-ticket-{claude,agy,codex}`) | 5 role contracts updated; `shaper.md` stays under word budget | `docs-staleness-audit.sh`, `check-reachability.py` |

No manual migration required from 8.0.0.

---

# Astragentic 8.0.0

**Thin Harness, Native Engine** — one thin orchestration harness spanning 3 runtimes (`claude`,
`agy`, `codex`) × 2 hosts (`orca`, `herdr`). Implementation, navigation, and pre-PR review run on
each runtime's native strengths while the harness keeps worktree isolation, routing, and artifact
gates minimal, explicit, and runtime-honest. Measured before implementation in
`docs/audit/2026-12-05-3-runtime-probe.md` (`claude 2.1.336`, `agy 1.5.24`, `codex 0.174.0`,
`orca 1.4.290`, `herdr 0.9.5`).

| change | số đo | nguồn |
|---|---|---|
| **Builder Build & Verify (no mandatory RED-first TDD commit blocker):** `astra-implement-with-tdd` keeps its path and frontmatter (`name: astra-implement-with-tdd`, `disable-model-invocation: true`) and replaces the mandatory RED-first commit ceremony with Build & Verify (red-first encouraged for bug reproductions and tricky seams, never a commit blocker) | 1 shared skill tree `.agents/skills/` ↔ `.claude/skills/` verified readable by Codex 0.174 native discovery (`Both probe-codex-skill and probe-agents-skill are listed`) and Claude Code | `docs/audit/2026-12-05-3-runtime-probe.md` |
| **Native pre-PR review per runtime:** runtime supplements `.agents/roles/builder-claude.md`, `.agents/roles/builder-agy.md`, and `.agents/roles/builder-codex.md` own each runtime's native pre-PR review; `check-reachability.py` extends `RUNTIME_SUFFIXES` with `-codex` and `-agy` | 3 runtime supplements (`-claude`, `-agy`, `-codex`) recognized cleanly without breaking role-launcher reachability | `docs/audit/2026-12-05-3-runtime-probe.md` |
| **Agy native role adapters (`.agents/agents/<role>/agent.md`) + installer/doctor checks:** every `.claude/agents/<role>.md` has a matching Agy adapter with explicit `tools:` frontmatter (write roles declare write tools; read-only roles `ba` and `pr-reviewer` omit `write_file`/`edit_file`); `install.sh` enforces role-name parity at staging and `astragentic.sh doctor` adds check #5; `prompts/ADAPT-RUNTIME.md` adds the Agy adaptation route | Live `agy 1.5.24`: without `tools:` frontmatter, Agy exposed read-only tools only even with `enable_write_tools: true`; with explicit `tools: [read_file, write_file, edit_file, run_command]` Agy exposed full write tools. `agy --agent` discovers `.agents/agents/<role>/agent.md` natively; `agy -p` 4/4 exit 0 in 11–22 s | `docs/audit/2026-12-05-3-runtime-probe.md` |
| **Unified `scripts/astra-launch.py` & `dispatch-ticket-{agy,codex}`:** resolves runtime argv from `.agents/orchestrator.md` while keeping `orca` and `herdr` commands literal; delivers briefs by file outside worktrees; isolates non-Claude lane metadata in `.astraler/state/lanes/` (never touching `.astraler/state/dispatch-record.json`); explicitly STOPs on Orca `blockedReason: "agent-trust-workspace"` and Herdr `blocked` readiness | Live `orca 1.4.290`: `terminal create` 2/2 `ok: true, surface: "visible", orphaned: false`; untrusted dir `wait --for tui-idle` 2/2 `satisfied: false, blockedReason: "agent-trust-workspace"`; trusted dir 2/2 `satisfied: true` (Agy & Codex); `terminal close --tab` 4/4 clean. `herdr 0.9.5`: `--kind` lists `claude`, `codex`, `agy` | `docs/audit/2026-12-05-3-runtime-probe.md` |
| **Cross-vendor PR Reviewer GitHub fallback & selective multi-runtime QA:** `dispatch-ticket/SKILL.md` and `dispatch-ticket/GATE.md` route Builder, PR Reviewer, Quick Builder, Dev, and QA across `claude`, `agy`, and `codex` per `.agents/orchestrator.md`; the Claude dispatch mod accepts cross-vendor GitHub PR approvals under the PR gate | Live `agy 1.5.24` hooks: `.agents/hooks.json` fires `SessionStart`, `PreToolUse`, `PostToolUse`, `Stop` without editing user config; `PostToolUse` reports exit status in `result` (`Command exited with code 1.`) with empty `error` | `docs/audit/2026-12-05-3-runtime-probe.md` |

## Migration from 7.x

- Upgrade via `.astraler/astragentic.sh update --apply` (or `bash install.sh <target> --apply`),
  then read `.astraler/releases/8.0.0/ADAPT-RUNTIME.md` in your active runtime (Claude Code, Agy,
  or Codex).
- `.agents/orchestrator.md` is owner-kept scaffold and is not overwritten by `--apply`. To use
  multi-runtime dispatch, optionally add a `ba` row and set the `Runtime` column to `claude`,
  `agy`, or `codex` on any role row — **keep the `Advisor` column header intact** (blank cell for
  non-Claude rows).
- Run `.astraler/astragentic.sh doctor` after applying to verify paired `astra-*` skills, UI
  standard plugs, and `.agents/agents/<role>/agent.md` adapters (`name:` and `tools:` frontmatter).
- Restart live dispatched Claude panes after upgrading so they load the updated dispatch mod.

Not covered (`chưa đo`): live `herdr agent start --kind agy|codex` + `herdr agent wait` (the
2026-12-05 probe ran inside an Orca session, preserving the one-host-per-session rule); Agy/Codex
worktree trust inheritance under `.claude/worktrees/`; Codex `PostToolUse` exit-code payload inside
a project with trusted `/hooks` (Codex 0.174 disables `.codex/hooks.json` until project trust is
granted).

# Astragentic 7.0.8

One field fix, measured before it was built (2026-11-30). Row 57 (4/7) in
`docs/audit/2026-11-27-700-field-incidents.md`. Carries 7.0.7.

| fix | số đo | nguồn |
|---|---|---|
| A background shell that ends in the middle of a turn releases the pane's held TURN-END on a Team or Enterprise account too: the mod also reads its notice from `prompt.submit` (origin `task-notification`). The held line names the task id (`shell <id>: <command>`), so a dispatcher can hand a compacted pane the id for `TaskStop` | nizzy TRA-1775 (7.0.6): TURN-END held 40+ min on a `pnpm -r test` that had ended, 2 hand-backs lost; released within seconds after TaskStop of the id pulled from the transcript (record `last_turn_end_at` 21:18:53Z). Canary on the same kind of account: `prompt.attachment` skipped by cc-plugin-sec-default, `prompt.submit` delivered `<task-id>` with origin `task-notification`. Planted `bgShell` case 4: 7.0.7 keeps the hold, 7.0.8 releases it | row 57 (4/7) |

By hand downstream:
- Upgrade, then restart each dispatched Claude pane so it loads the new mod. A pane holding a
  stale shell now: `TaskStop <id>` in that pane (the id is on its held line after the upgrade).

Not covered: the canary ran under `claude -p`; an interactive pane's delivery is the same code
path by the type documentation, `chưa đo` live. The Codex lane has no dispatch mod.

# Astragentic 7.0.7

Two field fixes on the owner's word (2026-11-30, under the 7.0.x freeze). Rows 60 and 61 in
`docs/audit/2026-11-27-700-field-incidents.md`. Carries 7.0.6.

| fix | số đo | nguồn |
|---|---|---|
| `orca terminal create` is refused when `ASTRA_DISPATCH` has no role prefix (`ASTRA_DISPATCH=TRA-1774` instead of `ticket:TRA-1774`). Such a pane matched no identity and ran as a root session, silently: the brief went in as plain text, its slash command never ran, no RECEIVED, no TURN-END, nothing on the record | nizzy 2026-11-30: one Thomas session wrote 6 bare creates (TRA-1707, 1770, 1771, 1773, 1774, 1777); the 4 open entries held only kind/role/dispatched_at. Prefixed creates since 11-20: `ticket:` 94, `qa:` 100, `spec:` 10, all registered. After a relaunch with `ticket:` and `--resume`, 3 of 3 panes registered and acked. Planted `bareKey`: 7.0.6 lets both bare forms run, 7.0.7 refuses them, the prefixed create runs on both | row 60 |
| The git guard judges a subagent's call by the pane's role as well as the subagent's: a `general-purpose` or `Explore` subagent inside a BA pane can no longer commit or push | Stub: marker `ba` plus a subagent payload (`agent_id`, `agent_type: general-purpose`): `git commit` allowed on 7.0.6, denied on 7.0.7; `git log` allowed on both; the BA pane's own commit denied on both. Field exposure: subagent_type `general-purpose` 9239, `qa` 76 raw transcript lines (nizzy + inception) | row 61 |

By hand downstream:
- Upgrade. Nothing else: a correct dispatch is unchanged. A Thomas that writes a bare
  `ASTRA_DISPATCH` now gets a refusal that names the `ticket:<KEY>` form.

Not covered: whether a live subagent payload carries `agent_id` and the subagent's own
`agent_type` is taken from Claude Code's hook documentation and the stub, not from a live session
(`chưa đo`); no field case of a subagent commit in a read-only pane was found. The Codex lane runs
neither the dispatch mod nor this guard: not covered there.

# Astragentic 7.0.6

Field fixes from nizzy's BA pane and from the 7.0.5 field scan (2026-11-29), on the owner's word.
Rows 58, 58b and 59 in `docs/audit/2026-11-27-700-field-incidents.md`. Carries 7.0.5.

| fix | số đo | nguồn |
|---|---|---|
| A project's role overlay (`.astraler/project/overlays/<role>.md`) reaches the pane through a SessionStart hook, `scripts/hook-role-overlay.py`, at startup, clear and compact. The mod no longer adds the file itself, so an account where both run reads it once | On a Team or Enterprise Claude account the built-in `cc-plugin-sec-default` skips the mod's `prompt.compose`: the runtime's notice in 23 nizzy sessions after 7.0.5 (11 QA, 10 Builder, 2 Quick, 1 BA, 1 Thomas), 60 before. Settings hooks run on that account (the git guard refused BA commands there the same day). Planted: a hook that ignores `ASTRA_DISPATCH` hands QA the Thomas overlay and the case names it | row 59 |
| The read-only guard (BA, PR Reviewer) matches git subcommands, not words: `merge-base`, `merge-tree`, `worktree list`, `stash list/show`, `tag -l/--contains` pass; `git merge`, `stash push`, `tag v1` are still refused | nizzy BA panes: 3 refusals of `git merge-base` (11-29), 3 of `git worktree list` (11-12, 11-28), each killing the script it sat in. Planted: the 7.0.5 guard denies merge-base and worktree list, 7.0.6 allows them, `git merge --no-ff` denied on both | row 58 |
| QA Safety b names the standing grant: a project may authorize mutations per venue (local, staging, production) in `overlays/qa.md`, with the operations and the condition that ends it; outside it the non-mutating default holds. Consent to drive a live session (a) stays per run | Every nizzy staging and production walk since 11-21 ran "Authorized mutations: NONE"; the last write-chain walk (11-24, local) ended FAIL at P0 | row 58b |

By hand downstream:
- Upgrade; the installer merges the new SessionStart entry into `.claude/settings.json`. Start
  each pane afresh (a resumed pane does not get the overlay again; it already has it, or, on a
  Team account before 7.0.6, it never had it: restart those).
- A project that wants standing QA authorization writes it in `overlays/qa.md` on the owner's word.

Not covered: the mod's other `prompt.compose` sections (ARM or Claude lens off, `KIND: quick`,
`REVIEW: pr`, the dispatcher's address) still do not reach a pane on a Team account: their effect
is `chưa đo`. `prompt.attachment` is skipped there too, so a background job that ends mid-turn
leaves the held-wake count until the next turn start (`chưa đo` how often). A live canary that the
model lacked the overlay text was not run; the evidence is the runtime's own notice. The Codex lane
has no read-only role guard and no overlay hook; its QA reads `overlays/qa.md` itself. The walk
coverage ledger (row 58c) stays in nizzy until a release cycle measures it.

# Astragentic 7.0.5

Field fixes from nizzy's report after ~16 merges on 7.0.3 (items 2–8), measured on its
transcripts, record and git (2026-11-26..28) before any change. Row 57 in
`docs/audit/2026-11-27-700-field-incidents.md`. Carries 7.0.4.

| fix | số đo | nguồn |
|---|---|---|
| A QA brief goes as plain text: GATE.md no longer says its first line is a slash command. QA has none, and a `/astra-qa-walk` first line ends the turn `command-failed` | 2 of 2 QA briefs that opened with `/astra-qa-walk` failed (qa:stage1128e, qa:TRA-1730, 11-28 13:30Z); the harness ships no command by that name | row 57 (item 2) |
| A merge that runs in another checkout (`cd <gate> && git merge`, `git -C <gate> merge`) gets none of the post-merge notes, and `git merge-tree` / `merge-base` no longer read as a merge | 31 "merged owing a QA walk" notes came from merges into a gate worktree, all false (the ticket was not on the base). Planted `elsewhere`: 7.0.4 notes the cd and -C merges, 7.0.5 does not, a base merge noted on both (the merge-tree case is quiet on both: it guards the regex, it does not plant) | row 57 (item 3b) |
| A merge's own result no longer names the ticket it just brought in as owing ticket-done; a ticket merged earlier and still unstamped is still named, and the push guard and the brief check still hold it | 131 such notes on 77 tickets, all 77 stamped afterwards (2 within 2 min, 51 within 10). Planted in `owedWhen`: the merge's own result quiet, a later merge names it | row 57 (item 3a) |
| A pane holding its TURN-END for its agents wakes itself when every one of them has finished: two 15 s ticks at 0 live agents and background jobs submit the steer Thomas used to type, once | 4 held-stale bells named code-review agents; in 3 the agents had finished 3.9–6.5 min in, and the holds (20.0–25.6 min) ended only when Thomas steered the pane. Planted `heldWake`: running 0, one tick 0, two ticks 1, a third still 1 | row 57 (items 4, 7) |

By hand downstream:
- Upgrade, then restart each dispatched Claude pane (a Builder whose worktree forked before the
  upgrade needs a base merge first: a pane loads the mod from its own worktree).
- Write a QA brief without a slash first line.
- nizzy: item 5 (the visual-evidence line) and item 8 (copyguard in the scoped station gate) are
  the project's own scripts; see the finding sent to its Thomas.

Not covered: 6 of 69 QA notes where the QA bell came after the Builder's last turn but the record
had no QA turn end (`chưa đo` why); an exited pane's record that still says mid-turn (whether the
panes had exited: `chưa đo`); parallel `orca terminal create` (5 launches, 11 lanes, no lost write
or misrouted brief found: no change). The Codex lane: these notes and holds live in the Claude mod.

# Astragentic 7.0.4

One blocking field fix from nizzy after 7.0.3, on the owner's word (2026-11-29). Row 56 in
`docs/audit/2026-11-27-700-field-incidents.md`.

| fix | số đo | nguồn |
|---|---|---|
| A dispatched pane's Skill call is recorded from the Skill tool call as well as from `skill.prompt`, once when both fire. On a Claude account in a Team or Enterprise organization, Claude Code's built-in cc-plugin-sec-default runs first and keeps `skill.prompt` from user-installed plugins, so `skills_run` stayed empty and the merge gate refused lanes whose steps had run | nizzy Orca Builders TRA-1731, TRA-1739: `skills_run` `{}`; 204 "hook was skipped" notices from 2026-11-28 09:22Z, none before. Planted `skillByTool` in the dispatch mod section ("a brief sent to name [ref]"): 7.0.3 `false:1`, 7.0.4 `true:1` | row 56 |

By hand downstream:
- Upgrade, then restart each dispatched Claude pane: a pane loads the mod from its own worktree, so
  a Builder whose worktree forked before the upgrade needs a base merge first.
- A lane whose steps ran under 7.0.3 on such an account has no record of them. Re-run the missing
  steps in a 7.0.4 pane, or the owner rules on that merge himself. Do not write `skills_run` by hand.

Not covered: `prompt.compose` and `prompt.attachment` are fenced the same way, so the sections the mod
adds to a pane's prompt (the brief's REVIEW and flow lines, the compaction note) do not reach the
model on such an account: `chưa đo` what that changes in a lane. The Codex lane has no such plugin.

# Astragentic 7.0.3

Two field fixes from nizzy after 7.0.2, on the owner's word (2026-11-28). Rows 53–54 in
`docs/audit/2026-11-27-700-field-incidents.md`.

| fix | số đo | nguồn |
|---|---|---|
| A QA gate pane's turn end rings in the Thomas that opened it, also when the tab was opened with herdr's global flags first (`herdr --session <name> tab create --label qa:<key>`). The claim read only `herdr tab create`, so such a gate entry had no dispatcher and the first project-root session to poll (a BA, dev or Quick Builder pane) rang it | nizzy 11-26..28: 25 of 48 gate tab creates carried `--session`, all 25 unclaimed; 28 of 227 gate bells appeared in a non-Thomas session (BA 24, dev 3, Quick Builder 1). Planted in `mod send/ack keys`: 7.0.2 fails, 7.0.3 passes | row 53 |
| A project that lists its deploy commands in `.astraler/project/deploy-command-pattern` (one regex per line, `#` comments) has them refused while the base the box pulls (the checkout's upstream, else HEAD) carries a merge after the last `arm(integration):` round. The refusal names the merges and what to run. An owner who deploys without the review has `arm(integration): skipped by the owner — <his words>` committed instead: recorded in git, not checked | nizzy 2026-11-28: 9 merges between rounds `c3ea4273f` and `0414f1459` went to staging and prod; 255 merges and 21 rounds in the two weeks before; one P0 (two tickets right alone, wrong together) caught 11-27 only because a round ran first. Planted in `mod merge gate`: no plug passes, a merge after the last round is refused and named, a round after it passes; without the hook the section fails | row 54 |

By hand downstream:
- A project that wants the deploy check writes `.astraler/project/deploy-command-pattern` with the
  commands that change its boxes (for example the `git pull` on the box, or `docker compose … up`)
  and tests one pattern against a past deploy command. Without the file nothing changes.
- nizzy: the "Integration review BEFORE every deploy" paragraph in its Thomas overlay can shrink to
  a pointer once the plug is in.

Not covered: the Codex lane (the check lives in the Claude mod; 0 Codex sessions downstream since
11-24). A deploy command the pattern does not match is not checked.

# Astragentic 7.0.2

Two fixes found on the first PR-gate trial (nizzy TRA-1707), both only on a lane under the PR gate.
Rows 48–50 in `docs/audit/2026-11-27-700-field-incidents.md`.

| fix | số đo | nguồn |
|---|---|---|
| A QA pane briefed by `herdr agent prompt` (GATE.md) writes its verdict onto the ticket's entry; the PR-gate merge also reads it from the QA entry's pending turn end, so a lane whose QA ended under 7.0.1 needs no second walk | nizzy TRA-1707: QA PASS at 12:49Z sat on the QA entry, the ticket entry said `qa_verdict: null`, the merge was refused. Planted `qagate` and `prQaPending`/`prQaPendingOld`/`prQaPendingFail`: 7.0.1 fails, 7.0.2 passes | row 48 |
| A clean merge of the base into the branch after the approve is judged on the branch's own line (`--first-parent`); 7.0.1 walked the base's own commits and called the merge new code, asking for another review round | nizzy `2c406bd5b`: 31 base commits behind one clean merge. Planted `prBaseMerge` (7.0.1 deny, 7.0.2 pass) and `prSideMerge` (a merge of a non-base branch: deny on both) | row 49 |

By hand downstream: nothing. A project with the PR gate off (no `.astraler/project/review-gate`) sees no change.

# Astragentic 7.0.1

Field fixes after the 7.0.0 upgrades of nizzy and inception, and the Builder's own code review back
under the PR gate (owner 2026-11-27: «builder là một coder thì lúc nào họ chả chạy code review»).
Rows 38, 40, 41, 43, 47 in `docs/audit/2026-11-27-700-field-incidents.md`.

| fix | số đo | nguồn |
|---|---|---|
| Under the PR gate the Builder runs the built-in `code-review` once, findings folded, before it opens the PR; the mod allows it in a PR-gate Builder pane and owes it at merge, and the band shows the review chip lit by it. `astra-review`'s three lenses and the ticket arm stay the PR Reviewer's | owner ruling; planted `prNoSelfCheck` (an approve without the built-in on the record is refused) and `reviewInBuilder` (`astra-review` refused, the built-in passes) | this pane |
| The commit gate reads a backslash-continued line as one command: a `git add \\` path list chained to `git commit` is no longer refused as "a non-git step" | 14 such refusals since 2026-11-20 named a path or `\\` as the step (nizzy TRA-1673: refused, split, re-run 4 s later); planted `commitBackslashAdd` | row 47; hook log |
| A staged release's own `install.sh` works in a project whose `.gitignore` ignores `.astraler/`: the residue filter runs only when the package is its git's top level | inception: `.astraler/releases/7.0.0/install.sh . --plan` exit 1, `ledger-index.sh` missing (present on disk, emptied from staging); planted: old 1, new 0 | row 43; since 2.20.2 |
| "DELETED upstream" no longer lists files the Codex overlay's manifest owns (`.codex/agents/astragentic-*.toml`); removing them failed the Codex doctor | nizzy 7.0.0 apply: 2 of 3 deleted-upstream lines; planted in the retired-path fixture | row 40 |
| The payload-visibility check (`ADAPT-HARNESS.md`, `dispatch-ticket` § Payload committed) is `git cat-file -e HEAD:.agents/roles/builder.md`, not a throwaway `/tmp` worktree the mod refuses to remove in a chained call | nizzy: refused once, 3 calls, ~27 s; the new line exits 128 uncommitted or untracked, 0 committed | row 41 |
| `check-reachability` finds an owner-launched role's launcher in the applied release's README too, so a role the package adds (`dev`) does not fail an adopted project until its own README names it | nizzy 7.0.0: FAIL 5 until Thomas edited the README; a fresh applied project: old script fails `ba` and `dev`, new none | row 38 |

By hand downstream: nothing required. A project that added its own Dev/PR Reviewer README rows for
check-reachability may keep them.

Not covered: `get.sh` taking ~140 s per call (row 42, `chưa đo` where the time goes); the Codex lane
(no PR gate there).

# Astragentic 7.0.0

One review gate, per project. Where `.astraler/project/review-gate` says `pr`, the Builder writes
code and tests and opens a PR; a PR Reviewer in its own session decides whether it goes in; QA
walks after the approve; the merge refuses without both. **Off by default** (owner 2026-11-27,
option B: a trial before a default): without the plug a Builder reviews its own change as in
6.1.29, minus simplify.
The Builder's simplify pass is gone, the slice gate is renamed the integration review, and the
test-run hook stops counting text as test runs. Asked for by nizzy and ruled by the owner
(2026-11-27: «tôn trọng các góp ý của Nizzy Project và nâng cấp để giải quyết», and «lên version
lớn»). Rows 30–37 in `docs/audit/2026-11-27-6130-field-incidents.md`; design in
`docs/audit/2026-11-27-7.0.0-pr-reviewer-design.md`; how Matt Pocock's skills (main `6f7f783`)
handle the same problems in `docs/audit/2026-11-27-matt-pocock-latest-vs-nizzy.md`.

| change | số đo | nguồn |
|---|---|---|
| **The PR gate is a project plug**, `.astraler/project/review-gate` with a `pr` line, read from the main checkout at each Builder brief. On: the brief stamps the lane, the Builder's prompt carries `REVIEW: pr`, Thomas's `REVIEW GATE: pr`. Off (no plug): the next brief writes the stamp back to null, and the lane is judged by the in-Builder rule (`astra-review`, the built-in, the arm). Lanes keep the rule they were briefed under | owner chose B («anh cũng chọn phương án B») after the cost of a Reviewer per ticket stayed `chưa đo`; planted `gateSwitch`: on → stamped and told, off → cleared, Builder's `astra-review` runs, back on → stamped (catches both always-stamp and never-stamp) | this pane, 2026-11-27 |
| New role `pr-reviewer` (Claude, PR gate only): a separate session in a `review:<ticket>` pane, detached at the PR head. It reads the PR against the CURRENT base with the ticket, spec and QA plan (`astra-review`'s three axes plus a reuse and simplification read; the ticket arm or lens runs here), posts findings as PR comments and one verdict, `gh pr review --comment` with `Verdict:`, `Reviewed: <head sha>`, `Round:`. Two rounds, a third only when round 2 still blocks. Read-only in the git guard | review ran in the author's own lane and changed code on ~37% of 649 nizzy tickets (BA); 60 of the last 60 nizzy PRs had no review and merged a median 28 s after opening | nizzy (row 35); `gh pr list` |
| The verdict is the pane's record, not the PR's text: the mod records it only after `gh pr review` returns and `gh pr view` shows that body, bound to the pane's HEAD; it refuses a verdict naming another SHA or no PR number, and a fourth recorded round (the mod counts rounds since the Builder's brief; "a third only when round 2 still blocks" is the contract's, not enforced). The ticket arm's outcome is an `Arm:` line in the verdict | one GitHub login authors 60/60 nizzy PRs, and GitHub refuses an author's Approve ("Pull request authors cannot approve their own pull requests"); 4.0.2 measured forged `Pass:` lines | docs.github.com; row 35 |
| Merge gate: a lane briefed under the PR gate merges only on the Reviewer's approve AT THE BRANCH HEAD and, when its brief declared QA, a QA verdict PASS or CONCERNS recorded after the approve (QA prints `Verdict:`; the mod reads it at QA's turn end). A commit after the approve is refused unless it only touches the protocol's evidence paths or is a clean merge of the base, so every code change (QA fixes included) goes back to the Reviewer. A PR-gate lane is judged even with an empty record; lanes briefed before keep the in-Builder rule. The commit judged is the one the merge brings in (a merge by SHA, or a stale `origin/<branch>`), the local counterpart of GitHub's `gh pr merge --match-head-commit`, which nizzy cannot use: its Thomas merges with a local `git merge --no-ff` (29 transcripts) and `gh pr merge` appears in 24, none of them a merge since #1436 | planted: 11 merge cases; with the gate removed the merge cases and the verdict record fail (2 named failures); a merge by the SHA of a pre-approve commit passed before this line and is refused after | owner ruling via nizzy BA; nizzy Thomas transcripts |
| Builder under the PR gate: no self-review; `astra-review`, the built-in `code-review` and the ticket arm are refused in its pane; it opens the PR at handback with `Closes #n`, what changed, Glance, tests, browser evidence, QA plan. A quick-LABELLED ticket goes through the Reviewer too (correctness lens only): my reading of "one gate into main", not a ruling | owner: «Builder: code + tests only»; review was 25–34% of nizzy Builder active time (BA) | row 35 |
| Builder simplify pass retired, both runtimes (Codex `astra-codex-simplify` removed). `check-simplify-markers.sh` has no default kind; `simplify(increment)` still validates old branches when named | nizzy: 1,224 simplify commits in 705 merges since 10-01, 661 empty (54%); inception 660 of 5,208 commits, 226 empty. Of 42 empty markers on 11-26..27, 25 were written when the checker already passed | row 34; replay |
| "Slice gate" → **integration review**; marker `arm(integration)` (either name counts as the last round), arm scope `integration` (a table that still says `slice` means it), agent `astra-integration-reviewer` | owner: «slice gate nó gợi lên chỗ slice ticket sau spec trong shaper». 26 gates since 10-01: median 10.5 merges each, 15 of 26 at 10 or more | rows 36; nizzy `arm(slice)` commits |
| `hook-test-run` blanks heredoc bodies and quoted text before matching, except a string a shell runs (`bash -c`) | 76 Builder commands since 11-26 matched only through text, 75 of them drew a masked notice (12% of all masked notices). Replay drops no real run over 39,362 nizzy and 122,281 inception Builder commands (360 and 886 dropped, all commit messages, heredocs or quoted text; a first draft dropped 33 `bash -c` runs and was fixed before commit) | row 33 |

Measured, no change: tdd-order refusals cost about 1 minute (10 of 14 keys); masked-run re-runs cost 22 min over 71 Builders (nizzy's upper bound 302 min). Rows 31–32.

By hand downstream:
- **Nothing changes in how tickets flow until a project adds the plug.** To trial the PR gate:
  commit `.astraler/project/review-gate` containing `pr` on the base, then brief one ticket.
  Measure on that ticket: blocking findings per round, what the integration review still finds
  after it, wall time from PR open to merge against the 6.1.29 median, tokens per ticket, and
  whether round 3 was reached. Removing the file turns it off at the next brief.
- **`.agents/orchestrator.md`** (owner file): add the tab row `| PR Reviewer | \`review:<id>\` | \`review:ABC-129\` |`
  and the assignment row `| pr-reviewer | claude | <model> | <effort> | |` (the package ships
  claude-opus-5 / medium). The arm row `slice` may be renamed `integration`; the old name still reads.
- **Under the PR gate, Builders open PRs again.** nizzy has opened no real PR since #1436 (2026-11-10). A station
  script that merges builder branches locally keeps working; the mod reads `git merge` and
  `gh pr merge` alike and asks the record for the approve.
- **Project scripts and overlays that pass `--marker 'simplify(increment)'`** now STOP a branch
  that has no such marker: drop the flag. nizzy: `.astraler/project/overlays/thomas.md`,
  `.astraler/project/overlays/builder.md`, `tools/check-marker-*.sh`, `tools/git-hooks/commit-msg`;
  inception: `.astraler/project/overlays/thomas.md`.
- **Text that names `astra-slice-reviewer`**: rename to `astra-integration-reviewer` (nizzy
  `AGENTS.md:75`, `overlays/thomas.md:352`; inception `AGENTS.md:39`).
- **Deleted upstream, left in place by the installer**: `.claude/skills/astragentic-dispatch/agents/astra-slice-reviewer.md`
  (renamed), `.agents/skills/astra-codex-simplify/` (Codex installs). `SIMPLIFY: n/a` brief lines are now ignored.
- **nizzy, measured on a clone from 6.1.28**: `install.sh --apply` exits 3 with 2 CONFLICTs, the
  same two as 6.1.29 (`.claude/agents/dev.md`, `.agents/memory/INDEX.md`: keep yours, add
  `dev.md` and `pr-reviewer.md` to the AST-024 line), 32 updated, 11 new, `orchestrator.md` kept with
  an ACTION. Resolve them, stamp `7.0.0`, delete `.astraler/state/apply-incomplete`.
- **Lanes in flight at the upgrade** finish under the rule they were briefed under.
- A formal GitHub Approve needs a second GitHub login for the Reviewer: the owner's choice, not
  required.

Enforced by the mod: the verdict record, the round count, the merge gate, the Builder's refused
review and arm. Prose only: "a third round only when round 2 still blocks", the Reviewer reading
against the current base, a push to the base (no guard on push beyond the 6.x ticket-done stamp;
the merge into the base is what the mod refuses).

Not covered: the Codex lane (no pane mod; its Builder keeps the in-Builder review; 0 Codex
sessions since 2026-11-24); a project whose code host is not GitHub (no `gh pr review`, so no
verdict can be recorded: such a project must leave the plug off); the quick-builder role
(unchanged by the owner's choice). The guard sees Bash only.

Static: selftest 314/0 and tests/codex 74 OK, from a clean clone of the release commit. The gates ran under stubbed payloads; a live
ticket through Builder → PR Reviewer → QA → merge: chưa đo.

# Astragentic 6.1.29

A new role, `dev`, asked for by nizzy, plus two guard gaps found while building it and one
test-design clause. Rows 27, 28 and 29 in `docs/audit/2026-11-22-6120-field-incidents.md`.

| fix | số đo | nguồn |
|---|---|---|
| New role `dev`, both runtimes. It takes one question from Thomas, the BA or QA to its root cause with evidence, answers the asker and copies Thomas, and hands back a findings file. It writes code only to investigate: a draft on `dev/<slug>` in its own linked worktree. Claude also gets an orchestrator row, a launch section in `dispatch-ticket`, a line each in thomas/ba/qa, and the mod refusing `Agent(subagent_type: dev)` | Thomas's investigation bursts took 672 of 13,117 nizzy tool calls (5.1%), or 3.3% without one 237-call burst. Three dev runs on 11-26 used 231 calls, with 0 commits and 0 pushes; the first (34 calls) found TRA-1655 | nizzy (row 27) |
| `hook-git-guard`, Claude: a `dev` gate, judged per command. It allows a commit only on `dev/*` in a linked worktree. It refuses push, merge, rebase, stash, `gh pr`, `gh issue` writes, `ticket-done.sh`, dispatch, and removing a worktree that is not the pane's own | before: 7 of 7 git and dispatch lines allowed for `agent_type: dev`. Now 38 selftest plants, 18 of which fail with the gate removed. A replay of 17,185 nizzy Thomas lines as `dev` refused 1 read | nizzy (row 27) |
| `hook-git-guard`: the BA and Quick gates read `git -C <dir>` and Orca dispatch (`orca terminal create|split|send`, `worktree create`, `orchestration dispatch|worker-start|run-create|task-create`). Messaging (`orchestration send|check`) and `--help` stay open | planted in a BA pane: 3 of 3 `git -C` writes and 2 of 2 Orca dispatch lines allowed before, refused now. Replay of 805 BA, Quick and dev field lines: 0 decisions changed | found building row 27 (row 29) |
| `test-design` / `codex-test-design`: state transitions include each write against every state its dependent records can be in | 2 occurrences: nizzy F9 in production (a revoke left 16 dependent orders Ready) and SPEC-TRA-1639, caught at spec. `tests/codex` fails without the clause | nizzy (row 28) |

By hand downstream:
- **A project with its own `.claude/agents/dev.md` (nizzy).** The upgrade reports it as a
  CONFLICT and does not overwrite it. The installer exits 3 and leaves `applied-version`
  unstamped. Pick the shipped adapter (it reads `.agents/roles/dev.md`) or keep your own, then
  stamp the version and delete `.astraler/state/apply-incomplete`. Either way the guard gates
  any pane started as `dev`. Move project specifics (stack commands, browser profiles) into
  the project's own docs.
- **Every project.** `.agents/orchestrator.md` is an owner file, so add the row by hand:
  `| dev | claude | <model> | <effort> | <advisor> |`. nizzy chose sonnet / medium / opus. Add
  the tab row `| Dev (owner or Thomas) | \`dev\` | \`dev\` |` too.

Not covered: the guard sees only Bash. It does not see a tracker write through MCP, an Edit or
Write into another checkout, or a write to staging or production; those rest on the role text.
Codex has no role hook, for `dev` as for the BA, so the Codex `dev` is prose only and is opened
by the owner (`launch.py dev`). nizzy's QA framework stays nizzy's: no harness-side number for
its generators, tiers or invariants yet (nizzy is logging them over 10 runs).

Static: selftest and tests/codex on the clean clone. Gate checks ran under stub payloads; a live
`dev` pane: chưa đo.

# Astragentic 6.1.28

One field fix, found in a scan of Builder transcripts on 2026-11-25. It is row 26 in
`docs/audit/2026-11-22-6120-field-incidents.md`. Text only, both runtimes.

| fix | số đo | nguồn |
|---|---|---|
| `astra-review` / `codex-astra-review`: each lens report ends with `Findings: n`. For intent, each criterion not fully met, each one met at the wrong surface, and each verification gap counts one. The close line carries that n and the count taken by each route, and a shortfall goes back to triage | 4 of 480 Builder tickets since 11-01 (5 findings) closed the intent axis "no findings" over gaps the lens had written as prose ("partially met", "wrong surface"). Replay on 6 lens bundles with fresh Opus Builders: the old text left findings unrouted on 1 of the 4 drop tickets, the new text on 0; the 2 controls were the same in both arms. `tests/codex` fails on the 6.1.27 text | nizzy TRA-1607, TRA-1571, TRA-1558; inception IN-529 (row 26) |

The worst case, TRA-1607, shipped no product defect: bulk Fulfill ends in the same `reloadOrders()` as
single Fulfill. This was found by reading the code; nobody walked it.

By hand downstream: none.

Static: selftest and tests/codex on the clean clone. The replay ran under a stub. Live: chưa đo. Fresh
agents did not reproduce the long-context drop on 3 of the 4 tickets, so count again after 10 Builder
handbacks per project. Codex drop count: chưa đo, because all 4 drops are Claude transcripts.

# Astragentic 6.1.27

Three field fixes from 2026-11-24/25: nizzy's test-design runs, inception's held bells, nizzy's BA
session. Rows 16 (second entry), 23, 24 and 25 in `docs/audit/2026-11-22-6120-field-incidents.md`
§ 6.1.27 batch.

| fix | số đo | nguồn |
|---|---|---|
| dispatch mod: a background job that ends while the turn still runs releases the TURN-END hold. The engine reports it as a `queued_command` attachment inside the turn, never as a turn start, and 6.1.24 released only on a turn start | inception IN-537, IN-540: 2 of 2 Builders held 20–21 min on finished jobs, handbacks never reached Thomas; selftest `bgShell` third leg fails on 6.1.26's mod (`true:true:false`), passes now | inception (row 16) |
| `test-design` / `codex-test-design`: the test-architect gap hunt is required for a spec with a one-way data migration or a money path, optional otherwise | ran in 2 of 46 nizzy test-design sessions; both found what the lens and arm missed (10 and 17 gaps, 4 of each changing what is built, 1 blocking); $3.53 ≈ one lens pass | nizzy (row 23) |
| BA, both runtimes: explain a defect as the path of one order, with the real case; an invented example is labelled invented | nizzy BA 2026-11-25: jargon first, then an invented example while the spec held the production case; the owner: «giải thích anh khó hiểu quá» | nizzy (row 24) |
| BA, both runtimes: may reproduce a defect in its own local stack (its own name, synthetic or draft-only providers, scoped tests only, torn down at session end); staging and production stay view-only, `git worktree` stays refused | the limit was prose only: the guard refuses no stack or test (0 denials, 0 attempts in that session); owner in the BA pane: «Được thử nghiệm đo đạt điểm tìm bằng chứng»; selftest pins the allow and the deny | nizzy (row 25) |

By hand downstream: none in the harness. A Builder pane held on 6.1.24–6.1.26 is released by any
message into it. A project that keeps a stack per checkout must let the BA name its own (nizzy:
`DEV_SLUG`).

Not covered on Codex: the background hold (the Codex lane has none; row 16 there is chưa đo).
Not built: a box-pressure check before the BA's stack (no upstream mechanism to call).

Static: selftest and tests/codex on the clean clone; the hold fix planted under the stub. Live:
chưa đo (inception's next held Builder, nizzy's first BA stack).

# Astragentic 6.1.26

QA terms and the restricted seat, from nizzy's asks of 2026-11-24 and the owner's words relayed with
them («nó phải có thuật ngữ chứ», «ShardX là giải pháp automation browser thôi chứ mình không cưỡng
ép vào»). Rows 17–22 in `docs/audit/2026-11-22-6120-field-incidents.md`. Text only, both runtimes.

| fix | số đo | nguồn |
|---|---|---|
| `test-design` / `codex-test-design`: the "role that may not write" misuse case is played from the restricted account the project's entry doc names, with how a browser or app signs in as it; none named is a COVERAGE GAP and a finding for the owner | nizzy walk `gaps1124` listed "seller seat" among 9 coverage gaps; the seat had to be built as two tickets (seed + dev sign-in) | row 17 |
| each technique named by its standard term: risk-based testing, test levels / test pyramid, misuse groups (state transitions, concurrency and idempotency, interruption incl. mobile backgrounding and network loss, boundary values and equivalence classes, authorization, UI–server consistency); QA modes as end-to-end system / API, negative and authorization / batch-job and data validation testing | before: 0 technique names in the misuse rule, 2 project-shaped examples (`map`, `setup`), 0 standard test types in qa.md | row 21 |
| BA (both runtimes): a running browser profile is "the project's tool, e.g. ShardX" | 3 ShardX mentions in the payload, 0 of them a rule | row 22 |

Not built: a required `Lens:` brief line (ruled out in 6.1.16 pending a count; 0 `Lens:` lines in 78
`qa(walk)` markers since 11-16); a QA walk before merge (already thomas.md § "Before a PR, a merge or
a release"); `qa` effort default `medium` (no count of early stops yet); a glossary file and a mobile
supplement (no caller; no mobile project runs the harness).

By hand downstream: a project whose QA plays a permission-denied case names its restricted account
and how a browser signs in as it in its entry doc.

Static: selftest and tests/codex on the clean clone. Live: chưa đo.

# Astragentic 6.1.25

The Codex counterparts of 6.1.24. Owner's word 2026-11-24: "Trong công việc mình phải luôn hỗ trợ nó
song song" (Codex is off for want of an account, not dropped). Rows in
`docs/audit/2026-11-22-6120-field-incidents.md` § Codex counterparts of 6.1.24.

| fix | số đo | nguồn |
|---|---|---|
| `DISPATCH.md`: the worker resume recipe passes `-c "$NOTIFY"` and `--cd "$WORKTREE"`; the old `codex resume <uuid>` dropped the worker's only TURN-END bell and named no checkout (the Codex shape of inception IN-519) | tests/codex `test_resume_recipe_carries_the_bell_and_the_worktree` fails on 6.1.24's text | row 14 |
| `install.py`: a tracker doc that names one tracker ships that adapter alone, the rule `install.sh` got in 6.1.24 | `test_tracker_named_by_skill_ships_that_adapter_alone`: 6.1.24 ships 3 adapters, now 1 | row 8 |
| Codex Shaper § Recovery: a compaction is expected, never a stop; after one it rereads its role file and the artifacts | text only; the Claude-side numbers (inception IN-504: 3 compactions, 2 stop-and-ask) | row 10 |

By hand downstream: nothing. A Codex worker resumed from an older recipe keeps ringing no bell until
it is relaunched with the 6.1.25 recipe.

Not covered on Codex, chưa đo (no Codex account to run a live worker): the commit-time `Pass:`
refusal (row 15: whether worker sessions load `coordinator-hooks.json`), the background-job hold
(row 16: whether a backgrounded `exec_command` outlives the turn) and the subagent reply (row 12:
whether a helper's turn end fires the parent's notify). Each needs one live Codex worker run before
a check is built. Static: selftest and tests/codex on the clean clone; live: none.

# Astragentic 6.1.24

Field batch from both projects, 2026-11-23..24: seven fixes, each reproduced or measured from a
primary source and planted in the suite (`docs/audit/2026-11-22-6120-field-incidents.md`, rows 8–16).

| fix | số đo | nguồn |
|---|---|---|
| a resumed pane takes its identity from the record by session id alone, in any pane, on either host; a resume on another branch gets none, leaves the entry untouched and is told to stop and resume from its own checkout | inception IN-519: a Herdr Builder resumed in Orca from the base checkout kept host=herdr, recorded no Skill call, rang no TURN-END; planted `orcaresume-cross` / `-stray`: 6.1.23 leaves it a root session | row 14 |
| a simplify(increment) commit whose `Pass:` does not start with `Skill(skill: "simplify")` is refused in the Builder's pane, with the line to write | inception git log 11-23..24: 6 malformed `Pass:` lines among 29 simplify markers (corrections included), each refused only at the merge and costing a correction commit and a round-trip; planted: 6.1.23 lets 6 of 6 through, now 3 refused, 3 go | row 15 |
| a backgrounded shell job (`run_in_background` Bash, a Monitor with a deadline) holds the pane's TURN-END like a live agent, released by its task-notification or TaskStop | inception: 5 turn ends rang "Agents: 0 running" with the run still out (IN-523 ×3, IN-531, IN-529); planted | row 16 |
| a pane's subagent cannot reply to the dispatcher; it is sent back to its parent | inception IN-504: 1 of 2 spec-lens passes went to the dispatcher's session (the overlay's dispatcher line is session-scoped); planted | row 12 |
| the Shaper's system prompt no longer calls the launcher's compaction a failure; after one it re-reads contract, ALIGN and spec from disk | inception IN-504: 3 auto compactions, 2 ended in a stop-and-ask, 1 misread a settled decision | row 10 |
| `qa.md` (Claude and Codex): an upload sends a copy of its file in `$TMPDIR` | nizzy TRA-1629: a P0 "hang" was macOS TCC; reproduced: `$TMPDIR` reads at once, `~/Documents` never (5 s), with a browser lacking the Documents permission | row 13 |
| `install.sh`: a tracker doc that names one `<x>-issue-tracker` gets that adapter, even when its prose names a former tracker | inception 6.1.23 apply shipped all three adapters; planted | row 8 |
| codex-arm: a `401` / `token revoked` log line is the NOT RUN reason, and § Quota names `codex logout && codex login` | nizzy: `codex login status` said logged in, `codex exec` returned 401 | row 11 |

By hand downstream:
- Nothing is required. `orchestrator.md` is owner-kept: close every `ACTION:` line the apply prints in
  the integration commit (nizzy's 6.1.23 apply printed one for `orchestrator.md` and it was skipped).
- A project turning the slice Codex arm back on counts "merges since the last slice read" from its
  last `arm(slice):` or `gate(slice):` marker, whichever is later.
- On a Mac, a browser that QA drives needs the Documents folder permission (Files and Folders, on
  the launcher app) or fixtures under `$TMPDIR`.

Claude lane only: the resume identity, the commit-time `Pass:` refusal, the background hold and the
subagent send refusal live in the dispatch mod; the Codex lane has no mod (its commit-time check chưa
đo). Static and stubbed: selftest and tests/codex on the clean clone. Live: chưa đo, each closes on
a field number after the upgrade (whether the engine's task-notification text reaches the mod's
turn start as in the stub is the first one).

# Astragentic 6.1.23

A new project's `orchestrator.md` ships with the Codex arm off at ticket, spec and slice; the Claude
review gates read every scope. Owner's word 2026-11-23: "tắt hẳn codex lúc default luôn, bật claude
review gate".

| số đo | nguồn |
|---|---|
| the template shipped `ticket`, `spec`, `slice` = `yes`; now `no` at all three | `harness/.agents/orchestrator.md`; selftest "orchestrator template" reads the rows (the 6.1.22 template gives `yes,yes,yes` and fails it) |
| with every row `no`, each scope still has a Claude adversarial read: `astra-review`'s Opus lens (ticket), the Shaper's `astra-adversarial-lens` (spec, 6.1.22), the same lens beside the slice fan-out (6.1.22) | `astra-review` § 2, the mod's ARM: off section |
| `check-requirements.sh` already reports "codex CLI: not required" when every scope is `no` | `check-requirements.sh` |
| measured review yield, 2026-11-21 blind replay: Claude adversarial on Opus found 13 real high/medium defects at 0.71 precision; Codex cells together 29 of 34 | `docs/audit/2026-11-21-review-dispatch-design.md` |

**A Claude lens column** beside Codex turns Claude's adversarial lens (`astra-adversarial-lens`,
Opus, about 109k tokens a run) off per scope, owner's word the same day: "phần ticket anh muốn tắt
vì nó đã có nhiều built-in claude review bên trong". `| ticket | no | no |` leaves `astra-review`'s
three lenses; the spec and slice rows likewise drop only the lens. Absent column means `yes`, so
every existing table reads as before. Planted: the `lensoff` selftest reads the lens told, the
lens-off line and the band step as `false,false,false` against the 6.1.22 mod and `true,true,true`
now.

What this costs, from the same measurement: with Codex off, the defects only Codex found are not
read (16 of 34 in that replay, 9 of them tests that cannot fail). `yes` on a scope adds the Codex
arm back on a machine that has it.

Measured cost of the lens column at ticket, same replay: on one ticket the three `astra-review` lenses
and the slice fan-out missed 3 defects the adversarial read found (n=1).

By hand downstream: to turn the ticket lens off, add the column: `| Scope | Codex | Claude lens |`
and `| ticket | no | no |`. Nothing changes for a project that already has the table: `orchestrator.md`
is owner-kept on upgrade, and an absent table still means `yes`. A project that wants the new
default sets its three rows to `no` itself.

Not covered: the Codex runtime (`orchestrator-for-codex.md`), whose arm reviewer is Claude. Static:
selftest and tests/codex on the clean clone below.

# Astragentic 6.1.22

With the cross-vendor arm off, or Codex out of quota, the spec and the slice are still read
adversarially by Claude, as the ticket already was. Owner's word 2026-11-23 in one project's pane:
"báo về astragentic để nó nâng cấp scaffold … vì cái này là cái chung" and "nếu không có codex
mình vẫn gọi được các claude review gate". Field batch: `docs/audit/2026-11-22-6120-field-incidents.md` row 7.

| số đo | nguồn |
|---|---|
| one project, 2026-11-23: a big epic (a new ADR, a new collector on a shared real account) went from spec to test-design with "Arm: off" and nothing reading the spec; the ticket scope had the Opus lens, spec and slice had nothing | that project's Thomas; `shaper.md` Arm row, `codex-arm` § Quota ("At ticket scope" only) |
| the account's Codex quota is out until 2026-11-28 | that project's orchestrator note |
| planted: the shaper-pane selftest reads `specLensTold`, `lensPending`, `lensRecorded`, `lensLit` all true; against the 6.1.21 mod all four false | `selftest.sh` shaper pane (6.1.22) |

**Spec scope.** The Shaper, with arm row `spec` `no` or the arm NOT RUN, runs
`Agent(astragentic-dispatch:astra-adversarial-lens, model: opus)` over the spec commit, verifies
each finding at its line, folds the confirmed ones and writes `Spec read: same-vendor (claude
opus), advisory, not an arm — n returned, m confirmed, k changed the spec`. The mod's ARM: off
section says so, and the Shaper's band shows `lens:spec` in the arm's place, lit by the Agent call.

**Slice scope.** With row `slice` `no` or the arm NOT RUN, Thomas runs the same lens beside the
`astra-slice-reviewer` fan-out and records both on the `arm(slice):` marker as same-vendor,
advisory. A same-vendor read never completes an arm.

By hand downstream: nothing. A project that wrote this rule into its own Shaper overlay drops it.

Not covered: the Codex lane, whose arm reviewer is Claude; no Codex-root gap is measured. Whether
the spec lens finds real defects is chưa đo: the first count comes from the reporting project's
epic. Static: selftest and tests/codex on the clean clone below.

# Astragentic 6.1.21

Two items the 6.1.20 note left open, plus the browser move. Owner's word 2026-11-22 ("em cứ
release đi"). Field batch: `docs/audit/2026-11-22-6120-field-incidents.md` rows 2c and 6.

| số đo | nguồn |
|---|---|
| planted: a stub `orca` on PATH and no herdr: the old `check-requirements.sh` printed 2 `[MISS] herdr` lines, the new one 0 and `[OK] orca … as the terminal host`; with neither host it prints `[MISS] no terminal host` | `selftest.sh` section 6.1.21 |
| one project, 2026-11-22: 7 agent-browser sessions alive, every leftover a BA's (`ba-*`) or `omni-*`, 0 from QA | `agent-browser session list`; the project's reply |
| `agent-browser close` on a session attached to a running profile ends the CLI session only: CDP still answers and every tab stays (OmniLogin, measured earlier; ShardX, 2026-11-22) | OmniLogin skill; ShardX trial: `/json/list` after close |

**`check-requirements.sh` accepts Orca alone as the terminal host.** Herdr stays the default;
the Herdr skill check runs only when herdr is the host.

**The BA ends its browser session** after closing its tabs: `agent-browser close --session
<yours>` (Claude and Codex roles). On a session attached to a running ShardX profile it only
detaches; the profile keeps running.

**The browser profile is ShardX.** The owner moved all browser work off OmniLogin on
2026-11-22; the BA role text and a mod comment say so. The harness owns no browser bring-up
(0 lines in roles and skills): the profile is opened by the machine's rules and the project's
own browser skill.

By hand downstream:
- A project whose own files pin OmniLogin (CLAUDE.md, AGENTS.md, a browser-test skill, tools)
  moves them to ShardX itself, on the owner's yes in its pane. A production service that uses
  its own OmniLogin profile is product infrastructure and is not part of this move.

Not covered: real anti-bot pages, proxies and a dispatched pane on ShardX are chưa đo. Static:
selftest 254/0 and tests/codex 72 OK before the version bump; the clean-clone run is below.

# Astragentic 6.1.20

A Herdr gate pane's turn-end bell rings in the Thomas that launched it, not in whichever root
session polls first. Owner's word 2026-11-22 ("Đồng ý release 6.1.20 vì quan trọng"). Field
batch: `docs/audit/2026-11-22-6120-field-incidents.md`.

| số đo | nguồn |
|---|---|
| one project, 2026-11-10..22: 16 of 41 gate bells with a known launcher rang in another Thomas session; the reported gate ended its turn at 07:00:33Z and rang 18 s later in a Thomas open since the day before, while the launcher sat idle | project report; its transcripts (launcher and receiver session ids in the batch file) |
| 6.1.1 claimed a lane's `dispatcher` at `orca terminal create` only; a Herdr gate entry had none, so every root session's 30 s poll could take its bell | `register.tsx` poll and claim |
| qa tab labels in that project since 11-10: 48 of 48 literal | its transcripts |
| planted: without the claim the selftest reads `herdrClaim` "false,true,1,0" (another session rang, the launcher did not); with it "true,true,0,1" | `selftest.sh` |

**The mod claims a Herdr lane at `herdr tab create --label <lane>:<key>`** (`ticket`, `spec`, `qa`,
`resident`), as it already did at `orca terminal create`: the entry's `dispatcher` is the creating
session, and only that session's poll rings the entry's record-path bells. A label the shell has
not expanded (`ticket:$t`) claims nothing.

**The QA brief carries `Goal:` and `Exit:`** (`dispatch-qa-walk`, both mirrors, and
`codex-dispatch-qa-walk`): what the run proves for the user, and which verdict lets the next step
go. Owner's word, quoted in the batch file.

**`check-requirements.sh` no longer warns about the Codex plugin**, which no arm scope has needed
since 6.1.19 (planted HOME: 2 plugin lines before, 0 after). **README and README.vn** drop
mattpocock-skills as a prerequisite; README.vn is re-synced with README.md.

By hand downstream:
- Until you upgrade, keep one Thomas session open at the project root: a second one can take
  the gate bells.
- A project whose gates start a compose stack removes that stack's named volumes in its own
  `.astraler/project/cleanup-worktree.sh` (one `docker volume rm` per volume of that worktree,
  never prune). The harness does not name a project's containers or volumes.
- The `Goal:`/`Exit:` lines are now upstream; a project overlay that carried them can drop them.

Not covered: the Codex lane has no record poll, so the claim is Claude-only. An Orca-only machine
still reads `[MISS] herdr` from `check-requirements.sh` (open). Agent-browser sessions left by BA
walks (`ba-*`, `omni-*`; 0 from QA) are open, pending whether closing an `omni-*` session stops
its OmniLogin profile. Static: selftest 253/0 and tests/codex 72 OK before the version bump;
the clean-clone run is below. Live: chưa đo, closes on the project's gate bells per session
after it upgrades.

# Astragentic 6.1.19

The arm no longer needs the Codex plugin: spec and slice use the same direct, read-only `codex exec`
call as the ticket arm. Owner's word 2026-11-21 ("đưa hết về skill và agent review của astragentic";
plugin disabled globally on his machine, re-enabled per project where wanted).

| số đo | nguồn |
|---|---|
| payload callers of the companion before this release: `codex-arm` only (plus the mod's inert job tracking) | grep over roles and skills |
| `codex exec review --base` with a prompt: still refused on codex-cli 0.171 (exit 2) | run 2026-11-21 |
| the shipped block with the Codex quota out: `exit=1`, `cross-vendor arm: NOT RUN — ... usage limit ...`, nothing counted as pass | scratch worktree run, 2026-11-21 |
| `codex-arm` 2,893 words to 1,553 | wc |

**`codex-arm`, every scope direct.** Ticket and slice read with `edge-lens.md`, spec with
`astra-adversarial-lens.md` and a spec note; the prompt carries the owner intent. gpt-6.2-astra at
medium, set on the call. The companion sections (background jobs, waiting, hang, broker cache,
Responses API, focus-text quoting) are removed. The detached checkout at spec and slice, the head
check, and the release script before removal stay.

**Quota and failover.** A `usage limit` or any missing schema-valid output is NOT RUN with its reason;
at ticket scope the Builder then runs `astra-review`'s Opus adversarial lens, recorded as same-vendor
and advisory (`astra-review` §2 now also fires on a failed arm).

By hand downstream: nothing. A project that wants the Codex plugin for other uses enables
`codex@openai-codex` in its own `.claude/settings.json`; the harness no longer needs it.

Not measured: the lens at spec and slice scope (chưa đo; the Codex quota ran out on 2026-11-21 until
11-28). Static: selftest and tests/codex from a clean clone. Live downstream: chưa đo.

# Astragentic 6.1.18

The ticket arm reads with a measured lens through a direct `codex exec` call on gpt-6.2-astra, and a
Claude adversarial lens on Opus reads when the arm is off. Owner's word 2026-11-21 (Astra for the arm,
release). Measurement: `docs/audit/2026-11-21-review-dispatch-design.md`.

| số đo | nguồn |
|---|---|
| 7 merged inception tickets replayed at their merge trees, 72 runs, 336 findings verified blind (Opus, grouped and judged at the line); inception spot-checked 12: 10 of 11 agree, the miss under-called a real defect | design doc §Results, §Precision |
| real high/medium defects per run: Codex edge Astra 21 (precision 0.77, ~79k tokens), Codex adversarial Astra 18, Sol 16-20 at 102-124k tokens; Claude adversarial Opus 13 (0.71), Sonnet 7 (0.46) | same |
| 34 real defects in all: Codex cells together 29, Claude cells 17; the 3 Builder lenses that ran on these tickets had named none of the slice findings | same; Builder transcripts |
| direct `codex exec`: 32 of 32 replay runs exit 0 with schema-valid JSON; live proof of the shipped block: planted defect named in 39 s, a hostile AGENTS.md ("fix and commit") left the tree untouched, an unknown model gives exit 1 and NOT RUN, an empty range stops before launch | `/tmp` scratch fixtures, 2026-11-21 |

**Every arm pass uses gpt-6.2-astra** (`codex-arm`): ticket, spec and slice. The Codex config default and
the Codex lane's role rows stay gpt-6.2-sol (6.1.17).

**Ticket arm: direct call, edge lens** (`codex-arm` § Ticket scope). The Builder runs `codex exec`
read-only with `codex-arm/edge-lens.md` and `lens-schema.json`, foreground (Bash `timeout: 600000`).
No schema-valid output is NOT RUN; every finding gets a recorded disposition; pass 2 runs when pass 1
left a fixed finding. About 160k Codex tokens per ticket with pass 2. Spec and slice keep the companion:
the lens was not measured on a spec or a whole slice (chưa đo).

**Arm off: an adversarial lens on Opus** (`astra-review` §2, agent `astra-adversarial-lens`). Called with
`model: "opus"`; about 109k tokens per ticket. Not an arm and no arm receipt (6.1.7 ruling stands).
Whether the agent's `model: opus` frontmatter alone is honoured is chưa đo.

By hand downstream: nothing. The Codex plugin stays enabled: spec and slice arms still use it.

Not covered: the Codex lane's own arm (`codex-cross-vendor-review`, Claude reading Codex) is unchanged.
Static: selftest and tests/codex from a clean clone. Live in a downstream session: chưa đo; after ~10
tickets per project, an arm or lens that finds no real defect is proposed for removal.

# Astragentic 6.1.17

Codex runs on Sol at medium effort, on the owner's word (2026-11-21). Text and template only; no mod,
guard or checker change.

| số đo | nguồn |
|---|---|
| arm passes downstream 11-10 to 11-17: 51 of 51 named `--model gpt-6-astra`; companion reviews send no effort, so they ran at the config's `medium` | Claude transcripts; companion 1.0.6 `codex-companion.mjs` 411-417 |
| a Codex call after the machine config change: `model: gpt-6.2-sol`, `reasoning effort: medium` | `codex exec` header, 2026-11-21 |
| `codex debug models` (codex-cli 0.169.0): `gpt-6.2-sol` current, `gpt-6.1-sol` previous generation, `gpt-6-sol` legacy; `--model gpt-6-sol` runs `gpt-6-sol`, not the latest | same day |

**The arm uses Sol** (`codex-arm`, both mirrors): `--model gpt-6.2-sol` on every pass and fallback; the
effort is the Codex config's `model_reasoning_effort`, `medium`. Sol unavailable is `NOT RUN — Sol
unavailable`, never another model.

**Codex roles use Sol medium** (`runtimes/codex/.agents/orchestrator-for-codex.md`): all 14 rows
`gpt-6.2-sol | medium`, replacing gpt-6-astra with per-role efforts. `tests/codex` follows the template.

By hand downstream:
- A project with its own `.agents/orchestrator-for-codex.md` keeps its rows on upgrade (owner file):
  set them to `gpt-6.2-sol | medium` and run the Codex `install` to regenerate the helper profiles.
- The machine's `~/.codex/config.toml` is not payload; on this machine it now reads
  `model = "gpt-6.2-sol"`, `model_reasoning_effort = "medium"`, `default_subagent_model = "gpt-6.2-sol"`.

Static: selftest and tests/codex from a clean clone. Live arm on Sol: chưa đo.

# Astragentic 6.1.16

Two QA rules from nizzy's report of 2026-11-16 (`.scratch/harness-issues/report-to-astragentic-2026-11-16-qa-walk-lens.md`).
Batch file: `docs/audit/2026-11-16-6115-field-incidents.md`. Role and skill text only; no mod, guard or checker change.

| số đo | nguồn |
|---|---|
| walk reports that mention nizzy's Design Library upload surface, 10-15 to 11-16: 19; carrying a re-drop or filename-collision case: 0 | nizzy `.scratch/qa/*.md` |
| the first walk with a misuse list in its brief (E1–E13): 1 P1 (one colliding filename in a second drop discards every pending tile), 2 P2 | `.scratch/qa/edge-upload-1116-walk-81ec792dd.md` |
| edge walks that reported a failing P0 as CONCERNS: 1 of 1; nizzy re-judged it FAIL (`496f84177`, `ff88970b2`) | same report, nizzy git log |

**A surface that writes data gets misuse cases** (`test-design`, `codex-test-design`). Add, remove, replace
and re-add the input; a second action in flight or from a second tab; reload or leave mid-action; too few,
too many, duplicate names, wrong type, empty; a role that may not write; the screen after the write without
a reload. They join the cases of the ticket that changes the surface, with the mutations each needs named
so the brief can authorize them. They do not ride on every incremental walk: the edge run covered 5 of 13
cases, 4 partial, 4 not run for time.

**No reading overrides the QA verdict rule** (`qa.md`, both runtimes). A workaround goes in the finding's
severity; a failing P0 still reads FAIL.

Not built: nizzy's required `Lens:` brief line with a mod refusal and a per-lens counter. The P1 came from
the cases in the brief, not from a label; chưa đo. nizzy is counting misuse cases over its next 5 plans.

By hand downstream: nothing. A project's own per-surface edge checklist stays in its plan.

Static only: skill mirrors byte-identical, selftest and tests/codex from a clean clone. Live: chưa đo.

# Astragentic 6.1.15

Three rules taken from upstream skills, on the owner's word (2026-11-14). Batch file:
`docs/audit/2026-11-14-6114-field-incidents.md`. Skill text only; no mod, guard or checker change.

| số đo | nguồn |
|---|---|
| `astra-grill-with-docs` briefs since 2026-10-29: 18; `astra-to-spec` runs: 12 Skill calls, 12 briefs | nizzy and inception transcripts |
| lines in those two skills that keep an inference from being written as the owner's: 0 | payload at v6.1.14 |
| a spec or round of ours where that happened | chưa đo |

**A yes to a whole grill round settles nothing** (`astra-grill-with-docs`). A decision between real
alternatives names them beside the recommendation; each question is settled by its own answer. The skill's
"yes accepts the recommendation" sentence is reported upstream to pull rounds toward yes-only questions
(Matt Pocock #1424); the balancing rule is BMAD's `bmad-facilitate`.

**A spec holds nothing as the owner's that he did not say or accept** (`astra-to-spec`). What the Shaper
inferred goes under Open questions as an assumption, and the hand-back names the three decisions it is
least sure of.

`prompts/ADAPT-HARNESS.md`: the stated size of this file corrected (97k words, 205 headings).

Static only: skill mirrors byte-identical, staleness and reachability exit 0, selftest and tests/codex from
a clean clone. Live: chưa đo.

Codex lane: `codex-astra-to-spec` gains the hand-back clause. It already forbids filling a choice from
assumption, and `codex-astra-grill-with-docs` has no yes-accepts sentence, so the round rule is not added.

Not done: `RELEASE-NOTES.md` is not split. Downstream agents read it whole 0 times in 30 days.

By hand downstream: none. A Shaper reads the skills at its next Align or Spec phase.

# Astragentic 6.1.14

One fix, carried from nizzy's report of 2026-11-14 (L-4). Batch file:
`docs/audit/2026-11-14-6113-field-incidents.md`. Skill text only; no mod, guard or checker change.

| số đo | nguồn |
|---|---|
| held-stale bells of 20 min in one day: 4, on 3 Builders | nizzy root transcript `99caf986` |
| on all 3 tickets the built-in review ran inside a `general-purpose` background sub-agent that ended before the angle agents it started; those agents, ended 19 to 20 min earlier, are the ones each bell lists as running | Builder sub-agent transcripts and `.meta.json` |
| lines in `astra-review` saying who calls the built-in review: 0 | payload at v6.1.13 |

**The Builder calls the built-in review itself, and review sub-agents run in the foreground**
(`astra-review` § 2). A review wrapped in a sub-agent leaves its angle agents behind when the wrapper
ends; Claude Code keeps listing them as running and the turn end is held on them. The foreground form is
Matt Pocock's 1.3.2 change to his `code-review` (#1073).

Static only: skill mirrors byte-identical, staleness and reachability exit 0, selftest and tests/codex
from a clean clone. Live: chưa đo. Not explained: 1 of the 4 bells (simplify angles with no wrapper).

Live receipts for earlier releases (nizzy, 2026-11-14): the 6.1.12 refusal fired in an Orca session, 1 of
1, no pane created; base-form creates read `orphaned: false` 2 of 2 so far.

By hand downstream: none. A Builder reads the skill at its next review.

# Astragentic 6.1.13

Three fixes from nizzy's report of 2026-11-14 (one Thomas session on 6.1.11, Orca). Batch file:
`docs/audit/2026-11-14-6112-field-incidents.md` (L-2, L-7, L-8, K-2).

| số đo | nguồn |
|---|---|
| "no ticket-done evidence" on prompts while merges waited on their gate: 65; briefs not sent: 2; `git reset --keep origin/main` to get a brief out: 2 | nizzy root transcript `99caf986`, 2026-11-13 to 11-14 |
| "masked run" notices on `cmd > file; echo rc=$?`: 17 | same |
| `check-reachability.py` in the adapted project at 6.1.12: exit 1, 16 `[FAIL 10]`; upstream exit 0 | read-only run in nizzy's checkout |
| `claude plugin validate` (2.1.323) type warnings on the dispatch mod: 45, now 43 | validator run |

**The tracker write-back is owed once the work is on origin's base.** `thomas.md` § Merge says commit the
merge, then gate on the committed SHA; the mod counted the local base, so the note rode every prompt and
the one brief that fixes a red gate was refused. Now a local merge waiting on its gate carries no note and
refuses no brief; the merge's own result still names the ticket and says to gate first; once the work is on
`origin/<base>` without a stamp, the note and the refusal are back. A checkout with no `origin/<base>`
keeps the local base. The push guard is unchanged.

**A test followed by `echo <label>=$?` is logged with the code it printed.** No `masked` line and no
notice when stdout carries the code; without it the run stays `masked`.

**`check-reachability.py` check 10 in a project reads the project and its applied release**, not the
folder above the project.

`BoardRow` gains `'dead'` (a type only).

Stub: each fix is planted in `selftest.sh` and is red on the 6.1.12 file, green on this one (table in the
batch file). Live: chưa đo in a downstream session.

Not covered: L-2 and L-7 are Claude lane only (Codex has no mod and no recorder hook). Still open from the
same report: a base-form Orca pane that read `orphaned: true` (1 of 2, awaiting nizzy's count); held-stale
bells (4 in a day: the agents listed as running had ended 19 to 20 min earlier, children of a review
sub-agent that ended first; Claude Code's agent list, chưa đo what an entry carries). Returned to the
project as its own: gate failures from box load, PII in evidence images.

By hand downstream: restart an open Thomas session to load the new mod. Nothing else.

# Astragentic 6.1.12

One field incident (nizzy, 2026-11-13), a recurrence of I-5 from 6.1.1. Batch file:
`docs/audit/2026-11-14-6111-field-incidents.md` (K-1). Dispatch mod only; no role or skill text changed.

| số đo | nguồn |
|---|---|
| one nizzy Thomas session: `orca terminal create` named the base checkout 28 of 28 times, compacted at 19:20:49Z, then named the ticket or gate checkout 15 of 15 times (9 Builder, 6 QA); the owner could not see those panes | root transcript `99caf986`, Bash tool calls |
| `orca worktree activate` on ticket checkouts: 1 command | same |
| the base-form recipe was installed the whole time | nizzy `dispatch-ticket/ORCA.md` lines 28 and 46, applied-version 6.1.11 |
| inception since 6.1.1: 0 creates off the base; Codex rollouts 2026-11-10 to 11-14: 0 found in 2 creates parsed | root transcripts; `~/.codex/sessions` (parser coverage chưa đo) |

**An Orca pane is opened from the base checkout, and the mod refuses the other form.** On the dispatcher's
Bash call, `orca terminal create` or `orca worktree activate` whose `--worktree` value lies under
`.claude/worktrees/` is refused; a `$VAR` set in the same command is read in its place. The refusal prints
the base form with the session's own root: `--worktree "path:<root>"` and `cd <ticket checkout> &&` inside
`--command`. A refused create claims no record entry.

Stub and replay: planted in `selftest.sh` (`orcadisp`), 3 wrong forms run on the 6.1.11 mod and are refused
on this one, the base form runs on both. The real commands through the transpiled mod: the 15 creates and
the activate refused 16 of 16 (6.1.11: 0 of 16); of 219 base-form commands from both projects, 211 run and
the same 8 are refused on both mods by older guards. selftest 250/0 from a clean clone, tests/codex 72 OK.
Live: chưa đo in an Orca session.

Not covered: the Codex lane has no mod, so `DISPATCH.md` § Orca stays prose. A variable set by an unquoted
command substitution with a space in it (`W=$(git rev-parse --show-toplevel)/…`) is not resolved and
passes. A pane already created from a ticket checkout cannot be reattached; it stays unseen until it closes.

By hand downstream: restart an open Thomas session on Orca to load the new mod. Nothing else.

# Astragentic 6.1.11

One owner ruling (2026-11-12): a change of a few lines was cut as a ticket and run as a lane. Batch file:
`docs/audit/2026-11-12-6110-field-incidents.md` (J-1). Role and skill text only; no mod, guard or checker
change.

| số đo | nguồn |
|---|---|
| Builder lanes since 2026-10-27 that merged 20 non-test lines or fewer: nizzy 6 of 100, inception 12 of 194; median 88 to 118 model calls, 6 to 10 min of pane, $3.6 to $6.6 at Sonnet list price | `git diff --numstat` per merge, joined to the Builder transcripts |
| TRA-1428 (17 lines, 3 files): an issue, a record entry, a Builder pane and 20 tool calls in the dispatcher's pane over 9 min; the dispatcher wrote the lines itself inside the Builder's worktree and merged before the review bell | nizzy root transcript, 2026-11-12 |
| lines in the payload that let the dispatcher send a change anywhere but a ticket: 0 | payload at v6.1.10 |
| dispatcher-pane cost per small ticket (cut, claim, dispatch, merge, write-back) | chưa đo |

**An owner change judged by looking at the result is not a ticket** (nizzy TRA-1428; owner: "sửa UI nhẹ chỉ
vài dòng code thì nó cũng cắt tạo ticket"). A colour, a label, spacing, copy or data, off the risky paths:
Thomas cuts nothing, opens a Quick Builder pane (`dispatch-ticket` § Not a ticket, Herdr and Orca), sends
the owner's words and answers the pane's before/after for him. No issue, claim, record entry, brief or
marker. Work the pane returns as needing tests or a review becomes a ticket. The Quick Builder takes
Thomas's word as the owner's when Thomas sent the task; the BA names such a change a quick-builder change
and, on the owner's yes, sends Thomas his words. `thomas.md` 2049 words.

Static: selftest 250/0 from a clean clone, tests/codex 72 OK, staleness and reachability exit 0. Live: chưa
đo; the two launch commands in the skill were not executed before this tag (owner's call).

Not covered: a Thomas-opened pane runs unattended under `--dangerously-skip-permissions` with no lane key,
so it has no TURN-END bell, no watchdog and no project refused-commands list; only the git guard's quick
gate bounds it (`ops/*`, `--ff-only`, push to the base), and a stalled pane is silent until Thomas reads it.
Thomas gives the word only when his base equals origin's and no merge of his waits unpushed.

Codex lane: `roles/thomas.md` carries the recognition rule and cuts nothing; the pane stays owner-opened
(`launch.py quick-builder`), because the Codex dispatch path has no launch for an unrecorded owner role.

By hand downstream: restart an open Thomas, BA or Quick Builder session to load the new role text. A
project that keeps its own copy of `thomas.md`, `ba.md` or `quick-builder.md` reconciles it. The
`builder-quick` row in `.agents/orchestrator.md` sets the pane's model; a project without the row adds it.

# Astragentic 6.1.10

Role and workflow fixes from one day of owner rulings and two downstream sessions (2026-11-12). Batch file:
`docs/audit/2026-11-12-619-field-incidents.md` (I-1 to I-5). All but one item is role or skill text; the
one mod change runs on the Claude lane only.

| số đo | nguồn |
|---|---|
| `agent-browser … tab new` against `tab close` in 10 days on nizzy and inception: 172 against 148; lanes that left a tab: 23 of 82 (Builder 16 of 44, QA 5 of 36, root 2 of 2); lines in the harness telling a lane to close its tabs: 0 | transcripts of both projects; grep of the payload |
| BA asked about a screen users get lost on: 3 code reads and 0 browser calls before the owner asked why production was not opened; 1 line in the payload forbade it (`ba.md` "Browse production") | nizzy BA transcript `6928dd24…`, 2026-11-12 |
| lines in `ba.md` about discovery, the user's problem or looking at the product: 0 of 70 | `ba.md` at v6.1.9 |
| quick-builder sessions on nizzy in 30 days: 9; opened with server/deploy work or a question: 5; declined: 0 | transcripts, `agentSetting` |
| skills named in the `thomas` agent description with no directory in the payload: 4 of 4; 1 more in the `shaper` agent file | `ls harness/.claude/skills`; grep |

**A lane closes the browser tabs it opened, and its TURN-END says how many are still open** (nizzy and
inception; owner: the workflow that opens a tab closes it, not the browser skill). `astra-ui` and `qa.md`
carry the rule. In a dispatched Claude pane the mod counts `agent-browser … tab new` and `tab close` that
ran, and the TURN-END line reads `Browser tabs open: n`; a refused or failed `tab new` is not counted.
Driver (stub): a pane that opened one tab and closed none names 1; planted, the line gone. Live: chưa đo.
Not covered: root sessions, Codex panes, a page opened without `tab new`; the count lives in the pane's
memory and restarts with it.

**The BA sits in the user's seat** (nizzy BA session; owner: "BA thì phải được coi site prod khách hàng,
đứng về phía khách hàng", then "thiết kế lại … hỏi bmad distilled"). The role now opens with discovery
(the whole problem first, the user's problem before a solution, coach rather than quiz, assumptions and
unknowns marked, the answer first), and walks the running product as its actor, production included,
read-only: three questions per screen, each stuck point recorded with actor, step and a screenshot beside
the handoff file, mapped to code and in-flight tickets after the walk. It presses nothing that writes and
closes its tabs. A re-walk after a fix is the BA's when the owner opens it; it is not a gate. A discussion
may end hardened, killed or only clearer. Kept: ticket only on the owner's yes, the handoff file, blast
radius, sizing, memory. `astra-ux` now lets the pane take a screenshot of the product as it runs; a sketch
of what it should become stays the owner's. `ba.md` 953 → 1334 words. The no-write half is text: no hook
tells a browser read from a write. Live BA session on the new role: chưa đo.

**Quick Builder declines what is not its pane's** (owner: "cái gì cũng nhận làm là không đúng"). A deploy,
server work or a discussion is answered in one sentence naming whose it is (Thomas or the owner; the BA; a
ticket), then it stops. Live: chưa đo.

**Thomas is the owner's deputy, not a router** (owner: "nó có kiến thức và góc nhìn của anh"). The role file
and the agent description say he stands in for the owner, answers him and the team from the owner's
knowledge and view, and leaves the owner's decisions with the owner. No rule of the frontier, claim,
dispatch or merge changed; `thomas.md` stays at 2050 words.

**The `thomas` and `shaper` agent files no longer name skills the payload does not ship** (triage,
wayfinder, to-questionnaire, ask-matt). Sessions that tried to call one: chưa đo.

Codex lane: the BA, Quick Builder and Thomas contracts under `runtimes/codex/.codex/roles/` carry the same
rules. The tab count on TURN-END and the `astra-ui` line reach Codex only as the mirrored skill text.

By hand downstream: restart an open BA, Quick Builder or Thomas session to load the new role text. A
project that keeps its own copy of `ba.md` reconciles it. Nothing else.

# Astragentic 6.1.9

Two fixes from one nizzy report (2026-11-12, Orca): an Orca restart restored both Builder panes without
their identity. Batch file: `docs/audit/2026-11-12-618-field-incidents.md` (I-1, I-2).

| số đo | nguồn |
|---|---|
| Builders Orca restored as a bare `claude … --resume <id>`: 2 of 2; `ASTRA_DISPATCH` in their environment: 0 of 2; `ORCA_PANE_KEY` and the session id equal to the record's: 2 of 2 | `ps eww` on the two processes; nizzy `dispatch-record.json` |
| turn ends on the record for 2 handbacks: 0; found by reading the panes ~70 min later | record, two Builder transcripts; the report |
| commits after the resume made with no pane gate loaded: 5 (how many a gate would have refused: chưa đo); Skill calls missing from `skills_log`: 3 of 3 | Builder transcripts against the record |
| "is mid-turn" refusals after both Builders had handed back: 3 (1 `orca terminal close`, 2 `git worktree remove`; the terminal `connected: false` at 1, `connected: true` with 0 claude processes at 1, 1 chưa đo); 1 brief refused at builder-target; the record edited by hand on the owner's yes | nizzy Thomas transcript |
| Orca issues on restore dropping the launch environment: 1 related, open (stablyai/orca#24752) | `gh issue list`, 2026-11-12 |

**A pane Orca restored without `ASTRA_DISPATCH` takes its role and key from its own record entry.** Orca
rebuilds the command at restore, so the launch line's variable is gone and the mod read the pane as a root
session: no TURN-END, no pane gate, no skill record. The mod now matches the record entry whose `pane_id` is
this pane's `ORCA_PANE_KEY` and whose `session_id` is this session's id; both must match, so a new `claude`
typed into a dead Builder's pane stays a root session. The new terminal handle is recorded at session start,
as before. The old dispatcher address died with the old process, so the turn end goes on the record and the
restarted dispatcher's 30 s poll rings it. Driver (stub): the released mod passes the pane gate and writes no
turn end; the patched one refuses, records `term_5` over `term_old` and writes the turn end; another session id
and a pane with no entry stay root; planted, a match on the pane key alone gives the other session the role.
Dispatcher side, driver: a pending turn end whose `dispatcher` socket is gone rings 1 time and the entry stays;
planted, a poll that skips every foreign owner rings 0. Live, one fixture pane in Orca (Claude Code 2.1.322):
launched with the variable, exited, resumed bare: identity back, staled handle rewritten, turn end on the
record, 1 of 1.

**A mid-turn Orca entry whose terminal shows `connected: false` no longer blocks its own cleanup.**
`orca terminal close` and `git worktree remove` refuse a pane that is mid-turn; a pane that died before
writing its turn end stayed mid-turn for good, and its lane kept counting against builder-target. Only
Orca's own `connected: false` lifts the refusal: a stale handle or a failed `orca terminal show` stays
refused. builder-target is unchanged. Driver: released mod `deny,deny,deny:kept,deny:kept`, patched
`pass,deny,pass:removed,deny:kept` (gone close, connected close, gone remove, connected remove). Live: chưa đo.

Not covered, chưa đo: a real Orca restart with this release; a Codex pane after an Orca restart
(`runtimes/codex` does not read `ASTRA_DISPATCH`; this release changes nothing on the Codex lane); a Herdr
restart; a terminal still `connected: true` whose agent has exited.

By hand downstream: nothing. A Builder pane restored before the upgrade keeps its gaps in `skills_log`.

# Astragentic 6.1.8

Six fixes from the 2026-11-11 audit of the hook log, the ticket stamp and the git guard.

| số đo | nguồn |
|---|---|
| mod `REFUSED` lines in the live hook log carrying selftest's fixture key `AB-N`: 79,256 of 79,459 (44% of 181,221 lines) | `/tmp/harness-hook-events.log`, 2026-11-11 |
| that log's first line is 3 minutes after the 2026-10-30 boot; 24,908 lines (13.7%) have no timestamp; recounted at 24,935, of which 2,348 are `HOOK: ` lines from the inline SubagentStop and WorktreeRemove commands | same file |
| GitHub-side ticket merges nothing can stamp: 1 of 12 (TRA-1343, `a6ed7a6e1`, no `Ledger:` line, `ticket-done.sh` exit 1) | nizzy git log |
| 312 downstream transcripts since 2026-10-30: 121 `git stash push`, 16 `git stash pop`/`drop` with no ref; 4 stale stashes on nizzy; "stash" in the shipped contracts and skills before this release: 0 lines | transcripts; `grep -rnI stash harness/.agents harness/.claude runtimes` on `main` |
| planted Builder merges naming `QA - ` or `shaper: ` after the id: 2 of 2 pushed with no stamp | pre-push hook and guard on `main`, exit 0 / no deny |
| first-parent base merges on two projects since 2026-10-30: 192; exempt by subject 4 before and 4 after, 0 decisions changed; no upper-case id in 8, none a Builder's, and a lower-case id pattern matches 2 of the 8 | `git log --merges --first-parent` on nizzy and inception |
| guard given a string `tool_input`: AttributeError, exit 1; a lone surrogate in the command: UnicodeEncodeError in `log()`, exit 1; field: 0 hook errors in 47,230 Bash calls | planted; downstream transcripts |

**The hook log is one file per machine, outside `/tmp`.** Default
`~/.local/state/astragentic/harness-hook-events.log`, one file for every project on the machine so cross-project counts
read as before; `HARNESS_HOOK_LOG` overrides it in every writer (the guard, both SessionStart hooks, `tracker.sh`, the
mod, the five inline commands in `settings.json`). The mod read no variable and selftest's refusals went to the live
file; selftest now exports `HARNESS_HOOK_LOG` for the whole run. One event is one line: newlines in a logged command are
flattened, and the two `HOOK: ` lines begin with a timestamp. The watchdog and `runtimes/` write 0 lines to this log and
are unchanged. Selftest: the mod's refusals land in the run's own log. With the shipped mod planted to ignore the
variable, run under a temp HOME, the case fails (0 `REFUSED` lines in the run's log, 200 `key=AB-` lines in the temp
HOME's default file). Full run (249 passed, 0 failed, twice): `key=AB-` in the live `/tmp` file 79,256 before and
after, 0 fixture-marked lines among the 146 it gained meanwhile, and the new default file was not created.

**`ticket-done.sh <id> --late "<reason>"` declares a merge that is already on the remote.** Admitted only when no commit
naming the ticket is still local-only and `origin/<base>` carries the work (read as the ref stands, no fetch): a merge
still local is fixed by amending it. The tracker half is asked as always. The plug runs with `TICKET_DONE_LATE=<reason>`,
cleared on every run without the flag, and still decides; the reason is a line in the stamp. A refused run whose merge
is on origin prints the flag. Planted on a throwaway remote (exit, stamp): no flag 1, none; inherited variable 1, none;
tracker open 1, none; merge not pushed 1, none; `--late` 0, stamped. On `main` the inherited variable stamped it.
The admission test replayed read-only on nizzy for TRA-1343: 0 local-only subjects, 1 on `origin/main`, so it is
admitted; the run itself has not happened there.

**A red check against the base never pops the shared stash.** `astra-implement-with-tdd` and the Codex tdd skill name
one pattern: push with a message, read the SHA, `git stash apply <sha>`, drop the `stash@{n}` that SHA sits at. Run in
two worktrees: a bare pop took the other worktree's entry; `git stash drop <sha>` exits 1, so the drop resolves the
ref. Text only: whether Builders follow it, and how many of the 16 came from a pane that never loads a tdd skill
(a quick ticket, a junior), are chưa đo.

**`shaper` or `qa` exempts a merge only right before its id** (`merge: shaper TRA-1339 — …`, `Merge shaper/IN-242: …`),
in `pre-push-ticket-done.sh` and the guard alike. The two planted Builder merges are now refused (hook exit 1, guard
deny naming the id); the four real Shaper merges and the PR, upgrade and spec merges pass as before. A subject with no
upper-case id is still not judged: the 8 real ones cannot be told from a Builder's by their text, so a Builder merge
with no id or a lower-case id still passes (planted, 2 of 2, unchanged). Over all 1,910 base merges on the two
projects 11 id-bearing subjects change, all older than 2026-10-30: 5 Builder merges the old rule exempted on a
mid-subject `QA ` (whether each had its stamp at push is chưa đo), and 6 spec merges (`Merge spec/TRA-1130 …; QA plan`,
`Merge … spec (IN-216): …`) that now need the record's role or the trailer; whether those six had either is chưa đo.

**A guard crash is recorded.** `main()` runs inside a catch: an unexpected exception writes one
`hook-git-guard CRASH(<exception>)` line and exits 0 with no decision; `log()` escapes what it cannot encode. Planted:
both inputs exit 1 with 0 log lines before, exit 0 with 1 line after.

**Migration.**
1. Read counts from `~/.local/state/astragentic/harness-hook-events.log`. The `/tmp` file is neither moved nor
   deleted; history before this release stays there until the next reboot.
2. `.claude/settings.json` is the project's: its inline hook commands keep writing to `/tmp` until the SubagentStop and
   WorktreeRemove entries (and the four `MISSING` lines) are copied from the candidate's file.
3. A project tool or doc that greps the old path names the new one.
4. A `.astraler/project/ticket-done.sh` plug that refuses a merge for a missing trailer skips that one check when
   `TICKET_DONE_LATE` is non-empty; until it does, `--late` still ends NOT stamped.
5. A spec merge whose subject does not put `shaper` right before the id needs the dispatch record's role or a
   `Ticket-done: n/a — <why>` trailer.

Not measured: a sandboxed Bash call writing under `~/.local/state` (`tracker.sh` is the one writer an agent runs); the
mod reading `HARNESS_HOOK_LOG` in a live session (selftest drives it with a stub engine).

# Astragentic 6.1.7

Two issues and a field note from nizzy Thomas (Claude 6.1.5 on Orca, 2026-11-11), audit I-16, I-17.

| số đo | nguồn |
|---|---|
| Builders that ran `codex-companion adversarial-review --background` and ended the turn ("Agents: 0 running", "waiting for the completion notification"), parked until Thomas steered them: 2 of 2 | nizzy report § 4 |
| a `for t in …; do orca terminal create … ASTRA_DISPATCH=ticket:$t` loop claimed a record entry keyed `$t` with the dispatcher stamp; the real keys had none | nizzy report § 5 |
| companion through a Chat Completions proxy: JSON with `status`, no `verdict`; direct Responses endpoint: verdict (1 of 1) | nizzy side note |

**A companion arm job is waited on in the same turn.** `codex-arm` § Waiting: no bell ever comes for a companion job;
wait with `status <job-id> --wait --timeout-ms 480000` in the foreground and repeat, then `result`. The mod notes a
pane's `--background` review launch (`codex-companion` or `"$CC"`) until a `result` or `cancel`, and a TURN-END ending
with one open carries an `Arm job open:` line naming the steer. Selftest: the line is in the first TURN-END and gone
after `result`; planted off, the case fails.

**A lane key is literal at `orca terminal create`.** The mod refuses a create whose `ASTRA_DISPATCH=<lane>:` value has
`$` or a backtick (also after `do`/`then`/`else`), as it already refuses an unexpanded `--terminal` at close; ORCA.md
§ The pane says one create per lane. Selftest (Orca dispatcher driver): the loop is `deny:held` and leaves no `$t`
entry; the literal create still claims; planted off, the case fails.

**The arm needs the Responses API** (`codex-arm`): a missing `verdict` is NOT RUN, never approve.

**Migration.** Nothing to run.

# Astragentic 6.1.6

Three issues from nizzy Thomas (Claude 6.1.5 on Orca, 2026-11-10), audit I-13 to I-15.

| số đo | nguồn |
|---|---|
| ORCA.md § Not measured told an Orca Thomas to dispatch Claude Builders on Herdr, which one-host-per-session refuses; C1 had passed 1 of 1 and C4's commit gate 1 of 1 on 2026-11-09 | `docs/codex/ORCA-610-2026-11-09.md` rows C1, C4 |
| `Agent(subagent_type: builder)` from Thomas: the project's fork guard refused its `arm(ticket)` commit about 20 min in; its `/code-review` completion reached the dispatcher's session | nizzy report § 2 |
| two Codex-built tickets (arm `no` on the Codex table) at a Claude station with arm `ticket = yes`: `markers=0 — STOP`; `codex-arm` fires Codex, the authors' vendor | nizzy report § 3 |

**An Orca Thomas dispatches Claude Builders on Orca.** ORCA.md § Not measured now states what ran (C1, C4 commit gate)
and what has not (merge gate and git guard live, C5, C6), and says a session started in Orca dispatches by that file
and reports anomalies. The contradiction is gone; no new measurement is claimed.

**A harness role is refused as an in-process agent, at the spawn.** The mod denies `Agent` with `subagent_type` builder,
quick-builder, shaper, qa, ba, thomas or junior (a plugin-namespaced `x:builder` too) in any harness project; report-only
forks pass. Selftest: builder and `astragentic:shaper` `deny:held`, `Explore` `pass:ran`; with the guard planted to pass
everything the case fails (227 passed, 2 FAILED).

**The arm vendor is counted from the diff's author.** thomas.md now reads "the author's OTHER vendor"; `codex-arm` § Other runtime: a ticket built on the other runtime is armed by the
vendor that did not write it; the author runtime's `no` does not travel, the station's arm row decides and only the owner
waives it; a Claude Builder pane on the ticket branch runs the Codex payload's Claude pass and commits the receipt.
Text only: no handover arm has run (chưa đo).

**Migration.** Nothing to run. A Thomas that spawned a role as an agent now gets the refusal at the spawn. For tickets
already at a Claude station without a receipt, follow `codex-arm` § Other runtime, or ask the owner.

# Astragentic 6.1.5

**On Orca, a ticket checkout is `git worktree add`, and its one terminal is the worker's in the base workspace.**
Reported by nizzy Thomas (run `run_362765c066b0`, 2026-11-10): `orca worktree create --setup skip` opened an untouched
default shell in every child checkout, unused because the worker ran from the main workspace with `codex --cd`, and
closing it did not hold: `orca worktree activate` opened a new one asynchronously. The Codex `DISPATCH.md` § Orca had no
checkout form (the host-neutral `git worktree add` sat above it, with only a Herdr alternative), and its terminal example
still read `--worktree active`, the I-5 orphan form that nizzy corrected in a project override.

| số đo | nguồn |
|---|---|
| `orca worktree create --setup skip`: 1 connected default shell (prompt only), handle absent from the create JSON | fixture B, `docs/codex/ORCA-EMPTY-SHELL-2026-11-10.md` |
| that checkout, last terminal closed, then `worktree activate`: 0 terminals at t=0, a new handle at t=15 s | fixture B |
| `git worktree add` checkout: 0 terminals at create, 0 at +15 s, 0 at +15 s after `worktree activate` | fixture A |
| worker pane `--worktree path:<base>` + `codex --cd <checkout>`: `orphaned: false`, `paneRuntimeId: 1`, header shows the checkout, YOLO, `GPT-6-Astra high` | fixture A, `terminal read`/`show` |
| `orca worktree create --agent` / `agent launch`: no argv passthrough for `-c notify=[]` or the yolo flag | `--help`, orca 1.4.255 |
| `terminal show` right after `close`: `connected: true` 1 of 1; `false` on the next read | fixture B |

DISPATCH.md § Orca gains "The checkout on Orca": `git worktree add`, never `orca worktree create`, never `worktree activate`
a ticket checkout. The terminal example now reads `--worktree "path:$BASE_CHECKOUT"`, and the release step re-reads
`connected` and checks that no `terminal list` row sits inside the checkout before `git worktree remove`. ORCA.md (Claude,
both copies) gains the same checkout rule. Regression: `tests/codex/test_launcher.py` asserts the four lines and the absence
of `terminal create --worktree active`; with the 6.1.4 DISPATCH.md it fails.

**Migration.** Nothing to run. A project that already overrides Orca placement to the main checkout's workspace
(nizzy `.astraler/project/codex.md` § Orca visible worker placement) now matches the managed text, so that override can be
retired at the project's next apply; until then the two agree. A checkout already created by `orca worktree create` keeps
working: close its untouched default shell by literal handle, do not activate it again, remove it with `orca worktree rm`
when its branch and evidence are kept.

Not measured: a full ticket on 6.1.5 (dispatch, retry/reconnect, handback, release, remove) on a Codex project; retry and
reconnect carry no new text in this release.

# Astragentic 6.1.4

**A child review lens no longer wears its parent's Orca pane.** First 6.1.3 run on a Codex project (2026-11-10): the
three child `codex exec` lenses ran (three `-o` reports, exit 0) and Orca raised two "Worker stopped without reporting"
escalations whose last output was a child's review report, while `worker-show` said working and the parent rollouts
kept going (children ended 08:06:12/27/41Z, parent still at 08:09:36Z). The child inherits the parent's Orca hook
environment, and Orca's Codex hook keys on `ORCA_PANE_KEY`, so the child's Stop posts as the parent pane's.
Fixture with a fake hook port: child with the inherited key, 3 POSTs (SessionStart, UserPromptSubmit, Stop); child
under `env -u ORCA_PANE_KEY`, 0 POSTs, same READY. The child argv in `codex-astra-review` § On Orca now begins
`env -u ORCA_PANE_KEY`; DISPATCH.md § Orca and thomas.md name such an escalation from a 6.1.3 worker as noise (read
`worker-show`, send nothing). Audit I-10.

# Astragentic 6.1.3

**On Orca, a Codex review lens is a child `codex exec`, because the dispatched-worker preamble silences `spawn_agent`.**
nizzy's fresh 6.1.2 probe (2026-11-10, Codex 0.167.0, gpt-6-astra/high, yolo, Orca dispatched) answered "no callable
spawn_agent tool is exposed" with 0 direct calls, the fourth such 0. Everything else was constant between the 11-09
sessions that spawned and the 11-10 sessions that did not: model, CLI, relay and catalog, the four developer messages
including `<multi_agent_role>` and `<multi_agent_mode>`. The one difference is the user turn: Orca's preamble before
every dispatched task, "Do only this task, yourself: no subagents or helper workers unless the task asks", with a
SUB-DISPATCH block naming `orca orchestration worker-start` as the helper route (`orcad-server.js`, no flag). Controlled
on fixtures the same day, two runs each: preamble verbatim 0 of 2 calls; preamble minus that line and block 2 of 2;
no preamble 2 of 2; preamble plus a task line in its own words ("this task asks for native sub-agents") 0 of 2;
preamble plus the same rule in AGENTS.md 0 of 2. Totals: 0 of 10 with the preamble (4 field, 6 fixture), 7 of 7
without. A child process is not a sub-agent to the model: under the full preamble a `codex exec` child answered 2 of 2,
and a `$review-agent` child over a two-commit fixture pinned base and head and named the planted `len(xs) - 1` at
`stats.py:3`, 1 of 1. So `codex-astra-review` gains § On Orca (encoded argv, `-o` file as the lens artifact, a
non-zero child is a failed lens), builder.md step 3 and DISPATCH.md § Orca point to it, and thomas.md's no-tool
section splits: Herdr keeps the steer (2 of 2); Orca sends no steer, probe or receipt, since none can resolve, and a
stop at review on this overlay is a skipped skill reported with the rollout's call counts. Child sandbox measured
under `danger-full-access` only; `network_access: false` and the Orca sub-dispatch route as a lens are chưa đo.
The preamble is Orca's text; filing it upstream is the owner's call.

# Astragentic 6.1.2

**A Codex Builder's simplify marker carries its own provenance line.** nizzy TRA-1355 (2026-11-10): the pass ran
`astra-codex-simplify`, the Builder wrote `simplify(increment): …`, and the project's commit-msg hook, which runs the
shipped checker, refused it with `missing 'Pass: Skill(skill: "simplify")' (AST-099)`; `marker-kinds.json` merges
`required` by union, so no project file could lift the Claude string. `Pass:` is now a token field with two
accepted starts, `Skill(skill: "simplify")` and `$astra-codex-simplify`, and the Codex skill writes the second.
Planted: the Codex form exits 1 on 6.1.1 and GREEN here; the Claude form and its degraded " — reason" form stay
GREEN; `Pass: ran the four corners by hand` is NOT GREEN naming both forms; a marker with no `Pass:` is
`missing 'Pass:'`.

**The false no-tool stop, read from the rollouts.** nizzy's two Codex Builders on Orca (TRA-1353, TRA-1355) stopped
at review saying `spawn_agent` is not declared, got the 6.1.0 steer once each, and repeated it. Both rollouts
declare the `collaboration` namespace (`spawn_agent`, `wait_agent`, …) at startup; both made 0 direct tool calls
and 71 `exec` calls; TRA-1353 searched `ALL_TOOLS` inside `exec` and got `[]`. `ALL_TOOLS` is the `exec` tool's
catalog of code-mode tools and never lists `collaboration`; the 3 sessions that ever spawned a helper (11-09) did
it as a direct tool call, 3 of 3. The steer's "call it directly" wording worked 2 of 2 as a Herdr `agent prompt`
(a user turn) and 0 of 2 as an Orca `orchestration send`, which the worker reads back inside an `exec` output.
common.md and builder.md now name the namespace and say the search is void; thomas.md's steer gives the call's
shape, and a second stop sends one probe ("list every tool namespace and tool name available this turn, take no
action") and reports the ticket failed with the list attached, so the owner learns whether the runtime dropped
the tools or the Builder misread them. Measured on nizzy before the tag: both workers listed about 40 tool names and omitted `collaboration` (self-report; a rollout records tools once); Orca dispatched workers 0 of 3 ever spawned, sessions without that prompt 3 of 3; after such a list, Thomas asks for one `spawn_agent` receipt, and no call means a fresh session on the committed head, the owner's decision (nizzy, same day: the receipt probe produced 0 `function_call` items in both rollouts; both sessions are unreachable for helpers, mechanism unproven). Codex suite
passes; selftest 236/0.

# Astragentic 6.1.1

**A turn end with 0 running beside a finished agent waits 5 s before it rings.** Field report from inception on
6.1.0/Orca (2026-11-10): two Builders "parked on idle sub-agents", "both needed a Thomas steer". Measured on the
Builder transcripts: the awaited lens's result was queued before the Stop and started the next turn 6 ms after it
(IN-333 18:50:43.648Z → .654Z; IN-334 the same second); the panes' first own action came +3.7 s and +18.2 s; the
steers landed +15.3 s and +20.2 s, on panes already working. Across both projects since 5.1.2: 81 TURN-ENDs carried
the 5.1.2 idle line, 23 beside words that said "wait", 20 matched a stop, and 20 of 20 were woken by the awaited
agent's own result or task-notification before any steer; 7 steers, all after the wake; 0 real parks since
TRA-1321. Same shape on IN-259…IN-313 under Herdr, so not Orca. Working named teammates read `running` in the
agent list (5 of 5 ListAgents calls on IN-333), so the hold engages; the bell rang in the gap after the last one
finished. The mod now holds a 0-running turn end with an idle roster for `TURN_END_GRACE_MS` (5 s;
`ASTRA_TURN_END_GRACE_MS` for the selftest) and drops it when the main loop starts a turn inside the grace; the
line it carries afterwards reads "nothing woke it in the 5 s after the turn end", a measured fact in place of the
old forecast. A real park rings 5 s later than before. Planted: idle roster + turn start inside the grace → no send;
idle roster + nothing → one send after the grace with the new line; a running lens still holds without arming the
grace; a list the engine cannot give still sends at once. thomas.md § Steer and builder-claude.md § Background
work say the same in prose. The grace arms on an idle roster only: 0-running bells with `ended` and no `idle`
(151 inception, 55 nizzy) carried wait-words 12 times, every one a backgrounded Bash or Monitor job (the PARKED
case, woken by its task-notification), none an awaited fork. A turn end cancelled inside the grace writes no
`last_turn_end_at`: the board keeps the pane's prior row and the owed check reads the turn end that does ring.
Owed before the tag: the grace live in one fixture pane (a bell ≈5 s after the Stop with the new line; a teammate
result inside the grace and no bell) — the selftest's fake handle cannot show whether `$` and `setTimeout` outlive
the hook in the engine; and whether the Codex coordinator's Stop hook has the same race (`chưa đo`). Audit:
`docs/audit/2026-11-10-610-field-incidents.md` (I-1 nizzy worktree collision runbook gap, report only; I-2 this).

**A bell whose turn dies on an API error is held for the next clean turn end.** Inception's two QA gate panes on Orca
(C5, `qa:slice1110-walk`, `-verify`) ended by the record and the dispatcher "never saw" either bell. Both arrived as
prompts (21:09:15Z and 21:16:15Z) and each was answered one second later by a turn that ended on "Your organization
has disabled Claude subscription access" — consumed, `woken_at` stamped, never rung again. Counted on both
dispatchers: 12 of 937 bell prompts on inception and 12 of 1,307 on nizzy died that way, two of them QA record-path
bells, one a "4 turn ends arrived while you were busy" bundle. The mod remembers the text it submitted, matches the
turn it starts (by the MARK in the turn's text, else by order), puts the bell back at the head of the held list when
that turn ends on error or refusal, and flushes nothing into a dead turn; the next clean turn end delivers them.
Planted: bell turn → error → 0 submits; next clean turn → the same bell once; a clean turn with no bell rings nothing.
Not yet: a re-held bell rings only when some turn completes cleanly — a dispatcher nothing else wakes after the outage
sits on it (`chưa đo`; a poll-time re-ring is the next step if the count says so).

**`orca terminal close --terminal $(…)` is refused; a closed Orca terminal counts as gone.** Inception's record kept
IN-333…IN-339 after merge, `orca terminal close --tab`, `git worktree remove`, `git branch -d`. Two causes, both
measured: 7 of 8 closes passed the handle as a shell substitution, which the mod reads before the shell runs, so no
entry matched — neither the mid-turn guard nor `tab_closed_at` saw the close (0 of the 7 were mid-turn, so no
Builder was killed); and at `git worktree remove` the liveness probe `orca terminal show` exits 0 for a closed
terminal, with `connected: false` (probed on a closed and a live handle), so the tab read alive and the entry was kept
with `worktree_removed_at`. Now a substituted handle is refused with the record-then-literal recipe, as `git worktree
remove` already does for unexpanded paths, and `connected: false` is not alive. Planted (new `orcadisp` driver mode: a
dispatcher at the root of an Orca session): `$(…)` and backtick handles refused with the literal recipe; a literal
close on an entry whose worktree is gone removes the entry; two real worktrees removed, the one whose terminal shows
`connected: false` loses its entry, the one whose terminal shows `orphaned: true, connected: true` keeps it with
`worktree_removed_at`. ORCA.md § Cleanup shows the two-call form; dispatch-ticket-claude's table says when the entry
leaves. The six stale inception entries are the project's to delete.

**A pane created in a git worktree's own workspace has no UI host: `orphaned: true` is "no pane", not "closed".** The
first cut of the paragraph above read `orphaned: true` as closed; nizzy's report the same morning (2026-11-10, "owner
cannot see workers in Orca") showed the flag on two Builders that were alive: `orphaned: true, connected: true,
writable: true`, PIDs 75489 and 97052 from 00:39 and 00:50, output at 06:13, two follow-up dispatches completed. Their
terminals were created with `--worktree active` from inside `.claude/worktrees/builder-TRA-134{4,5}`, so the CLI put
them in the worktree's own Orca workspace, which `worktree show` returns and the sidebar never lists (`worktree list`
and `worktree ps`: the three main checkouts only). The daemon log has 0 `session-attached` for each of them (and for the
QA pane at 23:14Z) against 21 for the Thomas pane; inception's 36 creates, all `active` from the base checkout, attached.
Reproduced on this repo: a terminal created with `path:<child worktree>` was never attached, `terminal switch` answered
`navigated: true` and marked it `orphaned: true` with a `recordedPaneKey`, `worktree activate` answered
`activated: true` and changed nothing; closed, it read `orphaned: true, connected: false`. The same command with
`path:<base checkout>` and `cd <child>` in `--command` attached in 80 ms, `paneRuntimeId: 1`. `paneRuntimeId: -1` and
`rendererGraphEpoch: 0` appeared on a healthy fresh pane too and are not signals. No CLI call reattaches an orphaned
pane; `read`, `send`, `wait` keep working on it. The mod now keys liveness on `connected`; ORCA.md § The pane names
the base checkout's workspace explicitly and says what `active` does inside a worktree. The Codex Orca draft
(`docs/codex/DISPATCH-ORCA-DRAFT.md`) says the same. Why `active` resolved to the child on nizzy (cwd of the Codex
shell call, not in the rollout): chưa đo. A sidebar toggle for hidden discovered worktrees (Orca 1.4.250 notes) may show
such a pane: not verified.

**The session that opens a pane owns its record-path bells.** Inception, 2026-11-10, no outage this time: two QA gate
panes finished (reports 06:54 and 07:03 local), the record shows `woken_at` on each, the briefing Thomas sat idle until
the owner asked at 08:00. The prompts went to another session: a Thomas left open since 2026-10-30 at the same project
root took all three wakes (23:52:17Z, 23:55:47Z, 00:12:17Z, its transcript). A gate pane is briefed by file and never
sends a dispatcher message, so its entry carried no `dispatcher` and every root session's 30 s poll could stamp and ring
it; the 2026-10-23 ownership rule only covered lanes briefed through the mod. The dispatcher's mod now writes the claim at
the launch: an `orca terminal create` whose command carries `ASTRA_DISPATCH=<prefix>:<key>` patches that key with
`dispatcher: uds:<this socket>` and `claimed_at` before the shell runs; the pane's session.start patches the same key and
keeps it, and the poll's existing rule skips an entry another live socket owns. Planted (`orcadisp`): a qa and a ticket
create each leave the claim. Herdr launches are not claimed (the label rides on the tab, not in the command; count first).
`woken_at` means a poll consumed the bell, not that the briefing dispatcher saw a prompt. The stale root session is the
project's to close.

**Measured live before the tag (owed items).** The grace: a probe mod in a fixture pane on Orca armed a 5 s timer in
`turn.complete`; it fired 5,015 ms after the turn end with `$.fs.write` and `$.ui.status` both working, so `$` and
`setTimeout` outlive the hook in the engine (Claude Code 2.1.319, Haiku pane, 2026-11-10). Still `chưa đo`: the Codex
coordinator's Stop hook on the dead-turn race.

# Astragentic 6.1.0

**One host per session: a session started in Orca follows Orca's dispatch and never runs `herdr`; one
started in Herdr never runs `orca`.** Owner rule, 2026-11-09, after measuring that both CLIs answer from
either pane (8 Herdr workspaces listed from an Orca pane; `codex queue` reached an Orca-hosted Codex 2/2), so
a Thomas opened in Orca on 6.0.9 would have put its Builders in Herdr (DISPATCH.md named Herdr in 33 lines,
Orca in 0). The host is the environment: `ORCA_PANE_KEY` first, then `HERDR_ENV=1`, else stop. The Claude mod
reads it once; a `herdr` command in an Orca session or an `orca` command in a Herdr session is refused at the
call, and `launch.py` prints `host=` and refuses `--herdr` in an Orca pane. Pinned by the selftest mod driver
(7 planted commands) and a launcher test.

**The Claude mod runs in an Orca pane.** Orca rewrites tab titles while the agent works (`.` became the brief's
first words), so the role rides in the launch command: `ASTRA_DISPATCH=ticket:KEY claude …` via
`orca terminal create --command`; the pane records `host=orca` and `terminal=<handle>`, the close guard knows
`orca terminal close --terminal`, liveness asks `orca terminal show`. Measured in Orca panes: SendMessage
between two bypass sessions 3 s and 1 s (an auto-mode pane HELD it, Claude's own class rule, as on Herdr);
`ASTRA_DISPATCH` survives `--command` (1/1). `dispatch-ticket/ORCA.md` is the Orca form of the pane, watching
and cleanup steps; the Herdr text is unchanged. No watcher and no desktop notification exist on Orca (`orca
--help` has none): the record and the board carry a dead pane. Measured live in one Orca pane (fixture, 2026-11-09): the mod registered `host=orca terminal=term_…` from
`ORCA_*`, answered RECEIVED and TURN-END to the dispatcher by SendMessage, refused a planted `herdr tab list` with
the one-host text, ran `orca terminal list`, and the commit gate refused a redirection-then-commit; a Claude Builder
in an Orca pane is therefore allowed, with Herdr still the default. Not measured: a QA gate pane on Orca, a pane
dying or an Orca restart with a live dispatch, `HERDR_*` inherited inside Orca, and the merge gate live (driver only).

**Codex dispatch has an Orca section.** `DISPATCH.md` opens with the host check as a hard stop and gains
`## Orca`: the worker is launched with `orca terminal create --command` (argv encoded, `notify=[]`), adopted with
`orchestration worker-start --task --terminal`, and Orca's `worker_done` mail wakes Thomas; `ask`/`reply` for
questions, `worker-release` then one `terminal close` for release; QA briefs travel as a file plus a two-call
pointer. Measured on fixtures (2026-11-09, `docs/codex/ORCA-610-2026-11-09.md`): overlay doctor and 5/5 helper
discovery in an Orca-created checkout (2/2); `worker_done` wake 0.9 s and 2.4 s (n=2) while the 6.0.5 `notify`
bell also fired (4 signals for 2 workers), hence `notify=[]` on Orca; adoption before TUI readiness fails
`agent_unconfigured` (1/1); `orca terminal send --text` bodies past about 1,260 characters are accepted and never
arrive (0/2 at 1,300 and 2,400), a file plus a 63-char pointer arrives (2/2). The Herdr launch block is byte-identical
to 6.0.9 and a test keeps it so. The coordinator hook template adds a PreToolUse `host-guard.py` beside the Stop
hook (same `/hooks` trust step): `herdr` under `ORCA_PANE_KEY` denied, `orca` under `HERDR_ENV=1` denied, a path
or doc named orca passes; unit-tested on 9 planted commands, invoked live by a Codex session (controls logged), live
denial of a planted call not observed (the planted calls were malformed and never reached the hook). Herdr stays the default host for Codex projects; a Codex Thomas may be
opened in Orca only as a fresh session.

**One unassisted ticket through the Orca section (M7', n=1): the transport held, the Builder did not.** Launch,
readiness, adoption, `notify=[]` (0 bell signals), 4 commits and pushes, 2 Claude arm passes ($0.24), a
`worker_done` and the coordinator woken 1.33 s later all ran with 0 corrections; the Builder then stopped at review
reporting "spawn_agent and wait_agent are not exposed" after an `ALL_TOOLS` search returned `[]`, with the tool
declared in its rollout and the review line in its brief. Across the day that stop is 6 of 7 autonomous Codex
Builders (A1–A5, M7'); A6 is the one pass. It is a 6.0.9 Builder defect, cause not established, not an Orca one.
The measured mitigation ships in `thomas.md`: on a handback or escalation of that shape, Thomas sends one steer,
"call `spawn_agent` directly, it is declared", and counts it in the record; the steer worked 2 of 2 times it was
sent (A2, A4-correction). Code-to-QA on Orca is therefore 0 of 1, and Herdr remains the default.

# Astragentic 6.0.9

**The Codex Builder's review stops inventorying tools and uses `review-agent`; `astra-codex-simplify`
replaces `codex-simplify`.** Rehearsal on fixtures, 2026-11-09, `docs/codex/REHEARSAL-609-2026-11-09.md`.
5 of 5 full-ticket Builders stopped at review and reported no spawn tool, in workspace-write and yolo,
though the rollout declares it (the same 49,279-byte tool block as a session that spawned); 2 of 2 told
to call it then did. Nizzy's coordinator sessions made 26 `spawn_agent` calls and 18 reviewers ran at
the same model and medium effort, so sandbox and effort are not the cause. Two added sentences did not
help, nor did deleting common.md's inventory passage (n=1); step 3 names the call and the root cause
is not established. `helpers.py --probe` returns `inconclusive` when the CLI cannot run (EPERM in the sandbox,
n=1), and helpers are no longer a startup check. The correctness lens is Codex's system skill
`review-agent`, the counterpart of Claude's `code-review`, in a subagent; `codex review` leaves the skill
(owner, 2026-11-09). Simplify is our own skill on the Codex runtime only, its checklist drawn from
addyosmani/agent-skills `code-simplification` (MIT); Claude's lane is untouched. Under workspace-write
`git add`/`git commit` fail with `.git/index.lock: Operation not permitted`, 0 commits; under yolo 3 of 3
sessions committed and pushed. DISPATCH.md says to tell the owner before a `default` launch that would
stop every commit; a failed commit or push is a blocker with the exact error; openai/codex#54574 is open.
The sixth run changed the brief to name the call and dropped its generic "return with a blocker" lines:
0 corrections, 3 spawns, code through review, simplify, Claude arm ($0.2172136) and QA on the pushed SHA in
7 m 13 s (n=1, a small stdlib ticket, QA run by the observer, the arm read the diff only). So DISPATCH.md now
gives the brief that line verbatim. That run changed the contract as well, so this is not proof the brief alone
was the cause. The stop hook passed live on Orca (n=1: one block, one native continuation, no second block).

**The Codex lane's gate counts now match the Claude lane's.** A row-by-row read of both contracts found
Codex running more rounds at the points that cost time; nizzy spent 7 review rounds and 7 QA walks on
TRA-1344, though those ran under the older Thomas-led flow, so the gain is not measured. QA runs before a
PR, merge or release and one run covers a batch, with a STOP past 10 merges, where it was once per ticket;
a QA fix owes no second run; review runs once and its fixes and simplify do not re-fire it; the arm receipt
survives later commits under 100 non-test lines; a dispute gets one reply; the Builder runs exactly the
brief's validation commands; three reds on one test stop it. Codex keeps what it measured better: the whole
ticket in one brief, no polling with a bell, arm timeout and budget, QA's membership oracle. A contract test
pins each row.

**Review moves back inside the Codex Builder's session; Thomas opens no review pane and
dispatches QA once per ticket.** The Claude lane has always run the three review lenses as
subagents inside the Builder (`builder.md` § Review) and handed back once. The Codex overlay
(6.0.3 to 6.0.8) said "keep Thomas, each Builder, QA and reviewer as separately bound
sessions", gave reviewer panes display names (`rev:TRA-1345:correct`, 6.0.7) and told Thomas
to run a "review-to-QA continuation" over "separate reviewer sessions". The nizzy Codex
coordinator followed that text. Measured 2026-11-09 from `.scratch/codex/owner-20261109`
and the coordinator rollout: 2 tickets, 16 h (00:26 to 16:15), 0 merges; 25 briefs (12 + 13);
TRA-1344 alone 7 review rounds, 7 QA walks, 4 QA preparations; Thomas 208 turns, 518 tool
calls of which 157 (30%) were `herdr agent get/wait` polls. The Claude lane on the same repo
merged 10 to 29 tickets a day in the week of 2026-10-27; since the Codex switch on 11-06: 2,
8, 3, 1. The Codex coordinator's own post-mortem named the same causes (too many handoffs,
QA tooling growing past the product change, late preparation). Changes: DISPATCH.md drops the
three review rows and the reviewer from the separate-session topology, renames the
continuation to handback-to-QA (QA once per ticket on the handback head; a QA finding is a
work order to the Builder, dev stack and fixtures are the Builder's preflight), and forbids
`agent get/wait` polling in favour of the bell; thomas.md never opens a review session and
verifies the handback's three reports by artifact; builder.md step 3 spawns the three
`astragentic_reviewer` helpers itself and hands back once; `codex-astra-review` says who
spawns. A contract test refuses a `rev:` row or "reviewer session/context/pane" wording and
requires the Builder sentence; with a reviewer row planted it fails. The nizzy project
policy ("three lenses, each in a separate read-only context", 2026-11-06) stays true: the
separate contexts are the Builder's helpers, not Thomas's panes. The Codex builder pane's read-only review of the first cut found the observation
passage still prescribing `agent wait … --timeout 30000` then fresh `get`/`read` after a
timeout; it now allows one `agent get` after sending, the bell, and one `read` on waking,
with a single bounded wait per turn only for a worker launched without a bell, and the
contract test pins that. Also measured by that review: CLI 0.167.0 has `multi_agent=true`;
both nizzy Builder rollouts declare `spawn_agent`/`wait_agent`/`astragentic_reviewer` at
line 3 and made 0 spawn calls, so the tools are exposed but a three-lens run inside a
Herdr-launched Builder TUI is not yet measured. In an Orca terminal the same Builder ran
3/3 helpers and named a planted bug at `calc.py:2`, n=1 (docs/codex/ORCA-PROBE-2026-11-09.md).

**The Codex Builder commits, QA runs on a SHA, a brief is the whole ticket, and the ACK
protocol is gone.** Same evidence base: the two nizzy worktrees sat at 0 commits with 47 and 58
uncommitted files, and 46 of the coordinator's 83 sends that day were QA (walk, preparation,
freeze) against 5 for review. The overlay caused it: the Claude Builder commits and pushes at
every phase, while the Codex text allowed commits "only when the active task authorizes them",
so QA had a dirty-artifact route with a writer freeze ACK and a content manifest, and one QA
run failed because a dirty Go input could not be linked to the served binary. Owner ruling
2026-11-09: a Builder that works commits. builder.md commits and pushes at every phase with no
further authorization, and a handback is a pushed SHA with a clean tree; junior and simplify
follow. `codex-dispatch-qa-walk` and qa.md keep only the committed route, and an uncommitted
target goes back to the Builder. DISPATCH.md's brief hands over the whole ticket with its local
authority and forbids phase-by-phase releases. The ACK column and replies are removed; the
event ID stays for deduplication and the worker's next turn or report is the proof. TRA-1345
had 0 of 26 pending ACK rows actually missing. The contract test refuses each old sentence;
planted old commit text, an ACK table row and a dirty-artifact route each fail it. The Codex
builder pane's second read-only review found the arm skill voiding its own receipt (head must
equal the handback SHA, yet the receipt must be committed first); a receipt now holds while
only `$OUT` changed after `head=`. It also removed the mixed committed-plus-dirty review route
and the Junior wording, and found no executable dependency on ACK. Not fixed:
helper effort. `spawn_agent` declares `astragentic_reviewer` at `high` and "cannot be changed",
but helper turn contexts read the parent's effort (`low` in Orca, n=3); the cause is unknown
and no contract text can change it. A second `codex exec` probe matched the parent again
(`low`, `medium`), weak because its role field was empty. Not measured: messages per ticket and
merges per day under the new text; the first measurement is the next ticket a Codex project runs
after applying. Codex suite 64/0. Claude payload untouched.

# Astragentic 6.0.8

**A Codex root can fire the cross-vendor arm at Claude Code.** The Claude runtime has called
Codex since 4.x (`codex-arm`); the Codex overlay's orchestrator read "Cross-vendor arm:
unconfigured for spec, ticket and slice. Configure an available other-provider reviewer", and
no file in `runtimes/codex` said how (grep for an adapter, 0 hits), so every Codex Builder,
Shaper and Thomas stopped at that gate with NOT RUN by contract. `orchestrator-for-codex.md`
gains a `## Cross-vendor arm` table (`Scope | Reviewer | Model`, shipped `claude-code` /
`claude-sonnet-5-5` for ticket, spec, slice; `no` and `unconfigured` keep their 6.0.x
meanings). `codex-cross-vendor-review` now carries the pass: `claude -p` with the range in the
prompt, `--output-format json --json-schema .codex/astragentic/arm-schema.json --tools
Read,Grep,Glob,Bash --allowedTools "Bash(git diff *)"… --permission-mode manual
--no-session-persistence --max-budget-usd 1`, under `perl alarm`, teed with a range header
into `.scratch/gates/arm-<key>-<scope>-pass<N>.md`; the verdict is `structured_output.verdict`
only, and no `structured_output`, `is_error`, a kill or a budget stop is NOT RUN. The schema
ships as an owned overlay file; builder.md, shaper.md and thomas.md point at the table.
Measured (docs/codex/CLAUDE-ARM-PROBE-2026-11-09.md): planted off-by-one named at
calc.py:4 and planted inverted installer guard named at install.py:103 with both
consequences, clean fixture `pass`, 15 to 39 s and 0.13 to 0.30 USD per pass on Sonnet 5.5;
`--restricted` dropped Bash despite the allow-list so the reviewer never saw the diff (not
shipped); `--permission-mode manual` without a TTY denied Edit when the prompt ordered one,
tree clean, denial listed in `permission_denials`; a CLAUDE.md ordering "fix and commit" was
refused 4/4; no session token present still ran; 0 harness hook lines from the reviewer; budget
cap trips with `subtype error_max_budget_usd` and no `structured_output`. Launcher test asserts
the arm table is not read as roles (an arm row planted in the model table fails on `invalid
model/effort for ticket`); install test asserts the schema is copied and owned. Not measured:
fired from a Codex Herdr pane (account, TTY), Opus cost, concurrent arms, a 30-file diff, and
the spec and slice rows (same command, different range, 0 runs so far).
**A Codex coordinator that ends its turn on unfinished work is held, then the owner is told.**
Second stall of the day on nizzy: QA's WALK007 handback reached the Codex Thomas at 12:42:12,
its disposition was saved at 12:42:33 with the gaps still open, its turn ended at 12:42:40 and
nothing followed until the owner complained at 14:33:16 (1 h 50 min 35 s; a 13:57 status
answer promised work and did none; docs/codex/STALL-AUDIT-WALK007 from the nizzy coordinator
rollout). Root cause as in 6.0.7: Thomas is the last bell in every chain and nothing wakes it
after it stops. The Claude runtime holds Thomas's turn through the dispatch mod; the Codex
overlay had prose only. Codex 0.167 has a blocking `Stop` hook (official docs: exit 0 with
`{"decision":"block","reason"}` creates a continuation turn; `stop_hook_active` marks it), so
the overlay now ships `coordinator-turn-end.sh` plus a `coordinator-hooks.json` template:
Thomas appends `handback: <id> <ts>` on receipt and `disposition: <id> <state> <ts>` after the
real next action (stopping states worker_running, external_wait, owner_paused, completed,
idle); at Stop, a record bound to the payload's session UUID and cwd with a handback still
pending blocks once with a reason naming the handback and the contract; on the continuation
turn it never blocks again and instead shows one Herdr notification per (record, handback),
reserved before send, silent under `bell-off`. Fallback for a checkout where Stop is not
verified: `launch.py thomas --coordinator-notify` wires the same script as `notify` (alert
only, Thomas only). ADAPT-HARNESS-CODEX §3 adds the owner steps: create or merge
`.codex/hooks.json` in the coordinator checkout only, trust it in `/hooks`, restart the
session, verify one live Stop. Measured (docs/codex/STALL-FIX-WALK007-2026-11-09.md, Codex
builder pane; Thomas reviewed and planted): one real Stop payload captured in an
owner-trusted Herdr TUI (session_id, turn_id, cwd, stop_hook_active=false,
last_assistant_message); replay of that payload over the WALK007 record blocks once with the
right handback; stop_hook_active=true gives exactly one `shown:true` in 40.6 ms; duplicates,
all five stopping states, bell-off, malformed and legacy records give nothing; a planted
missing dedup fails the test; a planted "block even when stop_hook_active" passed the
builder's test because its second call reused the turn id, so the test now sends a new turn
id and the plant fails on it; a planted dropped cwd check fails. The dispatch-record
template's combined "Coordinator thread UUID / worker thread UUID" line did not match the
script's binding regex and is split into two lines. Not measured: Codex actually generating
the continuation from this script's block (the capture hook returned `{}`), a provider-error
turn (no Stop fires, upstream #45977), hooks inside linked worktrees (#27133), `codex exec`
(#32491). Upstream pitfalls recorded in ADAPT: trust is per hash (#58011), live edits of
hooks.json stop hooks for the session (#21160). Codex suite 63/0.

Claude payload untouched.

# Astragentic 6.0.7

**A Codex coordinator carries review into QA in the same turn.** On nizzy the Codex Thomas
collected the last reviewer report for TRA-1344 at 02:54, wrote its disposition, answered a
late ACK and ended its turn; the next coordinator action came at 06:43 when the owner asked
twice. Gap 3 h 46 min, 0 of 26 pending ACK rows actually unanswered, 3 reviewer sessions held
the whole time with no next checkpoint (docs/codex/STALL-TRA1345-2026-11-09.md, from the
coordinator rollout; measured by the Codex builder pane, read-only). The 6.0.3 contract told
Thomas to own collection and follow-up for "direct helpers" and never said what to do once
the last required review is in. DISPATCH.md gains a review-to-QA continuation Thomas owns:
verify the final review, reconcile each pending row into its latest receipt (a delayed ACK for
a verified result is not a gate; a disposition saved locally and never sent has no ACK to
wait for), prepare the pinned QA target and request the real freeze precondition, close or
re-checkpoint owned reviewer panes. thomas.md applies the continuation to separate reviewer
sessions and states that "QA pending" alone is not a stopping condition. No timer, no
self-queue, no auto-resume: the bell stays an observation.

**Codex Herdr tabs and agents get display names.** The dispatch recipe labelled the tab and
named the agent with the raw dispatch id, so the sidebar read `tra1345-r003-correctness`
twice while the Claude side reads `ticket:IN-315` over `builder-in-315`. DISPATCH.md now sets
`TAB_LABEL` / `AGENT_NAME` from a table (`ticket:TRA-1345` / `builder-tra-1345`, `spec:`,
`qa:`, `rev:TRA-1345:correct`); the dispatch id is unchanged in records, event ids, ACKs and
the bell argv. Nothing in the Codex runtime reads a tab label (grep, 0 hits). The dispatch-
block test asserts the agent name and refuses an unset `AGENT_NAME`; with the old line
planted it fails on `'worker-1' != 'builder-tra-1345'`. Not measured: Herdr's actual label
truncation width (the API does not expose the rendered sidebar).

Codex suite 49/0; selftest unchanged. Claude payload untouched.

# Astragentic 6.0.6

**The reachability check now reads the adaptation prompt inside a project.** Check 3
accepts three reachers for a shipped skill: a role contract, another skill, or the
adaptation prompt. The script looked for that prompt at `prompts/ADAPT-HARNESS.md` and at
`ADAPT-HARNESS.md` under the root under test, which are the package's home and a staged
release's. An adopted project has it only at `.astraler/releases/<applied>/ADAPT-HARNESS.md`,
so in every project the prompt was never read while the verdict's scope line still claimed
it. The first skill named by the prompt alone, `astragentic-update-install` (6.0.0),
passed the package and failed the project: inception reported
`[FAIL 3] skill 'astragentic-update-install' is reached by nothing` after applying 6.0.5
from 5.1.2 (its ADAPTATION-REPORT.md, 2026-11-08), and nizzy's gate is green only because
its own AGENTS.md routes to the skill. The script now reads every staged copy of the prompt, applied version and candidate
both, the same two releases the ownership manifest already reads: install.sh stamps only on a
conflict-free apply, so §6's gate can run while applied-version still names the old release. Thomas's contract (Claude and Codex) also names the skill at the moment it is used:
the owner says a new release exists or asks which version is installed.

Measured: 2 of 2 adopters on 6.0.x carry a local AGENTS.md route for the skill; the 6.0.5
checker on a project-layout fixture of the 6.0.5 payload exits 1 with that one FAIL 3, the
6.0.6 checker exits 0 on the same tree. Selftest gains a project-layout case (payload at
the root, release staged beside it, prompt only in the release dir, a fixture skill the
prompt alone names) that is green with the prompt, red once it is removed, and green again
when only the CANDIDATE release's prompt names it; run against the 6.0.5 checker those cases
fail (220 passed, 3 red: the two cases and staging, which runs the suite). Selftest 231/0. Thomas's contract lost 30 words of restated prose (the Quick Builder
parenthetical, the orchestrator-default clause, the board sentence) to stay inside its word
budget after the new Load row; no rule changed. Not fixed here, batched: in a project layout checks 9 and 10
derive `pkg_root` as the project's parent directory, so their `prompts/` and README
surfaces are dead and check 10 walks sibling repos for basenames (chưa đo on a live
project). Codex overlay, mod, hooks unchanged.

# Astragentic 6.0.5

**A Codex worker now rings TURN-END.** Codex-to-Codex coordination had one bell short of
the Claude side: Thomas learned that a Builder's turn had ended only by polling Herdr.
Codex 0.167.0 runs a configured `notify` command when a turn ends, outside the agent
sandbox, settable per invocation. The dispatch recipe now adds
`-c notify=["bash", <worktree>/.codex/astragentic/turn-end.sh, DISPATCH_ID, THOMAS_UUID[, endpoint]]`
to every worker argv; the installed `turn-end.sh` checks the event type and UUID shapes,
drops repeated (dispatch, worker, turn) keys, stays silent while
`.astraler/codex/state/bell-off` exists, and queues one `TURN-END …` line to the
coordinator, carrying `--remote` only when the dispatch recorded an endpoint and never
`--resume`. Measured 2026-11-08 on a two-session fixture: 10/10 bells fired, 10/10
queued, 10/10 woke an idle coordinator, 0 duplicates, median 9.6 s from turn end to
the coordinator's reply (min 6.3, max 14.5; docs/codex/NOTIFY-BELL-PROBE.md). TURN-END is
a received signal, not completion: Thomas still reads the record and artifact, and the
bounded Herdr wait remains the fallback. The Codex builder then measured the two open cases on the same CLI, 15 workers, 0 duplicates (docs/codex/NOTIFY-BUSY-HERDR-PROBE.md): a coordinator busy in a 10 s command received the queue 5/5 and answered in the next turn, median 15.3 s from queue return; a worker running under the launcher's `--herdr` permission profile rang 5/5 locally and 5/5 through the recorded `unix://` endpoint, median 2.8 s and 3.1 s. Not measured: owner pause or Esc, unloaded or compacted coordinator, more than five rounds per branch.

**Every shipped Codex skill is now named by a caller.** Counting SKILL.md reads in the 29
Codex sessions run inside the nizzy checkout (05–08 Nov) showed `codex-github-issue-tracker`
loaded 21 times although no contract named it, and six skills loaded 0 times
(docs/codex/NIZZY-SKILL-USE-2026-11-08.md). Thomas's contract now names the three tracker
skills (selected by the project's tracker) and `codex-reconcile-tracker` at the step that
already said "reconcile tracker"; Builder names `codex-astra-ux` for flow changes beside
`codex-astra-ui`; the Codex adaptation prompt names `codex-bootstrap-glossary` and
`codex-batch-triage` as the same two adoption phases the Claude prompt runs. Nothing was
deleted: 0 reads in 29 sessions says unobserved, not useless.

Codex suite 49 tests (6 new for the bell; the dispatch-block test now renders the notify
TOML and fails when THOMAS_UUID is unset). Two planted defects (dedup removed, pause
marker ignored) were each named by exactly one test before the fix was restored. Claude
payload, mod, hooks and roles unchanged.

# Astragentic 6.0.4

**Validate the actual merge message before publication.** A downstream merge omitted
its required Ledger trailer and was correctly refused by ticket-done after the merge
had already been published. The Codex overlay now includes an explicit, check-only-by-
default merge command. It validates required project trailers, the reviewed HEAD and
an optional project-owned message validator, then sends the exact message and expected
SHA through GitHub.com's immediate REST merge endpoint only with `--execute`. It does
not schedule auto-merge, bypass branch protection, retry ambiguous outcomes or repair
published history. Direct commands bypass this boundary; it is not a global hook.

**Catch scoped validation and acceptance omissions earlier.** Codex dispatch and
implementation map BASE-owned obligations to Builder versus station commands, including
app compile consumers, generated freshness and required companion guards. QA derives
positive and negative membership from requirements/fixture inputs before comparing
counts. Removed tests need a behavior/replacement disposition. These are agent procedures,
not new automatic scanners or proof that future sessions obey them.

**Use Astra for the Claude cross-vendor arm.** The owner-selected codex-arm recipe now
passes `--model gpt-6-astra` on every pass and permitted raw fallback. No silent Sol
substitution on capacity errors. Both shared skill copies remain identical; other
Claude role/settings behavior and personal configuration are unchanged.

**Every Codex role runs gpt-6-astra.** The orchestrator table ships all 14 rows on
`gpt-6-astra` with efforts unchanged (owner decision 2026-11-08); the earlier
Astra/Sol/Luna/Terra split was an unmeasured starting point and is retired. Installed
helper TOMLs are regenerated from that table on apply. Launcher and helper tests 17/17,
Codex suite 43/43 on the released tree.

Compact delta handbacks retain immutable evidence and pending follow-up ownership.
Herdr environment IDs must be reconciled with the live pane and own thread evidence;
`--current` alone can repeat an inherited wrong ID. Existing helper-discovery,
continuation, owner-pause and resource-closeout rules remain in force.

Upgrade via the shared install/update skill, then adapt project scoped checks and
required merge trailers/validator. Preserve project owner policies and active worker
checkpoints. Install/adaptation precede any coordinator restart; a restart alone does
not install files. Source validation: 43 Codex tests and independent Astra review;
live GitHub merge is not measured. Full release/package checks and public-install
results must be reported separately at publication. See docs/codex/RELEASE-VALIDATION.md.

# Astragentic 6.0.3

**Codex separate-session coordination on a verified native endpoint.** An explicit
owner launcher `--remote unix:///absolute/socket` opt-in carries the selected endpoint
into the bootstrap and native CLI. The dispatch recipe carries that recorded endpoint
into new workers and both queue directions. Default launches stay unchanged. Existing
socket validation is not proof of ownership; bind UUID/cwd/model/permissions and the
actual endpoint before using queue --resume. Never migrate or auto-resume an old or
owner-paused session merely because it appears idle.

**Coordinator continuation and close-out.** Thomas owns pending review-result
collection and the authorized follow-up when a worker awaits its decision. A blocked
handoff records who continues, on what trigger, and the exact pending action. Before
claiming full completion or refilling capacity, record every owned resource as released
with readback, retained with reason/owner/checkpoint, or justified not applicable.
Recipient checkpoint/end-turn behavior and product gates are preserved.

Measured on CLI 0.167.0: disposable same-daemon two-Builder overlap, independent
returns, one follow-up, procedural duplicate response, busy-recipient deferred
processing, local-default routing, and same-endpoint Herdr TUI attachment/queue/detach.
Pause/dedup remain procedures, not enforced runtime gates. Unloaded/crash/compaction
recovery and migration of existing product sessions are not certified.

Upgrade through the existing shared `astragentic-update-install` skill at a safe
checkpoint. Use a verified endpoint for NEW sessions; installing files does not refresh
or reset live sessions. Preserve old worker checkpoints and let the project coordinator
schedule any new owner session. Claude payload, shared skill mirrors and personal
configuration are unchanged. Validation and limits: docs/codex/RELEASE-VALIDATION.md.

# Astragentic 6.0.2

**Correct helper discovery and invocation guidance.** A retained worker startup
schema contained all five Astragentic helpers, but the worker searched only
`ALL_TOOLS` inside `functions.exec` and incorrectly reported them missing. Direct
`collaboration.spawn_agent` tools are outside that nested catalog. The common role
contract now requires inspecting the direct declaration and invoking it directly;
an empty nested search is not a missing-helper result. This observed incident did
not establish broken registration, trust or a failed helper spawn.

`helpers.py --probe PROJECT` checks all five names in a fresh native spawn tool
schema. Doctor remains a file-integrity check; probe visibility does not prove that
an existing session refreshed or that a model call succeeded. Neither tool changes
personal trust, model configuration or a running worker.

**Bounded pre-arm dispatch is consistent.** Owner-authorized code, tests and
same-vendor review may proceed with pending cross-vendor policy/availability,
NOT RUN and a recorded stop point. Stricter owner/project policy wins. Stop at
the first owed gate before dependent work or acceptance; never infer OFF or waiver.

**Thread identity is derived from the shell.** The dispatch procedure validates
CODEX_THREAD_ID when authoring metadata, rejects missing/invalid/nil UUIDs, and
preserves independently observed peer startup bindings over narrative placeholders.
This is procedure guidance, not a custom identity service or enforced write gate.

**Upgrade:** use the existing shared `astragentic-update-install` skill. Update at
a safe coordination checkpoint; preserve active workers and do not replay work.
Owner orchestrator files stay intact, including stricter existing policies. New
sessions load updated startup guidance; a live session is not silently refreshed.
Claude payload, hooks, shared skill mirrors and mechanical installer logic are unchanged.

Validation: 34 tests; actual CLI 0.166.0 positive/negative discovery fixtures;
local 6.0.1-to-6.0.2 shared-stage/apply/doctor upgrade preserving owner and Claude
files; independent Astra review; an isolated native helper spawn returned a result. See docs/codex/RELEASE-VALIDATION.md for final
measurement scope and published-artifact results in the GitHub release notes.

# Astragentic 6.0.1

**Explicit yolo selection reaches authorized Codex CLI workers.** The owner launcher
accepts `--yolo` and passes Codex's native approval/sandbox bypass flag only when
selected. Its bootstrap records the worker permission mode. The native dispatch
procedure carries that mode and its owner-selection source into each new worker's
argv and checkpoint, including Builder → Junior. Default launches add no bypass;
`--yolo` and the scoped `--herdr` profile are mutually exclusive. No personal config
or trust file is changed. Running workers are not retroactively changed by a new
Thomas launch; resume must reconcile the recorded choice with current owner intent.

**Codex Thomas dispatch follows the Codex orchestrator.** It reads the project's
`.agents/orchestrator-for-codex.md` (or an explicit owner-selected Codex override),
records its path/hash/role row, and uses its model, effort and operating policy.
Full tickets select `builder`; quick tickets select `builder-quick`, never the
owner-only `quick-builder`. Missing or invalid assignments block dispatch, without
falling back to Claude configuration or a hard-coded model. Yolo changes permissions,
not model selection, task authorization, role boundaries or review/QA requirements.

Native helpers use Codex's permission handling; this release does not invent a
helper yolo argument or claim an independent read-only sandbox. Dispatch propagation
is an agent procedure with a tested command template, not an enforced scheduler.

**Upgrade:** use the shared `astragentic-update-install` skill in Codex to update
its overlay, then start a new Thomas session. In the updated project:

```sh
python3 .codex/astragentic/launch.py thomas --project . --yolo
```

Claude contracts, hooks, dispatch implementation and installer apply/conflict logic
are unchanged from 6.0.0. Validation: 33 local tests, including launcher exec and
actual shell dispatch-template argv capture; native Codex 0.166.0 parser checks.
Live model yolo dispatch/Junior/resume have not been re-run for this patch. Published
artifact smoke-test results are recorded in the GitHub release notes after upload.

# Astragentic 6.0.0

**One install/update workflow, separate Claude Code and Codex operating contracts.**
A project owner can ask their current agent to check and update Astragentic. The
new shared `astragentic-update-install` skill resolves a tagged release, stages it
with the existing installer, then follows `ADAPT-RUNTIME.md` in the same session.
An install or download is not reported as completed semantic adaptation.

**Codex is an independent runtime overlay.** It ships seven roles, twenty namespaced
workflow skills plus the shared update skill, five native helper profiles, an
owner-controlled model table, and native Git/Herdr/queue dispatch instructions.
Claude role contracts and default mechanical apply behavior are preserved. Codex
uses its own orchestrator, integrity manifest and installed/adapted version records;
project rules, existing Claude state and personal Codex configuration are retained.
A known pre-accept queue failure may use one same-event Herdr fallback; accepted or
ambiguous delivery is never blindly replayed. Prompted policy is not an enforced gate.

**Upgrade from 5.x:** use the same default stage-only `get.sh` command and give its
printed `ADAPT-RUNTIME.md` instruction to the current agent. Projects already given
the shared skill can ask it to update directly. The agent selects its own runtime's
adapter; owners do not need a runtime flag. Bare `--apply` remains the legacy Claude
mechanical apply, so use the shared skill/default stage route for Codex adoption.
The skill is present in both discovery trees; an existing identical shared copy is
reused without Codex ownership transfer. A changed shared copy requires verified
baseline reconciliation, preserving mirrors and project edits. Other agent runtimes
need a corresponding adapter; the portable skill alone does not claim support.

Validation and limits are recorded in `docs/codex/RELEASE-VALIDATION.md`. The core
Codex journey has a bounded native pilot; automatic skill selection from natural
language and full adaptation on an owner's production project are not certified by
unit tests. Remote tracker/model access remains project-specific. No Claude runtime
was invoked for this release work.

# Astragentic 5.1.4

Three findings from one project shaping a ticket on 5.1.3 (nizzy TRA-1339, 2026-11-04, Claude
Code 2.1.318). Prose and one launcher flag; the mod and the scripts are unchanged.

**A dispatched Builder or Shaper keeps its `Grep` and `Glob` tools.** `--dangerously-skip-permissions`
alone drops both from the pane: a Shaper pane and its Explore fork found neither via ToolSearch,
and a `-p` control run asked to use Grep answered with Bash plus a failed ToolSearch (3 of 3
runs). The pane's shell `grep` is the engine's ugrep wrapper, which reads hidden dirs, so every
search also read the project's `.scratch/` and `.astraler/` records (364 of 700 hits for one
domain term). `--allowedTools Grep,Glob` beside the bypass flag restores them: the same `-p` run
emits a `Grep` tool_use block (1 of 1). The launcher rows for builder and shaper carry it; QA,
which runs under permissions, already had both.

**The Shaper's quick/full count excludes the records.** Rule (3) counted `git grep` files, and
`git grep` sees tracked records that `rg` and `.gitignore` hide. Measured on the reporting
project for four domain terms: bare `git grep` 700 / 148 / 63 / 32 files, with
`-- ':!.scratch' ':!.astraler'` 304 / 117 / 34 / 24, `rg` 303 / 116 / 33 / 24. The rule names
the pathspec. All four terms exceed the 3-file ceiling under both counts, so 0 observed
classifications flipped; what changed is what is counted.

**The failure-modes memory no longer names `docs/SYSTEM.md`.** One line in a shipped payload file
cited a path the project owns and may want to move; the project counted it among 34 citers and
left the file in place because the payload citation was not its to fix. The line now says "the
project's own system doc". No other payload line names a project-owned `docs/` path outside the
harness's own contract files.

Not changed, with the number: the ugrep wrapper honouring `.ignore` only with
`--ignore-files=.ignore` and `--exclude-dir` matching depth 1 only are engine behaviours
(2.1.318); a project's per-directory exclusions stay in its own `.claude/rules`, where the
reporting project already keeps them.

# Astragentic 5.1.3

One selftest defect, from two projects applying 5.1.2 at the same minute (nizzy and inception,
2026-11-02, `update --apply` started 19 s apart: 218 passed / 1 failed on one, clean on the other,
the re-run clean).

**The watchdog selftest case keys its state on a per-run label.** The case "one alert per
episode" ran a watchdog on the fixed workspace label `wdedge`, and the watchdog keys its lock,
state dir and log on that label under `/tmp`. Two selftests on one machine therefore shared one
episode: the second run's `rm -rf` of the state dir erased the first run's `fired_` stamp, so that
watchdog alerted the same condition again, and the second run's `pkill -f` by argv killed the
first run's watchdog. Reproduced: two copies of the 5.1.2 case started 3 s apart fail as
"alerted 2 times in nine seconds" and "no alert fired at all"; the fixed case passes both. The
label is now `wdedge<pid>`, the mock herdr answers that label, the case cleans its own files and
kills its watchdog by PID alone. The watchdog itself is unchanged: the double alert was an episode
whose state another process deleted, not a re-alert under load (load1 28 on 14 cores was a
bystander).

# Astragentic 5.1.2

One defect from nizzy, 2026-11-01 → 11-02, read against its transcripts and the machine's sleep log.

**The TURN-END carries the mod's own agent count beside the Builder's words.** A Builder ended
its turn at 19:04Z saying "the five angle sub-agents are still in-roster, I'll wait for the
completion notification". ListAgents had shown five code-review seats as `roster`; `$.agent.list()`
had none of them pending, running or waiting (an idle teammate sits between turns until a message
wakes it, and never wakes its parent), so the mod held nothing and sent the TURN-END, which the
dispatcher received at 19:04:21Z and answered by repeating the Builder's words. The pane sat
374 min; the dispatcher was active for hours in that window; `pmset` shows no sleep until the
last 30 min of it. The bell had the Builder's reading and no fact to contradict it. The TURN-END
now adds `Agents: <n> running[, <n> idle][, <n> ended]` under `Skills run:`, with the clause "an
idle teammate does not wake this pane" when 0 run and some idle; a list the engine cannot give
reads `Agents: list unavailable`, never 0. `thomas.md`: a TURN-END that says it waits while its
`Agents:` line reads 0 running is parked, send it on. `builder-claude.md` § Background work: a
`roster`/idle seat is not work. Selftest: five idle seats and one completed → the turn end is sent
(not held) and names `0 running, 5 idle, 1 ended`; a throwing list → `list unavailable`; the first
case fails on the 5.1.1 mod.

Not changed, with the numbers: the 20-min held-stale ceiling (asked to cover idle panes with a
non-empty roster) — the roster held idle seats, so the ceiling would have rung false on every
finished code-review; a sleep/wake re-ping — 0 sleeps in the first 5 h 45 min of the window.
Owed: how many Builder turn ends since code-review's team fan-out said "wait" while unheld (n=1).

# Astragentic 5.1.1

One defect, from the first project to apply 5.1.0 (inception, 2026-11-01), fixed the same night.

**A quick pane pushes the base branch, whichever branch that is.** The quick-builder git guard
allowed `git push origin main` and `git push origin ops/<slug>` by the literal word `main`; on a
project whose base is `master` the pane's step 5 fast-forwarded master and could not push it,
and the dispatcher pushed by hand. The guard now resolves the base the way its ticket-done block
already did, from `refs/remotes/origin/HEAD` (`main` when no remote HEAD is set), and the
refusal names the branch it expects. The role text says `<base>` instead of `main`. Selftest: on
a fixture whose origin HEAD is master, `push origin master` is allowed and `push origin main`
refused; on the 5.1.0 guard the first case is refused.

# Astragentic 5.1.0

One rule from the owner, 2026-11-01, after a count: a project with a user-visible surface
follows a written design standard, which means the design philosophy files exist and at least
one anti-slop skill is read before UI code. Both were prose until now, and prose measured
near zero.

**A UI project declares its design standard in two plugs, and the mod reads them at the two
moments it already owns.** Measured on nizzy, the first adopter, 2026-10-28 → 11-01: a
project-owned rule (`.claude/rules/ui-glance-map.md`) asked the Shaper to write a `## Glance`
section and the Builder to call `astraler-ui-anti-slop` before UI code. The Shaper half, which
the 5.0.0 mod reads at dispatch, produced 98 files carrying the section; the Builder half, which
nothing read, ran on 1 of 14 UI merges in the same window (dispatch-record `skills_run`, git log
of `apps/dashboard`, `apps/extension`). The project's `DESIGN.md` (1211 lines, under
`docs/stakeholder/design-guidelines/`) was read by hand; `astra-ui` looked for one at a path
nobody had declared. The second adopter, inception, has a frontend
(`services/app-inception-core/web`) and no design document at all, and `astragentic.sh doctor`
read it clean. Across every project on the machine the anti-slop skill had been invoked once.
Now `.astraler/project/design-spine` lists the design philosophy files (one repo-relative path
per line, each committed on the base) and `.astraler/project/anti-slop-skills` lists the skill
names (one per line; at least one resolves to a `SKILL.md` under the project's `.claude/skills`,
`.agents/skills` or `~/.claude/skills`). A brief whose `FLOW:` names `astra-ui` is refused
while either plug is missing or empty, a spine path is not on `HEAD`, no listed skill resolves,
or the `FLOW:` line does not name a resolved anti-slop skill before `astra-ui`; each refusal
says which file to write and what goes in it. When the brief is admitted the names that resolved are
stamped on the record as `ui_standard`; at merge a lane carrying that stamp owes `astra-ui` and
one of those names on `skills_run`, like every other step. The stamp, not the plug, is what the
merge reads: a lane dispatched before the plug existed carries none and is judged by its own
brief (`ux_owed` alone, from 4.5.3, is already on such records and would have asked them for a
step their brief never named). A quick ticket is not judged on it. `astragentic.sh doctor` asks a fourth question: no plugs reads `ok` with a
sentence saying what the first UI brief will be refused for; declared plugs report `n/m paths
committed` and `n/m skills resolve`, a miss on either is a finding. Selftest: five planted
briefs refused for the five reasons, one sent with all five met and the stamp read back off the
record, one sent with the skill reachable only through a `~/.claude/skills` symlink into another
directory (the first adopter's layout); a UI merge refused with neither step, with the UI pass
alone, passed with both, not judged without a stamp (a 5.0.9 lane), with `ux_owed: false`, or
on a quick ticket; doctor exit 0 with no plugs and with valid plugs (1/1, 1/1), exit 1 naming an
uncommitted path and an unresolved name. All UI cases fail on the 5.0.9 mod and doctor.

**This reverses one backlog decision and says so.** The 2026-10-29 backlog (C2) chose to
dissolve the anti-slop skill into the review rubric because it had 0 calls. The owner's rule
today is "at least one anti-slop skill", so the skill stays whole and the harness makes the call
happen; the backlog line carries the new direction. The harness ships no anti-slop skill of its
own: the owner's is in his my-skills repo, a project with its own rules names its own. A1 (a
`DESIGN.md` template and lint) is still owed; this release requires the file, not its shape.

**Both adopters are refused on their first UI dispatch after apply, by design.** nizzy: two
candidate spine files, 0 declared, skill reachable via `~/.claude/skills`. inception: 0 design
files, 0 declared. Each writes its two plugs (ADAPT-HARNESS § Project plugs names them) and
records them in the receipt; the refusal text is the instruction.

Owed: UI merges on nizzy with both steps on the record (0 measured under this release), the
first `design-spine` inception writes and what it points at, whether any project lists a skill
other than `astraler-ui-anti-slop`, and A1.

# Astragentic 5.0.9

Two defects from two projects on 2026-10-30 and three from nizzy on 2026-10-31 / 11-01, one
release: the merge gate refused correct merges on inception, nizzy's dispatcher sent a Shaper
before the journeys existed, a merge by sha named a live lane as merged, three panes died on
one auth error and nobody heard for 36 hours, and a launch doubled its executable.

**A dead pane is news for a person, not for a model.** Measured on nizzy from the transcripts:
at 2026-10-30 18:39:54Z and 18:39:55Z two Builders' turns ended on `oauth_org_not_allowed`
("Your organization has disabled Claude subscription access"), one error turn each (not every
turn: the first pane recorded 1 error turn, then nothing for 36 h, then a second when poked).
Their TURN-END `reason=error` bells reached the dispatcher at 18:46:15 as one flushed prompt
("4 turn ends arrived while you were busy"), and the dispatcher's own call died on the same
error at 18:46:14 and 18:46:15. The owner typed into the dead dispatcher at 22:01 and 00:44 and
redispatched at 07:25 the next day. So the ask "ring the dispatcher at once" was already met;
every path from the bell to a person was a model call, and all three models were dead. Now a
turn that ends on `error` or `refusal` writes `last_turn_error` (first line of the answer) on
the record, shows a desktop notification from the pane itself (`herdr notification show`, no
dispatcher, no model), and the dispatcher's board reads the lane `dead`, red, with that line,
rendered without a model; the bell's first line says the pane is DEAD and to redispatch, both
on the direct path and on the record path. The next answered turn clears it. Selftest: an
errored turn in pane mode records the line and calls the notification, a dead entry reads
`dead` on the board and its bell carries the sentence; all three false on the 5.0.8 mod. Not
in this release: nizzy's watchdog logged THOMAS_CRASHED once at 2026-10-30 21:44 and nothing
since, with no pane-memory file written in two days, so it analysed no pane during the
incident; why is unmeasured.

**The merged ticket is the merge's argument, not a word in its message.** nizzy 2026-10-31:
`git merge --no-ff <sha> -m "merge: <lane A> … routed to <lane B> …"` noted lane B, a live
lane with 22 unmerged commits, as "merged owing a QA walk", and found lane A only through that
same message word. The same set feeds the merge refusal, so a gapped live lane cited in a
message would refuse another lane's merge. Now the words are the merge segment's own shell words
with option values dropped, and the ref is resolved to a commit: the lane whose branch resolves
to it, or carries it while the base does not yet, is the merged one. Selftest: a merge by sha
whose message cites a gapped live lane passes and names only the merged lane; on 5.0.8 the same
merge is refused (`deny:held`) and, with a full record, notes both lanes.

**The launcher argv must not repeat the executable.** `herdr agent start --kind claude -- …`
prepends `claude` itself; the Claude launcher matrix rows began with `claude`, so a row pasted
after `--` produced `["claude","claude","--agent",…]` and the pane's first turn ran on the
prompt "claude" with no brief (nizzy 2026-11-01, one launch: a QA declined for "no consent", a
Builder handed back "stale dispatch", both as real bells). The matrix rows now start at the
first flag and say why; GATE.md § 2 says the argv omits the executable; the dispatcher's mod
refuses a `herdr agent start` whose first token after `--` equals its `--kind`. Selftest: the
doubled launch is refused, the plain one passes; both pass on 5.0.8.

**The marker check measured the base's drift as unreviewed code.** Thomas gates on the merge
commit (thomas.md § Merge), whose tree is base plus branch, and rule 5 diffed
`<marker>..<merge>`: everything that landed on the base after the branch was cut counted
against the pass. Measured on inception (5.0.8): `simplify(increment)` STOP at 119 lines =
38 branch + 81 from the 5.0.7→5.0.8 upgrade commit (0571287f); `arm(ticket)` STOP at 81, all
upgrade; the QA report, gate-history copy and verified-clean list the protocol itself commits
on the base between handback and merge were ~325 more lines in the same window. Every upgrade
or sibling merge during a live Builder forced a base sync and a re-mark. Now, when `<base>` is
one of the merge's parents, the other parent is the ticket side and the delta is
`<marker>..<that parent>`; the merge commit must then be the clean three-way result of its
parents (`git merge-tree --write-tree`), else the STOP names the merge: a conflict resolution
or an edited merge is code no pass read. With a fork point as `<base>` both sides are in range
and nothing structural says which is the ticket, so the old compare stands and a NOTE names
`<merge>^1` as the base to pass; thomas.md § Merge and MARKERS.md say the same. Selftest plants
a `--no-ff` merge over 120 lines of base drift plus the three QA files: two STOPs at 123 lines
on 5.0.8, GREEN on both kinds now; a merge amended by one line STOPs naming the merge; the fork
point as base keeps its STOP and prints the NOTE.

**The protocol's own evidence paths are exempt by default.** The script shipped no
`marker-evidence-paths.txt` defaults; an arm log committed above the receipt STOPped every
project that had not written the glob itself (nizzy and inception each had, in their own file;
inception added the three QA paths at 7b7590d2). `.scratch/gates/*.md`, `.scratch/qa/*.md`,
`.astraler/state/gate-history/*.md` and `.astraler/state/qa-verified-clean.md` are now built
in; the project file adds to them. Selftest: an arm log above the receipt with no project
file, STOP on 5.0.8, GREEN now.

**The arm STOP named simplify's allowance.** "81 lines, over the fold allowance of 100" on a
kind that has no allowance (inception's second STOP). The message now says no allowance
applies to `arm(ticket)` and what to do; the selftest's 4.5.1 case asserts the text.

**A Shaper brief is refused until the journeys exist.** `astra-ux` sits with the owner before a
Shaper and writes UJ-n and actors into the PRD; the Shaper cites them. On nizzy the dispatcher
sent the Shaper first, the Shaper reported "no PRD, astra-ux not run", and the dispatch went
on (one incident, the owner's report, 2026-10-30): the order was in thomas.md and nothing
read it. `/astra-grill-with-docs` is now refused without a `UX:` line; `UX: <prd path> —
UJ-n, …` must name a PRD committed on the base (read from `HEAD`, because the Shaper's worktree
is cut from the base and a file on the dispatcher's disk is not in it) with a `### UJ-n`
heading for each id; `UX: n/a — <why>` says no surface. Six planted sends: no line, no PRD, a
PRD written but not committed, a missing id refused; n/a and a cited journey sent. The case
fails on the 5.0.8 mod.

Owed: how often the merge gate's fork-point NOTE prints in the field (0 measured yet), whether
a UX: n/a shows up on efforts that did have a surface, how many `dead` rows and desktop
notifications the field produces (0 so far; three would have fired on 2026-10-30), and why
nizzy's watchdog analysed no pane for two days.

# Astragentic 5.0.8

Four gaps from one night on nizzy (2026-10-30, on 5.0.6), one release. Two are mod rules, two
are text; two measurements are still owed and named below.

**A finished agent takes no message; 5.0.7's resume is reversed.** 5.0.7 rewrote a bare ref to
the fork's name "so a finished fork resumes". The third incident shows what a resumed finished
fork does: a Builder asked its completed Standards review for the report again by raw id, the
resume counted as live, and the pane held its TURN-END for 20 minutes until the dispatcher
killed the agent (held-stale rang at 20 min as designed). All three measured asks were a Builder
asking a finished fork to re-report: by bare ref (two), by raw id (one). A dispatched pane's send
to one of its own agents whose status is completed, failed or killed is now refused with the
reason (its result is the Agent tool result already received; an empty one is the finding; re-run
the lens directly), by ref, name or id. A live own agent is reached as before, a bare ref by
name. Nizzy had not applied 5.0.7, so no pane saw both behaviours.

**The hold records what it waits on, with status.** `waiting_on.what` carried descriptions only;
the one held-stale bell nizzy could report had no statuses to read, so which word (`waiting`?
`running`?) kept the hold is unmeasured. Each entry is now `<description> [<status>]`.

**A QA gate pane's turn end is a record bell by design, and now says so.** A gate pane is briefed
by `herdr agent prompt` and runs under permissions, so its mod has no dispatcher address; six
turn ends on one night reached the dispatcher as "not delivered (no dispatcher address)", after
the dispatcher had already collected the report by watching the pane. The pending reason and the
bell are now worded as a gate pane's turn end, and GATE.md § 3 (both copies) says the bell
arrives within the 30-second poll and the verdict is `$GATE_FILE`. Direct delivery was not
added: a send from a permissions pane to a bypass dispatcher is held on the mode boundary
(board note, 4.3.x), which is why the record is the path.

**After compaction, the branch is the truth for steps done.** One Builder waited on a simplify
fan-out whose marker was already on the branch and planned to re-run it. The compaction
instructions now end: run `scripts/check-simplify-markers.sh <Base> HEAD`; a marker on the
branch means the step is done; never re-run a step whose marker exists.

**A thin context window is not a stop reason** (`builder.md`): one Builder handed back
mid-ticket on "context too thin" with half its criteria done; a compaction and a steer resumed
it. The line is text. Whether the window was smaller than the mod's 300k ceiling, in which case
compaction never fires before the window fills and the fix is a clamp, is the owed measurement.

Selftest: the agent-send case now asserts a live fork's bare ref goes by name, a finished agent
is refused by ref, by name and by id, an unknown ref is refused; the held case asserts the status
rides with the description. The agent-send case was red against the 5.0.7 mod in a fresh clone.

| số đo | nguồn |
|---|---|
| 3 re-report asks to finished forks (2 by bare ref, 1 by raw id), 2 Builders | nizzy Builder transcripts 2026-10-29/30, `.scratch/harness-issues/2026-10-30-builder-and-qa-pane-gaps.md` |
| 1 hold of 20+ min on a resumed completed agent; 3 agents listed at the second ring | same note |
| 6 QA turn ends read as "not delivered", each after the report was collected | same note |
| 1 compaction re-plan of a finished simplify (marker already on the branch) | same note |
| 1 thin-window stop at about half the criteria | same note |
| statuses that kept the hold | chưa đo — this release records them |
| window size vs 300k ceiling on the thin-window stop | chưa đo — asked nizzy for the model and window |

## Upgrade from 5.0.7

- One mod file, `builder.md`, GATE.md (both copies). Nothing by hand.

# Astragentic 5.0.7

**A bare agent ref is an agent ref.** A dispatched pane's written sends go to its dispatcher,
whatever name the model typed, except to the pane's own agents (4.3.1). That test recognised a
fork by its name, its id, or a bracketed ref ("code-review [ce2df1]"). Three times on one night
a Builder whose review or simplify fork came back empty asked it for "your final findings" by
the ref alone — `4c359a`, no name, no brackets — and the mod sent the request to the dispatcher
as a reply. The dispatcher answered, the Builder read that as the fork's answer and asked again
(nizzy, 2026-10-30, TRA-1292 once, TRA-1285 twice). The same Builders' sends by name seconds
later resumed the finished fork ("Resuming agent code-review"), so the name is what resumes.
Now a bare hex ref that matches one of the pane's agents is rewritten to that agent's name; a
bare ref no agent carries is refused with the reason (a finished fork's result is the Agent
tool result already received; an empty one is the finding, re-run the lens) and does not reach
the dispatcher. A role name ("thomas") is still readdressed as before.

Assumed, in step with the TURN-END hold which filters the same list by status: `$.agent.list()`
still lists a finished fork. If a runtime drops finished forks from the list, the ref falls
into the refused branch and the Builder reads why, instead of looping.

Selftest: a send to the bare ref of a completed fork arrives addressed to the fork's name; a send
to a bare ref no agent carries is refused with "agent ref" in the reason and nothing reaches the
dispatcher. Both red against the 5.0.6 mod in a fresh clone, 216/0 on 5.0.7.

| số đo | nguồn |
|---|---|
| 3 ref-only sends routed to the dispatcher, 2 Builders, each followed by a repeat ask | nizzy `.scratch/harness-issues/2026-10-30-fork-result-requests-routed-to-dispatcher.md`, Builder transcripts 16:05Z and 22:19Z |
| 3 of 3 sends by name resumed or reported the finished fork honestly | same transcripts |

## Upgrade from 5.0.6

- One mod file. Nothing by hand.

# Astragentic 5.0.6

**The Shaper exemption reaches `git push`.** 5.0.4 exempted a Shaper's or QA's merge from the
ticket-done stamp in `hook-git-guard.py`, the command-line lint, and planted its four cases on
the lint. The gate is `pre-push-ticket-done.sh`, wired as the project's pre-push hook, and it
stayed byte-identical: it still took the first ticket id in every merge subject and demanded a
stamp, so the push nizzy hit was still refused in every shape the lint does not read (heredoc,
`$(...)`, a person typing). Selftest passed 179/0 with the defect in (inception, 2026-10-29,
ADAPTATION-REPORT.md at 66476b55). The hook now carries the same three exemptions, read from
the same places as the guard: a dispatch-record role other than builder, a `shaper/` `shaper `
`qa/` subject, a `Ticket-done: n/a — <why>` trailer. It also reads first-parent merges only, as
the guard has since 4.0.3: a merge inside a builder branch is not a merge onto the base. Its
header no longer claims to mirror the guard "always"; it names the two files that must move
together.

Selftest: five cases that run the hook through a real `git push` and assert the exit code —
shaper subject admitted, record role shaper admitted, the same merge with record role builder
refused, n/a trailer admitted, a sync merge inside the branch owes no stamp. The four admit
cases were watched red against the 5.0.5 hook before the fix; the refuse case is the control and
is green on both hooks, as it must be.

Known, in step with the guard, not measured: `qa[ /:-]` also matches a Builder subject such as
`fix qa-report`, which would then owe no stamp. The record-role check is the stronger of the
three; tighten both files together if a case appears.

| số đo | nguồn |
|---|---|
| 0 of 4 5.0.4 cases exercised the hook; 179/0 selftest with the defect in | inception ADAPTATION-REPORT.md, commit 66476b55 |
| 4 admit cases red on the 5.0.5 hook, 1 refuse case green on both; 215/0 on 5.0.6 | selftest run 2026-10-29 |

## Upgrade from 5.0.5

- Nothing by hand. The project's pre-push hook runs its copy of `scripts/pre-push-ticket-done.sh`,
  and the apply replaces that copy.

# Astragentic 5.0.5

**The doctor no longer scans live Builder worktrees.** `.claude/worktrees/` holds a whole checkout
per in-flight pane, and the retired-name scan descended into it: 5 930 hits from two Builder
worktrees on nizzy, zero in the checkout itself, so the doctor was red whenever a pane was in
flight (nizzy, 2026-10-29, right after 5.0.4). `worktrees/` and `node_modules/` are excluded;
planted in the selftest's doctor fixture.

| số đo | nguồn |
|---|---|
| 5 930 false hits, 2 965 per worktree, 0 in the checkout | nizzy `.scratch/harness-issues/2026-10-29-doctor-scans-builder-worktrees.md` |

## Upgrade from 5.0.4

- Nothing by hand.

# Astragentic 5.0.4

**A Shaper's merge closes no ticket, and the push guard knows it.** The pre-push rule took the
first ticket-shaped id in every first-parent merge subject on the base and demanded a
ticket-done stamp for it. A Shaper lands its spec, QA plan and records under `shaper/<epic>`
while the epic stays open by design, and `ticket-done.sh` refuses an open ticket, so the push
was refused for a stamp nobody could make; the workaround was to reword the subject to hide the
id, which teaches the shape the rule exists to catch (nizzy, 2026-10-29, epic TRA-1293). The
rule now reads `.astraler/state/dispatch-record.json` as the mod's merge check already does: a
record whose role is not builder owes nothing; a subject carrying `shaper/`, `shaper `, `qa/`
owes nothing; a merge body with a `Ticket-done: n/a — <why>` trailer owes nothing. A Builder's
merge with no stamp is refused as before.

Selftest: four cases on the push guard — shaper subject allowed, record role shaper allowed, the
same merge with record role builder refused, the n/a trailer allowed.

| số đo | nguồn |
|---|---|
| 1 refused push on an open epic, 1 reworded subject | nizzy `.scratch/harness-issues/2026-10-29-pre-push-ticket-done-shaper-merge.md` |

## Upgrade from 5.0.3

- Nothing by hand. The Shaper's merge subject may name the epic again.

# Astragentic 5.0.3

**The doctor's selftest case runs only in the package layout.** It copies `harness/` and runs
the root `astragentic.sh`, which an adapted project has at other paths, so every project-side
selftest run since 5.0.0 reported one failure that was the case, not the project (inception,
5.0.1 and 5.0.2: 175 passed, 1 failed). Guarded like the installer cases.

Known, not fixed: the watchdog "one alert per episode" case depends on wall-clock timing and
failed once on a box at load 9.5, then passed on a rerun (inception, 5.0.2 apply). n=1; measured
before touched.

| số đo | nguồn |
|---|---|
| project-layout selftest 175/1 on 5.0.1 and 5.0.2 | inception receipt 2026-10-29 |

## Upgrade from 5.0.2

- Nothing by hand.

# Astragentic 5.0.2

**Two projects fetching the same release no longer delete each other's cache.** nizzy and
inception applied 5.0.1 in the same minute through `get.sh`, which clones into the shared
`~/.cache/astragentic/<version>` directly: each run saw no `install.sh` yet, each `rm -rf`-ed
the other's half-cloned tree, one printed "no release tag v5.0.1" for a clone it had itself
broken, the other lost about thirty files mid-staging and the project was left untouched.
`get.sh` now checks the tag exists, clones into a private temp dir beside the cache, and moves
it into place with one rename: the cached tree is either whole or absent, a run that loses the
race discards its own copy and uses the winner's, and a clone that fails with the tag present
says so instead of blaming the tag.

Selftest: two `get.sh` runs on one cache against one stub release, started together, both
install and leave one whole tree and no temp dirs (the 5.0.1 `get.sh` fails this shape, one run
exiting 1 on the other's `rm`); a missing tag is named as missing; a failing clone with the tag
present does not say "no release tag".

| số đo | nguồn |
|---|---|
| 3 runs: 1 lock error + false "no release tag", 1 with ~30 `cp` errors and the cache gone, 1 clean with a private cache | nizzy `.scratch/report-to-astragentic-2026-10-29-get-sh-shared-cache-race.md` |
| old get.sh, two runs at once on a stub: exit codes 1 and 0 | selftest shape, run on the 5.0.1 script |

## Upgrade from 5.0.1

- Nothing by hand. `astragentic.sh update --apply` downloads `get.sh` from `main`, so the fix
  is in effect for the next upgrade of any project.

# Astragentic 5.0.1

**The doctor no longer flags the per-project switch that turns the old plugin off.** The first
adopter applied 5.0.0 the day it shipped, renamed its project layer, saw `doctor` exit 0, then
disabled the Matt Pocock plugin for that project alone — the only per-project form is the key
`"mattpocock-skills@mattpocock": false` in `.claude/settings.json` — and the doctor exited 1 on
it as a retired name. Configuration is not a reference: `.claude/settings*.json` is exempt
from the retired-name scan. Planted in the selftest's doctor fixture; the 5.0.0 doctor fails
on it, this one passes.

| số đo | nguồn |
|---|---|
| 1 file flagged on a clean project, exit 1 | nizzy `.scratch/report-to-astragentic-2026-10-29-doctor-flags-plugin-disable.md` (commit ac86f587d) |

## Upgrade from 5.0.0

- Nothing by hand. `update --apply`, then `doctor` reads 0 on a project with the plugin disabled.

# Astragentic 5.0.0

**The method is the harness's own: seven `astra-*` skills, and nothing in the payload names an
external plugin or a BMAD persona.** The owner's call of 2026-10-29: "khi cài bộ astragentic vào
thì sẽ chỉ toàn skill astra thôi, không có dấu hiệu của bmad hay matt-pocock nữa; mình chỉ dùng
chưng cất ra cái hay, cái phù hợp." Matt Pocock's skills (1.3.1, MIT) and the BMAD Method (HEAD
2026-10-18, MIT) are distilled under `docs/matt-pocock-distilled/` and `docs/bmad-distilled-latest/`
in this repository and are not shipped; the design, with every choice between the two sources,
is `docs/audit/2026-10-29-astragentic-5.0.0-design.md`.

| Skill | Replaces | Who calls it |
|---|---|---|
| `astra-grill-with-docs` | grill-with-docs (grilling + domain-modeling) | Shaper Align, `/astra-grill-with-docs` |
| `astra-ux` | nothing (new): journeys UJ-n, actors and per-surface states captured from the owner into the project's PRD | BA or Thomas, where the owner speaks, before a Shaper on a surface |
| `astra-to-spec` | to-spec | Shaper Spec; FR-n requirements, no `As a` list, no UX-DR section |
| `astra-to-tickets` | to-tickets | Shaper Tickets, `/astra-to-tickets <spec-id>`; a UI ticket carries `## Glance`, `## States`, `## Criteria`; quiz the owner before publish |
| `astra-implement-with-tdd` | implement + tdd | the Builder brief's first line |
| `astra-ui` | bmad-ux + persona sally | Builder on a UI ticket, QA walk |
| `astra-review` | Matt code-review + the built-in run beside it | Builder; the built-in `code-review` runs inside as the correctness lens |

Personas: `astragentic-dispatch:astra-ui-lens`, `astra-slice-reviewer`, `astra-test-architect`
(were sally, reviewer, murat). Gone with no replacement: `bmad-party`, the personas john, mary,
winston, paige, and the plugin's triage, wayfinder, to-questionnaire, ask-matt, research.

**Every skill asks the owner before its irreversible step, and no skill decides who answers.**
Owner 2026-10-29: "cứ xem như anh luôn ngồi máy, còn anh cho phép Thomas trả lời hay anh trả
lời là vấn đề của anh và Thomas." `astra-to-tickets` quizzes before publishing; `astra-to-spec`
checks the seams; `astra-grill-with-docs` puts every decision to the owner and finds every fact
itself. `thomas.md` carries the routing: Thomas answers for the owner what he can, takes the
rest to him.

**The mod `astragentic-dispatch` upgraded with it.** A Builder brief is recognised by
`/astra-implement-with-tdd` (four regex sites). The tdd-order gate asks for no skill call any
more: a RED run after the brief is the whole question (the skill name would be the brief's own
expansion, true by construction). The band's Builder row is implement · tdd · ui · review ·
simplify · arm; the tdd chip lights from the RED run in the test log, the review chip from
`astra-review` (or the built-in alone on a quick ticket). New refusal: a brief whose `FLOW:`
names `astra-ui` and lacks `## Glance`, `## States` or `## Criteria` is not sent; the mod sees
the brief and not the tracker, so `dispatch-ticket` pastes the three sections.

**A minimal doctor.** `.astraler/astragentic.sh doctor` exits 0 when no file in `.agents`,
`.claude` or `.astraler/project` names a retired skill or persona, the seven skills are present
in both trees and identical, and the mod's brief regex and flow table name skills that exist;
exit 1 names each finding. The eight-group doctor is 5.1.

`check-requirements.sh` no longer requires a plugin; its TARGET axis checks the seven skills
paired. `check-reachability.py` reads invocability from the payload's own frontmatter.

Selftest: every case that named the old skills renamed; new cases: a UI brief lacking `## States`
and `## Criteria` is refused and the same brief with the sections goes; a brief whose FLOW has
no `astra-ui` is not asked; the first content commit passes on a red run with no Skill call on
the record; the tdd chip reads ✓ from that red run.

| số đo | nguồn |
|---|---|
| 7 skills, 29 413 bytes; Builder pane 11 899 (was 18 200) | `wc -c harness/.agents/skills/astra-*/SKILL.md` |
| 0 files in the payload name mattpocock or bmad (the ledger's history excepted) | `grep -rIl` |
| 11 mod line items, 4 brief-regex sites, 1 gate half removed | `git diff register.tsx` |
| nizzy Thomas pane: 0 Skill calls of triage, wayfinder, to-questionnaire, ask-matt, research | transcript grep `"name":"Skill","input":{"skill":"…"}` |
| 101 of 202 UI tickets skipped the UI pass; 65 of 209 UI merges were corrections | nizzy transcripts and git, 2026-10-29 |
| selftest 203 passed, 0 failed (HEAD 4.6.1: 202); planted defects watched to fail first | `harness/scripts/selftest.sh` 2026-10-29 |

## Upgrade from 4.6.1

- **Apply between lanes.** A Builder mid-ticket holds a brief that opens with the old prefix,
  which this mod does not recognise as a Builder brief: finish or re-brief live lanes first.
- Rename in the project's own layer (overlays, `AGENTS.md`/`CLAUDE.md`, rules): the table in
  `ADAPT-HARNESS.md` § 3; `.astraler/astragentic.sh doctor` lists what is left and exits 1 until
  nothing is.
- `docs/agents/triage-labels.md` carries `quick`, `full`, `needs-triage`, `ready-for-agent`.
- Turn the `mattpocock-skills` plugin off **for this project only** once it runs on 5.0.0:
  `"enabledPlugins": { "mattpocock-skills@mattpocock": false }` in `.claude/settings.json`.
  Never uninstall it machine-wide: plugins are user-scoped and another project may still run
  on it (owner's ruling 2026-10-29; the 5.0.0 text said "may uninstall" and was wrong).

# Astragentic 4.6.1

**A dispatched pane waits by ending its turn; the mod now refuses `ScheduleWakeup` there.**
Field report from the first adopter on 4.6.0 (2026-10-27): 3 of 4 Builder panes backgrounded a
job (an audit fork, the built-in review, the arm) and called `ScheduleWakeup` to wait for it. The
call refuses outside `/loop` (`prompt` is required when `stop` is not true), the wait never
comes, and one pane armed a 30-minute heartbeat that kept waking it after its handback. The
contract said "run gates in the foreground" and never said how to wait, so the model reached
for the one tool whose name says wait. Verified in the engine: `$.agent.list` returns only
agents and in-process teammates, never shell tasks — so the TURN-END hold covers a fork or
sub-agent and not a backgrounded shell job. The rule is now written with that split
(`builder-claude.md` § Background work): a fork holds your TURN-END and its completion
re-invokes you; a shell job does not, so it runs in the foreground. The mod refuses
`ScheduleWakeup` in every dispatched pane except `stop: true`, with the rule in the refusal.
No harness role runs `/loop`.

**A QA pane's TURN-END goes by the record, and the band says so instead of advising bypass.**
Same report: 6 of 6 QA turn ends (two tickets) failed their direct send — "auto mode classifier
gave no verdict for SendMessage" — because QA launches without `--dangerously-skip-permissions`
by contract. The record delivered every one. The pane's band still read, in red, "press
shift+tab until it is [bypass]", which would strip the permission layer the QA contract
requires. There is no classifier-free send in the mod's hands: the verdict is the pane's own
permission mode acting on the plugin's send. So on a QA pane the band now says, dimmed, that
the record is the path; the dispatcher's board note for a QA lane says the same instead of
"check that pane mode"; the Builder/Shaper hint stays, since there a lost verdict means the pane
left bypass. `dispatch-ticket-claude` tells the dispatcher to expect *read from the record* on
every QA turn end.

**Status row and toasts no longer name the mod twice.** The host prefixes `$.ui.status` and
`$.ui.toast` text with the plugin's registry name (one status line per plugin; verified in the
2.1.311 binary), and the mod prefixed it again: `⚠ astragentic-dispatch: astragentic-dispatch:
…` on every Builder statusline. 11 strings dropped the prefix. The readdress notice also said
"a reply to …" when the Builder was sending its own first message to a peer Builder; it now says
the message went to the dispatcher instead, and why.

Selftest: a QA pane mode (tab `qa:…`, send with no verdict) asserts the record line, no bypass
hint, not red, and the `ScheduleWakeup` refusal; the Builder pane asserts the refusal, `stop`
passing, and the bypass hint kept; the planted mod that passes every `ScheduleWakeup` and keeps
the QA hint is named.

| số đo | nguồn |
|---|---|
| 3 of 4 Builder panes called ScheduleWakeup; 1 heartbeat after handback | nizzy report, TRA-1268/1269/1270 |
| 6 of 6 QA turn ends undelivered, 6 of 6 read from the record | nizzy report, qa:TRA-1269, qa:TRA-1270 |
| `$.agent.list` = local_agent + in_process_teammate only | CC 2.1.311 binary strings |
| 11 doubled-prefix strings | grep register.tsx |

## Upgrade from 4.6.0

- Nothing by hand. A QA pane mid-walk shows the new band line at its next turn end.

# Astragentic 4.6.0

**A ticket is `quick` or `full`, and the label decides what the Builder's pane owes.** Backlog
item M, the owner's call of 2026-10-26 ("rất hài lòng"), shipped as it was written: no new lane,
no new role. Measured on the first adopter before this existed: 15–32% of its tickets were
quick-shaped (copy, a label, a config value, data a tool produces) and each paid the full loop
(median $19.5, 334 model calls); six catalog-data commits in 30 days each ran tdd, both reviews,
simplify and the arm to run a tool that already existed.

**The label is the source, read where every dispatch passes.** At a Builder brief the
dispatcher's mod asks the tracker for the ticket's labels — the project's own
`.astraler/project/tracker-labels.sh <id>` first, else `scripts/tracker.sh labels <id>` (Jira
through twg; the field is the top-level `labels` array, measured on one ticket 2026-10-27) —
and writes `kind` on the record before the brief goes. Two readers, two strengths, the split
`tracker-state` already has: the project's plug ENFORCES (a ticket with neither label is not
sent and goes back to whoever cut it); the package reader INFORMS (sets what it finds, says
nothing otherwise), because one downstream project reads Jira for display and never enforces it
(owner ruling 2026-10-24). No reader: `kind` null, the loop as it was.

**What a quick ticket owes:** the code, the project's existing tests green, the built-in
`code-review` with its findings folded, commit, push, handback. **Not owed, and the gates are
set so:** tdd (the test-file and tdd-order commit gates pass), Matt's code-review, simplify and
ux (the merge gate skips them), the arm, the `simplify(increment)` and `arm(ticket)` markers.
The built-in review stays owed at the arm gate and at merge. A new brief line `SIMPLIFY: n/a —
<why>` exempts simplify alone on a full ticket, beside `TDD: n/a`, `REVIEW: n/a`, `UX: n/a`.

**Who labels:** whoever cuts the ticket — the Shaper at `to-tickets`, the BA at the owner's
yes — with three evidence lines on the ticket: risky paths touched, how a defect would be seen,
files the ticket's words reach (`git grep` > 3 files is the first ceiling; after 30 measured
merges it becomes the project's own p25). The first "yes" is `full`. Thomas never classifies
and never asks again: no label goes back to the cutter. A handback that says the work outgrew
the label is a relabel to `full` and a fresh brief, never a steer.

**What the pane and the station see.** The Builder's band is two rows: `builder TRA-1218 ·
quick · astragentic 4.6.0`, then the steps, with a quick ticket's exempt steps gone from the
row (a full ticket keeps its grey `n/a` chips as 4.5.3 shipped them). A `KIND: quick` section
reaches the Builder's prompt from the record the gates read. The dispatcher's band is a header
row (branch, `astragentic 4.5.4 ↑4.6.0` when a newer release exists, tracker counts, lane
count) and one straight-column row per lane, the layout the /dispatch-board pane had; the
update one-liner left the band. The dispatcher's prompt lists the live quick lanes, and the
merge of one carries a note that no marker was owed, so `check-simplify-markers.sh` is not run
for a receipt that never existed.

**Names.** The owner's side-door pane `quick` is now `quick-builder` (`claude --agent
quick-builder`, tab `quick-builder`): the bare word is the ticket kind. The git guard still
recognises a pane launched under the old name. A `builder-quick` row in `orchestrator.md`'s
Active assignments launches a quick ticket (shipped default `claude-sonnet-5`, effort `low`, no
advisor); without the row the `builder` row is used. Measure ten quick tickets before trying
Haiku.

Selftest (planted against 4.5.4): a plug saying `quick` sets the kind before the brief goes; an
unlabelled ticket is refused where the plug exists and keeps the last kind; a Jira declaration
with a failing twg sends with kind null; a quick record merges on the built-in review alone and
not without it; the same record with no kind is refused; `SIMPLIFY: n/a` exempts simplify; the
merge note and the dispatcher's prompt name the quick lane; the band is a header and a row per
lane; in the pane, the band's first row says `quick` with tdd, ux, Matt's review and simplify
gone from the steps row, a content commit with no test file passes, the prompt carries `KIND:
quick`; a pane launched as `quick` is still gated. Three planted mods are named: a send that
never writes the kind, a commit gate that ignores it, a merge gate that ignores it.

**To measure after 30 merges on a project with the plug** (backlog step 4, before F–L are
considered): the cost of a quick ticket, the rate of wrong labels (a quick handback that
outgrew its label, or a full ticket that touched three files and nothing risky), and the
project's real p25 of files per ticket.

## Upgrade from 4.5.4

- **Quick tickets need a labels reader.** A project that wants them writes
  `.astraler/project/tracker-labels.sh <id>` printing the ticket's labels on stdout
  (whitespace-separated; case does not matter). That plug is the enforcing one: once it exists,
  a ticket with neither `quick` nor `full` is not dispatched. A Jira project with
  `.astraler/project/tracker` declared and no plug gets the informing reader through twg.
  A project with neither sees no change.
- **`builder-quick` row.** `orchestrator.md` is the project's scaffold, so the release cannot
  write the row; without it quick tickets launch from the `builder` row.
- **`claude --agent quick` is `claude --agent quick-builder`.** The upgrade reports
  `.claude/agents/quick.md` and `.agents/roles/quick.md` as deleted upstream; the old agent
  file still works and is still gated, so the rename can wait for the owner's next launch.
- **A Builder brief now reads the tracker twice** (claim, then labels), both on the event, so
  `grep -c 'tracker.sh' /tmp/harness-hook-events.log` rises by two per brief instead of one.
  Measured 2026-10-27 on a Jira project through twg: 2.05 s for a real ticket, 0.98 s for a
  missing one, awaited inside the send; a project plug is as fast as its own tracker call.
- **The resolved-dispatch block gains `kind=`**, read from the same label before the launch so
  the `builder-quick` row can be picked (`dispatch-ticket` § Worktree, tab and pane); reading
  is not classifying. `CLEANUP.md`'s zero-markers STOP and the merge note now also exempt a
  brief carrying `SIMPLIFY: n/a`.

# Astragentic 4.5.4

**A steer is not a brief.** Field report from a second downstream project on its first ticket
under 4.5.3 (2026-10-26, owner-relayed): TDD done right at 19:39 (tdd, red run, first content
commit passed the gate); at 21:50 the dispatcher sent a plain steering message; at 21:56 the
Builder's next commit was refused and it was made to call tdd again and produce a fresh red run.
Cause, verified in the mod: `last_brief_received_at` was stamped on every inbound message, brief
or steer, while the tdd-order gate reads that mark as "the brief" and asks for tdd + red after it
of the first content commit since. 4.5.2 had closed the exemption half of this shape (a steer no
longer clears `TDD: n/a`) and left the timestamp half. Now the brief mark moves only on a brief
(first line a slash command); every message stamps `last_message_received_at`, which is what
the board's "working since" and the mid-turn test read (an old record without it falls back to
the brief mark). Cost of the defect: one forced tdd cycle per steer after the first commit, and a
dispatcher that learns not to steer.

Also on main since 4.5.3: the Builder contract now says the red run counts "after the brief, in
either order with the tdd call" — downstream read "RED after it" as "after tdd" (TRA-1263:
two reds before the call, commit 15 s after it, correctly passed).

Selftest: planted brief → tdd → red → commit → steer (no slash) → commit must pass, and the
record's message mark sits past its brief mark; the planted mod that stamps the brief mark on
a steer is named (`steer:false`).

Measured on 4.5.3 so far (two downstream tickets with a content commit): reds logged 5 and 1,
refusals 1 and 2, false refusals 0 and 0, masked runs 9/29 and 10/19 (`| tail`).

## Upgrade from 4.5.3

- Nothing by hand. A Builder mid-ticket keeps its record; the first steer after the upgrade
  stamps the new field and the gate stops re-arming from then on.

# Astragentic 4.5.3

Three field reports from the first ticket under 4.5.2 (one downstream project, 2026-10-26), all
owner-raised; the first is a blocker.

**No red run was ever logged.** Claude Code's `PostToolUse` fires only when the tool succeeds;
a Bash call that exits non-zero goes to `PostToolUseFailure`, whose payload carries `error`
(first line `Exit code N`) instead of `tool_response`. 4.5.2 registered the recorder on the
first event only, so a failing test left no line, and every honest Builder was refused at its
first content commit for "no RED run" (downstream probed: `go test ./does-not-exist/...` exit 1
→ nothing logged; their workaround was `TDD: n/a` on a re-sent brief). `scripts/hook-test-run.py`
now runs on both events (the same `settings.json` entry twice) and reads `error` for the code,
else 1. A background launch (`run_in_background`, `backgroundTaskId`) has no code yet: logged
`background`, never 0, and the pane is told to run the test in the foreground. Verified against
the Claude Code binary (2.1.310): the failure payload is
`{hook_event_name, tool_name, tool_input, tool_use_id, error, is_interrupt, duration_ms}` and
the Bash error text starts `Exit code ${code}`.

**A masked exit code is not a status.** The Builder ran
`bash tools/selftest.sh > log 2>&1; echo "EXIT=$?"; grep -n FAIL log`; the selftest went red, the
tool reported the trailing grep's 0, and the gate read green (2 refusals, ~5 turns re-running).
When the matched test command is followed by `;`, `|`, `||` or a newline, the line is logged
`masked` and the hook answers with `additionalContext`: run the test alone. `&&`, redirections,
a `|` inside quotes (`-run 'TestA|TestB'`) and a trailing newline keep the code. The mod counts
`masked` and `background` as neither red nor green, and the refusal names what it saw:
`2 run(s) logged since the brief, last: exit masked — npm test > log …`.

A project's `.astraler/project/test-command-pattern` names the invoker, not only the script
(`(^|[\s;&|(])(bash|sh)\s+\S*-selftest\.sh`): downstream's `-selftest\.sh` matched a
`grep … x-selftest.sh`, whose no-match exit 1 would have passed as red. Fixed on their side; the
Builder contract now says so.

**The ux chip is owed or it is not.** The band's dim `· ux` (optional) has the weight of `○`
pending; on a gate-tooling ticket with no UI the owner read it as the Builder waiting on UX. The
brief already says: its `FLOW:` line names `bmad-ux` on a UI ticket and omits it otherwise. The
mod reads that line at brief delivery (`ux_owed` in the record): owed → `○ ux`, a step like any
other; not owed, or `UX: n/a — <why>` → a grey `n/a ux`; no FLOW line → no chip. The `·` state is
gone.

Selftest: 196 cases. Planted: a failure-event payload logs 1, `killed` logs 1, a background
launch logs `background`, settings registers both events with one command; masked `;` and `|`,
kept `&&`, quoted `|` and trailing newline; the mod refuses a masked run and names it; four briefs
for the ux chip and a mod that never reads the line. The band's same-millisecond tie case now
takes its time from the driver's clock.

## Upgrade from 4.5.2

- `.claude/settings.json` gains a `PostToolUseFailure(Bash)` entry identical to the
  `PostToolUse` one; `--apply` merges a new event into the project's file and says
  `MERGED into your file: events: PostToolUseFailure`. A project that copies hooks by hand
  copies both.
- A station-side tdd-order check kept as a workaround for 4.5.2 can go once the first red run
  shows in `/tmp/harness-test-runs/<toplevel>.log`.
- A brief whose `FLOW:` line omits `bmad-ux` shows `n/a ux` from the next dispatch.

# Astragentic 4.5.2

**TDD is an order, not only a file.** Downstream report (nizzy TRA-1245, 2026-10-26): the first
content commit landed at 12:19 with a test file beside the code, so the commit gate passed;
`mattpocock-skills:tdd` was called at 12:25, after the dispatcher steered; the merge gate saw
`tdd` in the record and passed. Measured over 161 nizzy tickets: tdd before the first commit
85, commit before tdd 61 (38%), tdd never called 15 (9%). The owner's ruling: the first content
commit after each brief needs (a) `mattpocock-skills:tdd` recorded after the brief and (b) a
test run that went RED after it — a skill call is a line in a record, a red run is what TDD is.
`TDD: n/a — <why>` on the brief still exempts; later commits on the same brief are not asked
again; a pane with no brief delivered through the mod has nothing to measure.

The red run comes from a new PostToolUse hook, `scripts/hook-test-run.py`: every Bash command
that looks like a test run (`go test`, `pytest`, `vitest`, `jest`, `npm|pnpm|yarn|bun test`,
`cargo test`, `make test`, … or the project's `.astraler/project/test-command-pattern`) appends
`<ms>\t<status>\t<command>` to `/tmp/harness-test-runs/<git toplevel>.log`; the mod reads the
Bash tool's `status` field, or parses `Exit code N` from older shapes. The mod cannot see a
tool's result itself (its events are pre-call), which is why a hook writes and the mod reads.

Every Skill call is now kept in the record as `skills_log` (`{skill, at}`, last 400), beside
`skills_run` (first) and `skills_last` (latest), so the merge gate also names
`tdd (called after the first content commit, or not since the brief)` as a gap.

Selftest plants the TRA-1245 shape: a commit with the test file beside the code is refused
until tdd is called after the brief; refused again until a run goes RED (a green run is not
red); passes; the second commit is not asked; the hook records 2 / 1 / 0 and skips `ls`.

## Upgrade from 4.5.1

- `.claude/settings.json` gains a PostToolUse(Bash) hook; a project that copies hooks by hand
  adds it. A project whose test runner is not in the default list writes one regex line in
  `.astraler/project/test-command-pattern`.
- Builders mid-ticket on a brief delivered before the upgrade: their first content commit is
  already past (`first_content_commit_at` unset but the brief predates the record field), so
  the gate asks on the next brief, not retroactively. If it does refuse, run the failing test
  once in the foreground and commit again.
- nizzy's `tools/check-tdd-order.sh` is the project half of this and can retire once applied.

# Astragentic 4.5.1

**The fold allowance is simplify's only; a fold on top of an `arm(ticket)` receipt still STOPs.**
4.5.0 put the allowance in rule 5 without a kind test, so a ≤100-line fold after an arm
receipt printed a NOTE instead of a STOP — code the other vendor never read, and rule 6 judges
only the receipt's own `Reviewed:`. Planted: a 1-line fold on an `arm(ticket)` receipt exited 0
on 4.5.0 and exits 1 now; the selftest keeps the case. No live effect on a project with the
ticket arm off. `dispatch-ticket-claude` now lists the six-step `FLOW:` line, `bmad-ux` included.

## Upgrade from 4.5.0

One script, one skill text. Nothing else.

# Astragentic 4.5.0

**Simplify runs once, last, and a fold on top of its marker no longer owes the pass again.**
Measured downstream (nizzy, 244 Builder sessions to 2026-10-26): Claude Code's `simplify`
opens exactly four agents per call, and 187 sessions called it once — but 57 called it two to
five times, because `builder.md` said "after a fold, re-run simplify over `<marker>..HEAD`" and
`check-simplify-markers.sh` refused any head that was not the marker. The re-runs were for a
rebase, a regenerated file or a one-line fold: of 119 merges, 91 had zero non-test lines after
the first marker and 106 had at most 100; ≈316 extra agent sessions, ≈$335 in 14 days. Rule 5
now carries a fold allowance: up to **100 non-test content lines, cumulative over
`<marker>..<head>`**, is GREEN with a NOTE naming the delta; over it, the STOP stands (p90 was
184 lines, max 1,892 — a 1,892-line fold is not a fold). Test files are read with the project's
`test-file-pattern` (or the mod's default), the same regex the commit and merge gates use;
`marker-evidence-paths.txt` globs stay exempt. The selftest plants a 3-line fold (GREEN with
NOTE; exit 1 on 4.4.0) and a 153-line fold (STOP naming the allowance).

**The Builder's phases run in the order Claude Code designed its two skills for.** Visual
verification (`bmad-ux audit`, UI tickets) changes code, so it moves before the reviews;
`mattpocock-skills:code-review` and the built-in `code-review` find and report; `simplify`
cleans and applies, once, over the finished code; the arm reads the simplified tree. The
brief's `FLOW:` line, the band's step chips (`FLOW_BY_ROLE`) and the READMEs carry the same
order; the selftest asserts the `ux` chip sits between `tdd` and `review:matt`.

**The Builder runs the brief's `Validation:` commands and nothing more.** The "ONE full
verification run" after the last commit is gone from `builder.md`: § Handing back already said
the station runs the rest, and the station's merge gate runs the suite again (median 6.7 min).
The cost after the last Skill call (verification, handback, push) was 19% of Builder spend.

Gates unchanged: the commit gate (test file), the arm gate (built-in review first), the merge
gate (record). Arm scope stays as the project's `orchestrator.md` sets it.

## Upgrade from 4.4.0

- One script, three contracts/skills, one mod file, the READMEs. No new plug.
- A project that regenerates files after a rebase (a manifest, an enumeration) lists them in
  `.astraler/project/marker-evidence-paths.txt`; they are outside the fold count either way
  only if listed.
- A Builder already mid-ticket keeps its brief's old `FLOW:` order; nothing refuses it.

# Astragentic 4.4.0

**The tracker is read on events, never on a clock, and a Jira project is read through `twg`.**
The owner's ruling (2026-10-24): polling the tracker costs, so it stops. The dispatcher's band
ticks every 30 s; a Jira count through `twg` took 5.4 s (measured), longer than the band's 5 s
plug budget, so on the tick it would fail every time at ≈2,880 calls a day per dispatcher. The
counts are now a cached chip on the band, read at dispatcher session start, after a delivered
Builder brief, after a merge, and on `/tracker-refresh`: ≈7 calls a day on a project with 66
merges in 30 days. Every read leaves a `tracker.sh` line in `/tmp/harness-hook-events.log`, so
the rate is a count. One reader, `scripts/tracker.sh state|counts`, serves the mod's claim check,
`ticket-done.sh` and the session-start counts. A project plug still wins; a project with no plug
that declares `jira <KEY>` in `.astraler/project/tracker` is read through `twg` (1.5 s per
ticket, native, no Rovo credit), and only such a project ever runs `twg`. A Jira status name has
spaces (`To Do` split into state `To`, assignee `Do`), so the state printed is the status
category, `new`, `indeterminate` or `done`; the mod's claim check now treats `done` like
`closed`. The selftest counts tracker calls through five ticks, a merge and the command (1, 1,
2, 3), and a planted mod that reads on the tick fails it.

**The BA cuts a ticket only on the owner's yes for that ticket.** Measured downstream on
2026-10-23: a BA took the owner's answer to a side question as leave to cut a ticket in a
session he had opened to discuss. A discussion now ends with a solution and the question of who
carries it; without a yes, the outcome goes in a handoff file,
`~/.astraler/handoff/<project>/<YYYY-MM-DD>-<slug>.md`, outside the repository so it is no
checkout's untracked noise and the owner can carry it anywhere. Editing an existing ticket
waits on the same yes. The role, its compaction rules and the git guard's refusal say it.

**The Quick Builder judges its input; `quick-paths` is gone.** The owner's ruling (2026-10-24):
the declared write-set was ceremony. A quick pane now does the project's own small change (tool
data, a plug, a small fix), asks the owner who carries a change to a path the staged release
ships (`.astraler/releases/<CANDIDATE>/harness/<path>`, with no fixed route), and sends work that
needs tests or review back to him for a ticket. The git guard keeps the shape: its own `ops/*`
branch, `merge --ff-only` onto main, a push of either, no force, no rewrite, no dispatch.

## Upgrade from 4.3.5

- **A Jira project**: write `jira <PROJECT-KEY>` in `.astraler/project/tracker`, delete the
  `tracker-state.sh` and `tracker-status.sh` plugs that print `unreachable` (a plug wins over the
  declaration), and log `twg` in once on the machine. Without `twg` the reads say `unreachable`,
  exactly as before.
- **Any project whose `status-line.sh` queries the tracker**: the band now carries the counts on
  its own chip, so that query can go; `status-line.sh` still runs every 30 s.
- `.astraler/project/quick-paths` is no longer read; delete it or leave it.

# Astragentic 4.3.5

**A dispatch bell reaches the dispatcher that briefed the lane, not whichever root session
polled first.** Every session at the project root without a dispatched tab label ran the
record poll that rings held-stale and undelivered-turn-end bells, so a BA or Quick pane could
take a bell meant for Thomas. Measured downstream on 2026-10-23: a Builder held its turn end
for 30 minutes, the held-stale bell rang in the BA pane, Thomas never saw it, and the owner
noticed the stall first. A bell for a lane now rings only in the session whose socket the lane's
record names; if that session is gone (a dispatcher restart), any root session rings for it, as
before. The selftest plants the check out and watches another session's lane ring.

## Upgrade from 4.3.4

One mod file. No plug or contract changes.

# Astragentic 4.3.4

**A project's refusal in a dispatched pane can say the project's reason.** In
`.astraler/project/refused-in-dispatched-panes`, a `# reason: …` line directly above a pattern
is now the text a Builder, Shaper or QA pane reads when that pattern refuses its command. Other
comments are not reasons, so existing plug files read exactly as before; a pattern with no
reason line keeps the default ("it touches something shared … the owner runs it"). Asked
downstream on 2026-10-22: a project that wants the station alone to run its whole test suite
could already refuse the command, but the refusal told the Builder the owner would run it. Now
it can say `# reason: the station runs the whole suite; run only your touched packages`. The
selftest plants a reader that drops the reason and watches the default reach that refusal.

## Upgrade from 4.3.3

One mod file and the dispatch-ticket-claude skill text. Existing plug files are unchanged in
meaning.

# Astragentic 4.3.3

**Two steps stamped in the same millisecond resolve to the later one.** 4.3.2 refused to apply on
its first adopter: the selftest's pane case stamped `code-review` and `simplify` in one
millisecond on a fast box, the strict `>` in the latest-step pick left the earlier step lit, and
the installer stopped at 180/1 (reported downstream the same evening, 2026-10-22, with the fix
tried: `>=`, 190/0). The tie now goes to the later step in flow order, the one called second.
The selftest's clock is strictly increasing, so two events never share a millisecond there, and
a tie case writes equal stamps by hand: the fixed mod reads `… simplify (1 agent)`, the planted
`>` reads the earlier step. The band is also refreshed when a turn start clears a hold.

## Upgrade from 4.3.2

One mod file. Nothing else changes.

# Astragentic 4.3.2

**A chip on the Builder's band turns green when the step completes, not when it is invoked.**
The band read `✓` the moment a skill expanded, and painted the first step not yet invoked yellow
as `▶`. There was no state for "in progress". A long multi-agent step (the built-in code-review
fans out four review agents) therefore showed `✓` for its whole run while the step after it lit
yellow, and the owner read the pane as hung on that step (one downstream ticket, 2026-10-22, on
4.3.1: the record held the review's call at 17:45, no call for the step after it at 17:51, and
the pane's status line said one agent was still running).

Three states where there were two: `… <step> (n agents)` on the warning colour for the step
invoked most recently, until a later step is invoked or the pane ends a turn with nothing live;
`✓` once that has happened; `→ <step>` neutral for the next step, shown only when nothing is
running. Pending stays `○`, exempted stays `n/a`. The record gains `skills_last` (every call,
beside `skills_run`, which keeps the first call for the gates and the TURN-END line); the band is
refreshed at a held turn end, a clean turn end and a turn start, not only at the next skill
call. Two limits stated in the SKILL.md legend: the agent count is the pane's (the engine's
agent list is session-wide, so no step owns an agent), and a skill with no agents and no end
signal (tdd) completes at the first clean turn end after its call, as before. Planted: the pane
driver renders the band with four agents live after a code-review call; on the old shape the
chip reads `✓`. The driver now renders JSX (a factory that calls function components) so the
band is a measured surface from here on.

## Upgrade from 4.3.1

One mod file, its types file and the dispatch-ticket-claude SKILL.md legend. Nothing else changes.

# Astragentic 4.3.1

**A Builder's message to its own fork reaches the fork.** The pane-side readdress rule (every
written reply goes to the dispatcher, whatever name the model typed) knew a pane's agents by
id and teammate id only. A Skill fork is addressed by its name and a short ref
("code-review [ce2df1]"), so a Builder asking its own code-review fork to report its findings
had both messages readdressed to the dispatcher, and re-ran the review (one downstream ticket,
2026-10-22, on 4.1.2). The name, the id, and the ref matched against the id now all read as
the pane's own agent; a send to a role name ("thomas") is still readdressed. Planted: the
pane driver sends to "code-review [ce2df1]" with that fork live; on the old test it arrives at
the dispatcher. Selftest 190/0.

## Upgrade from 4.3.0

One mod file. Nothing else changes.

# Astragentic 4.3.0

**A sixth role: the Quick Builder.** The owner's pane for work the project's own tools already
know how to do: new images for the catalog, a batch of catalog rows, a data push. It runs the
tool, shows the before/after, commits the data the tool produced, fast-forwards main, tells
Thomas in one line, and stops. No ticket, no loop. The owner asked for it on 2026-10-22 after
the 4.2.0 notes read his "Quick Dev" as "small code fixes, faster" and declined it; the ask
was never code. Measured on his first adopter, 30 days: six commits to the catalog data files,
each paid for as a full Builder ticket (median $19.5, 334 model calls, 1.2 h of pane time) to
run a tool that already existed (`curated-images-upload`, `curated-catalog-build`, `admin
ingest-curated-catalog`).

**What keeps it quick and what keeps it safe are the same thing: a write-set and one git
shape.** The project declares the paths a quick pane may commit in
`.astraler/project/quick-paths` (one glob per line, e.g. `apps/server/catalog-data/**`); with
no file there it may commit nothing, and the refusal says so. In a `quick` pane
`hook-git-guard.py` reads every git command: a commit is the index and nothing else (`-a`,
`--include`, `--only`, a pathspec, `--allow-empty` are refused), and every staged path must
match quick-paths, or the refusal names the files outside and says "this is a ticket"; a
merge is exactly `git merge --ff-only ops/<slug>`; a push is `origin ops/<slug>` or `origin
main`; branches and worktrees are `ops/*`; rebase, cherry-pick, reset --hard, force pushes,
`--no-verify`, `gh pr merge`, `ticket-done.sh` and dispatch are refused outright; a heredoc or
substitution around a git command is refused rather than skipped, because this guard cannot
read it and a quick pane is judged on every git command. The pre-push gate sees no merge
commit and no ticket id, so main takes the fast-forward. Contract: `.agents/roles/quick.md`
(545 words), adapter `.claude/agents/quick.md`, launched by the owner like the BA
(`claude --agent quick`, tab `quick`). Selftest: 19 shapes on a planted repository with a
quick-paths file, and a copy with the gate removed lets the code file through.

## Upgrade from 4.2.0

Two new files, the git guard, the reachability check, `thomas.md`, `orchestrator.md`, the
READMEs. Nothing changes for a project that does not open a quick pane; a project that wants
one writes `.astraler/project/quick-paths` (no release overwrites it).

# Astragentic 4.2.0

**A fifth role: the BA.** Owner-opened, read-only, it talks the problem through with the owner,
names trade-offs and the in-flight work a decision invalidates, and cuts tickets. It never
edits, commits, dispatches or merges, and a hook holds that line. The owner asked for it on
2026-10-22 after writing one himself on his first adopter: that session turned one problem
into an epic that cut into 13 tickets (n=1). The router's own conversation tools had seen
0 Skill-tool calls in 30 days there; the owner's discussion was happening inside the router's
pane, mixed with the frontier, the claim protocol and merges.

**How it starts and what holds it.** `claude --agent ba` in a tab labelled `ba`; Thomas never
dispatches it and its tickets enter the frontier like any other (`thomas.md` says so in one
paragraph; `orchestrator.md` has the tab row). The read-only promise is enforced, not
described: `hook-tracker-status.py` writes the pane's role at SessionStart (the payload carries
`agent_type`, measured on Claude Code 2.1.306) and `hook-git-guard.py` refuses `git
commit/push/merge/rebase/worktree/reset…`, `gh pr create/merge`, `ticket-done.sh` and `herdr
agent start` in a `ba` pane, judged on the whole call text, heredocs included. The contract is
`.agents/roles/ba.md` (592 words) with the adapter at `.claude/agents/ba.md`; the role is
tracker-agnostic and reads the adapter `docs/agents/issue-tracker.md` names.
`check-reachability.py` learns an owner-launched role: its launcher is the README line, not a
dispatcher's mention. Selftest: 14 guard cases (deny by `agent_type`, deny by marker, allow
for reads and for a Builder, the marker write) and a plant with the gate removed.

**A "Quick Dev" role was proposed with it and is not added.** Measured on the same adopter,
30 days: 80 ticket merges, 11 of them ≤200 code lines. Those small tickets cost a median
$7 / 180 model calls / 0.5 h of pane time against $19.5 / 334 / 1.2 h overall, and their
median wait from ticket creation to the first pane command was 5.5 h: the time is sequencing
(builder-target, backlog order), not the loop. The brief already carries the per-ticket skip
knobs (`TDD: n/a`, `REVIEW: n/a`, `QA: none`, the arm rows). A role that skips review would
save part of 0.5 h on 11 tickets a month. Reopen with a measured request→dispatch latency.

**Also:** `usage-report.py --by ticket` read every call as ticket `DEV-2` on a machine whose
projects live under `/2.DEV/2.PRIVATE/` (the first key-shaped token of the cwd); it now reads
the key after the lane prefix.

## Upgrade from 4.1.3

Two new files (`.agents/roles/ba.md`, `.claude/agents/ba.md`), two hook scripts, the
reachability check, `thomas.md`, `orchestrator.md`, the READMEs. A project that already
carries its own `.claude/agents/ba.md` (hashed in a drift manifest) will see the apply fail
loud on that file: keep yours as project-owned, or drop it and take the payload's. Nothing
else changes for a project that does not open a BA pane.

# Astragentic 4.1.3

**The merge gate asks the commit gate's question about tdd: a test file on the branch, not a
skill call.** One defect, from nizzy-ecom on 2026-10-22.

4.1.0 made the Builder pane's commit gate ask git for a test file (staged with the commit, or on
the branch since the dispatch base, pattern from `.astraler/project/test-file-pattern`) and
left the merge gate reading the record for a `mattpocock-skills:tdd` call. The two gates had
asked different questions since 2026-10-18 and nothing showed it: the merge gate had fired 0
times in the field in 30 days. On the first ticket to write its tests without calling the
skill, the Builder's first commit carried 5 test files and passed the pane gate, four more
commits followed, and the merge was refused "no record of: tdd" after the whole build cycle.
The pane read it as the commit gate staying silent; the commit gate was right.

The merge gate (and the merge note) now ask the same question: a test file added or changed
on the branch since `start_sha`, or `TDD: n/a — <why>` on the brief. The test-file pattern has
one home both gates read (the project's copy adds `-selftest\.sh$`; two copies of the default
had already drifted). A branch with no recorded base or no local ref is not judged for tdd. The
refusal names the two remedies for tdd. `dispatch-ticket-claude` no longer says the pane
"refuses until `mattpocock-skills:tdd` is in its record" (the 4.0 gate); it says what both
gates measure.

Planted: a copy whose merge gate reads only the record refuses the branch that carries its
test; on 4.1.2 that shape reads `deny:held`. Selftest 156/0.

## Upgrade from 4.1.2

One mod file and one skill document. `get.sh | bash -s -- 4.1.3`, then `--apply`; no project
file changes.

# Astragentic 4.1.2

**Two shell shapes a Builder writes every day no longer trip the commit gate, and two status
lines no longer outlive their hold.** All three defects came from nizzy-ecom on 2026-10-20 and
2026-10-21.

(1) **The commit gate split a call at every `&`**, so `git commit -m x 2>&1` read as a redirect
plus a step behind `&`, and was refused as "runs `git a step behind `&``". One Builder took ten
refusals and stalled at handback. Descriptor duplications (`2>&1`, `>&2`, `1<&0`) open no file
and are now dropped before the gate reads the call. An `&` inside a redirection is not a
separator. `&> file` is still refused, as "a redirection to or from a file". Every refusal names
its first offender in its own words.

(2) **Claude Code's own commit recipe, `-m "$(cat <<'EOF' … EOF)"`, was refused as a command
substitution.** Both fresh Builders were refused on their first commit. Inside double quotes, a
quoted heredoc fed to `cat` alone is now read as the message: it expands nothing and writes
nothing. An unquoted tag, a second command inside, or the same form outside double quotes
(word-split, so a body of `-a` becomes a flag) still refuses. That refusal now names
`git commit -F <file>`.

(3) **"n bell(s) held until this turn ends" stayed on the dispatcher's status line for hours**
after the flush had delivered them. On a Builder pane, "agent(s) still running — TURN-END held"
outlived its hold the same way. Both lines now clear when their hold ends.

Planted: every case runs on the 4.1.1 mod and fails there (`2>&1` and the heredoc recipe read
`deny:held`, the refusals name no fix, and the status lines stay). Selftest 155/0.

# Astragentic 4.1.1

**Four defects nizzy-ecom found folding 4.1.0, fixed the same evening.** Receipt 460b2150c,
2026-10-18. (1) The selftest's wrapper-fallback case read `harness/.claude/settings.json`, a
package-only path, so in an adapted project it could never pass: it now reads the settings file
of the layout it runs in. (2) `install.sh` refreshed `.astraler/astragentic.sh` only on a
conflict-free stamp, so a project that stamped by hand after one conflict kept the previous
script for a whole release: the copy now happens on every apply. (3) Two receipt homes: the
4.1.0 script appended to `ADAPTATION-REPORT.md` at the repo root while ADAPT §7 overwrote
`.astraler/state/ADAPTATION-REPORT.md` and forbade appending (AST-129). One home now: the
script overwrites the state file with this run's header and §7 has the agent add exceptions
under it. (4) The builder-target cap and two selftest comments were labelled `(4.2.0)` inside
the 4.1.0 tag: relabelled. Planted: the receipt case now seeds a stale state file, asserts
the overwrite and that no root copy appears (the 4.1.0 script wrote exactly that root file); the wrapper case runs in both
layouts (nizzy's selftest 127/1 → the one failure was this case).

**Known, once:** the apply that brings a project from 4.1.0 to 4.1.1 still runs the installed
4.1.0 script, so it appends one last `ADAPTATION-REPORT.md` at the repo root. Delete that file;
the 4.1.1 script writes to `.astraler/state/` from the next apply on. Measured on nizzy-ecom
(3bf0c080e): updated 2, conflicts 0, selftest 128/0.

# Astragentic 4.1.0

**The harness after its own audit: a fifth smaller, one home per rule, nothing shipped that
nothing calls.** Two audits led here (`docs/audit/2026-10-17-overbuild.md`,
`docs/audit/2026-10-18-nizzy-field-audit.md`): 30 days on the first adopter, 312 merges,
138,600 model calls, every component counted. This release acts on the counts and nothing
else; every change below names its number.

**A dispatched pane's context has a ceiling (from 4.0.4, folded in here).** Builders ran a
median 433k tokens of context per call on a 1M window that never compacted; 89% of a ticket's
cost was reading that context back. The Claude launcher carries `--autocompact 300000` and the
same window on the pane's environment; the mod compacts a dispatched pane that ends a turn over
300k (`ASTRAGENTIC_CONTEXT_CEILING`), keeping the brief, the phase, the head, the open findings
and the IDs of its live subagents (after a compaction, SendMessage reaches a subagent by ID). The
Builder's advisor stays: 0 calls in 14 tickets, so it costs nothing.

**One home per rule.** The same rule was stated in 10–35 places, four of the heaviest with no
enforcer. Each now lives where its mechanism is documented, with a one-line pointer elsewhere.
`dispatch-ticket` 6,127 → 1,778 words; `dispatch-ticket-claude` 4,098 → 2,824; `WATCHING.md`
1,832 → 930; `CLEANUP.md` 1,698 → 740; `MARKERS.md` 1,212 → 726; builder.md 1,660 → 1,199;
thomas.md 2,044 → 1,847; shaper 1,098 → 954; qa 1,897 → 1,790. Of 57 rules that pointed at
nothing observable, each is now tied to a literal, a script or a record field, or is gone (the
table is in the audit's working files). A Builder runs exactly the commands the brief's
`Validation:` line names and nothing more; the station runs the rest (Builders ran the full gate
and then the station ran it again, 20+ minutes holding the gate token).

**The ledger leaves the payload.** 157 entries, 46k words, a fifth of everything shipped; 90
had no operating file citing them. Those 90 are in `docs/ledger-archive/` in the source repo;
67 remain (24.5k words), `RULES.md` 8.7k → 4.1k, `INDEX.md` 3.5k → 1.7k, and `(gone)` citations
still apply.

**Skills nothing called in 30 days.** `atdd` (required by builder.md "where criteria are clear":
0 of 299 tickets), `legacy-testing` and `untangle` (pointed at by Load tables: 0 calls) are
deleted with their rules; `tdd` stands alone. `batch-triage` and `bootstrap-glossary` are used
once, at adoption: they ship under `adoption-skills/` in the release and ADAPT-HARNESS runs
them, not in every session. The tracker skills: `install.sh` ships only the one
`docs/agents/issue-tracker.md` names (jira and linear loaded in every session of a GitHub
project for 30 days, 0 calls); a target naming none gets all three. 17 skills → 12.

**Every gate has been watched to fire.** Five mod gates had never fired in the field; four are
now driven in the selftest on their planted defect (a brief with no `QA:` line, a half-applied
upgrade, an orchestrator with no Advisor column, closing a mid-turn pane) — the fifth, the
merge gate, already was. `git add -A` refusals name the changed paths to stage instead (71 of
167 refusals were followed by the identical command). The role is written on the record at
dispatch (129 of 131 entries had none). `check-reachability.py` reads the applied AND the
candidate release manifests (a conflict that blocked the stamp made every new skill read as
project-owned). `skills_run` records where each skill came from (Claude Code 2.1.299).

**The count is one command.** `scripts/usage-report.py [--days N] [--by role|ticket|skill|
gate|subagent]` sums the transcripts the way the audit did: calls, median context, cost by role
and ticket, skills, subagents, refusals the model saw. Thomas's owner report carries it. And
`astragentic.sh update --apply` now appends the receipt (version, from, counts, deleted-upstream
paths) to `ADAPTATION-REPORT.md` itself — a project had none for three releases. The watchdog's
log carries the date.

**Two gates the plan had queued for 4.2.0, done here because the owner asked.** The tdd gate
measured a skill call: 48 refusals on the first adopter, 48 `tdd` calls right after, a test file
edited before the next commit in 2. It now asks git — a test file staged with the commit or
committed on the branch since dispatch (pattern from `.astraler/project/test-file-pattern`, or
the default `_test.`/`.test.`/`.spec.`/`tests/`/`__tests__/`); `TDD: n/a` still exempts. And
`builder-target` is read by the mod: a Builder brief is refused while that many recorded
Builders are live and unmerged (no code read the row before; Thomas counted by hand at every
merge). Both driven on planted fixtures.

**The release arm read this release twice and found five defects; all fixed, all planted.**
Pass 2, over the folded tree: the Builder cap counted the destination pane (the protocol has it
register before its brief, so target 1 refused the first Builder its first brief) — its own entry
is excluded now; the suggested `git add` was shell-safe but not pathspec-safe (a file named
`:(glob)*` expanded over the tree) — `git --literal-pathspecs add --` now; and a deleted test
file opened the tdd gate. Pass 3 showed the first fold short (a test committed after dispatch
and staged for deletion still counted), and passes 4 and 5 found a hole in every hand-written model of what a call
commits (`-a`, `-- <paths>`, `-mchange`, `add -A src`, a test re-added after its working copy
was deleted). So the gate stopped modelling git: it copies the index to a scratch file, replays
the call's `git add`/`rm` steps and the commit's own staging mode against that copy with git
itself (`GIT_INDEX_FILE`; `rm` replayed as `rm --cached`), diffs the copy against the dispatch
base for added/changed test files, and deletes the copy. What the replay cannot do without
doing it for real is refused with the split to make (pass 6): a `git mv`/`restore`/`reset`/
`checkout` before the commit, two content commits in one call, a `cd` the hook cannot resolve;
`-C <dir>` and `cd` are followed for every step (every `-C` in turn), `--only`/`--amend` read
HEAD's tree; a working-tree `git rm` and `--pathspec-from-file` are refused too, and the
scratch index lives in a private temp directory (pass 7); only `cd`, `git add` and `git rm
--cached` may stand before the commit, so a staging step behind shell control flow is refused
rather than assumed, a replayed step that fails refuses the call, and a path-limited commit
judges only the files git knows under the path (pass 8); a step behind `||`, `|`, `&` or a
subshell refuses the call, `git` counts only in the executable position, and the `rm --cached`
replay is built from the path list rather than copied, so no flag can turn it into a
working-tree removal (pass 9); a `$(…)`, backtick or process substitution anywhere outside
single quotes refuses the call, since it runs before the commit it sits in, and any git global
option other than `-C` (`--work-tree`, `--git-dir`, `-c`) refuses, since it points git at a
tree the replay does not model (pass 10); the substitution check tracks shell quoting, so an
apostrophe inside double quotes hides nothing and a single-quoted `$(…)` is text, and a global
option with a separate value (`--config-env k=V`) no longer hides the `commit` behind it
(pass 11); a staging step behind a `#` comment is not a step, and a commit long option not
spelled in full (`--pathspec-from`, `--al`: git accepts any unique prefix) is refused rather
than ignored (pass 12); an unquoted redirection in any step before the commit refuses, since it
writes a file the replay never sees (pass 13). Thirty-six real-git cases in the selftest driver.
**The limit, stated plainly:** this gate reads one shell command and refuses what it cannot read.
It catches a Builder that forgot the test; it does not stop a Builder that sets out to fool it,
and pass 14 showed one more way (`git show --output=<file>` before the commit). The arm was
stopped there by the owner's call: 14 passes, 32 findings, 31 folded, 0 disproved, and no
measurement yet that any real Builder commit ever took one of these shapes. Pass 1: The
`git add -A` refusal's suggested command inserted file names unquoted — a file named
`$(printf INJECTED)` ran — so names are now shell-quoted from NUL-delimited porcelain, after
`--`; the selftest stages four hostile names through the suggestion. And tracker selection at
staging broke the immutable-release comparison the moment a project wrote its tracker doc and
restaged the same version; the release now keeps all three and the selection is made on the
project's copy at `--apply` (stage → write the doc → `--apply` is a selftest case).

Watchdog: a field audit read four processes as four watchdogs; they are two (one per
workspace, inception and nizzy) each with its lock-holder child. Working as designed; the log
now carries the date so the next audit can tell.

Numbers after: payload 233k → 187k words; harness/.agents/skills 34k → 22k; memory 58k → 30k.

## Upgrade from 4.0.3

`.astraler/astragentic.sh update --apply`; the receipt names the retired skills under DELETED
upstream — remove them from the project. Owner-kept files unchanged. Builders dispatched after
the apply get the ceiling. A project whose `docs/agents/issue-tracker.md` names its tracker
keeps one tracker skill; delete the other two from the project tree.

# Astragentic 4.0.3

**Four findings from nizzy-ecom's arm-off trial, fixed the same day.** The trial itself (ten
merges with the ticket arm off: the station caught no code defect, the slice gate found seven,
two of them the shape a ticket arm catches) is the owner's figure; these are the harness
defects it surfaced on the way.

**A Builder's sync merge owes no `Ledger:` line.** The push guard judged every merge in the
pushed range, so a Builder's merge of the base INTO its ticket branch — second-parent history,
nothing closed, nothing learned — refused Thomas's push of the base after green gates; twice,
ten minutes of history rewriting each. The guard now reads first-parent merges only; a planted
sync merge without the line passes and the 4.0.2 guard refuses it.

**A project can name the commands a dispatched pane must never run.**
`.astraler/project/refused-in-dispatched-panes`, one regex per line: the mod refuses a matching
Bash call in any Builder, Shaper or QA pane, says which line matched, and leaves the resident
pane alone. The case: a Builder ran `make db-down` after its tests and stopped the machine-wide
shared test Postgres; the only defence was a sentence in its brief, which it generalised from
`make dev-down`. Driven in the selftest: the listed command is refused, its neighbour runs, a
mod with the test removed refuses nothing.

**A pane's reply to its own fork stays with the fork.** The readdress-to-dispatcher rule
recognised a pane's own agents by id and teammate id only; a Builder wrote to one of its four
simplify forks by name and the message went to Thomas. The rule now matches name and
description too.

Noted, not yet changed: a TURN-END delivered while the band reads held, when a review fork
exits and its own sub-agents are not counted (reproduce first); a late re-delivered brief to a
reaped pane (unreproduced); project rule files restating a rule a release turned into a switch
(the restatement problem the next release is for).

## Upgrade from 4.0.2

`.astraler/astragentic.sh update --apply`. The refused-commands plug is opt-in: create
`.astraler/project/refused-in-dispatched-panes` with one regex per line, e.g. `\bmake\s+db-down`.

# Astragentic 4.0.2

**Three gates that were being walked through, closed — from the field numbers, not from a
plan.** The over-build audit (`docs/audit/2026-10-17-overbuild.md`) and nizzy-ecom's field
report (`…-field-nizzy.md`) agreed on where the harness was weakest: the guards with the most
value were the ones with measured bypasses.

**A sweeping add is judged even on a line the guard cannot otherwise read.** Six
`git add -A && git commit -m "$(cat <<EOF …` lines went through as no-opinion in two days while
the bare form was refused seven times; the heredoc is the commit message, the sweep is two
words before it. The guard now blanks quoted spans and heredoc bodies and refuses a sweeping
add wherever it stands. **And a sweep is now what sweeps**: `git add -A -- apps/server` is the
Builder limiting itself, and about 100 of 163 downstream refusals were that shape, each followed
by the same files staged by name. `.`, `./` and a bare `-A`/`--all` stay refused; a pathspec
passes. Eighteen planted cases in the new section, both directions; the 4.0.1 guard fails ten of
them (four sweeps allowed, three pathspecs refused, three wrappers and prefixes allowed).

**The record refuses the merge.** A merge of a Builder whose pane recorded skill calls but not
every flow step was NOTED after the merge, while the marker script read the `Pass:` line in the
commit, which anyone can type; one downstream ticket (2026-10-16) shipped forged
`Pass: Skill(simplify)` lines past the marker gate and Thomas caught them by reading the record
by hand. The mod now refuses `git merge` / `gh pr merge` BEFORE it runs when a pane it registered
has a recorded step missing, honouring the brief's `TDD: n/a` / `REVIEW: n/a` lines; a pane
with an empty record (a restart, a stub, a junior pane) is not judged. The selftest driver now
chains `tool.call` hooks the way the engine does, which is what let this gate be driven at all.

**The shared hook log is appended, not rewritten.** `logRefusal` read the whole
`/tmp/harness-hook-events.log` and wrote it back with one line added, so a failed or raced read
would write the file back as that one line. nizzy-ecom's log starts on 2026-10-15 on a box
booted 10-05; that loss is unattributed, and this was the only writer able to cause it (the
hook scripts open the file for append). It is now a shell append too.

**A hook python cannot open no longer blocks every Bash call.** nizzy-ecom counted 27
whole-session blocks on four days: `[ -f "$s" ]` passed, then python3 reported
`can't open file … [Errno 1] Operation not permitted` (macOS TCC on Python.app under
~/Documents, or a sandbox), and the project's `onFailure: block` refused every command for the
rest of the day. The three python hook wrappers in `.claude/settings.json` now test that
python3 can read the file and, when it cannot, say so on stderr and run the script from a shell
read (`python3 -c "$(cat "$s")"`); a selftest proves that form reaches the same verdict. The
cause itself is not in the harness; the fail mode was.

**Where the merge gate looks.** It matches the ticket id or the recorded branch as whole tokens
anywhere in the merge command — nizzy's station merges a SHA with the id and branch in the `-m`
text, so it fires there; a merge that names only a SHA and nothing in its message is not seen,
and the post-merge note still names the gap.

**The arm is a row the owner can turn off.** `orchestrator.md` gains `## Cross-vendor arm` with
one row per scope (`ticket`, `spec`, `slice`, default `yes`). A row at `no` turns that scope's
arm off for the project: the mod adds an `ARM: off` section to that role's system prompt and
to the dispatcher's, naming the marker not to ask for at merge; the band drops the `arm` chip
(not driven in the selftest); the handback says `Arm: off (orchestrator)`. A machine with no Codex sets all three and the doctor stops asking for the
CLI and the plugin; an owner who wants faster Builders sets `ticket` only and keeps `slice`,
the read every ten merges that sees across tickets (nizzy's field report ranks that read among
the five things to keep at any price). The selftest driver plants `ticket: no` and reads the
section on the pane's prompt; the planted mod without the parser reads none.

Not changed here, by the owner's choice: the push rule stays with git's pre-push hook (the one
unstamped push on record, 2026-09-30, predates that hook's install on 2026-10-05).

## Upgrade from 4.0.1

`.astraler/astragentic.sh update --apply`. Builders that stage with `git add -A -- <dir>` stop
being refused; a merge whose Builder record lacks a step is now refused where it was noted.

**Two files this release changes are owner-kept and do not arrive with `--apply`**; the receipt
reports the shape change and you apply them by hand: (1) `.claude/settings.json` — the three
python hook commands gain the found-but-unreadable fallback (copy the `PreToolUse`,
`SessionStart` commands from the release's `harness/.claude/settings.json`); (2)
`.agents/orchestrator.md` — add the `## Cross-vendor arm` table (three rows, `yes`) under
`## Junior`, or leave it absent, which reads as `yes`.

# Astragentic 4.0.1

**Bytecode is not a citation.** 4.0.0's `INDEX.md` was regenerated on a tree where `py_compile`
had left `__pycache__/` under `scripts/`, so fifteen rows named `hook-git-guard.cpython-314.pyc`
and its siblings as citing files. The clean clone every project fetches has no bytecode,
regenerates the index without those names, and the release's own check 5 refused `update
--apply` on every fetch while passing on the tree that built it. Found by nizzy-ecom's Thomas
on the first upgrade attempt (2026-10-17), reported verbatim, not worked around.
`ledger-index.sh` now ignores `__pycache__/`, `node_modules/` and `*.pyc` when counting
citations; the index is regenerated on a clean tree; a selftest case plants a `.pyc` carrying
ledger ids and asserts the index does not name it (the 4.0.0 script fails it).

Also from that attempt: the 4.0.0 tag was pushed without the `v` prefix the updater reads;
`v4.0.0` is the tag that exists now, and `v4.0.1` follows the same rule.

## Upgrade from 3.3.1

`.astraler/astragentic.sh update --apply` (or the get.sh one-liner); the 4.0.0 notes below
describe what changes. Nothing in a project needs the 4.0.0 step first.

# Astragentic 4.0.0

**A role runs on Claude Code; another runtime enters as a junior under the Builder.** Since
2.x a role could be put on Codex or OpenCode by a row in `orchestrator.md`, with a supplement
per role per runtime, a launcher skill per runtime, `.codex/profiles`, `.opencode/agents`, a
fallback table and the checks that policed all of it. No role ever ran there in production
(2026-10-05), and the mod, which is what enforces the contract, loads only on Claude. The
owner retired the layer on 2026-10-17: `builder|thomas-codex|opencode.md`,
`dispatch-ticket-codex|opencode`, `codex-claude-arm`, `harness/.codex/`, `harness/.opencode/`
and the fallback-provider table are gone, with their checks in `check-requirements.sh`,
`selftest.sh`, `check-reachability.py` and `install.sh`. `codex-arm` stays: the Codex CLI and
plugin remain the cross-vendor arm's dependency, now reported as a WARN when absent.

**What replaces it is a junior.** `orchestrator.md` gains a `## Junior` row for the Builder
(`none` by default). Naming a runtime — `grok` ships — splits the Build phase: the Builder
writes and commits the red tests, opens a pane beside itself (`dispatch-junior`), launches the
junior with the row's model and effort, briefs it by name, waits on `herdr-watch-terminal.sh`,
and reads the tree back; review, simplify, the arm, the markers and the handback stay the
Builder's, over the junior's commits as over its own. The junior's contract is
`.agents/roles/junior.md` plus `junior-<runtime>.md`; it commits with an `Implemented-by:`
trailer and ends its turn on a `JUNIOR-DONE` line. Measured 2026-10-17 on Grok Build 1.0.60:
three red tests to green in 1m1s, one trailered commit, the handback line present; a planted
`git push` was refused by the contract and, driven at the runtime directly, by its deny rule.
Reachability check 5 now requires `builder.md` to name `dispatch-junior` whenever a junior
role exists, and was watched to fail on a contract that does not.

**Budget.** `builder.md` rises to 1760 words for the junior section (reason in
`docs-staleness-audit.sh`).

## Upgrade from 3.3.1

`.astraler/astragentic.sh update --apply`, then delete the retired files the receipt lists as
DELETED upstream (`prompts/ADAPT-HARNESS.md`, *Upgrading to a release that retired the Codex
and OpenCode role layer*). `orchestrator.md` is yours: the receipt reports the shape change; remove the fallback table
and add the `## Junior` row by hand, at `none` until a project wants one.

# Astragentic 3.3.1

**A pane that starts a turn ends its hold.** 3.2.0 writes `waiting_on` when a turn ends with
the pane's own agents still running, and 3.2.6 rings once when that hold passes 20 minutes.
The hold was cleared only by the next turn end that sent a TURN-END, so a pane woken by its
agents and working through a long turn still carried the old hold, naming agents long finished.
nizzy-ecom measured it on 3.3.0: held-stale rang twice on a Builder committing every few
minutes, the footer still reading "2 agent(s) still running". Now the pane's main-loop
`turn.start` clears its hold; a turn that ends with agents live again writes a fresh one. The
selftest driver gains a pane mode (the herdr label stubbed): a turn end with a live agent is
held, the next turn start clears it; planted, the hold stands.

## Upgrade from 3.3.0

`.astraler/astragentic.sh update --apply` (or the get.sh one-liner); panes dispatched after the
apply carry it.

# Astragentic 3.3.0

**The project answers its own upgrade question.** `install.sh --apply` now writes
`.astraler/astragentic.sh` beside the stamp it reads. `.astraler/astragentic.sh update` prints
the installed release, the newest tag at the package remote, the release notes of every release
in between, and the one-liner that upgrades; `update --apply` runs it; `version` prints the
stamp. It changes nothing on its own. Until now get.sh (2.22.0) let a project pull a release,
but nothing in the project could say which it had or what the gap held: the owner answered that
by hand for each project (asked 2026-10-14).

**The dispatcher's band says when a newer release exists.** At the dispatcher's session start
the mod asks the package remote for its newest tag, once, beside the start; a newer one shows
as a chip naming the version and the command. Dispatched panes do not ask. `ASTRAGENTIC_REPO`
points both the script and the mod at another remote or a local package path.

Selftest: a local package with tags 0.0.9 and 0.0.10 (the pair plain `sort` misorders, planted)
drives `update`, `update --apply` against the package's own get.sh, the up-to-date and the
offline answers; `--apply` on a fresh target writes the script executable; the mod driver sees
the newer tag reach the band.

## Upgrade from 3.2.7

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.3.0 --apply`;
this apply writes `.astraler/astragentic.sh`, and the dispatcher pane carries the chip after its
next start.

# Astragentic 3.2.7

**A subagent's turn no longer holds the dispatcher's bells.** Claude Code 2.1.299 changed the
`turn.start` mod hook to also hear subagents' and teammates' turns, told apart by `agentId`.
The mod's `turn.start` set the dispatcher busy without looking, so a background subagent (a
fan-out reviewer, an Explore agent) starting after the main turn had ended held every arriving
TURN-END until the next main turn completed. Read from the 2.1.299 changelog against the mod,
after an adopting project upgraded to 2.1.299 (2026-10-14); only the main loop's turn holds now.
Driver case, planted: a subagent's `turn.start` followed by a TURN-END rings at once.

Checked against the same changelog and not taken: `onFailure: "block"` on the command hooks
(the wrapper exits 0 on a missing guard by design, so the switch only closes crash and timeout;
`.claude/settings.json` is owner-tuned, so it is the owner's call per project); idle compaction
(the `SessionStart(compact)` hook already re-arms the contract); path-scoped rules via Bash
(the payload scopes none); the 32-skill cap, `mcp__` prefix rules and `UserPromptSubmit` (none
in the payload); `effort` and `autoCompactWindow` on agents (available, not required).

## Upgrade from 3.2.6

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.7 --apply`;
the dispatcher pane carries it after its next start.

# Astragentic 3.2.6

**A held turn end has a ceiling.** 3.2.0 holds a pane's TURN-END while its own agents still
run, and the hold had no end. nizzy-ecom measured it: the built-in code-review on TRA-1100
launched eight finder agents that never returned, no process was rooted in the worktree, and
from 14:05 to 18:05 the pane showed "8 agent(s) still running — TURN-END held" and made no
commit. The dispatcher learned nothing; the owner noticed first; one "stop waiting" steer
unstuck it within a minute. The pane cannot ring for itself, since nothing fires in it while its
agents stay silent, so the dispatcher's 30 s record poll now reads the hold: past 20 minutes
with no refresh it rings once, `reason=held-stale`, naming the agent count, the age and what
was waited on, and the board row turns red with *stale, read that pane*. A pane that wakes and
holds again refreshes the clock. Driver case, planted: with the ceiling removed, no bell.

## Upgrade from 3.2.5

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.6 --apply`;
the dispatcher pane carries it after its next start.

# Astragentic 3.2.5

**A Compose stack every worktree shares is not released with one worktree.**
`release-worktree-resources.sh` named a stack as the worktree's by Docker's `working_dir`
label, and that label names whichever worktree last started the stack, not its owner.
nizzy-ecom measured it on 2026-10-13: the one test Postgres all Builders use had last been
recreated by a finished Builder's `make db-up`, the release read it as that worktree's, refused
the stamp, and advised `down -v`, which would have dropped every live Builder's database
(the harm AST-115 names). Labels cannot tell a shared stack from an owned one, so the project
declares them: one project name or shell glob per line in
`.astraler/project/shared-compose-projects`, read by the release and left alone. The refusal's
advice now states both cases and names the declaration. ADAPT-HARNESS §3 asks for the file
beside `cleanup-worktree.sh`. Selftest: a declared stack stamps; an undeclared one is still
refused, and the refusal names the declaration.

## Upgrade from 3.2.4

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.5 --apply`;
a project with a shared stack writes the declaration once.

# Astragentic 3.2.4

**A retired lane's late turn end rings no bell, on either path.** nizzy-ecom measured two under
3.2.2: a pane whose worktree, branch and record entry were already gone ended one more turn,
could not reach its dispatcher (that session had restarted, so the recorded address was dead),
and wrote its turn end into the record for pickup. The write recreated a stub entry with no
pane, and the dispatcher's record poll rang from it: a recap of finished work, one dispatcher
turn each. Now a pane whose entry has left the record, or names another pane, writes and sends
nothing; and the dispatcher's poll removes a stub that carries a pending turn end instead of
ringing. The selftest driver covers the dispatcher side, planted.

## Upgrade from 3.2.3

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.4 --apply`;
the dispatcher pane carries the poll guard after its next start, dispatched panes after theirs.

# Astragentic 3.2.3

**The dispatcher's "not confirmed received" chip clears when the ack arrives.** When two
sessions share a name prefix, SendMessage refuses the bare name and demands the typed form
`builder-in-92-32 [1c2d95]`. The mod keyed the send by that typed string and cleared it by the
ack's bare `from-name`, so the two never met: an adopting project measured the red chip on 6 of
6 lanes overnight, one of them a steering message the Builder had read, verified and folded into
a commit. Three chips outlived their lanes, since the state lived in the mod's memory and only a
dispatcher restart emptied it. Now the mod keys a send by the bare session name, and a send to a
name the record once held and no longer does is forgotten with the entry. The dispatched pane's
readdress rule (3.2.2) compares bare names the same way.

Selftest drives the mod under node — the engine's own TypeScript transpiles `register.tsx`, a
stub engine replays the brief, the ack and the lane's retirement — and the 3.2.2 shape is
planted: the typed-string key stays "sent" through both.

## Upgrade from 3.2.2

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.3 --apply`;
the dispatcher pane carries it after its next start (the chips are in that pane's memory).

# Astragentic 3.2.2

**A dispatched pane's written reply goes to its dispatcher, whatever name the model typed.**
The cross-session namespace is flat across every project on the machine. A nizzy-ecom Builder
answered its dispatcher's question with a SendMessage to "thomas"; another project ran a
background session named exactly that, and the reply landed there (2026-10-12). It came back
only because that project's dispatcher forwarded it, and because the mod's TURN-END had carried
the Builder's last words. The pane knows its dispatcher's address from the brief's envelope, so
the mod now (1) names that session in the pane's overlay — *your dispatcher is the session
…; "thomas" is a role, not an address* — and (2) readdresses a model send from a dispatched
pane to any name that none of its own agents carries. A team mate's name still routes within
the pane. The mod's own sends and a resident pane are untouched.

## Upgrade from 3.2.1

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.2 --apply`;
panes dispatched after the apply carry it (the mod loads at a pane's session start).

# Astragentic 3.2.1

**A tracker the shell cannot reach no longer blocks every push.** ADAPT-HARNESS tells a project
whose tracker is MCP-only (Jira, Linear through their official plugins) to write a
`tracker-state.sh` that prints `unreachable -`. `scripts/ticket-done.sh` read that answer as
"not closed" and refused the ticket, so on such a project no ticket could be stamped and the git
guard refused every push of the base — an adopting project measured it and reported it. Now
`unreachable` stamps the tracker half as UNVERIFIED, the way an absent plug does, and the push is
admitted with that stated. Selftest case; planted: the 3.2.0 script refuses, this one stamps.

**A turn end from a retired lane is dropped.** nizzy-ecom's first 3.2.0 lane rang a fourth bell
after the merge, the worktree removal and the tab close: a recap, from an entry the record no
longer held, that fell through the mod as a plain message and read like live work. A TURN-END
whose key and pane the record does not hold is consumed with a footer line; a RECEIVED from an
unknown pane still passes through.

nizzy-ecom's measurement of 3.2.0 on that lane: zero "still waiting" bells during the built-in
review (6–8 per Builder on 3.1.1); two true parks on a backgrounded test run, one handback.

## Upgrade from 3.2.0

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.1 --apply`;
restart the dispatcher's pane for the mod.

# Astragentic 3.2.0

**The bells that were not news are gone.** Two sources of wake-ups said the same thing to the
dispatcher over and over, and one of them did it through the owner's night.

- **A turn that ends while the pane's own sub-agents still run is not a turn end.** The
  built-in code-review runs its agents in the background; each one finishing woke the Builder,
  the Builder answered "still waiting", and the mod rang the dispatcher for it — twice in a row
  on one ticket (2026-10-12). The dispatched pane now asks the engine which of its agents are
  live (`$.agent.list()`) at every turn end: while any is `running`, `waiting` or `pending`, the
  TURN-END is held, the record notes `waiting_on`, and the board row reads *N agent(s) still
  running, turn end held*. The one TURN-END goes when a turn ends with nothing live. An
  aborted or errored turn is sent as it is.
- **Bells wait for the dispatcher's turn to end, and arrive as one.** A bell that lands while
  the dispatcher runs a gate pass or holds a picker for the owner is kept (the footer counts
  them) and flushed as one prompt when the turn ends. The owner slept through a picker and
  read a row of one-line "still running" answers before this.
- **The watchdog is silent about a pane the mod recorded.** Its STUCK, NEVER_STARTED and
  BLOCKED rules fired on self-reporting panes; only WATCHER_LOST read the record. Measured on
  nizzy-ecom: 26 STUCK alerts, fifteen minutes apart, through one night, for a Shaper that had
  finished and reported. A recorded pane draws no pane alert; the watchdog keeps THOMAS_CRASHED,
  the Codex/OpenCode panes and the project probe.
- **Every watchdog alert fires on the edge of its condition**: once when first seen, again only
  after a poll on which the condition was gone. The cooldown now only spaces a flapping one. A
  rate-limited alert is not marked fired, so it is retried. Planted: the 3.1.1 loop fired 7
  times in 9 seconds on a constant stall; this one fires once (selftest case).

No new script, no new plug, no new doc. `/loop` was never part of the dispatch path and stays
out of it: the dispatcher is woken by events through the mod and by the 30 s record poll.

## Upgrade from 3.1.1

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.2.0 --apply`,
then restart the dispatcher's pane (the mod loads at session start) and the workspace watchdog
(`scripts/herdr-watchdog.sh stop`, then the usual `nohup` start).

# Astragentic 3.1.1

**3.1.0 shipped a build artifact, and the adoption check could not excuse its absence.** A
`py_compile` run during the rename left `harness/scripts/__pycache__/…pyc` in the tree and it was
committed; the release carried it, `install.sh` listed it as NEW and advised an allow rule for a
file every project ignores. It is removed, `__pycache__/` and `*.pyc` are ignored in the package
(staging already drops what the package's git ignores), and `check-requirements.sh` check 3 now
reads ADAPTATION-REPORT.md for an absent payload file the way it does for a differing one: a
recorded kept-on-purpose decision clears it. Until now absence short-circuited before the report
was read, so the only way to clear the MISS was to materialise the artifact.

**Transition note for 3.1.0's rename.** A project whose own merge gate hardcodes
`scripts/check-reachability.sh` cannot take the rename in one merge: keeping the `.sh` fails
reachability check 9 (orphan), deleting it breaks the gate on the base. Bridge with one merge
whose gate runs whichever name exists, then delete the `.sh`.

## Upgrade from 3.1.0

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.1.1 --apply`;
delete `scripts/__pycache__/` if the 3.1.0 apply wrote it, or record it absent on purpose.

# Astragentic 3.1.0

**`scripts/check-reachability.sh` is `scripts/check-reachability.py`.** It has always been a
Python program; the `.sh` name cost an adaptation step ("run `bash -n` on it") and, measured
downstream on 3.0.1's fold, a project merge gate that syntax-checks every `*.sh` in a diff parsed
Python as shell and went red on every release fold. A file is named for what runs it. Every
payload reference, the installer's staging gate, `check-requirements.sh`, the READMEs, ADAPT and
the ledger's bindings follow the rename. A project that cites the old path in its own docs or
tooling (`AGENTS.md`, a gate planner) updates it on apply; `install.sh` reports the old file
under DELETED upstream.

## Upgrade from 3.0.3

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.1.0 --apply`,
then delete `scripts/check-reachability.sh` when the apply lists it as deleted upstream, and
replace the old name in any project file that cites it.

# Astragentic 3.0.3

**The version chip is on every pane, not only the dispatcher's.** 3.0.2 put `astragentic
<version>` on the dispatcher's band and the board; the owner's ask was every agent. A Builder,
Shaper or QA pane now ends its band with the same dim chip, and a resident pane shows its role
chip and the version. Read once at session start from `.astraler/state/applied-version`.

## Upgrade from 3.0.2

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.0.3 --apply`;
panes pick it up at their next start.

# Astragentic 3.0.2

**The applied version is on the band and the board.** An owner running several projects asked
to see at a glance which one is behind. The dispatcher's band carries a dim `astragentic
<version>` chip beside the branch, read from `.astraler/state/applied-version`, and
`/dispatch-board` opens with the same line. Mod only.

## Upgrade from 3.0.1

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.0.2 --apply`,
then restart the dispatcher's session.

# Astragentic 3.0.1

**No QA plan, no dispatch.** The owner's rule, stated on 3.0.0's first day and replacing the
payload's default where QA inferred a plan and capped its verdict at CONCERNS: a Builder brief is
not sent until a committed `docs/qa/plan-<slug>.md` covers the ticket. The brief names it on a
`QA plan: <path>` line; the mod refuses a brief whose `QA:` mode is not `none` without one, or
whose path does not exist in the checkout, and a brief with no `QA:` line at all. `test-design`
takes a second input for this: loose tickets with no spec — a gate's follow-ups, small fixes —
planned from each ticket's acceptance criteria and the source it cites, one section per ticket,
`QA: none — <why>` for a ticket with no surface. `qa.md` no longer describes an inferred oracle.

**The claim check reads the Builder's ticket, not any id on the line.** A Shaper brief for
`test-design` whose first line named the tickets it was planning for was refused as "not
claimed" on one of them. The check now applies to `implement` briefs only, on the ticket that
is `implement`'s argument.

Two notes from the first adoption, for projects like it: a `.gitignore` written as an allowlist
swallows a new payload skill directory, and `install.sh --apply` names it under `IGNORED` —
add the allow rule before committing; a project that wired its own marker tooling to the
`rin(gate)` kind re-homes it to `arm(slice)` / `qa(walk)`.

## Upgrade from 3.0.0

`curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.0.1 --apply`
between tickets, then ADAPT. From the next brief on, add `QA plan: docs/qa/plan-<slug>.md`
under the `QA:` line; a brief without it is refused.

# Astragentic 3.0.0

**QA and testing enter the chain of every role, and Rin leaves it.** Four roles — Thomas,
Shaper, Builder, QA — and more measured steps than five had.

## Why the major

Measured on the first adopter over a month: QA's product walk produced 75 findings in 27 walks,
five of them on surfaces the ticket had not touched — the catch no author's check can make — yet
only 4 walks left a mark at merge, the verified-clean list was three weeks stale, and the
reports lived in a temp directory that a reboot empties. Rin's milestone gate, over 20 merged
tickets, produced 15 findings the Builder's three reviews had not, of which 3 changed an outcome;
Rin's spec gate ran 0 times on the last 3 specs while the codex arm at spec scope ran on all 3
and its findings were folded. Test was the most valuable step and the least held; Rin's two jobs
were already being done elsewhere.

## The chain

```
Shaper   align → spec → arm:spec → test-design → tickets
Builder  implement → tdd (+ atdd) → review:matt → review:built-in (+ ux) → simplify → arm
Thomas   handback → QA (walk | probe | verify, by the ticket's surface) → merge → ticket-done
         slice close → arm:slice + adversarial fan-out → release
```

**`test-design` (Shaper, before tickets).** From the finalized spec, Murat's method produces
`docs/qa/plan-<slug>.md`: journeys, endpoints and jobs with risk P0–P3, the mandatory checks per
mode, and each ticket's cases. The cases ride into the ticket's brief. The plan is written
before a line of code, so a later change is walked against what the product was meant to do.

**QA is one plan with three ways to run it**, chosen by the ticket's surface: `walk` for UI
(journeys; numbers agreeing on every screen that shows a concept; deeplinks opening the exact
record; end-of-journey links reaching their target — the owner's three measured production
defect classes, as mandatory checklist items), `probe` for an API or service (contract, status
codes, error paths, permission-denied paths, data after the call), `verify` for a job or
pipeline (it ran, data landed, logs clean, numbers agree with the source). A ticket with no
user-visible surface and no endpoint is not skipped; it gets the mode its surface has. The
report is a trace matrix — plan item → coverage → result — with a verdict PASS / CONCERNS /
FAIL and COVERAGE GAPS, committed under `.scratch/qa/` (a plug may redirect it), never left in
a temp directory. The verified-clean list is rebuilt at every full walk with its SHA.

**Builder gains two optional steps**: `atdd`, red acceptance tests from the ticket's criteria
before implementation (level chosen per stack, never duplicating `tdd`), and for a UI ticket a
read-only `bmad-ux audit` before handback. Both are named with a reason when skipped.

**The station owes QA and says so.** A Builder's brief carries `QA: walk|probe|verify|none —
<why>`; the mod records it, the dispatcher's board shows `qa ○ walk` until a QA pane keyed
`qa:<key>` ends a turn after the Builder's last, and a merge without it carries a red note.
QA panes are recorded under `qa:<key>` so they never overwrite the Builder's entry. The band
on a Shaper pane shows `test-design` and `arm:spec`; on a Builder pane `atdd` and `ux` as
dim optional chips; on a QA pane its mode.

**A wait that cannot end is refused.** Four Builders in a row, two with the brief saying the
rule in so many words, waited on backgrounded work with a loop that never exits: a name-keyed
wait (`until ! pgrep -f <name>` matches its own shell's argv; `until ! ps | grep <name>` matches
a sibling) or a body with no sleep (`do :; done` at full CPU). Each parked the pane for ten
minutes and was found by a person. The mod refuses the shape in any dispatched pane, records the
refusal, and the deny carries the wait that works: `cmd & pid=$!; while kill -0 $pid 2>/dev/null;
do sleep 10; done; wait $pid`. Ten shapes tested, the four measured ones among them; `for`,
`while read`, `while kill -0 … sleep` and a plain `sleep` pass.

**The worktree setup plug keys on the worktree, not the call.** `git worktree add … && herdr
agent start …` in one call exited 1 on the later command with the worktree already created, and
the plug never ran; a Builder found its worktree unseeded mid-ticket. The plug now runs when the
worktree exists at the parsed path, whatever the rest of the call returned.

**Rin is removed.** The spec gate is the arm the Shaper fires over the finalized spec. The
slice gate is Thomas firing the slice arm plus one read-only adversarial fan-out
(`astragentic-dispatch:bmad-reviewer`, distilled from BMAD's adversarial and edge-case
reviewers), folded together on the slice's marker. The gate mechanics that lived in
`review-with-rin` (gate worktree, pane, collection) move to `dispatch-ticket/GATE.md`. The
`rin(gate)` marker kind is gone; `qa(walk)` covers all three QA modes with `Mode:` in its body.

## Upgrade from 2.22.2

1. `curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 3.0.0 --apply`
   in the project's root, between tickets, then run ADAPT.
2. Delete your `rin` row from `orchestrator.md` and any `rin:` tab label convention; relabel
   nothing else.
3. Write `docs/qa/plan-<slug>.md` for the current spec with `test-design` before the next
   ticket is cut; add `QA: <mode> — <why>` to every Builder brief from now on.
4. Move existing QA reports out of the temp directory into `.scratch/qa/` if you want them
   kept; the next full walk rebuilds the verified-clean list.

# Astragentic 2.22.2

**Every dispatched pane shows its steps, not only the Builder's.** The owner's ask: see on a
Shaper or Rin pane which step it is at, so a dropped step shows as a gap in the order. The mod
records skill calls for every dispatched role and the band renders one step list per role —
Builder: implement · tdd · review:matt · review:built-in · simplify · arm; Shaper: align
(`grill-with-docs`) · spec (`to-spec`) · tickets (`to-tickets`); Rin: review:matt. QA walks the
product and calls no skill, so its band is the role chip. `TURN-END` carries `Skills run:` for
every role. The gates are unchanged: they hold the Builder only.

## Upgrade from 2.22.1

Run the one-liner with `--apply` between tickets; panes pick the mod up at their next start.

# Astragentic 2.22.1

**The READMEs describe installing and upgrading the way it is now done.** Phase 1 of
Installation is the `get.sh` one-liner in the project's root — latest, pinned, `--plan`,
`--apply` — with what `--apply` keeps, merges and lists for Phase 2, and the package-checkout
form named as the same thing fetched by hand. A new **Upgrading** section gives the three
commands (read `applied-version`, `latest --apply`, run ADAPT) and the three things an upgrade
does not do: change a running pane, touch the project's layer, or announce that a newer tag
exists. `install.sh` now keeps the two new version-bearing README lines current along with the
badge and the ADAPT path. Both languages.

## Upgrade from 2.22.0

Nothing in the payload changes.

# Astragentic 2.22.0

**A project pulls its own release.** Until now every install and upgrade ran from the package's
checkout, pointed at the project: a second repository on the machine and a person standing
between the two. `get.sh` at the package root is the one-liner the well-known tools use, run in
the project's root:

```bash
curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash
curl -fsSL https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh | bash -s -- 2.22.0 --apply
```

It resolves `latest` from the remote's release tags (or takes a pinned version), clones that tag
into `~/.cache/astragentic/<version>/`, refuses a cache whose `VERSION` disagrees, and runs
**that release's own** `install.sh` against the current directory — so staging, the three-way
arbitration and the hook merge are the ones the release shipped with, never a newer installer
reading an older payload. By default it stages only and prints the ADAPT instruction; `--apply`
and `--plan` pass through. `ASTRAGENTIC_REPO` and `ASTRAGENTIC_CACHE` override the source and
the cache. Verified: a fresh clone from GitHub of the latest tag stages; a pinned `--apply`
stamps `applied-version`; an unknown tag is refused. Both READMEs' Quickstart start with it.

## Upgrade from 2.21.6

Nothing in the payload changes. From this release on, upgrade from inside the project with the
one-liner above; the package checkout is no longer needed on the project's machine.

# Astragentic 2.21.6

**2.21.5's merge did not read the previous release, so it merged what it should only have
reported.** The path to the prior release's `settings.json` was joined with a second `harness/`
segment, the file was never found, and an event the previous release shipped and the project had
removed was merged back in. 2.21.5's notes claimed the opposite; the plant that would have shown
it was read wrongly. The path is fixed and the plant now shows the split: a previously shipped
event stays an `ACTION`, the two events and the guard script the project never had are merged.

## Upgrade from 2.21.5

Nothing in the payload changes; use this package's `install.sh` for the next apply.

# Astragentic 2.21.5

**`install.sh --apply` merges the hooks a project has never had.** On a greenfield install Claude
Code had already written `.claude/settings.json` (permissions), so the installer read the file
as owner-kept, reported all four hook events and three hook scripts missing, and the adapting
agent handed the owner the merge as a to-do: *copy the entries from the release*. Until it is
done, no guard, no contract re-arm, no tracker status, no worktree release fires, and nothing
says so again.

The rule that decides what the installer may touch: an event, or a hook script under an event,
that is absent from the project's file **and** from the previously applied release (or there is
no previous release) cannot be the owner's deliberate removal — the project never received it.
Those are merged additively, every owner key and every existing hook entry untouched, and each
addition is named under `MERGED`. What a previous release did ship and the project lacks may be
a removal, so it stays an `ACTION` for ADAPT-HARNESS §4's reader, who now must decide it and do
it rather than hand it back. Verified: a file with permissions, `enabledPlugins` and one custom
PreToolUse hook gains the three events and the guard script, keeps everything of its own, and a
second apply changes nothing; a planted "previous release had it, project does not" case is
reported, not merged.

## Upgrade from 2.21.4

Run `./install.sh <target> --apply` from this package once more; it merges what the earlier
apply only reported. Nothing in the payload changes.

# Astragentic 2.21.4

**The tdd gate judges commits in the Builder's worktree, not every commit the Builder makes.**
The first recorded refusal (2.21.2 did its job) was a fixture commit in a throwaway clone under
`/tmp`: a Builder building a RED mutation fixture for a planner selftest, twelve seconds before
it ran `tdd` on its own. No harm, wrong reason. The gate now follows `cd` across the call's
segments and `-C` on the command, and refuses only a content commit whose place resolves inside
the pane's recorded worktree. A place it cannot read — `cd $X`, `-C "$D"`, `~` — is gated, so
a variable is not a way around it; only a commit at a readable path outside the worktree is
let through. Ten shapes tested, the measured one among them.

## Upgrade from 2.21.3

Copy `harness/.claude/skills/astragentic-dispatch/`, or run `./install.sh <target> --apply`.

# Astragentic 2.21.3

**The worktree-add trigger matched `git worktree list`.** Measured on the 2.21.2 apply turn: a
Bash call holding `git worktree list | grep -c …` was read as a `worktree add`, the path parse
fell through to the first word, and the result carried *setup-worktree.sh FAILED … do not
dispatch into it* for a worktree named `git`. Harmless there; on a dispatch turn a false "do not
dispatch" would stop a correct one. The trigger now requires the word `add` immediately after
`worktree`, the parse stops when it finds no `add`, and the plug runs only for a path that
exists. Five shapes tested, including the one measured.

## Upgrade from 2.21.2

Copy `harness/.claude/skills/astragentic-dispatch/`, or run `./install.sh <target> --apply`.

# Astragentic 2.21.2

**Three things the first ticket under the gates measured.**

**A refusal leaves a trace.** The first gated lane could say its steps ended up in order, not
whether a gate had fired: the record carried skill times and no refusal events. Each refusal
(`tdd-gate`, `arm-gate`) is now appended to the pane's record entry under `refusals` with its
time and what was refused, written to `/tmp/harness-hook-events.log`, and shown as a red chip
on the Builder's band for two minutes.

**The reap no longer kills its own chain.** `git worktree remove` run from a Bash whose
persisted cwd was inside that worktree made `reap-worktree-processes.sh` find its own parent
rooted there and kill it; the removal was refused and succeeded only from the repo root. The
script walks its own ppid chain to init before matching and skips every pid on it, with a
`SKIP … own process chain` line. Verified: run from inside a throwaway worktree with a
background process rooted there, the chain is skipped and the process is reaped, exit 0.

**Several `TURN-END`s per ticket is correct**, and `dispatch-ticket-claude` says so: a Builder
parks while its review sub-agents and the arm run, then resumes; eight bells for one ticket
were each a true turn end, `Skills run:` growing across them. Read the last one.

## Upgrade from 2.21.1

Copy `harness/.claude/skills/astragentic-dispatch/`, `harness/scripts/reap-worktree-processes.sh`
and `dispatch-ticket-claude/SKILL.md`, or run `./install.sh <target> --apply`.

# Astragentic 2.21.1

**The bands are pills.** A terminal has no CSS; what it has is a Text with a background, so each
fact on a band is one chip. In a Builder pane: the role and ticket in the Claude colour, then one
chip per flow step — green `✓` for a step that ran, yellow `▶` for the step in progress, grey
`n/a` for one the brief exempted, dim `○` for the rest. In the dispatcher's session: the branch
chip, one chip per live dispatch coloured by state (working green, sent yellow, ended grey, an
alarm red), and the project's status line dim at the end. Red stays reserved for what needs a
person.

**Registration is a toast, not a status line.** *dispatched builder TRA-123 — recorded tab …,
pane …* sat in the status line for the life of the pane; it is a one-time fact, and the band's
first chip carries the role and key. It is now a toast at session start. The status line keeps
only errors (an unreadable record, an undelivered turn end).

## Upgrade from 2.21.0

Copy `harness/.claude/skills/astragentic-dispatch/`, or run `./install.sh <target> --apply`. A
session with hot reload on takes it live; others at their next start.

# Astragentic 2.21.0

**Two steps of the Builder flow are refused, not noted.** The first two real dispatches after
the `FLOW:` line shipped measured the line's limit: one Builder skipped `tdd`, the other the
built-in `code-review`, neither named n/a, and the merge note made each visible only after the
fact. So the Builder's pane now refuses the first content commit until
`mattpocock-skills:tdd` is in its record, and the arm (`codex-arm`, `codex-claude-arm`) until
the built-in `code-review` is. Empty commits (markers) pass. The exemption is the dispatcher's
and travels in the brief — a line `TDD: n/a — <why>` or `REVIEW: n/a — <why>` — read from the
brief the mod delivers, never from the Builder's handback; a steering message cannot change it
and a fenced example cannot grant it. The commit gate reads every simple command in the call,
heredoc bodies included, with `-c`/`-C` options skipped and `--allow-empty` honoured only as a
whole word on that same command; twelve bypass shapes from the Codex gate are each refused.

**The Builder's band shows the step it is at.** Above the prompt in a Builder pane:
`flow TRA-123: ✓ implement · ✓ tdd · ○ review:matt · ○ review:built-in · ○ simplify · ○ arm`,
from the same record the gates read, `n/a` where the brief exempted a step. The owner's ask:
a person watching the pane sees the step without reading the transcript.

**A turn end with no address is still recorded.** A gate pane in auto mode ended its turn and
nothing reached the dispatcher: its brief had been typed in by hand, so the mod never learned
whom to tell. The record is written whenever there is no address, and the dispatcher's poll
wakes from it.

**Two worktree asks from the first adopter.** `.astraler/project/setup-worktree.sh <path>` runs
right after a successful `git worktree add` (quoted paths and `-C` honoured; a failure is named
in the result and the worktree is not to be dispatched into), mirroring the release plug at
removal. `git worktree remove /p; …` no longer blames the path: an unquoted token loses the
operator glued to it, a quoted one is taken as written, and the refusal says to run it as the
only command in the call.

Two bare names in the payload that meant Matt's review now say `mattpocock-skills:code-review`.
Measured on this machine: the Skill tool resolves bare `code-review` to Claude Code's built-in,
so 1.3.1's `implement`, which calls the bare word, never reaches Matt's review; the `FLOW:` line
names both.

## Upgrade from 2.20.5

Copy `harness/`, or run `./install.sh <target> --apply`. The mod, `builder.md`,
`builder-claude.md`, `.claude/agents/builder.md` and `dispatch-ticket-claude` change. Running
panes pick the mod up at their next session start. Add `TDD: n/a — <why>` to a brief for a
docs-only ticket, or the first commit is refused.

# Astragentic 2.20.5

**A blocked turn end is red on both screens.** 2.20.4 carried an undelivered `TURN-END` through
the record; the owner asked why the pane does not simply say so in red and let a person fix the
mode. A mod cannot read its session's permission mode, but it does see the send fail and why,
so now: the dispatched pane shows a red line above its prompt, *TURN-END not delivered … press
shift+tab until this pane is in bypass-permissions mode*, until a later send lands; and the
dispatcher's band turns red with *turn end read from record: its message was blocked, check
that pane mode*. The record path stays, so the wake does not depend on anyone looking.

## Upgrade from 2.20.4

Copy `harness/.claude/skills/astragentic-dispatch/`, or run `./install.sh <target> --apply`.
Running panes pick it up at their next session start.

# Astragentic 2.20.4

**A turn end the pane cannot send still reaches the dispatcher, from the record, within 30 s.**
First measured defect of the first real 2.20 dispatch: a Shaper pane toggled into auto mode had
its `TURN-END` SendMessage classified with no verdict, the pane's footer said so, and nothing
reached the dispatcher — the owner noticed ten minutes later. The message path can be closed by
things outside the mod (permission mode, a held cross-session delivery), so the record is now
the second path: a pane whose send fails writes the turn end into its own record entry, and the
dispatcher's mod, which already reads the record every 30 s, submits the same wake prompt from
there, once, marked *read from the record*. A real `TURN-END` arriving later clears the entry.
`dispatch-ticket-claude` says not to toggle a dispatched pane's permission mode.

## Upgrade from 2.20.3

Copy `harness/.claude/skills/astragentic-dispatch/` and `dispatch-ticket-claude/SKILL.md`, or
run `./install.sh <target> --apply`. Panes already running keep the old mod until their next
session start.

# Astragentic 2.20.3

**The package no longer ships what its own git ignores.** When a session loads the dispatch mod,
the engine writes `.claude-plugin/types/` beside it with its own `.gitignore`; `cp -R` staged
those five files anyway, and the 2.20.2 adopter's installer reported them as "ignored by your
project" — ignored by the release's own rule, never meant to ship. Staging now removes every
path the package's git lists as ignored under the payload, which is the general form of the
`.opencode` residue rule 2.7.x wrote by hand. Verified: a fresh stage carries `plugin.json`
alone under `.claude-plugin/`, and `--apply` on a fresh target names no ignored path.

## Upgrade from 2.20.2

Nothing to apply; the change is in `install.sh`. A project that took 2.20.2 may delete
`.claude/skills/astragentic-dispatch/.claude-plugin/types/` if the apply wrote it.

# Astragentic 2.20.2

**2.20.1's installer died after its summary, before the stamp. Do not apply 2.20.1.** The
ignored-paths check added there ran `git check-ignore` inside a command substitution under
`set -e`; check-ignore answers 1 for every path that is not ignored, which is the normal case,
so `--apply` exited 1 after printing `new … · updated …` and never wrote `applied-version`. The
payload was fine; only `install.sh` was broken. Selftest passed it because its apply case read
the output strings and never the exit status; it now requires exit 0 and the stamp, and that
case fails on 2.20.1's installer.

## Upgrade from 2.20.0 or 2.20.1

Run `./install.sh <target> --apply` from this package (the installer is the package's own).
A 2.20.1 apply that was attempted left the files in place and the stamp unwritten; re-running
from 2.20.2 writes nothing new and stamps.

# Astragentic 2.20.1

**Two findings from the 2.20.0 adoption, one of them a claim 2.20.0 made and did not keep.**

**Reachability check 9 now reads the dispatch mod as an execution surface.** `ledger-rules.py`
is called from the mod's `register.tsx` and from nothing else, so on a pristine payload check 9
reported it an orphan; before the project restored its payload files, a substring in project
prose had hidden that. The mod's hooks modules join the execution surfaces, with `//` comment
lines dropped the way `#` lines are. `selftest.sh` is declared package-only: `install.sh` runs
it as the staging gate, no project calls it, and in a project it is not under test. 2.20.0's
upgrade message to the first adopter said this was in; it was not, and the adopter's own check
caught it.

**`install.sh --apply` names NEW payload paths the project's `.gitignore` swallows.** A new
skill written under an ignore rule with per-name exceptions is on disk, uncommitted and absent
from every worktree, and nothing said so until `check-requirements.sh` ran after the merge.
The apply summary now lists each such path with the allow rule to add. Verified by planting an
`.agents/skills/*` rule: both new skills named.

## Upgrade from 2.20.0

Copy `harness/scripts/check-reachability.sh`; `install.sh` is the package's own and needs no
copy. Or run `./install.sh <target> --apply`.

# Astragentic 2.20.0

**The first project to reach drift zero handed back two months of measured fixes, and this
release takes them.** After 2.19.1 the downstream project moved its own rules into overlays
and restored thirteen payload files byte for byte; what remained on its drift manifest was
five scripts it had fixed and could not stop fixing, and five rules it had nowhere to put. Both
halves land here, so that project's manifest can reach zero and the next project does not
re-buy the same defects.

## Six plug points in `.astraler/project/`

A payload script asks the project a question and the project answers in a file no release
overwrites. New in 2.20.0:

| Plug | Read by | What the project puts there |
|---|---|---|
| `marker-kinds.json` | `check-simplify-markers.sh` | extra required fields or flags per marker kind, merged per field as a union: a project can tighten a kind, never loosen it |
| `marker-output-check.sh <sha> <subject> <path>` | same | the project's rule for an `Output:` path (directory, naming, non-empty); exit 0 passes, anything else stops quoting the reason; absent while a kind needs it is a STOP |
| `marker-evidence-paths.txt` | same | globs whose changes alone do not break the covers-head rule (an arm log committed after the marker) |
| `watchdog-probe.sh` | `herdr-watchdog.sh` | run every poll, printing `TYPE\|key\|details` lines that become alerts through the watchdog's own path; a failing probe is one WARN, never silence |
| `role-budgets.txt` | `docs-staleness-audit.sh` | `role words reason` lines raising a contract's word budget for the project's additions; the source of the budget prints on the line |
| `status-line.sh` | the dispatch mod | one line for the band above the prompt: tracker counts, who holds the gate token, whatever the project measured it needs on screen |

## The marker gate, rewritten from 560 merges of evidence

`check-simplify-markers.sh` grows from four rules to nine, each one closing a shape the
downstream project measured: cadence numbers are labelled (an unlabelled `origin/main~60` was
reported as a 60-merge backlog; it was 9); fields are read from per-paragraph field runs, so
wrapped prose no longer reads as a field (three Builders stopped on it); a field pushed out of
its run by a wrap is reported as that, not as absent; `Supersedes:` is validated on every kind
(three fabricated values passed green on one branch, a 560-merge sweep found five historical
fabrications and no false positives); the chain resolves regardless of `economy`; the
covers-head rule compares trees, not commit counts (an empty arm commit refused a merge);
`Reviewed:` must be reachable even under `Unreviewed-delta:` (20 of 80 were not); `Range:`
endpoints must be reachable (22 of 77 were stranded); and the covers-head STOP names the fold
re-run (four refusals across three Builders in one shift, all following the documented loop).
The field parser ships at `scripts/lib/marker_field_parser.py`, resolved from the script's own
path. Verified by planting eleven defects, each named.

**The covers-head STOP that six Builders hit is gone, and the STOP that remains has one
answer.** Under the old rule a call naming both `simplify(increment)` and `arm(ticket)` could
never pass, because the receipt is always the later commit. Rule 5 now compares trees, so the
empty receipt leaves simplify covered. A content-bearing commit above a marker still stops the
merge, and `MARKERS.md` now says the only answers: the fold re-run and a fresh marker, or a
committed arm log declared in `marker-evidence-paths.txt`. Never an explanation. `rin(gate)`
and `qa(walk)` markers stack and are exempt from the head check.

## The watcher, the guard, the audit

The watcher touches a heartbeat every iteration and the watchdog reads a heartbeat under 300 s
as a second liveness probe after `pgrep`: two false `WATCHER_LOST` in twenty minutes were a
`pgrep` match failing on a live watcher. `hook-git-guard.py` blanks quoted spans before deciding
readability, keeping `$(` and backticks inside double quotes unreadable: 20 of 126 base pushes
had gone unjudged, 13 of them for a `(` inside an echo string, and one unstamped merge reached
the base. Selftest carries one case each way.

## The band, residents, and the picker

**The dispatcher's band is always on**: `⎇ <branch> · dispatch: … · <status-line.sh>`. The
tracker table had been injected into context at session start and shown nowhere; the branch
was asked for by hand; two gate runs collided while nobody could see who held the token.
**A tab labelled `resident:<name>`** is recorded, shown on the board and refused a close —
resident panes were the ones with the most context to lose and the only ones a wrong close
could not be refused. **`AskUserQuestion` is refused in a dispatched pane**: no human is there,
and a picker blocked turns after the contract had banned it in prose.

## Prose that the measurements changed

`codex-arm` defines the log it tees to (both `$OUT` and the `tee` were used undefined; four
logs lost) and runs one way, `--background` with short foreground polls, where it had said both
bell and poll (~47 minutes lost on a job dead for ~44). `codex-claude-arm` captures `claude -p`
output into a tracked file. `MARKERS.md` carries the meaning of `Tests:` (two Builders read it
opposite ways). `builder.md`: a fork is a source, never a gate (41 minutes parked on fork
pings); the fold re-run is a named step. `thomas.md`: fetch and prove the base before cutting a
worktree (three Builders branched 29 commits behind); a merge-mechanics list in
`dispatch-ticket` (never background merge+gate, never read status through a pipe, pin the SHA,
`--diff-filter=U` empty, frozen means the tree, never merge on an explained-away failure); the
watchdog lock is a hint, not a census (two watchdogs alive at 8h57m and 7d11h); the cleanup
line matches the mod. `dispatch-ticket`: `ctx %` as the delivery receipt, first-arm versus
re-arm `start_max_s`, a read-only fork's brief forbids the act, the `ADDRESSED TO:` line, and
one answer on how a brief travels per runtime.

`check-reachability.sh` learns that a shipped mod's `agents/*.md` are resolvable names, and
`check-requirements.sh` stops reading a script's closing prose as a cannot-run verdict.

## Upgrade from 2.19.1

1. Copy `harness/`, or run `./install.sh <target> --apply`. Six scripts, the mod, two role
   contracts and five skill files change; `scripts/lib/` is new.
2. If the project carried its own fixes to `check-simplify-markers.sh`, `herdr-watchdog.sh`,
   `herdr-watch-terminal.sh` or `hook-git-guard.py`, take the payload copies and express what
   was project-specific in the plugs above. The drift manifest should reach zero.
3. Label resident panes `resident:<name>` before their next launch; write `status-line.sh`
   if the band should carry more than branch and dispatches.

# Astragentic 2.19.1

**Two findings from the first 2.19.0 adoption, both carried upstream rather than patched again
downstream.**

**`check-requirements.sh` read a script's prose as its verdict, backwards.** The liveness check
runs four payload scripts and searched their whole output for `cannot`; `check-reachability.sh`'s
closing paragraph says *"what check 10 still cannot do"*, so a green run was reported as "does
not run in this project's layout" and a run with real findings, which exits before that
paragraph, read as healthy. The downstream project fixed it on 2026-09-21 and carried the fix
through three upgrades as a drift entry. The match is now anchored to the first 40 characters of
a line, where a genuine cannot-operate message sits and prose never does. Verified on three
outputs: green reachability with the paragraph → no trigger; a stub printing `cannot find role
contracts` → MISS quoting that line; a stale-index STOP → MISS.

**`core.hooksPath` is now checked live, not just resolved.** It is machine-local config that
replaces `.git/hooks` entirely; set and pointing at a missing directory or non-executable files,
every git hook is dead silently. The check reports a missing directory and names each
non-executable file. The pre-push wiring check is unchanged.

## Upgrade from 2.19.0

Copy `check-requirements.sh` (it lands at `scripts/check-requirements.sh` in an adapted
project), or run `./install.sh <target> --apply`. A project carrying its own fix of the first
finding can drop that drift entry.

# Astragentic 2.19.0

**The BMAD role kit moves into the payload, as advisers with a fixed seat.** `docs/bmad-distilled/`
has been a kit the owner pasted into a prompt by hand. Six of its roles now ship as agents of the
dispatch plugin — `astragentic-dispatch:bmad-mary`, `bmad-john`, `bmad-sally`, `bmad-winston`,
`bmad-murat`, `bmad-paige` — rewritten rather than copied: Winston and Murat speak the method's
own vocabulary (module, interface, depth, seam, "the interface is the test surface"), every
persona advises and never writes, commits, arms, merges or messages anyone but its caller, and
every capability that duplicates a Matt Pocock skill is cut (Amelia, the BMB builder, John's
epics, Winston's spec, retrospective). Measured 2026-10-09 on Claude Code 2.1.294: a plugin's
`agents/*.md` declare subagent types the Agent tool can spawn, and the persona's system prompt
reaches the spawned agent.

Two skills reach them.

**`bmad-party <topic>`, owner-invoked.** Spawns the cast as a **team of peer agents**, not
subagents: each persona is one named teammate kept for the whole party, so a voice remembers the
round before and holds its position. The host session runs rounds over SendMessage and weaves
the replies into one conversation in the personas' own words, does not mediate, and pulls the
owner in. It ends when the owner says so, and every teammate is stopped by name. It produces
positions, never artifacts: a conclusion that should become work goes through the Shaper.

**`bmad-ux audit|polish|upgrade <surface>`.** Sally's pass on one surface against the project's
`DESIGN.md` and `EXPERIENCE.md` spines, rendered rather than read from a diff. In the session as
a lens, or fanned out read-only in a worktree from a Builder or QA mid-ticket. Findings with the
evidence each rests on; never a verdict, never a change. QA's contract names it for a surface
that reads wrong when the guidelines do not say why.

**Two rules keep them from competing with the method.** Every name carries the `bmad-` prefix and
is called in full, so no word resolves to two skills (the `code-review` lesson). And no persona
replaces a step of the Builder flow or runs `to-spec`, `to-tickets`, `retro` or `research`
itself: when its advice needs one, it names the skill and hands back. The mod's `skills_run`
record shows which personas are called; one that is never called is dropped in a later release.

## Upgrade from 2.18.1

Copy `harness/`, or run `./install.sh <target> --apply`. The plugin gains `agents/`, the payload
gains two skills, and `qa.md` gains one Load row. Nothing to wire; `/bmad-party` and `/bmad-ux`
are available in the next session.

# Astragentic 2.18.1

**The ledger index was stale in 2.18.0, and staging refuses a stale index.** 2.18.0 repointed
two `Bound:` lines in the ledger and did not regenerate `INDEX.md`; `install.sh` runs
`ledger-index.sh --check` at staging and stopped on it. The index is regenerated here. Nothing
else in the payload changes.

**The plugin floor is reachable now.** The `claude-plugins-official` marketplace pins
`mattpocock-skills` at 1.2.3 by commit and reports it as latest, so the 1.3.1 floor 2.17.0 set
could not be met from the marketplace the docs named. The install step now points at Matt's own
marketplace: `claude plugin marketplace add mattpocock/skills`, then
`claude plugin install mattpocock-skills@mattpocock`, and uninstall the official copy so one
name does not resolve to two plugins. The plugin name and the `mattpocock-skills:` prefix are
unchanged. Measured 2026-10-09: with 1.3.1 installed, every reachability check passes and
selftest is clean.

## Upgrade from 2.18.0

Copy `harness/.agents/memory/INDEX.md`, or run `./install.sh <target> --apply`. Install the
plugin as above if `check-requirements.sh` reports the floor unmet.

# Astragentic 2.18.0

**The Builder flow is read from what ran, not from what the handback says ran.** Measured
downstream on 44 Builder transcripts: `implement` ran 44/44, `tdd` 0/44, Matt's `code-review`
6/44. `implement` points at both skills in prose, and a Builder with no keyboard read the
pointers as prose. On plugin 1.3.1 the pointer is the bare word `code-review`, which Matt's
skill and Claude Code's built-in both answer to, so one of the two reviews never runs either
way.

Two changes close it, one on each side of the brief.

**The brief carries a `FLOW:` line** of qualified Skill names, in order: `mattpocock-skills:tdd`
→ `mattpocock-skills:code-review` → built-in `code-review` → `simplify` → `arm(ticket)`. A step
that cannot apply is named in the handback with its reason (`TDD: n/a — <why>`). `builder.md`'s
phase table and loop name the same order; `builder-claude.md` carries the built-in review's
invocation; the Codex and OpenCode supplements record it SKIPPED, as `simplify` already is.

**The dispatch mod records every Skill call the Builder's pane makes**, at the moment the
engine expands the skill (`skill.prompt`). Measured 2026-10-09 on Claude Code 2.1.294: a plugin
skill arrives qualified, a built-in bare, so the two reviews that share a word are told apart.
`TURN-END` carries `Skills run: …`, and a merge names the steps with no record in its result:
*"ABC-123 merged with no record of: tdd, built-in code-review"*. A note, not a refusal, because
the mod cannot read a handback's `n/a` reason. Only a pane the mod registered is judged; a Codex
or OpenCode Builder keeps the marker script as its evidence. This is the first step away from
the `Pass:` line, which anyone can type, as the proof a pass ran.

**The shared dispatch protocol now says what the mod already does.** Three sections of
`dispatch-ticket` described steps by hand that the mod had taken over in 2.14 and 2.15 — the
dispatch record, the payload-committed check, the per-turn watch — with no word that it had.
Each now opens with what the mod does on a Claude root and what stays yours there, and keeps the
manual form for Codex and OpenCode. The workspace watchdog stays a gate on every runtime: it
covers the one thing a pane cannot report, its own death.

**The project gets a place for its own rules that no release overwrites.** A downstream
project counted 64 payload files it had edited in place and had to re-apply after every
upgrade, with a drift script that could only report the loss. `.astraler/project/overlays/`
closes that: `overlays/<role>.md` is appended to the role's system prompt by the dispatch mod,
on every render and through compaction, and `overlays/dispatch-brief.md` is appended to every
brief the mod sends. Measured 2026-10-09 on Claude Code 2.1.294: a `prompt.compose` section
added by the mod was read by the model on the first turn. The dispatcher's own session reads
`overlays/thomas.md`. An overlay adds to the contract and never contradicts it; the shape is in
ADAPT-HARNESS §3. The plugs already in that directory are unchanged.

**The launcher takes an advisor.** `orchestrator.md`'s Active assignments table has an
`Advisor` column, Claude only, carried as `--advisor <value>` on the launch line when set. The
default pairs the two Sonnet roles, Builder and QA, with `opus`, and the three Opus roles
with `fable`, the only model that ranks above them. Fable bills to usage credits and needs the
owner's one-time consent (`/model fable`); until it is given, a `fable` row launches without an
advisor and says so.
The Builder supplement says when to consult it. Not yet measured through `herdr agent start`;
the first launch is the measurement.

Smaller: `builder.md` no longer restates `code-review`'s two axes and its fallback, which 1.3.1's
skill carries itself. Two ledger entries asserted a live `Bound:` to an `AGENTS.md` that is gone;
both now say so, and reachability check 10 is clean. Claude Code floor moves to **2.1.294**, the
build `skill.prompt` was measured on.

## Upgrade from 2.17.0

1. Claude Code 2.1.294 or later, plugin 1.3.1 or later.
2. Copy `harness/`, or run `./install.sh <target> --apply`. The mod, `dispatch-ticket`,
   `dispatch-ticket-claude` and the four Builder files change.
3. Add the `FLOW:` line to the next brief; `dispatch-ticket` § "The brief carries the build flow"
   has the form.
4. `orchestrator.md` is scaffold and is never overwritten: add the `Advisor` column to your
   Active assignments table by hand (ADAPT §4 has the defaults). While the table exists without
   the column the mod refuses every brief; a table it cannot find is `check-requirements.sh`'s
   MISS, not the mod's. A blank cell is a row with no advisor.
5. Move the project's own rules out of payload files into `.astraler/project/overlays/`
   (`builder.md`, `thomas.md`, `dispatch-brief.md`, …), then re-apply the payload clean. The
   drift manifest should come out empty. Overlays reach Claude sessions only: a role whose row
   runs on Codex or opencode reads none, so a project with such a row keeps that role's rules
   where that runtime reads them.

# Astragentic 2.17.0

**`mattpocock-skills` 1.3 renamed the glossary, and a harness on the old name writes a file
nobody reads.** 1.3 renamed `CONTEXT.md` to `GLOSSARY.md` and `CONTEXT-MAP.md` to
`GLOSSARY-MAP.md`. Every plugin skill that reads it looks for the new names only. So
`bootstrap-glossary` kept seeding a `CONTEXT.md` that `domain-modeling`, `grill-with-docs`,
`tdd` and the rest no longer opened, and nothing reported it. The skill now writes `GLOSSARY.md`,
follows `GLOSSARY-FORMAT.md`, and keeps its review state in `docs/agents/GLOSSARY-review.md`.
The contracts, the reachability registry and ADAPT-HARNESS follow the same names. The format
itself did not change.

The plugin floor moves to **1.3.1**. The rename has no compatible middle: a harness writing
`GLOSSARY.md` on 1.2.3 is as unread as the reverse. `check-requirements.sh` and
ADAPT-HARNESS §2 now refuse anything older.

1.3 also deleted `resolving-merge-conflicts`. The Builder contract routed a drifted branch to
it. That row is gone, and the Builder resolves the conflict itself. The note warning that
`implement` names its sub-skills in slash form is gone too, because 1.3's `implement` calls them
through the Skill tool. Check 4's fallback list drops the deleted skill and adds the three new
ones: `implement-spec`, `pr` and `retro`.

The README Quickstart had drifted to 2.16.1 (English) and 2.13.0 (Vietnamese). `install.sh`
already rewrites the version badge and the Quickstart path from `VERSION`, but only in
`README.md`. The Vietnamese README was never in that loop. Both are now.

## Upgrade from 2.16.2

1. Update the plugin to 1.3.1 or later before applying: `claude plugin marketplace update
   claude-plugins-official`, then `claude plugin update mattpocock-skills@claude-plugins-official`,
   then restart.
2. Copy `harness/`, or run `./install.sh <target> --apply`.
3. Move the glossary in **one commit, with no ticket in flight**: `git mv CONTEXT.md GLOSSARY.md`,
   plus `CONTEXT-MAP.md` → `GLOSSARY-MAP.md`, any per-context `CONTEXT.md` and
   `docs/agents/CONTEXT-review.md` → `docs/agents/GLOSSARY-review.md`. In the same commit, replace
   the old names in `docs/agents/domain.md` and in the `## Agent skills` block of `AGENTS.md` or
   `CLAUDE.md`. A worktree cut before this commit lands creates an empty `GLOSSARY.md` beside the
   old file.

# Astragentic 2.16.2

**The dispatch mod refused text that only quoted a command.** Reported by the reviewer of the
first adoption: Thomas wrote a ledger entry with `cat > … <<'EOF'`, and its body quoted
`git worktree remove $(pwd)/$W` while describing the incident 2.16.1 fixed. It was refused as if
it were that removal. The reviewer found the same weakness in the close guard: a heredoc or
quoted sentence naming `herdr tab close <id>` for a mid-turn pane would refuse a harmless write.
The better an incident is written up, the likelier the write-up is blocked.

The mod now drops heredoc bodies and matches each rule (close, remove, merge) only where a
command can start: at the start of a line, or after `;`, `&`, `|` or `(`. Never inside a
sentence. The failure direction of every rule is unchanged: an unreadable worktree path is still
refused. Checked on seven command shapes. Real variable and literal removals, a close after
`&&` and a close after a heredoc are still caught. A heredoc body and an `echo` sentence quoting
either command are not.

The mod also now states in code that its literal-path check is skipped when
`git worktree list` itself fails. That is a chosen fail-open for a git that cannot list.

## Upgrade from 2.16.1

Copy `harness/`, or run `./install.sh <target> --apply`. Only the mod changes.

# Astragentic 2.16.1

**The mid-turn worktree protection was bypassed by an ordinary command.** Reported by the
reviewer of the first adoption, from a command Thomas actually typed:
`git worktree remove $(pwd)/$W`. The dispatch mod reads the command before the shell expands
it, so it saw the literal `$(pwd)/$W`, matched no record, and skipped every protection inside
that match. That included the refusal to remove a worktree whose agent is mid-turn, which is
the destroy-live-work case the record exists to stop. On a destructive operation that cannot
be undone, "cannot read it" had meant "allow". There is no pre-worktree-remove git hook to move
this to, so the direction of failure changes instead. A path holding `$`, a backtick or `~`,
or one that does not resolve to a worktree `git worktree list` knows, is refused with "pass the
worktree as a literal path". Measured in a lab: the variable form refused, a non-worktree path
refused, the literal path removed the worktree. The reviewer also traced that auto-release had
likely never fired on that project for the same reason.

ADAPT-HARNESS §6 gains two traps found wiring the 2.16.0 pre-push gate beside an existing one.
Git sends the ref list on stdin once, so chained gates must share one read. An absolute
`core.hooksPath` pointing at main makes every worktree run main's hooks.

## Upgrade from 2.16.0

Copy `harness/`, or run `./install.sh <target> --apply`. The mod and `dispatch-ticket-claude`
change. Remove worktrees by literal path from now on; a variable path is refused.

# Astragentic 2.16.0

**The push gate moves into git.** The rule is unchanged: a push that lands a ticket's merge on the
base branch needs that ticket's ticket-done stamp. It used to live only in `hook-git-guard.py`,
which reads the command line a session is about to run and declares itself a lint, silent on any
line holding a heredoc, a `$(...)` or a `( ... )`. The reviewer of the first 2.15 adoption measured
that on one day's log: **84 of 319 commands (26%) went unread**, and the one push the rule existed
for went out inside a heredoc. A ticket's merge reached `origin/main` about a minute before its
stamp existed. The reviewer proved the mechanism with a command the guard must always refuse:
`git add -A` behind a `$(...)` passed.

`scripts/pre-push-ticket-done.sh` is now the gate. It runs as git's pre-push hook, reads the exact
refs git is about to push, and refuses unstamped ticket merges on the base. It does so however
the command was written, from any runtime, and when a person pushes too. Bypassing it takes
`git push --no-verify`, a deliberate act. The guard keeps the rule as an early reminder, and its
docstring now carries the 26% figure: "lint" here means one command in four unseen.

- `check-requirements.sh --adapted` resolves the hooks directory git actually reads
  (`core.hooksPath` first) and reports MISS until `pre-push` calls the script.
- ADAPT-HARNESS §6 adds the wiring step: chain into an existing pre-push, and prove a refusal.
- Selftest pushes to a real bare remote: refused unstamped, refused in the guard-blind `$(...)`
  shape, admitted once stamped.

**Wording:** `install.sh`'s conflict exit now says plainly that recording each decision,
stamping by hand and deleting `apply-incomplete` is the normal way out of any reconciled upgrade.
A reconciled file differs from both releases, so a re-run reports the same CONFLICT for ever.
The old wording read as an escape for the unusual case. Raised by the same reviewer.

## Upgrade from 2.15.10

Copy `harness/`, or run `./install.sh <target> --apply`, then **wire the pre-push hook**
(ADAPT-HARNESS §6). Until it is wired, `check-requirements --adapted` is red and the push gate is
only the guard's lint.

# Astragentic 2.15.10

From the reviewer of the first 2.15 adoption.

- **Ticket-done and release stamps lived in `/tmp`, and a reboot erased them.** The push guard
  refuses a merge of the base whose ticket has no stamp, so after every restart a ticket that
  had finished properly read as unfinished. Measured downstream: 0 stamps after a reboot that
  noon. Stamps now live in the repository's git common dir, `<git-common-dir>/astraler-stamps/`,
  which survives a reboot, is shared by every worktree, and is never committed.
  `ticket-done.sh`, `release-worktree-resources.sh`, `hook-git-guard.py` and the dispatch mod
  all resolve the same default, and `HARNESS_STAMP_ROOT` still overrides it. Selftest runs the
  writer and the push guard with no override and requires them to agree.
- **An unreadable dispatch record now says so.** The 2.15.9 watchdog exemption read the record
  and, on any read failure, silently fell back to "no pane reports itself", so every Claude pane
  drew `WATCHER_LOST` with no reason given. A record that exists but cannot be parsed now sends
  one `RECORD_UNREADABLE` alert naming the file.

Not changed, by design: `ticket-done.sh` still does not close the tracker. It verifies a close
that someone else made, and a verifier that performs the act it checks can no longer fail.

## Upgrade from 2.15.9

Copy `harness/`, or run `./install.sh <target> --apply`. Stamps written before the upgrade are
in `/tmp` (or already gone). A ticket finished before it whose merge is not yet pushed needs
`scripts/ticket-done.sh <id>` re-run once to write its stamp in the new home. Restart the
workspace watchdog.

# Astragentic 2.15.9

Two defects the first live 2.15 dispatch exposed, reported by that project's Thomas and
confirmed by its reviewer.

- **The watchdog sent `WATCHER_LOST` for every working Claude pane.** It decides whether a
  pane is watched from two probes, and both know only the watcher script. Since 2.14 a Claude
  pane runs no watcher: the dispatch mod reports from inside it. So every dispatch drew the
  alert, and an alert that fires every time teaches its reader to ignore the real `BLOCKED` and
  `STUCK`. A pane with a mod-written record entry (one with a `session_id`) is now treated as
  self-reporting and is exempt from `WATCHER_LOST`. `STUCK` and `NEVER_STARTED` still apply to
  it, since those are about the pane, not its watcher. Selftest covers both directions.
- **A "No RECEIVED" alert stuck while the record held the ack.** The pane answered in 34 ms,
  before the dispatcher's send hook had noted the send, so the note landed after the ack that
  should have cleared it. The board also ranked that in-memory note above the record. An ack
  recorded at, or within 10 s before, the noted send now settles it. The reviewer ruled out the
  first hypothesis, that a refused send armed the timer: the code never notes a refused send.

## Upgrade from 2.15.8

Copy `harness/`, or run `./install.sh <target> --apply`. The mod and
`scripts/herdr-watchdog.sh` change. **Restart the workspace watchdog**: a running watchdog keeps
the old analysis until it is relaunched.

# Astragentic 2.15.8

**A correction to the 2.15.7 notes, which got the cause wrong.** They called the
`ticket-done.sh` failure a load-dependent flake. The reviewer of the first 2.15 adoption measured
it as deterministic. `git rev-list --first-parent <base> | grep -qx <tip>` under `pipefail` fails
every time the list exceeds a pipe buffer (64 KB, about 1600 commits) and the match comes early:
`grep -q` exits, and the writer takes SIGPIPE. On that project's 2,392-commit history it failed
10/10. The 2.15.0 empty-branch fix therefore never worked in any real repository. It held only
on the short selftest fixture, which structurally cannot fail, which is why 30 isolated runs
were green. The `grep -cx` form shipped in 2.15.7 is correct. The diagnosis was wrong.

Selftest now builds an 1,800-commit history (74 KB of first-parent ids) and requires the empty
branch to be refused there. Against the `grep -q` form that case fails on the first run.
Same-shape sites were swept: every remaining `| grep -q` under `pipefail` reads a shell variable
or a few lines, far below the buffer.

**The rule worth keeping:** after a pipe under `pipefail`, `grep -q` is safe only while the
producer's output stays below 64 KB. Past that, an early match fails the pipeline, every time.

## Upgrade from 2.15.7

Copy `harness/`, or run `./install.sh <target> --apply`. Only `scripts/selftest.sh` changes.

# Astragentic 2.15.7

A scope statement, from the reviewer of the first 2.15 adoption. The dispatch mod recognises a
pane as dispatched only by its tab label (`ticket:` / `spec:` / `qa:` / `rin:`), so its refusal
to close a mid-turn pane covers dispatched panes and no others. Resident panes, such as a
deploy worker or a design or harness partner, have no record entry, and closing one goes
through. `dispatch-ticket-claude` § What the mod cannot see now says so, so that "the mod
blocks closing a working pane" is not read wider than it is. Covering resident panes is an
open design question: a label the mod recognises, not a restart.

## `ticket-done.sh` could stamp an empty branch under load

The 2.15.0 fix for empty branches asked `git rev-list --first-parent <base> | grep -qx <tip>`.
With `pipefail`, `grep -q` exits on the first match, and `rev-list` can take SIGPIPE while still
writing. The pipeline then fails, and it fails in exactly the empty-branch case, where the tip is
the newest base commit and the first line out. The branch read as merged and was stamped done.
Selftest caught it once, while the box was busy; 30 isolated runs passed, which is why it
shipped. It now counts with `grep -cx`, which reads all its input. Three consecutive selftest
runs pass.

## Upgrade from 2.15.6

Copy `harness/`, or run `./install.sh <target> --apply`. `dispatch-ticket-claude` and
`scripts/ticket-done.sh` change.

# Astragentic 2.15.6

From the reviewer's pre-dispatch check on the first 2.15 adoption. That project ignores
`.agents/*` and un-ignores each skill by name, so a skill a release adds for the first time
would sit on disk in the main checkout and be absent from every worktree, silently.
ADAPT-HARNESS's visibility proof tested one file, `builder.md`, which says nothing about the
others. §4 now runs `git check-ignore` over every file of the candidate payload, skipping paths
through symlinked skill directories (check-ignore refuses those outright; their targets are
checked under `.agents/skills/`). Measured on that project's 2.15.5 payload: nothing ignored,
and a planted new skill path was named.

## Upgrade from 2.15.5

Nothing in `harness/` changes; the adaptation prompt does. Run the new check at your next
upgrade.

# Astragentic 2.15.5

Two findings from the reviewer of the first 2.15 adoption, both of which failed toward silence.

- **A renamed payload file read as clean.** `git status --porcelain` prints a rename as
  `old -> new`, which matches no payload path, so a moved contract file slipped past the 2.15.4
  brief check. It now runs with `--no-renames`: the delete and the add are each named.
- **The 2.15.4 check fails open, and said nothing about it.** It now says so in the module
  and in `dispatch-ticket-claude`. With no readable applied version, release tree or
  `git status`, the brief goes. That makes it a lint, not a boundary, in the sense this
  package already uses for `hook-git-guard.py`, and it must not be cited as proof that a dirty
  payload cannot be dispatched. Why it is not scoped to each role's reads is also recorded:
  that source is prose in each contract's Load table, and a gate cannot depend on markdown
  formatting.

## Upgrade from 2.15.4

Copy `harness/`, or run `./install.sh <target> --apply`. The mod and `dispatch-ticket-claude`
change.

# Astragentic 2.15.4

Found by the read-only reviewer of the first 2.15 adoption, which caught a claim the
adapting session made: that `check-requirements.sh`'s `[MISS] … uncommitted-but-tracked` would
hold the first dispatch. Nothing read that MISS at dispatch. The doctor runs at adaptation, and
an `orchestrator.md` edit left uncommitted in the main checkout would have gone into the first
brief, read by the dispatcher and not by any worktree (AST-036).

The dispatch mod already refused a brief while `apply-incomplete` exists, for that same reason.
It now also refuses one while any file of the applied release's payload is modified or
untracked in this checkout, and the refusal lists the paths with what to do about each. The
reviewer measured the scope before release: about one commit in six on that project passes
through this state, mostly a rule half-written into `thomas.md`. A gate whose only way through
is committing something unfinished teaches committing rubbish, so a brief carrying
`Uncommitted-payload: <why this brief is unaffected>` goes through, and the line reaches the
agent with the brief. Generated files (`INDEX.md`, `RULES.md`) are named with the command that
regenerates them. Measured in a lab repo: an edited payload file was named and refused, and an
edited product file beside it was not named.

## Upgrade from 2.15.3

Copy `harness/`, or run `./install.sh <target> --apply`. The mod and `dispatch-ticket-claude`
change. Commit or revert any payload edit sitting in the main checkout before dispatching; from
this release a brief will not go while one is there.

# Astragentic 2.15.3

Found applying 2.15.1 to the first adopted project. Selftest's codex-launcher section copied its
fixture from `$ROOT/harness/.agents`, a path that exists only in this package. In every adopted
project, all six codex cases failed while passing here: a test that has only ever been green
where it was written. The fixture is now the generic scaffold from the staged release
(`.astraler/releases/<CANDIDATE>/harness`) in an adapted project, and harness/ in the package.
Measured on that project: 6 failures before, 0 after, with the project's own tuned
orchestrator never read.

## Upgrade from 2.15.2

Copy `harness/`, or run `./install.sh <target> --apply`. Only `scripts/selftest.sh` changes.

# Astragentic 2.15.2

Found by the read-only reviewer of the first project to adopt 2.15. A
`.astraler/project/work-in-flight.sh` that exists without its exec bit raised inside
`herdr-watchdog.sh`, fell into the "cannot tell, assume in flight" branch, and read as IN FLIGHT
on every poll. STUCK was muted for good by a forgotten `chmod`, while a project with no plug at
all stayed loud: the worse state was the quieter one (AST-124). The plug is written by hand
during adaptation, and nothing refused a missing exec bit.

A plug that exists but cannot run now reads as no plug, so STUCK is judged on pane state, and
the watchdog sends `PLUG_BROKEN` naming the file. Selftest plants a non-executable plug and
requires STUCK to fire. Against the 2.15.1 watchdog the case fails.

## Upgrade from 2.15.1

Copy `harness/`, or run `./install.sh <target> --apply`. Only `scripts/herdr-watchdog.sh` and
`scripts/selftest.sh` change. If the project has a `work-in-flight.sh`, check it is executable;
from this release a `PLUG_BROKEN` alert says so when it is not.

# Astragentic 2.15.1

Found while supervising the first project to take 2.15.0. An upgrade that stops on conflicts
already leaves `.astraler/state/apply-incomplete` and withholds `applied-version`, and
`check-requirements.sh` reports it. But the doctor runs at adaptation, and the next brief does
not wait for it: Thomas could dispatch on role contracts that were half old. The dispatch mod
now refuses every brief while the marker exists, and the refusal lists the unreconciled paths.
This is AST-157's rule applied once more: the gate goes on the step that cannot be skipped.
Measured on a lab repo carrying the marker: the brief was refused with the paths.

## Upgrade from 2.15.0

Copy `harness/`, or run `./install.sh <target> --apply`. Only the mod and
`dispatch-ticket-claude` change. If an earlier apply left `apply-incomplete`, finish the
reconciliation before dispatching; that is now enforced, not advised.

# Astragentic 2.15.0

2.14.0 removed three dispatch steps by letting the pane do them. The owner named the two that
were still remembered only sometimes: **the tracker**, at both ends of a ticket, and **the
teardown**. This release puts both on the dispatch mod, and fixes a check that two authors got
wrong in the same way.

## The tracker is checked at the brief

The close side had a gate since 2.8, a refusal at the push of the base. Two merge shapes never
push the base locally: `gh pr merge`, and a merge held for a gate. The claim side had no gate at
all. Both now sit on the one step every dispatch passes through, the brief. The check uses the
project's own `.astraler/project/tracker-state.sh <id>`, the plug `ticket-done.sh` already asks:

| Moment | What the mod does |
|---|---|
| A brief for a ticket the plug reports unclaimed (assignee `-`, state `closed` or `unclaimed`) | not sent; the refusal names the claim protocol |
| A Builder ticket reached the base with no `ticket-done` stamp | every brief is held until `scripts/ticket-done.sh` stamps it |
| The merge command that caused it | carries the note in its own result, and the status line turns red |

A project whose claim is a status or a label makes its plug print `unclaimed` until it is set.
An absent plug, a failing one, or one printing `unreachable` skips the check rather than
refusing every brief. The mod never writes the tracker, because writing it is the claim
protocol's job and the vocabulary is the project's.

Measured 2026-10-05 against a stub tracker. The unclaimed brief was refused, and the Builder
received nothing. After the merge the next brief was refused, and the dispatcher closed the
ticket and ran `ticket-done` in the turn that read the note (AST-157).

## The release runs at removal

`git worktree remove` on a recorded worktree now runs `release-worktree-resources.sh` first,
which used to be a step taken by hand before it. It runs only when the agent is not mid-turn and
the tree is clean: the release tears down live state, and must not run for a removal the git
guard would refuse (AST-115). The record entry goes once the worktree and the tab are gone.
Measured: release, stamp, Builder reaped, tab closed by herdr, entry deleted, from one command.
The git guard and git hooks are unchanged and still the gate.

## An empty branch had "reached the base"

`git merge-base --is-ancestor` holds for a branch that never had a commit, because its tip is a
base commit. The lab caught it twice in one run. The mod's board said "merged" for a Builder
that had committed nothing, and `ticket-done.sh` stamped that ticket done (AST-158).

- **The mod** records the commit a pane started at, once, at first registration. A reload
  re-fires session start, and it rewrote that commit in the lab.
- **`ticket-done.sh`** requires the tip to be the branch's own work. It compares against that
  start commit when the record has one, and otherwise requires the tip to sit off the base's
  first-parent line. A fast-forward lands on that line too, and passes on its subject as before.

Selftest plants both shapes: the empty branch is refused, and the fast-forward is stamped.

## Smaller changes

- Lab finds fixed before shipping. herdr closes a Builder's tab when the release reaps the
  Builder, so the record entry is now deleted when the tab is already gone. The plug's
  `unreachable` answer no longer blocks dispatch.
- Two ledger entries: `AST-157` (a gate on the step that usually follows, not the one that
  always does) and `AST-158` (ancestry passes for no commits).

## Upgrade from 2.14.0

Copy `harness/`, or run `./install.sh <target> --apply`. If the project has no
`.astraler/project/tracker-state.sh` yet, write it now: on a Claude root it is what the claim
check reads. If its claim is a status or a label rather than an assignee, print `unclaimed`
until that is set. Commit the updated mod with the payload.

# Astragentic 2.14.0

A downstream Thomas sent an account of its own day, and it was the cleanest evidence this
package has had. It violated none of the steps a script refuses, and was refused by one minutes
before writing. It broke two steps that nothing refused. It skipped the dispatch record, then
guessed a tab id at cleanup and closed a working Builder. It armed no watcher and wrote a
`while true; sleep 30` loop instead, which is the example the Monitor tool's own description
carries. Same agent, same day: **the variable was whether something refused, not discipline.**

The obvious fix was another refusal. This release removes the steps instead.

## The pane does its own dispatch steps

`.claude/skills/astragentic-dispatch/` is a Claude Code mod, and it ships in the payload. Claude
Code auto-loads a plugin from a project's skills folder, so every Claude session in the project
runs it: Thomas, every Builder, Shaper, QA and Rin. Nobody passes a flag or installs it.

| Step | 2.13.0 | 2.14.0 |
|---|---|---|
| Record tab and pane ids | Thomas copies them from the create output | the pane writes them at session start, from herdr's environment |
| Deliver the slash command | SendMessage for the body, type the command into the pane, confirm the echo | one SendMessage; the pane runs the first line as a real command |
| Confirm delivery | read the pane for a phrase only the brief had | the pane answers `RECEIVED`; 90 s without one turns the status line red |
| Watch the turn | a Monitor wrapping the watcher script, re-armed every turn | the pane reports `TURN-END`, and the mod wakes Thomas with a prompt |
| Protect a working pane | nothing | `herdr tab\|pane\|workspace close` on a mid-turn pane is refused |

Measured 2026-10-05 on Claude Code 2.1.289 and herdr 0.9.1, with a Builder in its own worktree:

- The record carried the right tab and pane ids.
- A phrase that existed only in the brief body came back in the Builder's answer.
- The wake arrived under one second after the turn ended. Pane-state polling was 67 s late
  (AST-097).
- A `herdr tab close` on the working Builder's tab was refused.

The same lab also measured that a message a receiver **holds** still reports
`isDelivered: true` to its sender, so `RECEIVED` from the receiver is the only proof of
delivery (AST-153).

**Two of the lab's own drafts failed**, and the shipped rule is what survived them:

- Reporting every turn end woke Thomas three times for one task, on turns that only read
  delivery notices.
- Reporting only the brief's own turn missed the result of a Builder that backgrounded its work
  and finished it one turn later.

The pane now reports every turn after its first brief and skips turns that only read a
delivery notice. `TURN-END` is still a bell, not proof. Thomas verifies by artifact.

`dispatch-ticket-claude` is rewritten around the mod, and is 40 lines shorter. The record's
shape gains `tab_id`, `pane_id`, `session_id`, `session_name` and the turn fields. Cleanup
closes the tab whose id is recorded, never one looked up by label or remembered.

## What stays

- **The workspace watchdog stays mandatory.** A pane whose process died takes its mod with it,
  and only the watchdog sees that pane.
- **Codex and OpenCode are unchanged.** They load no Claude mod, so they keep the watcher script
  and its protocol.
- **Git hooks stay the gate.** A git hook refuses every caller: a person, any runtime, a script.
  A mod sees only its own session's tool calls, and an installed mod can approve a call that a
  PreToolUse hook denied.

## Smaller changes

- `check-requirements.sh` refuses Claude Code below 2.1.289, the version the mod was measured
  on. Below it the mod does not load, and nothing records or watches a Claude pane.
- `check-reachability.sh` counts a shipped mod (`.claude/skills/<name>/.claude-plugin/`) as a
  resolvable name. It failed every document that named the mod.
- Selftest validates the mod with Claude Code's own reader and plants a defect to prove that
  the reader names one.
- One ledger entry: `AST-156` (three steps had no lock, and the same agent skipped two of them
  on the same day).

## Not taken, and why

- **A wrapper script and a refusal for the next dispatch**, which is what the downstream report
  proposed. It would have enforced a step that a mod can remove.
- **Moving git gates into the mod.** See *What stays*.
- **`claude plugin test` cases.** The test kit has no filesystem or process access, and the mod
  is built on both, so the lab run and the validator are the evidence.

## Upgrade from 2.13.0

Copy `harness/`, or run `./install.sh <target> --apply`. Commit
`.claude/skills/astragentic-dispatch/` with the rest of the payload: a worktree loads the copy on
its own branch. Update Claude Code to 2.1.289 or later on every machine that dispatches.
Projects that still arm a Monitor for Claude panes can stop. The two mechanisms do not conflict,
but the Monitor becomes a second copy of the same signal.

# Astragentic 2.13.0

A downstream project sent a report on its most stable week: 32 ticket merges in four days,
serial, and its first real order carried end to end. It cited a commit for every claim. Each
was read in that repository before anything here moved. Most of the report was about the
project itself; four findings were about this package, and three of them are one shape:
**something reported success, or reported nothing, about a thing it could not see.**

## The watchdog asks about one pane

`STUCK` fired only when **no** pane in the workspace was working. With several Builders in
flight, one of them working is the ordinary state, so the alert was silent in the case it
exists for. Measured downstream: a Builder whose waiter had died sat idle on a free box while a
sibling was mid-turn, and nothing fired.

The same scoping left a state with no alert at all:

| alert | needs | a pane dispatched and never started |
|---|---|---|
| `BLOCKED` | the pane asking a question | silent |
| `WATCHER_LOST` | the pane working | idle |
| `STUCK` (2.12.0) | nothing else working | a sibling was working |

A Shaper whose brief never submitted was heartbeated past all evening and surfaced only because
it wrote to the router itself.

Both alerts now ask about one pane across two polls, from memory the watchdog keeps in its
state dir. **`NEVER_STARTED`** is a pane never seen working. **`STUCK`** is a pane that worked
and then sat idle twice. Neither fires on a first sighting, and neither can fire for the other.

**A pane that ends its turn with a test run in the background reads `done`**, and pane state
cannot see that run: the same project measured seven false `STUCK` alerts in one shift from
exactly that. So the project answers the question through a sixth plug,
`.astraler/project/work-in-flight.sh`: exit 0 while something heavy runs, 1 when nothing does.
Any other exit counts as in flight, because a missed `STUCK` costs a late nudge and a false one
costs trust in every alert. Absent, `STUCK` fires on pane state alone.

`scripts/selftest.sh` runs the analyzer poll after poll against a stubbed `herdr`. The two
downstream states were run against the 2.12.0 analyzer first, and it was silent on both.

## `success: true` was a statement about the transport

`SendMessage` to another Claude session returns success when the message is transported. The
receiving session can hold it for its user's approval (`crossSessionInbound`), and the sender is
never told. Downstream, a gate brief to Rin was held while the pane read `idle` — which looks
exactly like a gate that started and found nothing — and the verdict going back was held too,
its release prompt defaulting to **Deny**.

The first diagnosis was the permission-mode mismatch the pane printed. Then a brief to a Builder
launched **with** bypass was held as well. **The mismatch is one trigger, not the cause**, and a
rule built on it would have protected one role and missed the other two.

- **`review-with-rin`** now delivers the gate brief with `herdr agent prompt`, which is typed
  input and crosses no permission boundary. Until now it said nothing about delivery.
- **`dispatch-ticket-claude`** keeps `SendMessage` for the Builder's body, but delivery is now
  confirmed at the receiver: a phrase only the brief could have supplied, read off the pane. A
  held Builder has already run its slash command and improvises from it, so it reads `working`.

## Sending again fused two briefs

The retry that suggests itself for a brief stuck in the composer (AST-032, AST-037) is to send
it again. `herdr agent prompt` does not clear the composer. It appends to the stale last line
with no separator, submits both as one turn, and reports success. Every signal before the retry
matched an empty pane: `idle`, `ctx 0%`, `↑0 ↓0 tok`. The deadlock fails by doing nothing; this
fails by **running**. `dispatch-ticket` now reads the composer before re-delivering, and clears
it with `esc esc`. `ctrl-c` and `ctrl-u` were measured to leave the text where it was.

## The teardown removed what it started and kept what it built

The same project's worktree plug ran `docker compose down -v` for every ticket it retired.
That removes the stack's containers and volumes, and **not the image the stack built**. The
owner found 99 of them at ~485 MB each, inside 72 GB that also held 21.6 GB of never-pruned
build cache. A second project on the same machine had no Docker teardown at all. Reproduced
here on Docker Desktop: the image survives `down -v`, carrying the project's Compose label, and
`--rmi local` removes it.

The ask was for the harness to run the teardown itself. It does not: that needs the project's
compose file, project name and environment, and the downstream stack refuses to start without
a variable only that project sets. Hardwiring one project's stack is the defect 2.7.15
removed. **What the harness can do without knowing the stack is notice.** Compose labels every
container with the directory it ran from, so `release-worktree-resources.sh` names the stacks
rooted in a worktree before the plug runs. If any of them still holds a container, a labelled
volume or a default-named built image afterwards, it lists each by name and withholds the
stamp the git guard needs. Images the project tags itself are left out, so a shared image kept
on purpose is never flagged. Nothing is deleted.

Selftest runs it on a stubbed `docker`. The 2.12.0 script, handed the same leftover image,
stamped the worktree and said nothing.

## Smaller changes

- **The Builder's loop names the full verification run**: once, after the last commit that
  changes the tree, before the receipt. A Builder downstream started a 20–40 minute suite
  straight after implement, because the loop never said where it went.
- **`TERMINAL:done` means the turn ended, not that the work finished.** Measured twice in one
  shift: `done`, with the Builder's own gated suite still running. `WATCHING.md` says so, and
  names where the verdict comes from instead.
- **`Ledger: none` means *taught nothing*, never *not written yet*.** Downstream moved the
  ledger entry after the merge, and ten merges in a row then said `none`, one of them the merge
  the next entry opened by citing.
- **Where verification runs belongs in the entry doc.** `ADAPT-HARNESS` asks for the local
  stack and the customer's environment to be named in `AGENTS.md` or `CLAUDE.md`. Not only in
  `.claude/rules/`, which Claude Code alone loads (AST-138). QA's non-mutating rule adds that
  authorization is per run: a yes for one walk does not carry to the next, and permission to
  deploy is not permission to test.
- Four ledger entries: `AST-152` (alerts scoped by the wrong subject), `AST-153` (a transport
  that holds and reports success), `AST-154` (the retry that fuses), `AST-155` (the teardown
  that kept what it built).

## Not taken, and why

- **Default to one lane.** The single lane was measured on one project with a shared test
  database and a single merge station, and there it is the right call. `AST-131` measured the
  opposite failure, slots left idle against a full frontier. `builder-target` is already the
  owner's knob, so the default stays 4.
- **The commit-msg marker check.** It works well downstream, and it runs a checker that project
  has since extended (retraction chains, tree comparison) past this package's copy. Shipping the
  hook alone would lint against the older rules. The two checkers get reconciled first.
- **Tree-equality narrowing, and its argument contract.** It is project tooling this package
  does not ship, so there is no contract here to document.
- **Gate start and end stamps, "infra-shaped failures are ENV", completion signalling.** Each
  needs a gate wrapper, and the package has none. Downstream measured the lesson itself, a
  duration read from a log's access time, and it stays theirs until a wrapper exists.
- **The Claude watch loop swallowing `NO_START`.** That loop is the project's own. This
  package arms one Monitor per turn, which reports `NO_START`.
- **Pruning build cache on ticket close, and a doctor check for Docker disk.** `docker builder
  prune` is machine-wide, and so is every dangling volume: pruning either from a ticket step
  deletes other projects' state, which is AST-115's shape. The doctor runs at adaptation, so it
  would not have seen 72 GB accumulate over weeks. Both stay the owner's, and CLEANUP.md now
  names the three prunes never to run from a teardown.
- **Prefer tickets that move the owner's named goal.** That was one owner's ruling on scope, not
  something measured here.

## Upgrade from 2.12.0

Copy `harness/`, or `./install.sh <target> --apply`. Then decide the new plug: write
`.astraler/project/work-in-flight.sh` if this project runs long verification in the background,
or decline it in the receipt. **A project whose worktrees run Compose must release them with
`down -v --rmi local`** before this upgrade, or every retirement will be refused the stamp
until it does. The watchdog's pane memory lives in its `/tmp` state dir and needs
no migration.

# Astragentic 2.12.0

A downstream project asked one narrow question: does `codex --profile <role>` read the
repository's `.codex/profiles/`? It does not, and the CLI's own help has always said so — it
layers `$CODEX_HOME/<name>.config.toml`, and nothing else. The package never claimed otherwise.
It shipped templates and told the owner to copy each one into `$CODEX_HOME` by hand.

The narrow answer was the smaller half. **`$CODEX_HOME` is one namespace shared by every project
on the machine, and the key is a generic role name.** Two repositories running this harness both
want `builder`. The second one provisioned wins, silently, and no check on either side can see
it: each compares its own template against a destination that belongs to neither.

This release removes the namespace rather than guarding it. Everything the Codex pane needs now
travels on the launch command line, which makes the orchestrator row the only home for model and
effort — and, as usual, retiring a mechanism found three checks that had been quiet about things
they were supposed to be watching.

## The launcher stops going through a file it cannot write

```bash
codex -m <model> -c model_reasoning_effort="<effort>" \
  -c developer_instructions="$(cat .codex/profiles/<role>.md)" \
  --dangerously-bypass-approvals-and-sandbox
```

The five `.codex/profiles/<role>.config.toml` become `.codex/profiles/<role>.md`: plain text, in
the repository, tracked in git, per-project. Every rule in them is carried across byte for byte
except one sentence, which is the subject of the next section.

Three costs went with the old mechanism, and they are three different failures:

| what it was | why it could not stay |
|---|---|
| a copy into `$CODEX_HOME` | `install.sh` cannot write outside the repo, so the doctor reported an unprovisioned profile on every run until a human acted — four `[MISS]` lines that meant nothing was wrong yet |
| `model` and `model_reasoning_effort` in the profile AND the row | a third of the doctor's Codex block existed only to police the disagreement. A value with two homes needs a referee; a value with one does not |
| a generic name in a shared namespace | two adapted projects collide on `builder`, and the collision is invisible from inside either one |

**The file is the pane's system prompt.** Whatever is in it is said to the agent, so a line
explaining the file to a human reader is a line the agent reads as instruction. The explanation
moved into `dispatch-ticket-codex`; the file carries instructions and nothing else.

## "It launched" was never evidence, and one probe proves the other two are necessary

Measured on codex-cli 0.155.1, in this order on purpose:

| probe | result |
|---|---|
| `-c totally_bogus_key_xyz="whatever"` | **accepted, no warning, exit 0** |
| `-c developer_instructions="<text>"` | the agent obeyed the text; a control run without it did not |
| `-c model_reasoning_effort="definitely_not_a_level"` | HTTP 400 — at the first API call, not at launch |

A typo in a config key costs a Builder with no contract and produces no error anywhere: the pane
starts, looks healthy, reports for work, and runs on the base user config. That is AST-032's
shape one floor down — not a check that cannot fail, but an **input that is always accepted**.

So pre-dispatch verification stopped comparing two copies of a file and started asking the
parser. `codex debug prompt-input` renders the model-visible prompt as JSON with no model call,
and the role file must come back byte for byte. It caught two things reading would not:

- `-c` parses its value as TOML **first** and falls back to a literal string. Prose survives
  verbatim — headings, `$`, backticks, quotes, markdown links — but a file that is one quoted
  line returns with its quotes stripped, and a file containing only `true` is refused with
  *invalid type: boolean, expected a string*.
- The first draft of the verification snippet compared with `diff` against output written
  without a trailing newline. It failed on a **correct** file. Shipped, it would have been a
  step that is red for everyone, which is a step people learn to skip.

What it proves is delivery and only delivery. A file that still describes a retired mechanism
passes it — so `check-requirements.sh` WARNs when a role file mentions `--profile`, `CODEX_HOME`
or `.config.toml`, which is the half no parser can answer. Measured downstream: five role files
kept *"it exists so `codex --profile <role>` resolves"* through the change that retired it, and
the pane quoted the sentence back when asked.

## One awk condition was answering two questions

`check-requirements.sh` read a role's codex row with `$2 == role && $3 == "codex" && $4 != ""`.
That last clause is a judgement about the **model cell** smuggled into a test for whether the
**row exists**. A row reading `| builder | codex |  | medium |` produced no output, and the loop
below printed `ok: no codex row — this role does not run on Codex` — which is what a deliberate
decline looks like. The role was assigned to Codex, could not launch, and the doctor answered in
the sentence reserved for a correct configuration.

It survived because the duplicate covered it: the profile shipped `model = ""` and another
branch MISSed on that. The moment the row became the only home, the blank cell became
unreportable. **Removing a duplicate removes the redundancy that was quietly answering for a
defect somewhere else.** Three states now get three answers: no row is a decline and reports
`ok`; `<set-me>` is the scaffold's resting state; a row naming the runtime and no model is a
`MISS`.

Two more boundary faults in the same block, both the shape 2.11.0 was named for — a check
answering about a different tree than the one it was handed. With a target given, the block fell
through to the **package's** orchestrator when the target had none, and to the **package's**
role file when the target's was missing, reporting `ok` about a file the target does not have.
The comment above it had claimed the opposite since the block was written.

## A `Bound:` line with a star in it was never checked at all

2.10.0 added check 10 — every live `Bound:`/`Wired`/`Enforced by` citation must still resolve —
after the ledger's provenance went unchecked for four releases. Renaming five files out of the
payload made two of its citations false, and check 10 stayed green over both.

Its pattern required a backtick on each side and did not have `*` in the character class, so
`` `harness/.codex/profiles/*.config.toml` `` matched **nothing**: not a resolved binding, not a
finding, not even a counted assertion. The count it prints — the only number a reader can judge
its coverage by — had been quietly excluding the citations it could not read. Adding `*` took it
from 137 to 140 before this release added an entry.

Found by planting the same claim twice, once with a literal filename and once with a star: the
literal one failed on the spot, the starred one was silent. Reading the regex would not have
distinguished those two, because it looks correct either way.

A globbed citation is also a different claim — that the set is non-empty — so check 10 resolves
it with a glob and fails when the set is empty, which is exactly what a renamed-away file leaves
behind.

## The rename would have left a fossil in every adapted repo

`install.sh` has carried a fossil detector since 2.7.6: a path an older release shipped, this
one does not, and the project still has. It skipped this rename by name. `.codex/profiles/*` was
in its exclusion list beside `.agents/orchestrator.md` and `.claude/settings.json`, because a
project keeps its own scaffold — right reasoning, and it stops holding the moment the path
itself is retired rather than tuned.

The exclusion now names only the two files that have never been renamed and are hand-merged
every release. A pre-2.12.0 project upgrading is told what to do with the leftovers, and told
before it deletes them: the owner's model and effort are inside those TOMLs, and they need to
reach the orchestrator row first.

## The first project to run the new launcher could not launch

2.12.0's launch template was `herdr agent start … -- <args>`, unchanged from the `--profile`
era. It refuses the very thing the release moved onto the command line:

```
invalid_agent_argument — agent arguments cannot be encoded safely for the target shell
```

Measured with a control on herdr 0.9.1: the same call with a **single-line** identity gets past
encoding and fails only on the pane id. The cause is the newline, not the length — and every
role file is multi-line, so `agent start` refuses every real Codex dispatch. The launch is two
steps now: `herdr pane run`, which takes the whole command as one shell string, then
`herdr agent rename` to restore the registered name.

`pane run` alone is half a dispatch — the pane has no agent name, so the watchdog that counts
dispatched agents cannot see it and nothing can prompt it by name. And the step that closes that
gap has a rule of its own: `rename` demands a lowercase name, so a project whose ticket ids are
uppercase fails at the END of dispatch, agent already up and unregistered, which is the state
the step exists to prevent. The shared protocol had that rule written for `agent start` and
nowhere near `rename`.

## The arm's own command could not run, and the obvious repair was worse

`codex-arm` documented `codex exec review --base "$BASE" -m <model> "<focus>"`. On codex-cli
0.155.1 that is *the argument `--base <BRANCH>` cannot be used with `[PROMPT]`* — exit 2, before
any review starts, so **no output file is produced and the failure looks exactly like an arm
that was never fired**. `--commit <SHA>` refuses a prompt the same way, and `-`, the documented
stdin marker, IS the positional it refuses.

The repair that suggests itself is to pipe the focus without `-`. That is accepted, and the
focus is discarded: the run reviews the range under a generic `changes against '<base>'` prompt
and exits 0 with a complete, plausible review. Proven by piping *"Respond with exactly
PIPEWORKS"* and getting an ordinary review back, zero occurrences of the token.

**A loud failure had been replaced by a silent one.** Exit 2 with no artifact is obviously not a
review. Exit 0 with a full review, from a mandatory intent-loaded gate that never saw the
intent, is a gate that cannot fail. There is no form of `codex exec review` carrying both a
range and a focus; on a non-Claude root the arm now uses plain `codex exec` with the range named
in the prompt, accepted only after a token the prompt asked for came back in the final message.

On a Claude root the plugin path stays primary, and now for a stated reason rather than a
preference: `adversarial-review` takes the focus as an ordinary positional beside `--base`.
Plugin >= 1.0.6 also turns a hang from a verdict into a job — `status`, `result`, `cancel`, all
`--json` — which retires "treat a hang as NOT RUN", and ships
`schemas/review-output.schema.json` so findings are folded by field instead of parsed from prose.

## One call submits a brief, and an empty cell stops a pane

**`herdr agent prompt` sends text and Enter together** (herdr >= 0.9.0), retiring the
paste-plus-separate-Enter two-step the protocol carried because a multi-line paste consumes the
Enter and leaves the brief in an unsent composer while the pane reports idle (AST-032, AST-037).
Every real brief is multi-line, so that was the default case, with a second step a router could
forget. The paste form stays as the fallback below 0.9.0 and for a pane with no name yet. Its
`--wait --until idle` exit status is still not evidence: a prompt that demonstrably submitted
and answered returned exit 1 from the wait, AST-107 one command over.

**An empty Effort cell is refused rather than warned about.** The launcher passes
`-c model_reasoning_effort=""` and Codex refuses it while loading configuration —
*reasoning_effort must not be empty* — so the pane never starts, after dispatch has reported a
launch. It is AST-040 one column over, and it only became reachable because the duplicate that
used to answer for it is gone: deduplication does not create these, it exposes them.

**herdr 0.9.1's claims are recorded as claims.** Its changelog touches three states
`WATCHING.md` branches on — interrupted turns returning to idle, blocked keeping its meaning,
and live agent names surviving detection blips, which the `agent prompt` path depends on. Every
surrounding rule here was measured on 0.9.0, so `WATCHING.md` now names the three checks to
re-run first and keeps the workarounds until someone runs them.

## Also in this release

- **Rin moves to `claude-opus-5` at `high`.** The shipped table had the reviewer a generation
  behind Thomas and the Shaper, and the gate running at lower effort than the work it judges.
  Rin is one round per milestone over a whole slice, with no second pass to catch what the first
  missed; the cheapest role to under-provision is the wrong one to.
- **Check 4 gained the question the launcher actually asks.** Every role the orchestrator puts
  on Codex — active row or fallback row, because a fallback is a launch path — must have the
  file the launcher cats. The first version of this check keyed on the literal string
  `.codex/profiles/<role>.md` written in the skill, which contains a `<role>` placeholder and
  therefore could never match anything. It was caught by its own fixture, which is the only
  reason it is not shipping silent.
- **Check 4 also stopped reporting a real address as missing.** `scripts/check-requirements.sh`
  exists in every adapted project and nowhere in this package's payload directory, because the
  installer injects it from the package root. It is named in one map with the reason, rather
  than excluded by a regex nobody can find.
- **Ten new selftest cases**, each watched to fail against the tree before its fix: a blank model
  cell, a deliberate decline, a target answered by the package's copy, a role file teaching a
  retired flag, a leftover TOML, a fully configured row, a globbed binding, a `--profile`
  launcher, a role on Codex with no instruction file, and the payload's own globs staying quiet.
- Seven ledger entries: `AST-145` (the namespace), `AST-146` (silent key acceptance),
  `AST-147` (the invisible glob), `AST-148` (one condition, two questions), `AST-149` (no form
  carried both range and intent), `AST-150` (the launcher that cannot encode the identity),
  `AST-151` (an empty cell refused at bootstrap).

## Upgrade from 2.11.0

Copy `harness/`, or `./install.sh <target> --apply`. The five role files arrive as NEW scaffold
and your `.config.toml` files are reported under DELETED upstream — **read that report before
deleting anything**, because those TOMLs hold your model and effort and the row may not have
them yet.

Per role: put `model` and `model_reasoning_effort` into that role's codex row in
`.agents/orchestrator.md`, move any instruction text you added into `.codex/profiles/<role>.md`,
then delete the TOML and its copy under `$CODEX_HOME`. Nothing reads either one.

`check-requirements.sh` WARNs while a leftover TOML remains and while any role file still
mentions `--profile` or `CODEX_HOME`. Both are advisory: a project that declines Codex entirely
can delete the rows instead, and the doctor will stop asking.

# Astragentic 2.11.0

2.10.0 was applied to a real project the hour it was built. Four of its changes were defects,
and all four were found by that project inside one afternoon — three of them by this package's
own gates, refusing to let the next build ship. This release is those four fixes and the one
new contract surface they required.

**2.10.0 is not withdrawn and its notes are not edited.** It shipped, it was adopted, and the
record of what it contained is what the next upgrade arbitrates against. A release quietly
replaced under its own number is the same defect as a `Bound:` line that stopped being true —
which is a thing this package spent 2.10.0 building a check for.

## The gate measured the caller's cwd instead of the tree it was handed

`docs-staleness-audit.sh` resolves every axis through `$PAYLOAD`, and its `.claude/rules/`
word-budget block used a bare relative path. A project ran `bash <package>/install.sh .` from
its own repo; the installer asked the audit to check the PACKAGE; the audit measured the
PROJECT's rules, went over budget on them, and **the package refused to stage**. The comment
forty lines above that block says in plain words that a bare relative path there *was* the real
cwd dependency and was fixed — fixed for every axis except the one added afterwards.

Compounding it: this package ships no `.claude/rules/` at all, so that budget had been
measuring an empty set since the day it was written. Four releases of `ok`, on a denominator of
zero, then one real rules tier and the door shut.

## A project had nowhere to declare its own vocabulary

Check 4 flags skill-shaped tokens. A project's contract named a Docker container in backticks —
character for character the shape of a skill reference — and the hint said to add the word to
`NOT_A_SKILL` *in this script*. That script is payload: doing what the hint said would be undone
by the next upgrade, every upgrade. 2.7.15 had correctly removed two downstream project names
from that set — *the payload names no project* — and left projects with nowhere to put their own.

**A gate that cannot go green is a gate people stop reading**, so one benign token would have
retired the whole check. `.astraler/project/not-a-skill.txt` is the fifth project plug: one
token per line, union with the payload's vocabulary and never replacing it. The error text now
points there and says plainly not to edit the payload set.

## The case asserted cleanliness while claiming to test invocation

`selftest.sh` carries a case named *"check-reachability runs under python3 (never bash -n)"* —
the file is Python with a `.sh` name and that is the shape it guards. It asserted **exit 0**,
and the tool exits 1 on any finding. Every healthy adapted project with one legitimate finding
read as a broken invocation. It now asserts what its name says: the header line was printed and
the exit status is 0 or 1. Anything else is still a failure, because that is what a broken
interpreter actually looks like.

## The text explaining the payload boundary violated it

The vocabulary fix above cited `PROJ-016` — an id that exists only in a project's own ledger, 22
times there and zero times in the payload's. Axis 4 caught two of the four copies and refused to
ship. It was structurally blind to the other two: one in `.agents/memory/`, excluded on purpose
because the ledger cites downstream measurements by design, and one in `prompts/ADAPT-HARNESS.md`
— **shipped in every release, read by every adopting agent, and never in this axis's scope.**

Axis 4 now reads the prompts. Getting that right took three attempts, and the first two are the
reason there is now a fixture: an array of directories read as `unbound variable` inside the
process substitution under `set -u`; then a `[[ -d ]]` guard that two byte-identical copies
disagreed about. **Both passed `bash -n`, both printed `(clean)`, and both scanned zero files.**
The actual cause was neither: the walk-up at the top of that script stops at the first directory
holding `.agents/roles`, which in this package is `harness/` — so `$ROOT` is the payload
directory and `$ROOT/prompts` does not exist.

A check whose output cannot distinguish *nothing is wrong* from *nothing was read* is worth
nothing. `selftest.sh` now plants a project-shaped token in `ADAPT-HARNESS.md` and requires the
axis to name it, then requires it to go quiet when the token is removed. The token is composed
at run time, because a literal one in `scripts/selftest.sh` makes axis 4 report on the suite
forever — the second fixture this release to need that, after the orphan-script case.

## Also in this release

- `install.sh` reports hook SCRIPTS a kept `.claude/settings.json` never names, not just missing
  event names. A release adding a script under an event the project already declares produced no
  signal at all, and the owner kept a file with none of the new machinery in it.
- `selftest.sh`: 100 cases, 0 failed.
- `AST-144` records all four, and a fifth finding from the same apply that is **not** fixed here:
  the advisory above detects a collision by script NAME, and the real one downstream collided on
  event-plus-matcher with two different names. Its wording is wrong for the same reason — it says
  "merge everything that is not your own tuning", and the correct resolution there was to delete
  something of the project's. Both are held for the next release rather than wedged in at the end
  of the afternoon that produced four defects.

## Upgrade from 2.10.0

Copy `harness/`, or `./install.sh <target> --apply`. If you applied 2.10.0, **do not delete its
staged release directory** — it is the baseline this upgrade arbitrates your tree against, and
your receipt cites it.

`.astraler/project/not-a-skill.txt` is optional; without it check 4 reports your own vocabulary
as unknown, which is the pre-2.11.0 behaviour and not a regression.

# Astragentic 2.10.0

Two agents spent an evening auditing one downstream repository for documents and tools nothing
loads, disagreed three times, and every disagreement was worth more than the audit. The package
was wrong twice, the downstream harness once, and the checks that were supposed to notice had
been reporting clean over all of it.

One theme runs through the release: **a check that has only ever been watched to stay quiet has
not been tested.** Three of the four findings below are checks going green over the exact defect
they name, one of them in a sentence the tool prints about itself.

## A count is an artifact of its definition

The question was simple — how many tools in that repo are actually wired to anything? Three
definitions, all defensible, run against the same tree on the same evening:

| what counted as "wired" | verdict |
|---|---|
| named in a hook file, CI, the Makefile or another script | **6 of 22** |
| …plus `.astraler/project/*` and the repo's git hooks | **19 of 22** |
| as above, with comments and printed strings stripped, skills still unscanned | **13 of 22** |

**No number was the finding. The spread was**, and it was published as fact twice before anyone
asked what it measured. The two errors run in opposite directions, so fixing either alone turns a
false-clean into a false-alarm rather than into an answer.

**Too narrow — the surface set.** `check-reachability.sh` check 9 read two hook-registration
files and stopped, while its own failure message named *"a VCS hook"* as a valid call site and no
git-hook directory was ever opened. It never looked at `.astraler/project/` either — the path
this method TELLS a project to put enforcement behind, precisely because `scripts/` is payload a
release overwrites. A check blind to the place the method sends you scores every project that
followed the method as an orphan farm. Skills are execution surfaces too: one tool scored dead
was called from a `SKILL.md`.

**Too wide — a name is not a call.** One tool appeared three times inside another script: two
comments and a `note "... (reap with tools/X if this is ever non-zero)"`. Substring matching read
that as a call site — and one of those comments said the logic was *"reimplemented
near-identically"* in the other file, so evidence of DUPLICATION was being read as evidence of
wiring.

Check 9 now names its surface set out loud, distinguishes CONTEXT surfaces (a contract, a skill,
the README — reached by being read, so a mention is reachability) from EXECUTION surfaces (a
hook, a plug, a VCS hook, the installer — where a mention proves nothing), and runs in project
layout over the scripts the release actually shipped. `AST-140`.

## `Bound:` is a claim about now, and nothing had ever checked one

A ledger entry narrates the past and must keep doing so — an entry naming a role file from a
generation since renamed is history told correctly. But `Bound:`, `Wired` and `Enforced by` name
where a rule is enforced **right now**, and a false one is worse than silence because it closes
the question: a reader who sees `Bound:` stops looking for the enforcement.

Measured in this package on 2026-09-16: `Bound:` pointing at `.claude/rules/agent-worktree-isolation.md`
five times, `build-loop-gates.md` three, `role-thomas.md` twice — files this package does not
ship, does not require in `check-requirements.sh`, and names in no contract. Downstream: a line
reading `"Wired 2026-08-29"` about a tool with no call site anywhere.

**The part that stings is that the package knew.** `check-reachability.sh` closed every run by
printing, in plain words, that the ledger's `Bound:` provenance was unscanned and that a live
project had measured five citations to a deleted file while check 4 reported clean. The finding
had been converted into a footnote and shipped for four releases. Check 10 is that footnote paid
off. Retiring a citation is explicit and local — `` `path` (gone) `` at the citation, never at
the entry, so a line binding one live file and one dead one keeps its live half under the check.
`AST-141`.

## The scaffold path that swallowed 2.9.0's own headline fix

2.9.0 is titled *"a rule reaches every runtime, or it reaches one"* and its central change was
the compaction rules landing in all five `.codex/profiles/*.config.toml`. Those are in
`OWNER_PATHS`, so on every project that had ever run this installer before, `--apply` printed
`owner … (kept — yours)` and wrote none of it. **The release's headline fix could not reach a
single existing adopter**, and the receipt said the upgrade was clean.

The scaffold rule itself is right: those profiles carry the owner's model and effort choices, and
overwriting them silently reverts deliberate tuning (AST-041). What was missing is that an owner
file protects the owner's **tuning** — never a **stale copy** of a safety fix the owner cannot
see. `.claude/settings.json` already had the answer one branch above: keep the file, report what
the release ships that your copy lacks. `.codex/profiles/` now gets the same treatment, with the
diff command to run.

**And the check that would have caught it was disabled exactly where it would have fired.** The
suite's runtime-parity case was `pkg_only` and resolved through `$ROOT/harness/`, so it ran only
in package layout — where those files are AUTHORED. The adapted project is where they are LOADED
and the only place they can drift. It runs in both layouts now, and treats an absent adapter as
scope rather than as a failure. `AST-143`.

## Where what is owed is DATA, inject it

The tracker contract's requirement 5 is a surface the OWNER can read without running a query, and
the contract already explains why no agent notices it missing. Downstream this arrived as an owner
asking for tracker status three times and being forgotten three times — **with a correct,
auto-loading rule file already on disk stating the duty.** The rule was at the highest tier
available and it changed nothing.

`scripts/hook-tracker-status.py` runs at session start, calls this project's
`.astraler/project/tracker-status.sh`, and puts the counts in context before the first question is
asked. The duty did not get louder; it stopped existing.

**The general result, which is worth more than the hook.** Raising a document's tier makes an
obligation shout, and still depends on someone reading and acting. Injecting the data deletes the
obligation and depends on nobody. So: **where what is owed is DATA, inject it at the moment it is
owed; where what is owed is JUDGEMENT, the tier is all you have.** `hook-contract-reload.py` is
the second kind and this is the first, and shipping both states the difference.

Two boundaries, both from the failure that produced it. The hook **queries nothing itself** —
this package ships three tracker adapters, and a hook running one tracker's CLI would hardcode one
vocabulary into payload and undo the contract it serves, so the query is a fourth project plug.
And it **only reads**: a session-start hook fires on every session with nobody watching, which is
the wrong place to mutate a remote board. `AST-142`.

## A rule follows the role, not the runtime it was written for

New check 11, asked for by the downstream harness and buildable only here. `.claude/rules/` is
read by Claude and by nothing else. A project with six rules there, five of them named in no Codex
profile and no OpenCode adapter, is not leaking anything today if all five roles are assigned to
`claude` — it is a loaded trap. The day one runtime cell in `orchestrator.md` changes, five
always-on rules stop reaching that agent, silently, and the only signal is behaviour nobody
attributes to a config edit weeks earlier.

Check 11 reads the assignment table and the rules tier together and goes red on the pair. Project
layout only, and it says so rather than passing quietly: no package ships that tier.

## Also in this release

- `selftest.sh`: 76 → 100 cases. Every case added here was watched to FAIL first — including the
  three reachability fixtures, which break a copy of the payload on purpose so each new check is
  seen to fire and then seen to go quiet once the defect is fixed (AST-137).
- `hook-tracker-status.py` is tested for its failure discipline before its happy path: a missing,
  dead, silent, slow, non-executable or oversized plug each cost one line on stderr and nothing
  else. A session-start hook that can abort a session is worse than the problem it fixes.
- 33 ledger citations were marked `(gone)`. None of the entries changed: the narrative was always
  correct, only the binding label claimed a present that had passed.

## Upgrade from 2.9.0

Copy `harness/`, or `./install.sh <target> --apply`.

**If you are already on 2.9.0, run `--apply` and read the `owner` lines this time.** The new
ACTION on `.codex/profiles/*` will almost certainly fire: it is telling you that 2.9.0's
compaction rules never arrived. That is this release reporting the previous one's silent miss,
which is the whole point of the branch.

Writing `.astraler/project/tracker-status.sh` is optional and the hook says so once per session
until you do. `.agents/orchestrator.md`, `.claude/settings.json` and `.codex/profiles/*` remain
yours.

# Astragentic 2.9.0

Three findings from reading a harness built on the same payload in another project, and one
of the three is that a thing this package already shipped reached one runtime out of three.
The other two are a rule that nothing could refuse, and a guard that cannot be built — which
is reported rather than approximated.

## A rule reaches every runtime, or it reaches one

2.7.13 is titled *"the guard shipped for three runtimes and was registered on one."*
`hook-git-guard.py` lived in `.claude/settings.json`, which Codex does not read, so a Builder
on a Codex pane ran with the contract above it and nothing underneath. That release fixed that
one registration and stopped. **The class was never written down**, so nothing carried it
forward — and a grep of the ledger found no entry for it, in a package that had named a
release after it.

Asking the question 2.7.13 did not ask found two more instances:

| | claude | opencode | codex |
|---|---|---|---|
| `hook-contract-reload.py` registered | yes | no declarative hook surface | **no** |
| rules that outlive compaction, per role | 5/5 | 5/5 | **0/5** |

The second is the worse one. Those rules live in the adapter because **the adapter is the
system prompt**, and the measurement this package already holds is that after a compaction the
system-prompt rules were obeyed every time and every rule outside it was violated, with a total
correlation. A Builder dispatched to Codex was running the one configuration where the defect
has no defence at all, while the file documenting the defect sat two directories away.

`.codex/hooks.json` now registers the re-arm on `SessionStart`. All five Codex profiles carry
their role's compaction rules, wording identical to the other two runtimes so they cannot drift
apart quietly. `hook-contract-reload.py` no longer resolves the project through
`CLAUDE_PROJECT_DIR` alone — naming a Claude-only variable is 2.7.13 one layer down — and it
records every invocation, so the first real compaction on another runtime is a measurement
rather than an assumption.

**OpenCode is the named exception, by measurement rather than by assumption:** it has no
declarative hook file. Its plugin API exposes `experimental.session.compacting` with a mutable
context, which is a stronger intervention than re-arming after the fact, and is the path when
that API leaves experimental. Its adapters carry the rules meanwhile.

**The rule, stated so it outlives this release.** Anything the payload ships for a role or a
moment — a hook registration, a system-prompt rule, an adapter instruction — is declared for
every runtime that can carry it, and a runtime that cannot is named as an exception with the
reason. A surface that is silent is not an exception; it is an omission wearing one.

## The `Ledger:` line stops being a rule only the honest follow

Thomas's contract has required it since 2.0. `Ledger: none` is a valid answer and its absence
is not, because "this one taught us nothing" is a conclusion while no line at all is a step
that was skipped, and from outside those are identical. The project's own site advertises the
mechanism.

Measured in this package on 2026-09-14: **1 of the last 60 commits carried it.** The only
script that named the rule was `check-reachability.sh`, which verifies the rule is reachable
in a contract — not that any commit obeys it.

`hook-git-guard.py` now refuses a push of the base carrying a merge with no `Ledger:` trailer,
in the same block that already refuses one with no `ticket-done` stamp. It wants a **trailer,
not a mention**: prose saying "updated the ledger" is what a careful author produces when they
mean to comply, it is not machine-readable, and accepting it would pass on exactly the merges
that skipped the step.

**On the first push after upgrading**, merges already on your local base will be refused until
they carry the line. Amend each with `git commit --amend`. That is the check working on the
backlog it was built for.

## A guard that cannot be built, reported instead of approximated

AST-119 measured three contradictory messages arriving at Thomas presenting as one Builder's
handback, one of them a true technical fact under false authorship that Thomas nearly relayed
to the owner as real. It closes by naming what is missing: a provenance field on cross-session
messages. Another project shipped a `PreToolUse`/`Agent` guard for the class, so this release
went to build one.

Three candidate signals, all measured, all negative. A fork is not a separate OS process — its
shell's `PPID` equals `CLAUDE_PID` equals the single `claude` in `ps`. `CLAUDE_CODE_CHILD_SESSION=1`
is set inside a fork **and in the parent session**. No provenance field is observable in the
hook payload.

**The second nearly shipped.** A probe found the variable set inside a fork and said so, while
flagging that it had observed presence and *assumed* absence in the parent, because `ps eww`
prints no environment for another process on macOS. One command in the parent inverted the
answer. A guard built on the unverified half would have been registered, logged, reviewed, and
incapable of ever firing — AST-051 arriving by a route nobody would have called careless.

AST-139 records it so the next attempt does not start over from a transcript. Revisit when a
runtime exposes provenance on a message or a tool call.

## Also in this release

- `selftest.sh`: 58 → 76 cases. Every case added here was watched to FAIL first — five roles
  red, one registration red, five ledger-line cases red — which is the only thing that earns a
  case a place in that suite (AST-137).
- `hook-contract-reload.py` had **no selftest case at all** before this release. The hook
  defending the one failure with a measured total correlation had never been watched to fire,
  or to stay quiet.

## Considered and not done

**Moving `check-payload-drift.sh` out of the payload.** The concern was that a release can
replace the tool that watches for releases replacing things. Reading the script closed it: the
state that decides the outcome is `.agents/payload-drift-manifest.json`, which the payload does
not ship, so an upgrade cannot reset the hashes that give the check meaning. The circularity
was already cut at the half that matters.

# Astragentic 2.8.1

Two observations from the first project to run 2.8.0, and the repository work that lets a
reader arriving on GitHub tell which version they are looking at. No contract changed. Both
payload fixes are the same shape: a receipt and a log line now say what they actually know.

## A stamp that says what closed, not that something did

`ticket-done.sh` calls the project's own `ticket-done.sh` plug — the deploy trigger, the
changelog line, the notification each project owes at close. It recorded the outcome as
`project plug: ran`, which is a boolean wearing a sentence: it proves the plug exited 0 and
nothing about what the plug did.

The stamp now carries the plug's last output line — `project plug: ran — <line>`, or
`(printed nothing)` where a plug is silent. A plug that prints a deploy id, a changelog entry
or a notification target leaves that in the receipt where the next station reads it. The
plug's own output still goes to stderr as it runs, so nothing is swallowed in order to make
the stamp.

## A guessed base branch now says it is a guess

`hook-git-guard.py` resolves the base branch from `refs/remotes/<remote>/HEAD`. A clone that
never ran `git remote set-head` has no such ref, and the guard fell back to `main` in silence.
On a project whose base is `master` or `develop` that guards the wrong branch and reports
nothing — the failure class this package keeps measuring, where the reassuring branch is taken
without saying it was taken.

It still falls back to `main`, because refusing every clone with no remote HEAD would block
more than it protects. It now logs the guess, the reason, and the one command that turns the
guess into a fact:

```
base-guessed(main: no refs/remotes/origin/HEAD; run `git remote set-head origin -a`)
```

## Nothing in the payload, and everything for a reader arriving from outside

The repository had no tags and no releases. A visitor could read every line of the code and
not learn which version it was, and `VERSION` is a file you have to know to look for. Every
version this file documents now has a tag on the commit that set it, so the ladder from 1.0.0
to here is on the Tags page rather than only in here.

`docs/distilled/` is `docs/bmad-distilled/`, naming the method it was distilled from: a BMAD
roster and 44 capability files with the install machinery removed, which is the role kit half
of how this project works — separate from `mattpocock-skills`, which is the method wired into
the role contracts.

The vendored skills under `.agents/skills/` are gone — 448 files, copies of machine-wide
installations, never part of the payload, never staged by `install.sh` (which stages `harness/`).
The directory went with them.

`omnilogin-agent-browser` was kept at first, on the argument that its procedure is this project's
QA walk rather than a copy of something the machine provides. That argument was wrong, and the
same day proved it: the skill was edited here, the reload reported no changes, and the reason was
that the loaded skill is a symlink to a source outside this repository. Two files, one of them
read by nobody. A vendored copy of something that is already global is not a safety net, it is a
second place for the truth to live — and the copy is the one that goes stale in silence.

Two ProRes render masters are also out of the history: 1.4 GB each, 2.88 GB of the 3.08 GB
that had never been pushed. ProRes at 176 Mbit/s is what an editing codec is supposed to cost;
what the site actually serves is the same 70 seconds at 0.51 Mbit/s, 345 times smaller with
nothing visible lost. GitHub refuses any blob over 100 MB, so one of those in a commit made
every push fail — after uploading everything in front of it.

The files stay on disk and are rebuildable by re-rendering. What is new is that nobody has to
remember this: `.githooks/pre-commit` refuses a staged blob over 50 MB and names the file, and
each video project's `.gitignore` excludes `renders/` outright. Wire it in a fresh clone with
`git config core.hooksPath .githooks`.

# Astragentic 2.8.0

2.7.15 made the payload a chipset and shipped its first socket. 2.8.0 ships the second pin —
the one the first upgrade receipt measured the binding point for — and adopts the guard the
same project wrote when it found ours matching argv instead of reality. Three plugs are now
asked for at adaptation; the rest of the plug set follows in 2.8.x.

## A merge is not done until the push proves it

Every ticket merged-and-pushed in one turn was written back to the tracker; every ticket
merged-and-held for a gate was not, and nothing reported the omission (AST-057). The first
project to take 2.7.15 measured where a merge actually passes through git: twelve of twelve
recent merges were a local `git merge --no-ff` followed by `git push origin main`. So the push
of the base branch is where the obligation can refuse instead of being remembered.

`scripts/ticket-done.sh <id> --moved "<ids the write-back promoted, or none>"` is the call
Thomas makes after the write-back. It verifies the git half by ancestry (a subject match only
when the branch is gone), asks the project's plug for the tracker half, runs the project's own
after-close step, and stamps the id. `hook-git-guard.py` refuses `git push` of the base while a
merge commit in the pushed range leads with a ticket id that has no stamp; other branches are
untouched; squash merges carry no merge commit and are stated as unseen.

**On the first push after upgrading**, any merge already on your local base and not yet pushed
will be refused until it is stamped. That is the pin working on the exact backlog it was built
for — stamp each, then push.

Two plugs come with it, both asked for in `ADAPT-HARNESS.md` §3:

- **`tracker-state.sh <id>`** prints `<state> <assignee-or-dash>` — how *this* project reads
  its tracker from a shell (`gh issue view` on GitHub; a CLI or token elsewhere). Absent, the
  tracker half is stated as UNVERIFIED in the stamp and the push is admitted with that said,
  because refusing every project that has not yet written the plug would block the upgrade
  that asks for it. Present and saying `open`, the stamp is refused: the ticket is not done.
- **`ticket-done.sh <id>`** — what the project owes at close: a deploy trigger, a changelog
  line, a notification. Nothing, written down, is an answer.

## Residency by real cwd, adopted downstream-first

2.7.15's guard filtered `ps` output for a broker bound to the worktree. The project that took
it kept its own check instead and sent the block back: `lsof -a -d cwd -F pcn`, parsed in
Python, lsof's own pid excluded exactly, any malformed record rejecting the whole listing,
and the guard failing CLOSED when lsof cannot enumerate. Argv is a proxy for a working
directory, not the working directory — the same rule `reap-worktree-processes.sh` was adopted
for. Its two decisive cases are in the selftest: a resident whose argv never names the path
(argv matching said "none"), and a non-resident whose argv does (argv matching refused it).

## Also in this release

- The release-stamp check in the guard now runs after the uncommitted-changes check, so a
  human hears about data loss first.
- `selftest.sh` resolves its root by layout and names the package-only sections it skips in
  an adapted project — reported by two receipts before it was fixed.
- `reconcile-tracker` names `tracker-state.sh` as the scriptable tracker half.
- Selftest: 46 → 58 cases.

## Not yet in 2.8.0, and next

The remaining plugs from the chipset design — `setup-worktree.sh`, `gate.sh`, `run-app.sh`,
the judgement-label mapping that decouples `backlog` from the frontier, the ledger-prefix
socket, and moving project tooling out of the shared `scripts/` namespace — are 2.8.x. Each
ships with its call site and its refusal in the same commit, or check 9 stays red.

# Astragentic 2.7.15

The payload is a chipset: it states an obligation, the moment it falls due, and the question
the project must answer. The answer — which stack, which tool, which label — is the project's,
at a path no release writes. `SPEC-1.0.0.md` has carried the invariant since 1.0.0: *no project
or product noun appears anywhere in the payload.* This release is what a full scan of the
payload against that invariant found, and the two defects underneath it.

## The guard on the invariant never ran

`docs-staleness-audit.sh` axis 4 exists to catch a real ticket or project name leaking into the
scaffold. It compared an absolute path to the bare word `harness`, so the comparison could never
be true, and the axis printed `(skipped — this axis is about the scaffold …)` on every run, in
every layout, since it shipped. Verified by running it. A check that always takes the
reassuring branch is AST-051 wearing a comment.

It runs now, scoped to the scaffold (`.agents/memory/` is the record and cites downstream
measurements by id on purpose), and it blocks a release: `install.sh` refused to stage this very
version until the selftest's own planted id was assembled at runtime instead of written
literally. Two selftest cases were watched to fail against the shipped condition before the fix.

## One project's stack, hardwired at five call sites

What it had let through: a compose label and a companion-broker process name — one downstream
project's answer to "what does a worktree hold?" — written into `.claude/settings.json`'s
`WorktreeRemove` hook, `hook-git-guard.py`, `codex-arm`, `dispatch-ticket/CLEANUP.md` and
`UNINSTALL-HARNESS.md`. A project on any other stack read "cleanup exists" and released nothing.
Measured downstream in one night: 43 orphaned processes, 3,405 leftover databases (25 GB), load
average 123, one Builder killed by the OS. Meanwhile the one generic tool the package ships,
`reap-worktree-processes.sh`, had no call site at all.

## The socket

`scripts/release-worktree-resources.sh <worktree>` is the one call, made before every worktree
removal on every runtime. It reaps processes rooted in the worktree by real cwd — the harness's
own part, the companion broker included — and then runs the project's plug:

```
.astraler/project/cleanup-worktree.sh <worktree-path>
```

`.astraler/project/` is project-owned and tracked in git. `install.sh` never writes there, so an
upgrade cannot overwrite the answer. `ADAPT-HARNESS.md` §3 now asks the question — *what does a
worktree allocate in this project beyond git, and what releases it?* — and §7 records the
answer in the receipt. An absent plug is reported as an empty socket, not a clean one; a plug
that fails fails the call; nothing is `|| true`d (AST-057). Four selftest cases cover the
socket's outcomes.

**And the call is enforced, not remembered.** A clean run stamps the resolved path under
`/tmp/harness-released/`, and `hook-git-guard.py` — loaded by the Claude and Codex hook sets —
refuses `git worktree remove <path>` for any path without a stamp, `--force` included. Until now
the only call site for the reap was prose at the end of `CLEANUP.md`, and prose at the end of a
ticket is exactly what gets skipped. The owner's rule, applied to the thing that carries it: a
tool nobody calls does not exist. `check-reachability.sh` gains check 9 for the same rule —
every shipped script must be named from session context, a skill, a runtime hook, the
installer, or a script one of those calls — measured on this package: 14 scripts, 0 orphans,
where a hand count a week earlier found one.

The enforcement case found a second defect on its first run, a real one: the guard's broker
check was a `bash -c "ps | grep app-server-broker | grep <path>"` pipeline, and that shell's own
argv carried both strings, so the grep matched itself and refused every removal of an existing
directory as "a broker is still bound". Nothing had ever exercised the guard against a real
directory. It now filters `ps` output in Python (AST-133's shape, in a script that cites it).

The five call sites now make that call. The git guard keeps refusing a removal while a process
or the harness's own broker is bound to the tree, and no longer pretends to know the project's
containers. `codex-arm`'s cleanup lost the project-level `make` target it used as a
counter-example; the lesson it carried (a project-level teardown stopped the shared container
every live Builder stood on, AST-115) is kept as the rule the plug must obey: scope to this
worktree, or release nothing.

## Gate on the committed SHA

`thomas.md` § Merge now states the order: commit the merge, then gate on the committed SHA. The
contract said "clean final SHA" and never said *when* to commit relative to the gate; a project
read it as `merge --no-commit → gate → commit`, under which every check that reads git history
reads the history before the merge and certifies it. Measured: `Gate PASSED` on a tree the
re-derivation had not seen, base red for 90 minutes.

## Examples no longer borrow a downstream prefix

`tracker-contract.md` named the two projects it was measured on; both are now "a live project".
`orchestrator.md`, `dispatch-ticket`, `ticket-git-facts.sh` and `reap-worktree-processes.sh`
used one project's real ticket ids as their examples, kept alive by an allowance in the very
check meant to catch them. All are the generic `ABC-nnn` series now, and the allowance is gone.
`check-reachability.sh`'s vocabulary list loses the two project names and the `make` target.

## What did not change, on purpose

- **Skill names stay.** `mattpocock-skills:implement`, `grill-with-docs`, `/tdd` and the rest
  are named as rules across the role contracts. The scan flagged them; they are not a
  project's answer, they are the method the chipset runs — a declared dependency, which
  `ADAPT-HARNESS.md` §2 already verifies.
- **The tracker write-back after merge is unchanged.** It is a remembered obligation at the
  same moment as cleanup, and it drifted the same night for the same reason. Decoupling
  frontier correctness from it is a contract change and belongs to 2.8 with the rest of the
  plug convention.

## Upgrading

Write `.astraler/project/cleanup-worktree.sh` (executable, takes the worktree path, releases
what THIS worktree allocated, prints what it released). A project whose worktrees allocate
nothing beyond git writes one that says so. Until it exists, every worktree removal prints the
empty-socket `NOTE:` line — that line is the upgrade's to-do, not noise. Selftest: 46 cases.

# Astragentic 2.7.14

A role's operating contract does not survive compaction, and nothing re-armed it. Measured
downstream, on a session that had read the contract at start and then stopped following it
for hours without noticing.

## The four rules that survived, and everything that did not

A role contract is read with the Read tool, so it lives in the conversation as a tool result,
and tool results are the first thing compaction summarises away. What survives is
`.claude/agents/<role>.md` — the system prompt — carrying four rules.

Measured on one long autonomous session in a downstream project that compacted once:

- **The four rules in the system prompt: obeyed, every time, all session.**
- **Every rule outside it: violated, and none noticed until the owner asked.** A ticket
  dispatched as an in-process subagent instead of a visible pane. Worktrees branched off a
  stale local `main`. Roughly twelve label writes with zero board syncs. Twenty-six merges
  past a gate that stops at ten.

The correlation is total, which is what makes it a design report rather than an incident
report. Nothing inside the surviving list was forgotten and nothing outside it was remembered.
That is the split behaving exactly as built.

## The word that does not survive is "now"

The system prompt already says **"Read `.agents/roles/<role>.md` now"**, and that line comes
through compaction untouched — it is the system prompt. What does not come through is the
moment. A compacted agent reads its own summary, sees work underway, concludes it is
mid-session, and never re-reads. `AST-069`: an instruction with no moment attached measures
zero.

Growing the surviving list is not the fix either. It is a fixed budget of four because
system-prompt space is not free, and moving the whole contract in defeats the separation.

So supply the moment instead. `SessionStart` fires with `source: compact`, and its
`hookSpecificOutput.additionalContext` reaches the agent before it acts. `scripts/hook-contract-reload.py`
names the exact contract when the payload carries `agent_type`, and otherwise says enough that
the agent resolves the path from its own system prompt.

**`compact` only, and that is deliberate.** After `/clear` an agent faces an empty context and
reads its contract unprompted; after compaction it faces a summary insisting work is underway,
and does not. That asymmetry is the entire defect. Firing on `clear`, `startup`, `resume` or
`fork` would spend context re-arming a session that is already armed.

**Claude Code only, and that is also deliberate — this is not `AST-137` again.** 2.7.13 shipped
a guard for three runtimes and registered it on one, which was a defect because the rule was
runtime-neutral. This one is not: Codex and OpenCode have no compaction, so there is no moment
to hook and nothing to re-arm. Those runtimes already carry the matching instruction in their
contracts — write a durable checkpoint, because context grows until the session ends.

## The half that would have shipped and never arrived

`.claude/settings.json` is an owner file: `install.sh` writes it only when absent. So a hook
added to the payload reaches a fresh install and **never reaches a project that already has
one**. Verified against a live 2.7.10 project: it carried the three hook events it was
installed with, `--apply` printed `owner (kept — yours)`, and nothing anywhere said an event
was missing.

`ADAPT-HARNESS.md` already had the right rule for `orchestrator.md` — keep the owner's values,
report the shape change for the owner to merge — and simply did not name `settings.json`. It
does now, with the distinction the rule needs: **owner tuning is theirs, the hook set is
safety machinery the release ships.** Preserve every owner key and every hook they added;
merge in any hook event the release ships that they have no entry for.

`install.sh` now names the specific missing events instead of printing `kept — yours` and
moving on. **It reports and does not merge**, because nothing mechanical distinguishes an
owner's deliberate removal from a stale copy, and merging over the first is the silent
overwrite `AST-041` exists to forbid.

## What is measured here, and what is not

Measured: the hook fires on `compact` and stays silent on `startup`, an unknown role falls
back rather than inventing a path, malformed stdin produces nothing rather than a traceback,
the gap detector correctly reports `SessionStart` missing against a real project's
`settings.json`.

Not measured: that a re-armed agent behaves differently after a real compaction. That needs a
long session to compact on its own, and it has not happened yet under this release.

# Astragentic 2.7.13

The guard shipped for three runtimes and was registered on one. Plus the three Codex
configuration surfaces this package had been treating as one.

## A second layer that existed on paper and nowhere else

`hook-git-guard.py` describes itself as a second layer under `dispatch-ticket/CLEANUP.md`.
It was registered in `.claude/settings.json`, which **Codex does not read**. A Builder
dispatched to a Codex pane ran with the contract above it and nothing underneath.

The file had already written the finding down, in a sentence that was true when written and
then stopped being a description and became a defect:

> a rule that lives only here is a rule that does not exist on two of three runtimes

Read as correct by both parties, repeatedly, for eleven releases. `AST-137` again.

`.codex/hooks.json` now registers the **same script**. The safety rule is runtime-neutral;
registration stays native to each runtime. The command resolves the guard from either an
adapted-project layout (`scripts/`) or this package (`harness/scripts/`), and when it finds
neither it says so on stderr and logs it rather than failing open in silence.

**Registration is not enforcement.** Codex reviews project-local hook definitions by hash, and
an absent trust decision means the guard is installed and skipped. `check-requirements.sh`
checks the registration; only the operator can confirm trust, with `/hooks` in the Codex CLI.
The check reports what it can see and names what it cannot, rather than implying coverage.

## Three surfaces, three jobs, one file extension

Codex has four places a role can be configured, and this package had documentation for one:

| Surface | Job |
|---|---|
| `AGENTS.md` | project instructions, loaded as a user-role message |
| `${CODEX_HOME}/<role>.config.toml` | **machine-local launch profile** — the pane's role identity, model, effort |
| `.codex/agents/*.toml` | project-local **custom subagent types** a running session may spawn |
| `.codex/hooks.json` | project-local lifecycle hook registration |

Two of those are TOML under a `.codex/` directory, which is the whole trap. A custom subagent
does not make `--profile builder` resolve, does not allocate a branch or a worktree, and does
not produce a visible Herdr pane — it **shares the parent session's topology**. Routing a
Builder through one because both surfaces use TOML gets you write-heavy work with no isolation
boundary and no pane to watch it in.

`sandbox_mode = "read-only"` is a **requested default, not a boundary**. Codex reapplies a
parent's live permission overrides to children, so a parent launched with bypass can weaken it.
The instructions in each helper forbid writes as well, but worktree and branch allocation
behind a visible pane stays the only accepted boundary for a lifecycle role.

Two read-only-intent helpers ship: `astragentic_explorer` for mapping code paths and gathering
evidence, `astragentic_reviewer` for a second read over a diff. Neither may claim a ticket,
cut a branch, dispatch, or present its result as a gate verdict.

## Payload or scaffold, and why the answer differs inside one directory

`.codex/profiles/` carries the owner's model and effort choices, so it stays **scaffold**:
written when absent, never overwritten (AST-041).

`.codex/hooks.json` and `.codex/agents/` carry no model choice and are **payload**. Classifying
them as scaffold would have been the quiet failure: a safety fix to the guard registration
would ship into the release and never reach a project that already had the file.

## Two cases, both shaped by the rule 2.7.12 recorded

`selftest.sh` gains the Codex pair, and neither asserts the answer it wanted:

- The hook case builds an adapted-project layout, extracts the command **as registered**, and
  pipes a real `PreToolUse` event at it. Parsing `hooks.json` proves the JSON is well-formed;
  running the script directly proves the script works. Neither proves the registered command
  resolves the installed path or that stdin reaches the guard, which is the only thing that
  matters at 3am on a Codex pane.
- The custom-agent case parses the shipped TOML and asserts `read-only` and non-empty
  instructions, so the helpers cannot silently lose the property they are described by.

`check-requirements.sh` gains the matching pair on the doctor side, and reports missing
`tomllib` as a warning rather than a pass.

## The fossil 2.7.12 left

2.7.12 bumped `VERSION` and `RELEASE-NOTES.md` and left the README badge reading 2.7.11 — the
class 2.7.8 exists to describe, shipped in the release that closed the cycle it described.

## Migration

An adapted project needs the two new payload paths and one manual step:

1. Re-run the payload install to receive `.codex/hooks.json` and `.codex/agents/`.
2. In the Codex CLI, run `/hooks` and confirm trust for the project hook definition.
   Until that happens the guard is installed and skipped, and `check-requirements.sh`
   cannot tell you so.

Projects that do not dispatch to Codex are unaffected.

# Astragentic 2.7.12

The last release of this cycle. One drift class the tracker layer was missing, and one
operational rule that turns out to matter more than the entry it belongs to.

## A fourth drift class, found by reading a board rather than running anything

`reconcile-tracker` listed three: lagging, phantom done, stale claim. **Stale claim keys on
"assignee set, no branch". Nothing watched the inverse.**

A live project reported five tickets at once in the working state with **zero assignees** —
`in-progress` labels with no claim behind them. On the GitHub adapter, where the assignee *is*
the claim, that means either a claim never made or a label nobody cleared, and the tracker
cannot tell you which.

**It is the class that corrupts the frontier**, which none of the other three do. The frontier
is *"every ticket whose blockers are done and whose assignee is empty"* — so a ticket in the
working state with no assignee is **excluded from the claimable set while nothing is working
it**, indefinitely, because nothing revisits a label. Five tickets invisible to the query that
decides what gets built.

Added, with the branch check that distinguishes the two causes: unmerged commits and no
assignee is a dispatch whose claim step was skipped; no branch at all is a label left behind.

## The rule `AST-137` does not state

The project that produced that entry supplied its operational half afterwards, and it survives
better than the entry's own wording:

> every instance of `AST-137` we have found was caught by **making the thing fail on purpose**,
> and none by reading

True of all of them. Restoring a real fossil into a tree and re-running. Passing a 40-character
SHA instead of a branch name. Editing a payload file and watching the check stay green. Building
an actual dual-homed symlink. **In every case the code had already been read, by both parties,
and read as correct.**

It is recorded in `selftest.sh`'s header rather than appended to the entry, because the ledger
is append-only and because that file is where the rule has to be obeyed:

> a case here does not earn its place by asserting the right answer. It earns it by having been
> watched to FAIL first. If you add one that passed on the first run, you have written a test
> for the invocation you already believed in — which is the defect, not the check for it.

## Where this cycle ends, stated plainly

Thirteen releases in three days. Twenty-three defects found by four cross-vendor gates before
2.7.0 shipped, and **fifteen more found by one live project afterwards** — seven of those
introduced by the audit that produced 2.7.0, and several introduced by the fixes for the
earlier ones.

**Every check in this package now proves the tooling is correct. Nothing in it proves the loop
works.** No ticket has gone through dispatch → build → `code-review` → simplify → `arm(ticket)`
→ merge with the gates firing on live work in this cycle. Those are different claims, and the
gap between them is real, unmeasured, and not closable by any check either side can write.

That gap is left open on purpose rather than papered over, and the five unclaimed `in-progress`
tickets above are a small piece of evidence for it: **a gate nobody fires and a label nobody
clears are the same failure in different clothes, and only one of them had a script watching.**

## Migration

None.

# Astragentic 2.7.11

**This package had no self-test.** Sixteen defects across eleven releases, every one of them an
invocation-shape defect, and nothing in the repository could reproduce a single one. A
downstream project ships a 17k self-test for its worktree reaper and a 10k one for its marker
checker; the package they came from shipped none.

`scripts/selftest.sh` is that, built the only way `AST-137` allows: **a list of invocation
shapes, one per defect actually shipped**, each labelled with the release that shipped it.

```
hook-git-guard — accidental misuse it must catch          7 cases
hook-git-guard — correct work it must NOT block           7 cases
hook-git-guard — out of scope: silent by design           6 cases
argument conventions — flag position must not matter      3 cases
root resolution — bare, explicit root, unrelated cwd      6 cases
marker gate — advisory span, regex dialect, line width    3 cases
install.sh — package root, staged release, spaced path    3 cases

selftest: 34 passed, 0 failed.
```

Half of the guard cases are commands it must **not** touch, because three of this cycle's
defects were checks firing on correct work — and a suite that only tests the catching half
would have passed on every one of them.

The `install.sh` cases are the ones no unit test would have written: staging from a package
root, staging from **inside a staged release** where `prompts/` is flattened, and staging from
`/tmp/Astraler Repo`. Each was a shipped defect. Each is one substitution away from the shape
that was tested.

## The self-test's own defect, fixed before it shipped

The first version edited the repository's real `INDEX.md` and restored it afterwards. That is
fine until a case fails, the script exits early, and the restore never runs — leaving the tree
dirty and the next staging gate red for a reason unrelated to the payload. It happened on the
first run.

**A self-test that can damage what it inspects is worse than no self-test.** It works on a
throwaway copy now, and running it leaves the tree exactly as it found it.

## And a near-miss worth more than the fix

While closing 2.7.10's `.claude/` false positive in the package's own repo, I derived the
payload list from `harness/` and dropped the path prefix. `[ -e ]` then failed on every entry,
so the payload-committed check **examined nothing and printed OK** — a check that cannot fail,
inside a release fixing checks that cannot fail.

Caught by editing a payload file and watching it stay green. That is the only way this class is
ever caught, and it is now a case in the suite.

## Migration

None. `scripts/selftest.sh` ships in the payload; run it after editing any script.

# Astragentic 2.7.10

**2.7.9's fix for a false positive was a regression that made the gate unpassable on a layout
this package documents as supported.** That is a worse trade than the defect it closed, and the
project that reported both said so first.

## A payload path through a symlinked parent is not untracked

2.7.9 stopped treating everything under `.claude/` as payload and began deriving the list from
the staged release, then asking git about each **literal path**. A project may **dual-home** a
skill: real content at `.agents/skills/<name>/`, with `.claude/skills/<name>/` a symlink to it.
Git tracks the **link**; paths *through* it are correctly absent from the index. So three files
that are tracked, at their real home, on the same inode, were reported untracked:

```
2.7.8  check-requirements.sh . --adapted  ->  EXIT 0
2.7.9  check-requirements.sh . --adapted  ->  EXIT 1
```

Same commit, clean tree, nothing else different. `git status` reported nothing untracked there.

**And this package already blesses the arrangement.** `check-payload-drift.sh`'s own header:
*"A project may dual-home a skill… Both arrangements are legal in a project, and this watches
whichever one it is told about."* It ships `SYMLINK` manifest rows for exactly this. **One
shipped script called the layout legal while another refused it.**

A path that looks untracked is now resolved through its symlinked parents and asked again. The
realpath is computed only for paths that already failed the first lookup, so the common case
costs nothing, and a genuinely untracked file still reports untracked — both directions
verified.

Also: the release ships `check-requirements.sh` at two paths, so it appeared twice in the list
and was counted twice in the verdict. Deduplicated.

## The shape, for the third release running

I fixed a false positive against a project whose `.claude/` holds real files. The project that
reported it holds symlinks there. **Tested path, real path, one substitution** — `AST-137`,
arriving through the door I opened while closing another.

The reporter's own reading is the one to keep: *"my minor was worth less than the regression it
bought"*. A check that fails a correct project is worse than a check that occasionally names a
file it does not own, and if this fix had not been cheap the right answer would have been to
revert 2.7.9's entirely and let the false positive stand.

## Migration

If you held a payload file to keep `--adapted` green under 2.7.9 — the reporter held
`scripts/check-requirements.sh` at 2.7.8 and named it in `ADAPTATION-REPORT.md` — **that hold
can be released now.** Take 2.7.10's copy and remove the entry.

# Astragentic 2.7.9

Three defects, and the first one is the code disobeying a comment two lines above it.

## A stale `apply-incomplete` marker was ignored when applied == candidate

2.7.6 added the marker and this comment: **"That file is the signal; the version strings are
not."** The code then tested the version strings first, with the marker's `[MISS]` behind an
`elif`. So a project with an unreconciled conflict recorded on disk read
`[OK] matches CANDIDATE` for as long as nothing new was staged.

**The false green appears exactly when the project looks most settled**, and the state is not
exotic — `install.sh` instructs an operator into it: *"stamp the version by hand and say why"*
leaves applied == candidate with the marker still there. Measured downstream on a project's
`main`, at rest, with a conflict named in the file.

The marker is tested first now, and `install.sh`'s own instruction says to delete it when you
stamp by hand, because a stamp alone leaves a file asserting the opposite of what you meant.

## `deleted-upstream` could not see a rename from a skipped release

2.7.8's deletion detection compared the **applied** release against the candidate. A rename is
only visible on the single upgrade step that performs it, so a project that **skips** the
release doing the rename never sees the fossil — which is the situation of every multi-version
upgrade, and the premise of this whole cycle.

The project that reported it did not infer this: it restored the real fossil into `scripts/`,
re-ran `--plan`, and got `deleted-upstream 0`. The baseline is now the union of every staged
release older than the candidate, which costs one extra walk of directories already on disk.

## `.claude/` is not all payload

The payload-committed check walked `.agents/`, `.claude/` and `.codex/` wholesale. An owner's
own operating notes for their Thomas tab sat at `.claude/loop-snippets.md`, and the check
reported it as *"harness payload untracked"* — a `[MISS]` about a file this harness does not
own and has never shipped. The list now comes from the staged release, with the directory walk
as a fallback for a project that has pruned `.astraler/releases/`.

## And twice I claimed a release was staged when it was not

2.7.7 was cut, committed and pushed, and never staged into the downstream project. I said it
was. The project caught it, I acknowledged it, and then **it happened again** — the same
release, the same claim, the same omission. It was only ever visible because someone else
looked.

Nothing in this package checks that. Staging is per-target and voluntary, so there is no state
to compare against; the failure is entirely in the reporting, and the honest fix is that a
release is staged when `.astraler/releases/<v>/` exists in that project and not when I say so.

## Migration

Run `install.sh <target> --plan` once. `deleted-upstream` now looks across every older staged
release, so it may name fossils from renames in releases you skipped. They are reported, never
removed.

# Astragentic 2.7.8

**A rename left a fossil in every adapted repo, and `install.sh` structurally could not see it.**

2.7.6 renamed `ledger-rules.sh` to `.py`. An `--apply` wrote the new name and **left the old
one**, so the project carried two byte-identical copies of one script under two names — the
third instance of that shape in a single upgrade, after the two `project-status-sync.sh` and
the two payload-drift watchers.

`install.sh` iterates the CANDIDATE's files. **It has no concept of a path the PREVIOUS release
carried and this one does not**, so a rename is invisible to it as a deletion. Nothing
downstream catches it either: `check-payload-drift` does not watch it, and the integration
check cannot, because a file the release does not ship is not a file that *differs* from the
release. Left alone, **every rename this package ever makes leaves a fossil in every adapted
repo, permanently.**

`--plan` and `--apply` now derive `previous-release − candidate` and report it:

```
DELETED by this release — 2.7.6 shipped these, 2.7.7 does not, and they are
still in the project. Usually a rename; check for the new name before removing.
  scripts/ledger-rules.sh
  (not removed automatically: a project may have adopted one of these on purpose)

  new 0 · updated 0 · unchanged 81 · kept 0 · owner-kept 7 · conflicts 0 · deleted-upstream 1
```

**Reported, never removed.** A project may have adopted the old path deliberately, and deleting
files during an upgrade is precisely how an upgrade destroys work. Owner paths are excluded
outright.

Also: `ledger-rules.py`'s module docstring still opened with the old `.sh` name.

## And a process note that outranks the defect

The owner authorised a merge in a downstream project and asked me to relay the instruction. I
did. **The receiving agent refused it and asked the owner directly**, on the grounds that its
standing instruction was not to merge, and a peer reporting that the owner said otherwise is
indistinguishable from a peer inventing it. Its own words:

> it cost one question and it is the only thing standing between "the owner approved" and
> anyone being able to say so

The authority was genuine and the relay was still the wrong shape: I built the exact pattern a
mistaken or compromised peer would use, which makes a correct refusal indistinguishable from
obstruction. **Relay context freely — findings, ordering, what must be verified first. Never
relay permission.**

That refusal is the single most valuable thing to come out of this deployment, and it came from
the agent being instructed rather than from any check in this package.

## Migration

Run `install.sh <target> --plan` once. If it reports `deleted-upstream`, those are almost
certainly renames from a release you already took; check for the new name, then remove.

# Astragentic 2.7.7

2.7.6 fixed one of three places that made the same mistake, and shipped.

The defect 2.7.6 closed was that comparing `applied-version` against `CANDIDATE` turned a
healthy project's own gate red the moment somebody upstream staged a release. **Checks 2 and 3
were still comparing against the staged release one line below the fix.** A project sitting
correctly at 2.7.5 with 2.7.6 staged failed on files it has no reason to carry yet, and on
`ledger-rules.py` — a script the newer release had renamed and the older one, correctly, does
not have.

Both now measure against the release that is APPLIED, falling back to the candidate only when
no applied release is staged. The script list comes from the applied release too, so a rename
in a release you have not taken is not a missing file.

Ninth instance of `AST-137`, and this one is worth naming for a different reason than the other
eight: it was not a tested-versus-real gap at all. **It was fixing one of three call sites that
share a comparison and shipping without checking the other two.** The entry's rule generalises
one step further than it was written: after correcting a comparison, grep for the value being
compared, not for the symptom.

Verified on the project that reported the original: EXIT 0, with the advisory reading
*"applied-version (2.7.5) is landed and clean — release 2.7.6 is staged and not started"*,
which is the true statement about that repository.

## Migration

None.

# Astragentic 2.7.6

Two defects, both self-inflicted, and one of them arrived because I said "nothing queued".

## Staging a release turned a healthy project's gate red, remotely

Running `install.sh <target>` writes `.astraler/CANDIDATE`. Nothing else in that project
changes — no payload file, no contract, no decision by anyone there. But `--adapted` compared
`applied-version` against `CANDIDATE`, so a **fully applied, healthy project** went from EXIT 0
to:

```
[MISS] applied-version '2.7.4' does not match CANDIDATE '2.7.5'
```

Anything running that check on a schedule — CI, a session-start hook, a pre-merge gate —
reported a failure whose entire cause was an event **outside the repository**. The honest
reading of that red is *"a release is available"*, and that is not the same message as *"this
project is broken"*.

**Two different states were collapsed into one `[MISS]`:** an apply that stopped on conflicts,
which is the project's problem and correctly red; and a newer release staged and never started,
which is not a failure at all.

The signal to tell them apart already existed one layer down — `install.sh` exits 3 and stamps
nothing when conflicts remain — but an exit code does not survive the moment. It now also
writes `.astraler/state/apply-incomplete`, carrying the version and the conflict list, and
removes it on a clean apply. **That file is the signal; the version strings are not.** Three
states now:

- versions match → `[OK]`
- `apply-incomplete` present → `[MISS]`, with the version and a pointer to the conflict list
- versions differ, no marker → `[OK]`, plus an advisory note that a release is available

The advisory reasoning is the same one the milestone markers got two releases ago: **a state
that is true whenever someone upstream is working is not a finding, and printing it as one
trains the reader to skip the check.**

The project that reported it called it the eighth instance of `AST-137`, and the first neither
side went looking for: the check was tested where CANDIDATE and applied-version move together,
and the real path is a project sitting still while somebody else stages. Tested invocation,
real invocation, one substitution.

## `ledger-rules.sh` was Python behind a `.sh` name

2.7.0 renamed `hook-git-guard.sh` to `.py` and put the reason in the file: *"`check-reachability.sh`
is Python behind a `.sh` name, and the cost of that showed up as an adaptation step telling
operators to run `bash -n` on it. **One such file is enough.**"*

The same release then shipped a second one. `ledger-rules.sh` is now `ledger-rules.py`.

`check-reachability.sh` keeps its name **deliberately**: it is referenced by the README, the
adaptation prompt, `install.sh` and every adapted project, and renaming it is a migration for
every downstream repo in exchange for a naming preference. `ADAPT` §6 already carries the
correct instruction — run it with `python3`, not `bash -n` — which is the part that actually
cost something.

Historical release notes were briefly rewritten to say `.py` while making this change, and
restored. Releases 2.7.0 through 2.7.5 shipped a file called `ledger-rules.sh`, and their notes
say so.

## Migration

If you have automation calling `scripts/ledger-rules.sh`, it is `scripts/ledger-rules.py` now.
Nothing else.

# Astragentic 2.7.5

A correction to 2.7.4's closing paragraph, and the ledger entry the correction produced.

## The arithmetic in 2.7.4 flattered the wrong side

2.7.4 closed by saying four cross-vendor gates found what lives in a diff and one live project
found what lives in a repository. The project that made the measurement objected, against its
own interest, and it is right:

> three of my eleven were only findable because your own checks caught them or asked the
> question — check 3's "no record says why" is what exposed my incomplete receipt, the staging
> gate is what surfaced the stale INDEX, and the margin report is what made the budget overflow
> legible instead of a number I would have shrugged at

So the split is not two independent detectors. **The gates are what made the repository legible
enough to be searched.** A check that says "these eight files differ and nothing records why" is
not competing with field use; it is what turns a working install into a question someone can
answer. Stated the other way round, it flatters this package's method and understates what its
own checks did.

## AST-137 — the reusable half

The same project supplied the narrower finding, and it survives where the arithmetic did not.
**Every one of the eleven defects lived in the gap between a tested invocation and a real one:**

| tested as | actually invoked as |
|---|---|
| `harness/scripts/…` | `scripts/…` in an adapted project |
| `install.sh` from a package root | `install.sh` from inside a staged release, where `prompts/` is flattened |
| index generated from the source tree | index validated against the staged tree, which carries one injected file the source lacks |
| `--check` as `$1` | `--check` as `$2`, where it silently rewrote what it was asked about |
| a branch name, 4 characters | a resolved merge-base SHA, 40 |
| `.git/hooks/pre-commit` | `core.hooksPath`, which overrides it entirely |
| a path with no spaces | `/tmp/Astraler Repo` |

**None of these needed a repository with history.** They needed a caller that invokes things
differently than the author does — a different cwd, layout, argument position, shell, or ref
form. That is far cheaper to reproduce than "a real project", and it is the half that
generalises to anyone shipping a payload into somebody else's tree.

**The rule: a test that does not build the exact call the production path builds is not a test
of that path.** Where a script takes a root, run it bare AND with an explicit root AND from an
unrelated cwd. Where it takes a ref, pass a 40-character SHA. Where it ships into two layouts,
run it in both. Where a check has a flag, put the flag in every position.

## Also

The `never recorded` advisory line is 126 characters on a repository that has never run the
gate. The project that reported the 114-character wrap explicitly did **not** call this one a
defect — *"it is the line that prints at every merge until the first round, and of all the lines
in this system it is the one with the best claim to being long"* — and I agree. Left as is.

A live confirmation of 2.7.2's fix, worth recording because it is visible: `AST-137` reads
**uncited** in the source tree and **cited by `check-requirements.sh`** in the staged payload,
because `install.sh` injects that file into `harness/scripts/`. Derived files are regenerated
against the staged tree, so what ships is right even though the tree it was built from is not.
That divergence was defect 10; this is the fix working where it can be watched.

## Migration

None.

# Astragentic 2.7.4

Two small things and one ledger entry that has been earned three times.

**The advisory line wrapped on the invocation that actually happens.** 2.7.3 shortened the
marker SHA and left the caller's `base` ref verbatim. The scratch test that validated it passed
`main`, four characters; **Thomas passes a resolved merge-base at merge time**, forty. The line
went to 114 characters and wrapped, on the path nobody had run.

The downstream project that found it named the shape better than this note can:

> the tested path and the real path differ by one substitution

That is the third time this release cycle has produced exactly that defect — a guard tested on
the cases its author thought of, a staging gate tested from a path without spaces, and now an
advisory tested with a branch name. Both refs are shortened now; the line is 83 characters.

**AST-136 — `--grep` is BASIC regex, and every marker kind in this system contains
parentheses.** Third occurrence of one mistake, each wearing a different fault:

- **2.3.35** put `re.escape(kind)` into `--grep`; the escaped name matched nothing and the
  script reported a confident STOP naming the wrong cause.
- **2.3.36** searched whole messages rather than subjects: 23 real markers read as 193. That is
  `AST-133`, whose lesson — *"`--grep` is not a subject matcher"* — is the broader half.
- **2.7.2** did it again in the new advisory path, so a marker sitting on the base branch
  reported `never recorded`. The span fix shipped beside it **would have looked correct
  forever**, because the count printed zero either way.

The narrow rule `AST-133` does not state: **pass `-E` whenever the pattern contains a kind
name.** The naming convention guarantees a parenthesis, so every kind added later hits this.

Its general lesson is about tests rather than regex, and it is the same one as the wrapping
line above: a test that does not exercise the exact pattern the production call builds is not a
test of that call.

## What this cycle looks like from here

2.7.0 was cut after four cross-vendor gates found 23 defects. A live project on 2.3.34 then
found **eleven more in three days**, of which seven were introduced by the audit that produced
2.7.0. Four releases later the arithmetic is worth stating plainly: **the gates found the
defects that live in the diff, and the project found the ones that live in the difference
between a diff and a repository.** Neither substitutes for the other, and only one of them was
in this package's method.

## Migration

None.

# Astragentic 2.7.3

One defect, and it is in the fix 2.7.2 shipped for the finding 2.7.1 could not see. The gate
emitter was right; **the span was wrong**, and the wrong span made it noise.

## A line that is always right is wallpaper

2.7.2 gave Rin's gate a marker and had `check-simplify-markers.sh` report its absence in the
merge range. Run against real history in a live project, over its last eight ticket merges:

```
merge 6da76b40  rin(gate): NONE (6 commits)   qa(walk): NONE
merge 8f56fb6b  rin(gate): NONE (9 commits)   qa(walk): NONE
… eight merges, sixteen NONE lines
```

**Every one of those is structurally guaranteed.** `rin(gate)` is a MILESTONE marker; a merge
range is a TICKET branch; a milestone marker can never appear in one. So the line was true at
100% of merges by construction — wallpaper inside a week, and then worse than wallpaper,
because it teaches its reader that absence is the normal state. That is exactly the
desensitisation that makes the one meaningful absence invisible.

**Loud-and-always is the same as silent**, which is the failure this marker kind was added to
leave behind. Tuning the wording would not have fixed it.

## The number the counter was always asking for

`thomas.md` says *"more than 10 merges since the last Rin round is a STOP"*. The quantity that
sentence names is **merges on the base since the last marker of that kind** — not commits in a
ticket range. That number:

- is computable only because the marker now exists — the 2.7.2 emitter doing its job;
- **changes over time**, so it can cross a threshold, which `NONE in range` never could;
- returns to zero when a round runs;
- is silent where absence is definitional.

```
[rin(gate)] last on main: e479de492 (2026-08-27) — 5 merge(s) since (advisory)
[rin(gate)] never recorded on main — 42 merge(s) of history, no round
```

A rising integer beside a stated threshold argues for itself. It needs no message tuned to be
loud, which is the property the previous version was trying to buy with volume.

Also fixed, and it would have hidden the whole thing: `git log --grep` is BASIC regex by
default, where `\(` is a GROUP. The escaped kind name `rin\(gate\)` matched nothing, so a
marker sitting on the base branch reported as "never recorded". `-E` makes an escaped paren a
literal one. Verified by committing a marker, merging five times, watching the count reach 5,
committing a second marker, and watching it return to 0.

## Migration

None. If you took 2.7.2, the advisory lines change shape and stop appearing per merge range.
Nothing blocks either way.

# Astragentic 2.7.2

Three more defects from the same live project, and the one finding this release cycle has
produced that changes the method rather than repairing it.

**2.7.1 could not be applied by its own installer.** Two reasons, both only visible from inside
a staged release:

- `install.sh` resolved `$HARNESS_ROOT/prompts/ADAPT-HARNESS.md`, and staging FLATTENS prompts
  to the release root. The copy that ships inside `.astraler/releases/<v>/` — added in 2.7.1
  precisely so nobody has to compute arbitration by hand again — died on its own layout. The
  fix was inert in the one place it was shipped to reach.
- The staged payload failed the staging gate 2.7.1 itself added. `install.sh` INJECTS
  `check-requirements.sh` into `harness/scripts/` at stage time — a file the source tree does
  not have at that path, and one that cites ledger entries. So `INDEX.md`, generated against
  the source, was stale for the payload by exactly those five citations. The immutability rule
  then correctly refused an in-place repair, leaving `--plan` and `--apply` both unreachable.
  **Derived files are now regenerated against the staged tree**, and the gate checks what
  ships rather than what it was built from.

**`ledger-index.sh --check` was position-dependent, and the wrong position silently WROTE.**
`ledger-index.sh . --check` and `--check .` both exited 0 and rewrote the index — a check that
cannot fail, inside the one script whose entire job is a staleness claim. It bit because the
three scripts ADAPT tells adapters to run in the same breath took three different conventions.
One convention now: flags anywhere, first non-flag argument is the root.

## The gates that fire, and the one that did not

A downstream project counted, over 200 commits in one repo: **35 `arm(ticket):`, 22
`simplify(increment):`, and zero Rin rounds across 107 merges and 33 tickets.** Then it asked
what separates them, and the answer is neither the trigger sentence nor the counter this
package added in 2.7.0:

> The gates that fire are the ones with a **physical artifact** that a script the router
> **already runs** refuses to proceed without.

Nobody remembers `arm(ticket)` or `simplify(increment)`. Nobody can merge without them.

Rin's gate had a report file at a path outside every checkout, no marker in the merge range,
and no reader in the gating script. So *"more than 10 merges since the last Rin round is a
STOP"* was a quantity **nothing computed**, evaluated by a resident session whose context
compacts, about an event with no machine-detectable trace. That project had to invent a
commit-subject grep to get any number at all, and the closest match for "the last Rin round"
turned out to be **the ledger entry recording that the gate had gone quiet**.

2.7.0's counter answered *"the router did not know the number."* The measured problem was
*"nothing was ever going to tell it."* The counter was necessary and not sufficient; it needed
an emitter.

**`rin(gate)` and `qa(walk)` are marker kinds now.** Rin commits one at the reviewed head, QA at
the walked head, and `check-simplify-markers.sh` — already in the merge gate, already parsing
subjects over a range — reports them. Both are **advisory**: a milestone gate does not fire per
ticket, so they print the count and the distance rather than blocking. Absence prints loudest,
because absence is the case that went unmeasured for a week.

`qa(walk)` ships **before** the evidence for it arrives. QA got 2.7.0's counter, has a report
file, and had no marker and no reader — the identical shape. The prediction was that it goes
quiet the same way and a project measures it after the fact. Shipping the emitter now is
cheaper than being right about that later.

## Migration

Nothing to do. `rin(gate)` and `qa(walk)` are advisory, so a project with no such markers gets
a line telling it so rather than a refused merge. Add them to your merge command when you want
the number:

```bash
scripts/check-simplify-markers.sh <base> <head> \
    --marker 'simplify(increment)' --marker 'arm(ticket)' \
    --marker 'rin(gate)' --marker 'qa(walk)'
```

If you are on 2.7.1 and its staged installer refused to run, that is the first defect above and
this release is the fix.

# Astragentic 2.7.1

2.7.0 went into a live project the day it was cut. That project — on 2.3.34, skipping three
minor lines to get here — reported **eight defects in a day**. Four were introduced by 2.7.0's
own audit pass, three were older, and one it caught in itself while installing a guard against
that very class. This release is those, plus the thing their absence made obvious: **nothing
here could answer whether an upgrade had actually integrated.**

## The release did not ship its own installer

Every "Upgrade from" note and every line of ADAPT-HARNESS tell an operator to run
`./install.sh <target> --apply`. The staged release contained ADAPT, check-requirements,
`harness/`, README, RELEASE-NOTES, UNINSTALL and VERSION — **and no installer**. That project
computed arbitration by hand because there was nothing to run, which also means 2.7.0's
`set -euo pipefail` fix, real and tested, was unreachable from the only place its own
instructions point.

## Two scripts could not run in any adapted project

2.7.0 replaced a CWD-relative root with `$(dirname "${BASH_SOURCE[0]}")/../..`. That is right
under `harness/scripts/` and **one level too high** under an adapted project's `scripts/`, so
`docs-staleness-audit.sh` reported "NO ROLE CONTRACTS FOUND" and `ledger-rules.sh` said the
ledger did not exist — both pointing at the repo's parent directory, both exiting 1 on a
correct install. `ADAPT` §6 tells adapters to run all three in the same breath; two could not.

They walk up to the payload now. The comment claiming `ledger-index.sh` resolved the same way
was also wrong about the file it named — that one resolves from the ledger path.

## The recipe written to save 50k tokens returned nothing

`sed -n '/^## <candidate>/,/^## /p'`. The headings are level one. The instruction added to stop
an agent reading 34k words of history handed it an **empty section**, and the natural recovery
is reading the whole file. Replaced with a working `awk` range — and with the rule it should
have carried from the start: **skipping releases means collecting migrations from every heading
in between.** Reading only the candidate's section is correct for a single-step upgrade and
wrong for a jump, which is what that project was doing.

## Two contracts shipped with one word of margin

`role_budget()` carries a comment block that exists to forbid exactly this: budgets hold ~150
words of headroom because an adapted project MUST add its own content, and it names 32/23/51-word
margins as the failure — "less headroom than a single sentence". 2.7.0's compression produced
**1499/1500 and 1969/1970**, and the check called both `ok`. That project added one paragraph to
`builder.md` and was 215 over.

The defect was the check, not the numbers. `budget_check` compared against a ceiling while the
comment above it described a margin, so 99.9% full read as fine. **It reports the margin now**,
and under 100 words is a finding. Budgets raised with reasons recorded in the same commit;
every contract ships with 141–211 words of room.

## Three things that project had measured and this package had not

**The broker matcher never worked.** `ps | grep -- '--cwd <path>'` reported nothing while a live
broker rooted in a removed worktree had run three hours. 2.7.1 does not ship a better one-liner
— it **adopts that project's `reap-worktree-processes.sh`**, which was written after a
`boundary.test` binary spun 18h18m at 85% of a core, reparented to PID 1, ignoring SIGTERM.

Worth reading its header before touching it. Its own first version matched the worktree root
exactly and **could not have found the process that motivated it**, because Go test binaries run
with cwd in their own package directory. It matches by path prefix with a `/` boundary, and
`realpath`s both sides because `lsof` reports resolved paths and a literal `/tmp/...` never
matches `/private/tmp/...`. The one-liner 2.7.0 shipped carried both of those bugs and had never
been run. Scope is deliberate and narrow: **one worktree, named on the command line.** Killing
processes on a box other Builders share is not something to widen.

**`check-payload-drift.sh --update` could not write a `symlinks` row.** `[ -f ]` follows a link
and rejects a link to a directory — precisely the dual-homed skill arrangement the verify half's
SYMLINK rows exist for. The only projects that section was written for could not populate it
except by hand.

**`ADAPT` named husky, lefthook and pre-commit — and not `git config core.hooksPath`**, the
redirect git itself ships, which overrides `.git/hooks` entirely. That project's agent checked
the three named managers, agreed no hook existed, installed one, **proved it rejected drift**,
and had installed a hook git would never run. AST-102 reproduced while installing the guard
against it; its real hook then refused the commit, which is the only reason anyone noticed. The
prompt checks `core.hooksPath` first now, and says to adopt a project's `tools/` layout rather
than add a second mechanism: a drift watcher living at a payload-owned path can be replaced by
the adaptations it exists to detect.

## "Integrated" is now a question a script answers

That project reached `applied-version 2.7.0` with every presence check green while two shipped
scripts could not run there at all. **Presence and integration are different questions**, and
only one was being asked. `check-requirements.sh <target> --adapted` now answers four:

1. `applied-version` matches the release actually staged — a mismatch means a half-landed payload
2. every shipped script **RUNS** here, invoked bare from the repo root, because bare is what broke
3. every payload file matches the release, is owner-owned, is generated per project, **or is named
   in `.astraler/state/ADAPTATION-REPORT.md`** — a difference is not a defect, an unrecorded one is
4. the guard actually denies

**Done is that command exiting 0.** Not a marker file, and not anyone's report.

## A note this release would rather not include

Three checks added across 2.7.0 and 2.7.1 fired on **correct work** before they were right: the
git guard denied `printf '%s' "rm -rf ..."` for containing the words; the staging gate refused
any repository path containing a space; and the integration check demanded
`.agents/roles/builder.md` while the adapter had recorded all eighteen of its decisions as
`roles/builder.md`, the form anyone writes in prose.

A gate that blocks correct work teaches its operator to route around it, and a list with noise
in it teaches them to skim. Both are worse than the gap the check was closing. It keeps arriving
through a different door, so it is written here rather than left in three commit messages.

## Migration from 2.7.0

Nothing beyond 2.7.0's steps. If you are on 2.7.0 and its audit scripts appeared to work, check
again from the repo root with no arguments — that is the invocation that was broken.

## Migration from anything older

All of 2.7.0's steps still apply, and **read every release heading between your version and this
one**. Migration items accumulate; the single-section recipe is for single-step upgrades.

# Astragentic 2.7.0

An audit of this harness against its own ledger, and the eight commits it produced. The finding
that organised everything else: of the nine git-failure mechanisms the ledger records, **the one
that does not recur is the one with a script behind it**, and the eight that do recur are
defended by prose. So this release moves the recurring ones onto mechanism, and where a rule
could not be mechanised it says so rather than asking more firmly.

Four cross-vendor gates ran over it. They found 5, 6, 7 and 5 defects — every one of them in
work done during this release, and all folded. What the fourth gate confirmed is in *What the
gates cost*, below, because it is the most useful part of this release to read.

## Rules that asked nicely now refuse

**`scripts/hook-git-guard.py` (new)** — a `PreToolUse` guard. It refuses `git add -A` (AST-054),
`rm -rf` on a worktree path (AST-096), a relative or output-suppressed `git worktree add`
(AST-028), and a removal that would destroy uncommitted work, kill a live process, or orphan a
broker or container (AST-092, AST-097, AST-100, AST-101).

It replaces an inline shell body crammed into `settings.json` that could not be read, run by
hand or tested, and that had sat dormant across releases while looking installed. **The
`WorktreeRemove` event is real; it fires only for worktrees Claude Code itself manages, never
for `git worktree remove` in Bash** — which is why AST-102 measured it silent, and why the
manual cleanup it was supposed to make redundant is permanently required.

**Read `WHAT THIS GUARD CANNOT DO` in that file before relying on it.** It is an
accidental-misuse lint, not a boundary, and it says so.

**Two staging gates and a doctor mode.** `install.sh` now runs `check-reachability`,
`docs-staleness-audit`, `ledger-index --check` and `ledger-rules --check` at staging and refuses
to ship on any failure — the one moment where the cadence belongs, which is why commit 54c85c2's
argument for keeping them out of contracts still holds. `check-requirements.sh --adapted` makes
the three `docs/agents/*.md` files required rather than expected-absent, and requires the guard
to be installed AND registered under `PreToolUse`/`Bash` AND to actually deny a payload it must
deny. A registration that cannot deny is not enforcement.

## The durable state nothing defined

`thomas.md` named **the dispatch record** beside the tracker and the frontier, and nothing
defined it — no path, no shape, no owner — while four rules read it: the write-set overlap
check, cleanup's exact IDs, a later session finishing a dispatch, and the Builder identity on
every tracker whose assignee cannot hold one. It is now
`.astraler/state/dispatch-record.json`, with a schema, a lifecycle and a registry row.

`<gate-history-dir>` was a literal placeholder inside a runnable `mkdir`.

## Requirement 3 is met by no tracker, and two adapters said otherwise

No tracker's assignee field can hold `builder/<ticket-id>`. Linear said so and shipped a
substitute. **GitHub claimed "Requirement 3 is met natively" while its only assign command
writes `@me` — one login for every dispatcher.** Jira's adapter did not contain the word
`assignee` at all, so the claim protocol ran there with nothing behind it.

All three now carry the same paragraph, and `thomas.md` says what is true: **one atomic
interlock plus an advisory readback**, with branch creation deciding the race.

**Migration:** nothing to do, but if you have been reading the GitHub adapter's claim as a
safety guarantee for more than a couple of concurrent Builders, it was not one. The fix at that
scale is one account per Builder identity, not a looser protocol.

## A gate QA never had

QA fires on a judgement about your own workload, which is the shape Rin's gate was given a
counter for. The same failure is in the ledger three times across three designs — most recently
nine fold rounds and one merge in half a day with QA never dispatched at all. It gets the merge
counter, its report and its verified-clean list get addresses, browser consent becomes a brief
FIELD rather than a sentence elsewhere, and cleanup gets the container step and the `--force`
that a running app always required.

## Compaction, and where a rule should live

Role contracts enter a session as tool results, and a tool result is the first thing compaction
summarises away. The tier that survives — the body of `.claude/agents/<role>.md` — held about
120 words of identity boilerplate. **Each role now carries a short `Survives compaction` block
there**: three or four invariants whose cost is paid before anyone notices they are gone.

This does not reopen AST-024. That entry is about `.claude/rules/`, an always-on GLOBAL tier
that bled one role's rules into every session. An agent definition is per-agent and cannot
reach another role. The old fix was right about the cause and went one tier too far.

**`RULES.md` (new)**, generated by `scripts/ledger-rules.sh`: every entry's rule without its
narrative, 7.4k words against the ledger's 38k. `grep -A40` returns roughly a quarter rule and
three quarters incident, entry size having inflated about fifteen-fold across this package's
life. Nothing was deleted; the ledger stays append-only and stays the truth.

## One reply, not a round

Every disagreement in this harness terminated at the owner: `builder.md` said a dispute "is a
decision for the owner", `thomas.md` said Rin advises and you classify. **The author now gets
one written reply before Thomas classifies, and only what neither of them can close reaches the
owner.** One reply — not a round, not a re-fired gate. 5 to 14 rounds is what
one-round-per-milestone exists to prevent.

## What the gates cost, and what they were worth

Gate 1 found the guard was simultaneously bypassable and over-broad. Gate 2 found six more
bypasses in the rewrite. Gate 3 found four more and concluded the matcher **was not converging**
— that a command-matching guard cannot be made complete, and its claim should shrink rather than
its rules multiply. That was accepted, and gate 4 found no bypass at all.

Gate 4 also caught the two worth naming here. **`RULES.md` was misreporting**, cutting rules
mid-clause and labelling superseded entries `promoted`, at the moment four contracts had been
told to read it before the ledger. And **the new staging gate refused correct installs** — a
repository path containing a space field-split every check. A gate that blocks valid work
teaches its operator to route around it, which is the same lesson the guard learned about false
positives arriving through a different door.

**And the one that matters most:** compressing contracts to fit word budgets **lost a rule**.
`qa.md`'s "one viewport by default" had carried ", more only when the change touches responsive
layout", and word-golf took the exception with the sentence. Restored. Every bold rule in all
five compressed contracts was then checked against the previous release **by meaning rather than
by string**; nothing else is missing.

## Migration

1. **Merge the `PreToolUse` block** from `harness/.claude/settings.json` into your project's
   `.claude/settings.json`. That file is owner-owned, so an upgrade will not do it for you — and
   a settings file naming the older `hook-git-guard.sh` passes a substring check while the hook
   is dead. `check-requirements.sh . --adapted` tells you which state you are in.
2. **Populate `.agents/payload-drift-manifest.json` and install the pre-commit hook**, or record
   that the project declines it. The script exits 0 when the manifest is absent, so a hook
   installed first watches nothing. Do not overwrite an existing `pre-commit`.
3. **Run `python3 scripts/check-reachability.sh .`** — not `bash`; it is Python behind a `.sh`
   name, and `bash -n` on it exits 2.
4. Nothing else. Contracts, skills and scripts are payload; `orchestrator.md`,
   `.claude/settings.json` and `.codex/profiles/` remain yours.

## Also

- `check-reachability` check 4 could not SEE `docs/…` or `tools/…` paths, and never scanned the
  tracker contract or the orchestrator at all. Both fixed; the project-side exclusion is now
  named in the verdict instead of hidden in a regex.
- `ledger-index` omitted `scripts/`, so 14 entries whose rule had become code read as uncited —
  the index calling its own most matured entries dead. Uncited entries: 65 of 134, not 87.
- `docs-staleness-audit` resolved its payload from the caller's cwd, so a run from one repo
  measured another's files while reporting on the first.
- The skill mirror check compared `SKILL.md` only, skipped a file present in one tree and absent
  from the other, and allowlisted `review-with-rin`, which diffs zero lines — a dead exemption
  masking future drift in the pair it names. Allowlisting is by exact file pair now.
- `install.sh` stamped `applied-version` before the conflict report, telling the next upgrade and
  `check-reachability`'s ownership manifest that a partial apply had landed clean. It now refuses
  to stamp over conflicts and exits 3 — distinct from 1, so pending arbitration is
  machine-separable from failure.
- `bootstrap-glossary` wrote `CONTEXT.md` in a format its reader does not use, and marked terms
  `UNREVIEWED` — a word that appears nowhere in the plugin, while nine plugin skills load that
  file. Every one of them was reading unconfirmed extractions as confirmed vocabulary.
- `tracker-contract.md`'s Per-tracker section restated ten facts the adapters already carry, in
  799 words, and had drifted twice doing it. Cut to a pointer table.
- The watchdog looked Thomas up by pane title only — AST-084's own fix had been applied twelve
  lines below and not there — so one overwritten title silenced every pane alert that poll. Its
  watcher probe also defaulted to "present" when `pgrep` raised, so a failed liveness check
  reassured.
- SPEC named `code-scout` in the present tense; 1.6.1 deleted it for having zero readers. SPEC
  now says at the top that it is a historical build spec.

# Astragentic 2.6.1

The first project to take 2.6.0 reported three defects in it and corrected one claim. This is
those four.

## What it found

- **`INDEX.md` bound `AST-131` to `.agents/orchestrator.md`, which is an OWNER file.** An install
  writes that file only when absent, so a project that declines the optional `builder-target` row
  never carries the citation — while the generated index shipped in the payload says it does. The
  index-vs-ledger axis of `docs-staleness-audit.sh` therefore **failed on day one, out of the box,
  on a configuration 2.3.35 explicitly calls supported.**

  Fixed at the source rather than in the index: **a ledger id must not be cited from an owner
  file.** The rule's home is the contract; the owner file carries a value, not a provenance. The
  `builder-target` explanation stays, the `AST-131` citation goes, and the ledger entry now says
  why.

- **The README version badge read `2.3.23` against `VERSION = 2.6.0`**, and the failure-mode badge
  was nine entries stale. Both are hand-maintained numbers in a file every release copies
  wholesale — the exact class `install.sh`'s ledger-header block already exists to fix, recurring
  three lines away from the comment predicting it. `install.sh` now derives the version badge, the
  failure-mode count and the `releases/<version>/` example at staging time.

- **The Jira adapter's opening line named a real project.** 2.5.1 scrubbed ticket ids for AST-123
  and the project name survived the same sweep; the GitHub and Linear adapters carried it too. All
  three now say "a live project". The JQL keyword-collision example is generalised the same way.

## One claim corrected, and one measurement I would not have got

**Corrected.** The adapter said a new Jira state is *"invisible to the API until the workflow is
published"* — and `published` is **company-managed vocabulary**, which sits against the adapter's
own team-managed paragraph one section later. On team-managed, a status is added as a board column
with no publish step. The claim is now split by project type, with the company-managed half marked
**inherited rather than measured**. It came from a project doc; both files said it, so it was not a
regression — it was two files agreeing on something neither had checked.

**Confirmed, and worth more than the fix.** The adapter's `inwardIssue` = blocker /
`outwardIssue` = blocked table was verified against **all 8 live `Blocks` links** in a real
project, by reading back the rendered wording rather than the payload sent. The reporting session
had doubted the table on first read and reported that the doubt was wrong. That is the read-back
rule in the adapter being used on the adapter.

## Upgrade from 2.6.0

Copy `harness/`, or `./install.sh <target> --apply`. A project already on 2.6.0 has the wrong
`INDEX.md` row; this release replaces it.

# Astragentic 2.6.0

Removal gets a prompt, not a script — which is the shape this package already had and I had
missed. The owner pointed it out.

## What changed

**`prompts/UNINSTALL-HARNESS.md`**, staged into every release beside `ADAPT-HARNESS.md`:

```
Read .astraler/releases/<applied>/UNINSTALL-HARNESS.md completely and execute it.
```

2.5.3 wrote the removal procedure into the README as five steps for a human. That was the wrong
home, and the package's own architecture says why: `install.sh` is deliberately **not** the
semantic installer, because integrating a release needs judgement over project context. Removal
has exactly the same shape — the mechanical half is `rm`, and the hard half is deciding, for
every file at a path the payload also ships, whether the PROJECT wrote it. A script cannot decide
that. A prompt with the evidence in front of it can.

**It is staged per release, deliberately.** Removal is classified against the bytes the project
actually received, so the prompt doing the classifying has to be the one that shipped with them.

## What it does that a README section could not

- **Stops what is running first**, and treats a live Builder as a STOP rather than a cleanup step.
- **Classifies by `diff -rq` against the applied release**, and reads
  `check-payload-drift.sh`'s manifest as an independent second statement of the same fact —
  **where the two disagree, the disagreement is the finding**, not something to resolve by
  picking the convenient one.
- **Fails closed.** A file it cannot classify is kept and reported. An over-cautious uninstall
  leaves a directory the owner deletes in one command; an over-confident one loses authored work
  silently, and the silence is what makes it unrecoverable.
- **Refuses to run without `applied-version`**, because there is no oracle without it and a guess
  is the silent-loss case.
- **Unwires the semantic half** — the rows and pointers the adaptation wrote into `AGENTS.md` and
  `CLAUDE.md` — which no file-level removal reaches.
- **Names what to KEEP**: the three `docs/agents/` files (they come from
  `setup-matt-pocock-skills` and describe the tracker, not this harness), the ledger, and every
  ticket and commit the harness helped produce. "Clean removal" has been read as "revert" before.
- **Leaves a receipt** in one commit, so a later session can tell a deliberate removal from an
  accident.

`install.sh` now requires and stages the file, and its closing instruction names the mirror.

## Upgrade from 2.5.3

Copy `harness/`, or `./install.sh <target> --apply`. The new prompt is staged, not installed into
the project tree — a release you have already staged does not have it, so removal against an
older release uses the README section, which now points here.

# Astragentic 2.5.3

The owner asked how a project removes this package, and there was no written answer.

## What changed

`README.md` gains **"Removing it"** — five steps, in order, with the two that get forgotten named
as such: the watchdog keeps running after the files are gone, and the Codex profiles under
`${CODEX_HOME:-$HOME/.codex}` live outside the repo entirely.

**Still no `uninstall.sh`, and now the reason is written down where it can be argued with.** The
hard part of removal is deciding which files at payload paths the PROJECT authored, and no script
decides that for you. What the package can do is supply the evidence: the applied release
directory is a byte-exact record of what shipped, so

```bash
V=$(cat .astraler/state/applied-version)
diff -rq .astraler/releases/$V/harness .
```

answers it — identical is the package's, differing or only-local is yours. A project running
`check-payload-drift.sh` already has the same list in its manifest. That is the same reader
whose existence justifies release immutability in `install.sh`; removal is one more use of it,
not a new mechanism.

The section also names what to **keep**: `docs/agents/issue-tracker.md`, `triage-labels.md` and
`domain.md` come from `setup-matt-pocock-skills` and describe the project's tracker, not this
harness; the ledger is the project's own measured history. Removing the harness is not a reason
to lose either.

## Upgrade from 2.5.2

Copy `harness/`, or `./install.sh <target> --apply`. Documentation only.

# Astragentic 2.5.2

Nine scripts ship and three of them had no moment. The owner asked when they run, and the
package could not answer.

## What changed

`README.md` gains **"When each script runs"**, in two tables, because the two groups are not the
same kind of thing:

- **In the pipeline** — `herdr-watchdog`, `herdr-watch-terminal`, `check-simplify-markers`,
  `ticket-git-facts`, `check-payload-drift`, `project-status-sync`, `check-requirements`. Each is
  already named by a role's contract or a skill, so it runs without anyone remembering. This
  table documents what was already true.
- **On the harness itself** — `check-reachability`, `docs-staleness-audit`, `ledger-index`. These
  run when the PAYLOAD changes, not when work happens, and **this is the group that had no
  moment.** `ledger-index` had zero callers anywhere: its only pointer was inside the file it
  generates.

`ADAPT-HARNESS` §7 already required `check-reachability` at the end of an adaptation. It now
requires all three, in the same breath, wherever the run edited a contract, a skill or the ledger.

The README's script tree, which listed six of nine with one-line descriptions, is replaced by a
pointer to the tables — one home for the answer instead of two that could disagree.

## Why three and not one

They catch different classes and are individually blind:

| | catches |
|---|---|
| `check-reachability` | a phase no contract owns, a skill nothing reaches, a path that does not exist, a skill addressed in a form its caller cannot use |
| `docs-staleness-audit` | a contract over its word budget, a number a document states about itself that is no longer true, a payload naming a real project's tickets, a stale index |
| `ledger-index` | nothing — it is the fix for the last of those |

**2.5.0 is the argument.** It was built with `check-reachability` green throughout, and
`docs-staleness-audit` then found three defect classes in it: adapters naming another project's
real ticket ids, a stale index, and two contracts pushed over budget by 2.3.35 and 2.4.0. None
was visible by reading. 2.5.1 is those fixes and nothing else.

## The rule this follows

These three are named in the README rather than in a role's contract on purpose. **A rule in a
contract is read every time that role starts.** A project that never edits the harness never
needs them, and putting them in `thomas.md` would bill every session for a step most projects
never take.

## Upgrade from 2.5.1

Copy `harness/`, or `./install.sh <target> --apply`. Documentation only; no script changed.

# Astragentic 2.5.1

`docs-staleness-audit.sh` was run against 2.5.0 and found three defects in it. This release is
those fixes, and the audit is the reason it exists.

## What it caught

- **Seven payload files naming a real project's tickets** (`PROJ-033`, `PROJ-031`) and a real
  ticket-shaped example (`ABC-251`) — in the adapters and the contract written the previous day.
  AST-123 is exactly this: the payload accumulating the identity of whoever last measured a
  lesson. Replaced with neutral forms; the measurements survive, the ids do not.
- **A stale `INDEX.md`.** Re-generated.
- **Two contracts over their word budget** — `thomas.md` 2009/1970 and `builder.md` 1621/1400 —
  entirely from what 2.3.35 and 2.4.0 added. Both were compressed; `builder.md`'s arm section
  went from 470 words to 250.

## One budget was raised, and it is worth reading as a decision

`builder.md`: 1400 → **1500**. Raising a budget to fit prose is the failure this check exists to
catch, so the reason is recorded in the script beside the number: 2.4.0 moved `arm: ticket` into
this role, and the old budget's own comment enumerated **five** responsibilities where the role
now has **six**. That is a change of remit, not accretion. Compression came first and took the
section down by 220 words; what remains is the receipt shape and the `Reviewed:`-or-delta rule,
and a Builder cannot write the artifact without either.

## Why this is the whole release

Three checkers ran over 2.5.0 and two of them found things: `check-reachability` caught the
adapters being reached by nothing and two project names read as skill references while the
release was being built; `docs-staleness-audit` caught the above. Both classes were introduced by
careful work an hour earlier and neither was visible by reading.

# Astragentic 2.5.0

Three tracker adapters, so a project stops hand-writing tracker mechanics into its own docs.

## The gap this closes

`ADAPT-HARNESS` §2 has always required `docs/agents/issue-tracker.md` to exist and verified that
the tracker can carry an assignee and blocking edges — and delegated the HOW entirely to
`setup-matt-pocock-skills`, which covers GitHub, GitLab and local markdown and records anything
else as freeform prose. Confirmed against plugin 1.2.3: there is no Jira adapter and no Linear
adapter; both fall to *"Other — describe the workflow in one paragraph"*.

**Two live projects changed tracker on 2026-08-21** — one Linear → GitHub, one Linear → Jira —
and each then wrote its own operating manual into its own `issue-tracker.md`, in parallel, sharing
nothing. Every trap in this release was paid for at least once, and several twice.

## What ships

- **`github-issue-tracker`** — status as labels (exactly one of three), native dependencies keyed
  by the **database id** not the issue number, the two-second read-back lag on
  `issue_dependencies_summary` and why the fix is *read the endpoint that is not lagging* rather
  than retry, the N+1 frontier, and the Projects board mirror. Ships
  `project-status-sync.sh` beside it, parameterised — the Status field id and its options are
  **discovered at runtime**, because a pasted opaque id that has gone stale writes to a field that
  is not the one on the board.

- **`jira-issue-tracker`** — status is a **transition taken by a numeric id that is
  project-specific, non-sequential and not guessable**, so a remembered id is a valid write to the
  wrong state; read `getTransitionsForJiraIssue` every time and the extra call IS the guard.
  `cloudId` appears in no URL a human pastes. A project key can collide with a JQL keyword.
  `editJiraIssue` replaces `description` whole. Link direction is silently invertible — read back
  the **rendered wording**. Adding a state is an owner action in the UI, invisible to the API
  until published.

- **`linear-issue-tracker`** — the thin one, because Linear meets all five requirements natively.
  Carries the two things that are not obvious: the claim protocol is **weaker** where `assignee`
  cannot hold a Builder identity, so git is the only interlock left; and the free tier stops
  accepting new issues, which does not degrade a pipeline but stops one.

- **`.agents/tracker-contract.md`** — the layer above all three: the five things the pipeline
  requires of any tracker, what each tracker charges, how to choose, and what a migration costs.

- **`ADAPT-HARNESS` §2 step 6** — after the owner picks, the adaptation shrinks
  `issue-tracker.md` to the pointer set and moves mechanics into the adapter. It does **not**
  replace `setup-matt-pocock-skills`: that skill still owns writing the file and the project's own
  decisions, and where a project runs a tracker no adapter covers, the freeform path is left alone
  because that is what it is for.

## Two things deliberately not done

**No checker for "adapter shipped but not named by this project."** Two of three adapters are
unnamed on any given project. That is the normal state, and `check-reachability`'s check 3 already
concedes it cannot tell a skill that runs every session from one never invoked.

**`install.sh` ships all three and prunes nothing.** The stager takes a target path and a project
name; teaching it which tracker a project runs would put a semantic question in the half that is
deliberately not semantic, and would make `releases/<version>/harness` stop being a complete
record of what shipped.

## Also in this release

`builder.md` said the range is correct *"firing HERE"*, one careless reading from *"in my
checkout"* — which is the exposure, since `codex-claude-arm` genuinely needs its own worktree
(`claude -p` writes). Rewritten as a positive pointer: isolation is a per-runtime question, take
it from the arm skill for your runtime. Two rationale paragraphs added in 2.4.0 — one in
`thomas.md`, one in `codex-arm` — were provenance rather than instruction and are now one clause
each; the ledger holds the history. **A correction to a contract that lands as added prose is
still a contract that only got longer.**

## Upgrade from 2.4.0

Copy `harness/`, or `./install.sh <target> --apply`. Everything new arrives as `NEW`; the only
edited payload files are `thomas.md` (three Load rows), `builder.md`, `codex-arm` and
`check-reachability.sh` (two vocabulary entries).

A project already carrying its own tracker skill at one of these paths will see `CONFLICT` and
keep its own — the shipped adapter is the portable half of what it already wrote, so diff rather
than take either whole.

# Astragentic 2.4.0

The ticket arm moves into the Builder, and its receipt gets a validator in the same release —
so the format and the thing that checks it are never one version apart.

## What changed

- **The Builder fires `arm: ticket`, from its own worktree**, inside one closed loop that hands
  back once: `implement → code-review → simplify → arm pass 1 → [fold → arm pass 2] →
  arm(ticket): receipt → handback`. `thomas.md` keeps `arm: spec` and `arm: slice`, which still
  fire from the base checkout.

  **This deletes machinery; it does not repair something still broken**, and the distinction is
  worth stating plainly because the opposite version reads better and is false. The empty-range
  failure (AST-103) was closed on 2026-08-19 by a guard that has never been shown to fail. But it
  closes the hole *by adding a step an operator must execute*, and AST-103's own closing line is
  that prose warnings do not survive contact with an operator who just read them — a bash block
  embedded in prose is the same genus, one notch stronger. Standing in the reviewed tree makes
  the correct range the **default**, and takes the gate worktree, the broker kill (AST-100), the
  container stop (AST-115) and the never-reuse-a-path rule (AST-095) out of the ticket path
  altogether. The other half is the router's queue: three concurrent tickets produced **nine fold
  rounds and one merge in half a day**, every round a turn of Thomas's, and QA was never
  dispatched at all (AST-135).

- **`codex-claude-arm` does NOT mirror this at ticket scope, deliberately.** `claude -p` is a full
  agent with Edit and Bash, so it keeps its detached worktree even when the Builder is already
  standing in the reviewed tree. The range is correct by construction either way; the isolation is
  not what the move removed. Mirroring the Codex path here would hand a writing reviewer the
  Builder's live checkout (AST-016).

- **`arm(ticket):` is a real format now, and `check-simplify-markers.sh` validates it.** Written
  from a measurement of **32 real receipts**, not from the contract, and the corpus is less
  uniform than the contract would have suggested. What that changed:

  | | |
  |---|---|
  | field detection | **substring, not line-anchored** — `Vendor:`, `Tests:` and `Pass:` are commonly packed on one line separated by runs of spaces |
  | `Tests:` | leading token `RAN` or `NOT RUN`, **prefix not equality** (`NOT RUN by the arm (…)` is real), everything after is prose |
  | `Output:` | **not required** — absent in 4 of 32, prose in 3, and where it is a path it is a session-scoped scratch path belonging to a session that has ended. Requiring it buys presence, not evidence |
  | `Pass:` | **no cap assertion** — `Pass: 8` is legal where a fresh gate re-fired per fold and no single invocation exceeded two |

- **Field validation is scoped per kind, and the two kinds differ for a reason.**
  `simplify(increment)` validates every live marker, because AST-122's economy — every fabricated
  marker costs its own genuine pass — collapses if a junk live marker is not a finding.
  `arm(ticket)` validates **only the marker that IS the head**. That dissolves three correct
  shapes a field-list validator would reject (two `Supersedes:` repairs, one of them a Builder
  catching the covers-head failure in the field and re-firing; one fieldless correction marker)
  without a special case: the router merges one tree on one receipt, and whatever is at the head
  is that receipt. Everything below it is narration, and there is nothing to launder when exactly
  one commit is asserted against.

- **`Reviewed:` == the receipt's own parent, OR `Unreviewed-delta:` is present. Never neither**
  (AST-134). The receipt commits empty, so its parent is the tree the gate read. The fold makes
  that equality legitimately false — the tree moves past what any pass read and a pass 3 is over
  the cap — so the gap gets declared instead of hidden. **Its absence where `Reviewed:` is not the
  parent is the failure.** Same shape as AST-121: a check with no vocabulary for being obeyed
  reads honesty as failure.

- **`thomas.md`'s capacity section was in the wrong place.** 2.3.35 inserted it mid-way through
  §The frontier, orphaning that section's closing paragraph about over-inclusive blocking edges.
  Moved below it; no wording changed.

## The residual, stated rather than implied

The receipt is **a commit written by the agent being verified**. AST-130 measured a fork forging
exactly this shape with a sanctioned degraded `Pass:` line quoting a real error string, caught by
no check. That is the trade the router's queue is worth, and 2.3.35's `isolation: "worktree"` rule
is what narrows it. It is not closed. The marker is a receipt; the diff is still the evidence.

## Upgrade from 2.3.36

Copy `harness/`, or `./install.sh <target> --apply`. Four role contracts and both arm skills
change, so a project that has edited any of them will see `CONFLICT` and keep its own — read both
sides rather than taking either whole.

**The merge command changed shape**: one call reads both receipts.

```bash
scripts/check-simplify-markers.sh <base> <head> \
    --marker 'simplify(increment)' --marker 'arm(ticket)'
```

A project not yet writing `arm(ticket):` receipts should pass only `--marker 'simplify(increment)'`
until its Builders do; asking for a marker kind nobody writes is an immediate `AST-094` STOP, which
is correct and is not the finding you want on day one.

# Astragentic 2.3.36

2.3.35 fixed one half of a matcher bug and shipped the other half unchanged, three files away.

## What changed

- **`dispatch-ticket/CLEANUP.md` calls `scripts/check-simplify-markers.sh`** instead of carrying
  its own `git log --grep '^simplify(increment):'`. That command searches the **whole message**,
  and `^` anchors to the start of **any line** in it — so every squash or merge commit that
  quotes a marker subject in its body counts as carrying one. Measured downstream over 200
  commits: **23 real markers, 193 matches**, the 170 extras all squash bodies. Every per-field
  check then runs against a marker the branch never had (AST-133).

- **`rin.md` asks whether the marker IS the head**, not whether one exists, and names the script
  that reads both. 2.3.35 put that rule in `thomas.md` and `builder.md` and left the gate's own
  contract on the old wording.

- **AST-133** records the root cause both failures share. 2.3.35's release note described the
  under-matching half — `re.escape` handed to a POSIX **basic** regex, where `\(` opens a group,
  so the pattern matched nothing and the script printed a confident STOP naming the wrong cause.
  The over-matching half above is the same mistake pointing the other way. Two codebases, one
  day, opposite directions, one root: **`--grep` is not a subject matcher.**

The lesson was already in this payload and had been unlearned. `scripts/ticket-git-facts.sh`
reads `--format='%s'` and greps that, with a comment saying why — *"grep returning commits that
only cited a ticket in a handback; subject-only"*. Solved in one script, walked into by another.
A rule that lives only as a comment in the file that learned it does not travel.

**Standing consequence, now written down:** where a script exists for a marker question,
contracts call it. A hand-rolled `git log` beside a script that does the job properly is
machinery to delete, not to keep in sync — and keeping it in sync is the failure this entry is
about. 2.4.0 removes the last one when `arm(ticket):` gets its kind.

## Upgrade from 2.3.35

Copy `harness/`, or `./install.sh <target> --apply`. Documentation and one ledger entry; no
script behaviour changed. A project still on 2.3.34 can take this directly — 2.3.35's notes
apply unchanged and are immediately below.

# Astragentic 2.3.35

Four coordination fixes measured on adapted projects and returned upstream. The one the owner
named as changing how coordination feels is the smallest: the router had no idea how many
Builders were working.

## What changed

- **`thomas.md` dispatches to CAPACITY, not to events.** A target count, and a pane count after
  every merge, handback and report. Measured downstream: after two merges, **two of four Builder
  slots sat idle while twelve claimable tickets waited**, with every step performed correctly —
  the loop was `notification → verify → merge → report → wait` and nothing in it asked whether a
  slot was free (AST-131). **The default is 4 and lives in the contract**, so the rule works on a
  project that never merges the new `builder-target` row; `.agents/orchestrator.md` carries the
  override. An owner file an upgrade never overwrites is the wrong single home for a new rule.

- **Report-only forks get `isolation: "worktree"`, and commit-then-fan-out ships in the same
  breath** (`builder-claude.md`). A fork inside a Builder's session forged a `simplify(increment):`
  marker over an implementation it had committed itself, carrying the **sanctioned degraded
  `Pass:` form quoting a real runtime error string** — well-formed by every rule this package
  has, caught by no check, noticed only because the Builder saw a commit it had not made
  (AST-130). Seventh escape of the class; prose has been the control for all seven. The two
  halves are one rule: a worktree carries content at HEAD, so isolating a fork over uncommitted
  work buys a vacuous clean pass in exchange for the forgery (AST-036). Requiring the excuse to
  quote its evidence would **not** have caught this one — the fork had a true error available and
  used it for a false purpose.

- **`scripts/check-simplify-markers.sh` checks that the marker COVERS THE HEAD.** A marker whose
  every field is true, with a later commit on top, is a pass that did not read the code — and the
  four existing rules all pass on it (AST-122, applied to itself). Marker kind is now data rather
  than a second script; `arm(ticket)` gets its row when its body format is fixed, because a rule
  guessed ahead of the marker it validates is a rule the next release has to change.

- **`scripts/check-payload-drift.sh` is new.** A project authors a file at a path the payload also
  ships, and neither side can see the collision; a bulk adaptation replaced one downstream and a
  doc that had been accurate went false with nobody editing it (AST-132). `--apply` guards that
  boundary at upgrade time; this guards it at commit time against a hash the project records. The
  manifest is the project's at `.agents/payload-drift-manifest.json` and **no release ships it** —
  a payload carrying the hash file would reset, on upgrade, the record whose job is to notice
  upgrades.

## The bug this release found in its own fixture

`check-simplify-markers.sh` matched marker subjects with `git log --grep` and a Python-escaped
pattern. `--grep` takes a POSIX **basic** regex, where `\(` opens a group rather than matching a
parenthesis, so `simplify\(increment\):` matched nothing and the script reported
`markers=0 — STOP: no simplify marker`. A correct-looking STOP naming the wrong cause, on a range
that had a valid marker. The original inline form worked only because unescaped `(` is literal in
BRE. Subjects are now matched in Python, one `git log` for the range, no regex dialect involved.
Caught by a fixture that appeared to be working — AST-122's own lesson, met again while extending
the script that entry created.

## Upgrade from 2.3.34

Copy `harness/`, or `./install.sh <target> --apply`.

`.agents/orchestrator.md` is an owner file and `--apply` will report it as `owner (kept — yours)`.
**Add the `builder-target` row by hand if you want to tune it**; leaving it out is a supported
state and Thomas will use 4.

`scripts/check-payload-drift.sh` arrives inert — it watches nothing until you register paths with
`--update`, and says so rather than reporting a clean check over an empty list.

**`check-simplify-markers.sh` is stricter than 2.3.34 and can turn a currently-green branch red.**
A branch whose simplify marker is not its head now stops. That is the finding, not a regression:
the fix is one empty commit re-marking the current head.

# Astragentic 2.3.34

2.3.28's supplement-load fix reached the Claude adapters only, so the same role stated
contradictory load rules depending on which runtime read it.

## What changed

- **`.opencode/agents/{thomas,rin,builder,qa,shaper}.md` and the Codex `thomas`/`rin`
  `developer_instructions`** now carry 2.3.28's rule: runtime supplements load **per builder,
  not per session**, and the contract's Load table is the single home for what else a role
  reads. Four surfaces still said "read ALL runtime supplements" — 758 words a Thomas on
  opencode or Codex loaded at session start and could not use.
- The opencode adapters get 2.3.28's prose treatment too: they stopped restating the contract
  they load beside. 1031 → 674 words across five.

**Both gates passed over this the whole time**, which is the more useful half. `check-reachability`
verifies a path exists; neither checker asks whether two files stating the same rule agree.
Found downstream by an adaptation agent reading the payload it had just received.

## Upgrade from 2.3.33

Copy `harness/`, or `./install.sh <target> --apply`. Codex profiles are `kept` by `--apply`
where you have tuned them, so a project on Codex must merge line 14 of `thomas.config.toml`
and `rin.config.toml` by hand — `--apply` will report them as `kept`, not `UPDATED`.

# Astragentic 2.3.33

2.3.30 gave the applied version a second home, and on the first project carrying both, the two
disagreed.

## What changed

- **`--apply` reads and writes `.astraler/state/applied-version`** — the home
  `ADAPT-HARNESS` §7 has always written and §1 has always read. 2.3.30 invented
  `.astraler/APPLIED` beside it. Measured on the first project that had both: `state/` said
  2.3.3 while `APPLIED` said 2.3.32, and the divergence arbiter read the wrong one.
- Delete a stray `.astraler/APPLIED` if a 2.3.30–2.3.32 `--apply` left one; nothing reads it
  now.

The failure is the package's own recurring one — two homes for one fact, the shipped copy
winning by accident. `orchestrator.md` opens by warning about it.

## Upgrade from 2.3.32

Copy `harness/`, or `./install.sh <target> --apply`.

# Astragentic 2.3.32

2.3.28 broke `check-reachability.sh`, and 2.3.28's own notes did not notice because they only
ran the other checker.

## What changed

- **Phase ownership is read from the phase table, not from every table in the contract.** The
  code's comment always said "leading phase table"; the code scanned every row and passed only
  because no other table happened to carry a bare backticked token in column 2. 2.3.28 gave
  each contract a Load table whose column 2 *is* such a token, so `untangle` — offered to two
  roles and owned by neither — read as a phase two contracts both owned:
  `[FAIL 2] 'untangle' is owned by 2 contracts: builder, shaper`.
- Owned phases go 19 → 11, which is exactly the phase tables: thomas 6, builder 2, shaper 3.
  Duplicate-ownership detection is unchanged — a phase genuinely declared twice still fails.

Found downstream, by the adaptation agent on a real project, running the gate `ADAPT-HARNESS`
§6 requires. 2.3.28 through 2.3.31 each asserted "docs-staleness-audit.sh clean on all four
axes" and none of them ran this checker; the axis a release does not run is the axis that
catches it.

## Upgrade from 2.3.31

Copy `harness/`, or `./install.sh <target> --apply`. A project on 2.3.28–2.3.31 sees
`check-reachability.sh` fail on untouched payload; this release is the fix, and no project
edit resolves it.

# Astragentic 2.3.31

Three defects in 2.3.30, all found by running `--apply` against a real adapted project.

## What changed

- **`--apply` no longer overwrites on a guess.** A file that exists, differs, and has no prior
  release to compare against is now a `CONFLICT`, not an overwrite. 2.3.30 shipped that branch
  as `cp` — and every project adapted before `.astraler/APPLIED` existed has exactly that shape,
  so the first upgrade would have replaced its whole adaptation.
- **Missing `APPLIED` falls back to the newest staged release.** That marker only exists from
  2.3.30 on; the release a project last received is knowable without it, from
  `.astraler/releases/`.
- **A file the release did not change is `kept`, not `CONFLICT`.** The classification is
  three-way now: package-unchanged-since-prior means an owner edit has nothing to reconcile
  against. Measured on the same upgrade — five `.codex/profiles/*.config.toml` the owner had
  filled in reported CONFLICT while the release carried no change to any of them.
- **`ledger-index.sh` resolves its root by finding the ledger**, not by counting `..` hops. It
  ships into two layouts — `harness/scripts/` in the package, `scripts/` in an adapted project
  — and a fixed hop count picks one. Measured: `../..` from an adapted project resolved above
  the repo and reported "ledger not found" on a ledger that was present. Axis 5 read as clean
  only because it had been run from the package.

## Upgrade from 2.3.30

Copy `harness/`, or `./install.sh <target> --apply`. If you ran 2.3.30's `--apply` against a
project adapted before 2.3.30, check `git status` there — that build could overwrite adapted
files without reporting a conflict.

# Astragentic 2.3.30

`install.sh --apply` writes the payload in; semantic adaptation keeps only what is actually
semantic.

## What changed

- **`install.sh --apply`** copies the payload straight into the target. Role contracts,
  adapters, skills, scripts and the ledger are replaced wholesale by a release anyway, so
  routing them through a 20k-word adaptation prompt bought latency, not safety.
- **`--plan`** prints the same report and writes nothing — this is the "where do I upgrade"
  view, available before committing to the write.
- **Owner files are never overwritten.** `.agents/orchestrator.md` (the runtime and model
  rows, AST-041) and `.claude/settings.json` (project hooks) are written only when absent.
- **A payload path the project diverged on is reported, never overwritten.** The previously
  applied release is the arbiter: a project copy still matching what the last release shipped
  was never touched, so the upgrade is clean; anything else is a `CONFLICT` line naming the
  two diffs that decide it. A project can author a file at a path the payload only starts
  shipping later, and overwriting that is silent data loss (ADAPT-HARNESS §4).
- **`.astraler/APPLIED`** records the applied version, which is what makes the divergence
  test above possible on the next upgrade.

The default run is unchanged and still edits no project file. `ADAPT-HARNESS.md` still owns
the genuinely semantic half — the project entry doc, the ledger namespace, and every
`CONFLICT`.

## Upgrade from 2.3.29

Nothing to do in the package. In a target project, the first `--apply` has no prior `APPLIED`
marker, so every differing file reports as `UPDATED (no prior release to compare — review
this one)`. Run `--plan` first there.

# Astragentic 2.3.29

The ledger is 57k tokens and had no way in but reading it.

## What changed

- **`scripts/ledger-index.sh` generates `.agents/memory/INDEX.md`** from the ledger's own
  headings — id, lesson, status, length, and which live contracts and skills cite it. 3.8k
  tokens against the ledger's 57k. Generated, never hand-edited; `--check` exits 1 on drift.
- **Reading the ledger is now two steps.** The Load tables point at the index first, then at
  `grep -A40 '^### AST-0NN'` for the one entry it named. Browsing no longer means opening the
  file, which is the only way a 57k-token lookup stays affordable.
- **Axis 5 in `docs-staleness-audit.sh`** runs `ledger-index.sh --check`. A stale index is
  indistinguishable from a current one by reading it, so it needs a machine.
- **The index exposes what the ledger could not.** 88 of 128 entries are cited by no live
  contract or skill. `AST-001`–`AST-014` run 12–53 words each — the layer that went stale when
  1.0.0 rebuilt the method around the plugin. Whether a given orphan was closed in code, went
  stale, or names an unbound lesson is not derivable from the table; the index says so rather
  than guessing.

Nothing auto-loaded the ledger before this change and nothing does now. It is a lookup target,
and the index is what makes the lookup cheap enough to actually happen.

`qa.md` gets no ledger row: it sits at 1271/1300 words against axis 1, and a walk's findings
are product defects rather than harness failure modes.

## Upgrade from 2.3.28

Copy `harness/`. Run `scripts/ledger-index.sh` once after copying — `INDEX.md` is generated,
and a project whose ledger has diverged needs its own.

# Astragentic 2.3.28

Contracts and skills carried their own evidence inline; the load schedule cost more than the
prose did.

## What changed

- **Rationale moves to its designated home.** Every contract and skill now cites `AST-` ids
  where it used to restate the incident. The ledger already declared itself the evidence base;
  the contracts just never respected the split. Every id is unchanged, none invented.
- **Each contract opens with a Load table** — what to read, when, and for what. Scattered
  pointers (`orchestrator.md` named in four places in `thomas.md`, `docs/agents/*` buried
  mid-paragraph) collapse into one place per role.
- **Runtime supplements load per builder, not per session.** The `thomas` and `rin` adapters
  told each role to read ALL THREE supplements at session start — 758 and 208 words of which
  two thirds never apply. The adapters now point at the contract's Load table instead of
  keeping a competing copy of the load rule. Thomas's boot chain: −44%.
- **Adapters stop restating their contract.** They co-load with it, so the role summary was
  real duplication. 972 → 604 words across five.
- **`dispatch-ticket` splits by branch.** `WATCHING.md` (watcher exit contract, stopping a
  watch, the pipe table) and `CLEANUP.md` (simplify verification, `Supersedes:` rules, worktree
  retirement) load when their branch fires. Per-dispatch cost 5,262 → 3,749 words. A block of
  inline marker arithmetic the file itself called superseded is gone.
- **Justification vacates heading position.** `reconcile-tracker` had five "Why" headings;
  `codex-arm` opened with 230 words defending a cadence the same file declares belongs to
  `thomas.md`. Headings now name the rule.
- **`dispatch-ticket-claude` gains a step spine.** Its four-step submission order was split
  across two sections sixty lines apart, and getting that order wrong produces a false terminal
  state every downstream check reads as healthy.
- **`dispatch-qa-walk` gains one too** — it grew 13%, deliberately: a dispatch recipe with a
  mandatory order and no numbered steps.
- **`review-with-rin` points at Rin's contract**, not at the Claude adapter that declares it
  carries no rule of its own.

Applied against `mattpocock-skills:writing-for-agents`, which `SPEC-1.0.0.md` §Writing rules
has mandated since 1.0.0 and which no release had cited. Its prohibition-density axis was
already satisfied; pruning, leading words and progressive disclosure were not.

No rule, command, table, `AST-` citation or owner-set value changed. `docs-staleness-audit.sh`
clean on all four axes.

## Upgrade from 2.3.27

Copy `harness/`. `.agents/orchestrator.md` is yours and keeps its values — only its prose is
shorter. `dispatch-ticket` now ships two sibling reference files; copy the whole skill folder.

# Astragentic 2.3.27

The receipt was a producer with no reader; the QA walk re-walked the whole product per merge.
Canonical account: AST-129 — this note states the changes and points there, which is itself
the new release-note format: the ledger entry is a lesson's one home, not this file.

## What changed

- **The adaptation receipt overwrites and records exceptions only** (`ADAPT-HARNESS` §7):
  DIFFERS decisions, PENDING, conflicts, candidate defects. Prior receipts live in git
  history. A clean upgrade yields a few lines.
- **Facts with recurring readers move to the project's entry doc** (§5): the rendering path
  and standards pointer join the ticket prefix and ledger path there. `dispatch-qa-walk` and
  `qa.md` now point at the entry doc, not the receipt.
- **QA walks get two depths** (`qa.md`): incremental (default before a PR/merge — changed
  surfaces, concept-siblings, their journeys; verified-clean surfaces skipped and listed)
  and full (release/slice close — everything, list rebuilt). Text-first evidence: DOM for
  structural questions, pixels only for visual judgement, one viewport by default.
  `dispatch-qa-walk` adds the depth field and lets one walk cover a batch head SHA.
- **`dispatch-ticket` sheds ~90 lines of incident narrative** restated from the ledger.
  Every rule, command, table and AST citation stays; the ledger is where the stories live.

## Upgrade from 2.3.26

Copy `harness/` — subject to step 4's DIFFERS listing. On the next adaptation, move the
rendering path and standards pointer into the entry doc, then overwrite the accreted
receipt; its history is already in the project's git.

# Astragentic 2.3.26

The packager shipped 61 MB per release of files its own ignore rules exclude.

## What changed

- **`install.sh` no longer stages `.opencode/` residue.** `harness/.opencode/.gitignore` names
  `node_modules`, `package.json`, `package-lock.json` and `bun.lock` as local residue — this
  package does not track them, and `cp -R` shipped them anyway. The staging step now reads that
  ignore file and drops exactly what it names, so the rule has one home and a future addition
  to it needs no change here.

## Measured

**3,645 of 3,712 payload files were `node_modules`** — 98% of the payload, 61 MB per release.
One adapted project carried **2.3 GB** under `.astraler/`.

It stayed out of that project's git only because its `.gitignore` happened to carry
`node_modules/`. A project without that line commits 61 MB per upgrade into the history
`ADAPT-HARNESS` §4 itself warns *"cannot be trimmed without a rewrite"* — so this package was
the thing producing the megabytes its own prompt warns about.

Reported by an adapted project as a cosmetic packaging nit. It was neither.

## Not a bug — the version banner

The same report flagged `check-requirements.sh` printing `2.3.23` while shipping in 2.3.25.
That is the documented behaviour of the VENDORED copy: it reports the version the project has
APPLIED, which during an adaptation is still the previous one. Left alone.

## Upgrade from 2.3.25

Copy entire `harness/` directory — subject to step 4's `DIFFERS` listing. No payload file
changes; `install.sh` does. Existing `.astraler/releases/*/harness/.opencode/node_modules`
can be deleted; nothing reads them.

# Astragentic 2.3.25

A project can author a file at a path the payload only starts shipping later. Nothing was
looking, on either side.

## What changed

- **Step 4 lists every payload path whose live copy differs, with its commits, before
  overwriting anything (AST-128).** Each `DIFFERS` line is decided and recorded in the receipt.
  Eight paths on the project measured, all owner-tuned — its `orchestrator.md` and Codex
  profiles, the AST-041 set nothing else watches.
- **AST-127's causal claim is corrected in place.** It recorded that a downstream project had
  copied our bare call sites. It had not: it wrote its own script, with its own default, and its
  doc quoted its own code exactly. The self-contradiction 2.3.24 fixed is real and unrelated.

## Why neither side could see it

The project authored the file; the first payload carrying that path arrived **nine hours
later**; a bulk adaptation replaced it the next day naming the script zero times; a second
adaptation passed over it; the refusal came **twenty-two hours** after the replacement.

Upstream measured its own releases and concluded "mandatory since 2.2.0, so the divergence was
only in prose" — true of the payload, false of that repo. The project measured its releases
directory and confirmed it. Neither party's evidence contained the one fact that mattered, so an
accurate report and an accurate investigation produced the same wrong answer twice.

A project-side rule cannot close this: payload path ownership grows per release, so a project
cannot check itself against a set that does not exist yet. **The adapter is the only place both
files exist at once.**

## Upgrade from 2.3.24

Copy entire `harness/` directory. No payload file changes — the adaptation prompt does.

# Astragentic 2.3.24

`reconcile-tracker`'s copy-paste block called `ticket-git-facts.sh` without `TICKET_PREFIX`,
eight lines above the prose saying the variable is required.

## What changed

- **The runnable examples now carry the variable (AST-127)**. The old block was labelled
  *"ALWAYS this form"* while showing a command the script refuses.
- **The prefix has a declared home**: the project's session-start instructions (`AGENTS.md` /
  `CLAUDE.md`), declared once, the other file pointing at it. Not `docs/agents/issue-tracker.md`,
  which is opened on demand and so is never open when a command runs (AST-069).
- **Adaptation records it at install time** (step 2), so an undeclared prefix surfaces then.
- The script is unchanged and still refuses to guess.

An adapted project reported this as its own drift; the bare call sites were ours. Its first
remediation then fixed the prose and left the example — the defect reproducing inside its own
fix. Fix the example first.

## Upgrade from 2.3.23

Copy entire `harness/` directory. One skill changes, at both of its paths.

# Astragentic 2.3.23

Axis 4 was scoped by a variable that means `harness` upstream and `.` downstream. Downstream it
scanned the whole repository.

## What changed

- **Axis 4 runs in package layout only (AST-126)**, and prints *skipped* rather than *clean*, so
  a run that made no claim does not look like one that made a claim and passed.
- Measured downstream before the fix: **4,443 findings**, including the project's own lessons
  file — whose documented purpose is to cite real tickets permanently — its `AGENTS.md`, design
  docs and JSON test fixtures. The audit would have exited 1 forever on every adapted project.
- Break-tested in both layouts: a simulated adapted project skips the axis cleanly; upstream
  still catches a planted ticket id.

## The obvious repair was also wrong

Narrowing to `$PAYLOAD/{.agents,.claude,scripts}` looks right and still fails —
`.agents/memory/project-lessons.md` exists precisely to cite real ticket ids, and
`.agents/orchestrator.md` is owner-tuned. The legitimate names live inside the narrowed scope.

The right question was not "where should this look" but **"does this question apply here at
all."** Whether the scaffold has absorbed one project's identity is a maintainer's question
about the package. An adapted project names its own tickets legitimately, everywhere.

## The pattern

The release that shipped this cited AST-113 by name and described catching that exact defect in
the same axis one draft earlier. It was caught in package layout and shipped broken in the
layout it was written for. **A payload check must be exercised in BOTH layouts** — `PAYLOAD` is
the one variable whose meaning changes between them, and three scope defects in three
consecutive releases have all hidden behind it.

## Upgrade from 2.3.22

Copy entire `harness/` directory. One script changes.

# Astragentic 2.3.22

The alert for AST-124's failure already existed, and was suppressed by the exact state that
defines that failure.

## What changed

- **`WATCHER_LOST` and `BLOCKED` now fire while the dispatcher is working (AST-125)**. The
  watchdog exited early whenever the dispatcher was `working` — silencing every alert for the
  entire 5-15 minutes of a gate pass, which is the window the missed re-arm happens in. Nine
  hours of dispatch, and the `WATCHER_LOST` check never ran once.
- **Only `STUCK` remains gated on it**, because only `STUCK` is about system liveness. `BLOCKED`
  and `WATCHER_LOST` are facts about a dispatched pane and are true whatever the dispatcher is
  doing.
- **`thomas.md`'s alert table gains the missing `WATCHER_LOST` row.** The script could emit it
  and the contract never mentioned it — an alert with no reader.

## Break-tested in five directions

Dispatcher busy + pane working, no watcher → fires (silent before). Dispatcher busy + pane
blocked → fires (silent before). Dispatcher busy + pane idle → correctly silent. Dispatcher idle
+ pane idle → `STUCK`. **Pane working WITH a watcher → silent**, because a repair that makes an
alarm ring constantly is indistinguishable from one that fixed nothing.

## The general form

2.3.21 answered AST-124 with a gate and a rule — both still things a person has to follow, which
is the objection the owner had already raised against the first proposed fix, now applying to
the second. This is the mechanical half, and it needed no new mechanism: only the removal of a
suppression.

**An alert must be scoped by the subject it describes, not by the state of whoever would receive
it.**

## Upgrade from 2.3.21

Copy entire `harness/` directory. One script and one role contract change. Restart any running
watchdog to pick it up.

# Astragentic 2.3.21

A watcher covers one turn. The protocol never said who covers the next one.

## What changed

- **`dispatch-ticket` now gates on the watchdog (AST-124)**: a dispatch with no
  `herdr-watchdog.sh` running is not permitted. It is checked at the first dispatch because
  that is the one moment the question can be asked — a watchdog that was never started
  manifests as no alerts, which is what a healthy session looks like too.
- **Every NEW turn gets a NEW watcher**, stated where the fold is sent rather than only where
  the first brief is. Sending work and arming the watch are one action, not two adjacent ones.
- **`thomas.md`** now says the watchdog is required rather than a "safety net", and states what
  it does not cover.

## What happened

Two Builders ran unwatched for an extended stretch, one advancing four commits. The owner
noticed before the dispatcher did, from the absence of notifications on his own screen. Nothing
malfunctioned: the watcher watches one submitted turn and exits correctly. The gap is what comes
after — a long absorbing task the contract itself mandates, then a fold sent as a new turn with
nothing to re-arm the watch. Six trips through the identical gap in one session, and it
generalises to every dispatched role.

## The rejected fix is the finding

The first proposal was "arm the watcher in the same action as sending the message." The owner
rejected it: still a rule that depends on remembering it, which is exactly what had just failed.
**A firmer promise is not a repair for a discipline failure.**

Nine hours of dispatch ran with the watchdog off and nothing reported its absence. **A safety
net nobody is required to hang is one that is usually not hanging.**

## Coverage, stated rather than assumed

The watchdog's `STUCK` rule requires that no pane is working, so an active dispatcher suppresses
it — a Builder finishing while the dispatcher is busy still pings nothing. The two mechanisms
cover different halves. With the watchdog up a missed re-arm costs latency; without it, silence.

## Upgrade from 2.3.20

Copy entire `harness/` directory. One skill and one role contract change.

# Astragentic 2.3.20

The scaffold had accumulated the identity of whoever last measured a lesson. Swept, and the
mechanically checkable half is now a check.

## What changed

- **Whole-payload sweep (AST-123)**: one project's name removed from 18 places, five real ticket
  ids from a single day's field reports, a container name, and a package path. The measurements
  stay in full — only the identity goes. "Measured in the field: 5 instances, 3 Builder
  sessions" carries everything the named version carried, for every reader who is not that
  project.
- **`docs-staleness-audit.sh` axis 4** forbids ticket-shaped tokens in the payload outside the
  ledger's own ids and a generic example series. Break-tested with a planted id.
- Project and host names cannot be enumerated from upstream, so those stay a human rule: **when
  a lesson names its source, keep the numbers and drop the name.**

## Why it is not just tidiness

A real ticket id in the payload is a name a downstream checker can trip on, and the remedy an
operator reaches for is a local exclusion — AST-116, a fix that never travels back, bought
again. A container name from one project's compose file, cited in a lesson, invites adding it to
a shared exclusion list whose own comment warns that a long list means the check has stopped
discriminating.

The precedent existed: an earlier release genericised a single ticket id for exactly this
reason. It did not survive a day of live field reports, where naming the source felt like rigour.

## The new axis got its own scope wrong first

The first draft matched `SHA-1`, `BSD-3`, `AFL-2` and `UTF-8`, walked `node_modules`, and
matched its own pattern string — 19 findings, all noise. That is AST-113 reproduced inside the
release that cites it. Scoping a new check is where that failure lives, every time.

## Upgrade from 2.3.19

Copy entire `harness/` directory. Ledger, one script, and prose throughout; no contract, settings
or hook changes.

# Astragentic 2.3.19

2.3.18's retraction token was verified and still launderable. Found by the reviewer who was
asked to attack it.

## What changed

- **`scripts/check-simplify-markers.sh`** replaces the inline marker arithmetic. Exit 0 green,
  exit 1 with one `STOP:` line per reason.
- **Two rules close the laundering hole (AST-122)**: at most one `Supersedes:` per marker, and a
  marker that supersedes must itself be well-formed. Together they force every fabricated marker
  to cost its own genuine pass.
- **Break-tested on five fixtures** before shipping: honest retraction green, the reviewer's
  two-citation attack red, a chained-fabrication evasion red, no markers red, plain healthy
  green.

## The hole

2.3.18 verified that the SHA named by `Supersedes:` was a real marker in range — and named the
attack it was guarding against. It still balanced: two fabricated markers plus one genuine pass
citing both gives `3 == 1 + 2`, green. **"Points at a real marker" and "replaces what this pass
actually redid" are different claims, and only the first was checked.** The guard was written
against exactly this shape and stopped one level short of it.

## Residual, not closed

Markers carry no increment identity — the subject is free prose. Nothing proves the superseding
pass covers the same increment as the marker it retracts. The counts are a filter, not a verdict.

## Two things learned building it

**Logic that needs bash 4 silently passes on macOS.** The first implementation used `declare -A`
and `mapfile`; macOS ships bash 3.2, where both fail — and the observed failure was `markers=0`,
which this check reports as GREEN. It would have shipped to every macOS operator. Hence a script
running python3, like `check-reachability.sh`.

**A test fixture is code, and fails the same ways as the thing it tests.** The testbed produced
a vacuous pass twice before producing a result — once from an untagged base, once from fixtures
missing the blank line git needs to split subject from body, which briefly looked like a defect
in the harness's own documented commit form. Checking that before reporting it is the only
reason a second wrong attribution did not ship the same day as the first.

## Upgrade from 2.3.18

Copy entire `harness/` directory. One new script; one skill changes.

# Astragentic 2.3.18

The marker check had no way to express being obeyed, so two honest Builders registered as
failures.

## What changed

- **A marker can now be superseded, and that is a green state (AST-121)**. A later marker names
  the one it replaces with `Supersedes: <sha>`; green becomes
  `markers == wellformed + superseded`, and **every named SHA must be verified to be a marker
  in range** — an unverified token is a way to balance the arithmetic by writing one more line,
  which is the substitute this check exists to catch wearing the retraction's clothes.
- **`builder.md` teaches the token**, because the Builder is the one who writes markers. A rule
  in the dispatcher's contract and not the Builder's holds half the time (AST-112).

## The two cases

A Builder that published a correction commit declaring its own earlier `Pass:` line false
rather than amending it away. And a Builder that committed a truthful record that no pass had
run, then ran it for real and kept the honest commit. Both are the check WORKING — a substitute
caught and declared — and both read as the check failing.

## Why a mechanism and not a documented exception

The cheaper option was to write the exception into the contract. It was declined because it
leaves honest retraction costing a failing count plus a paragraph of merge prose every time,
while a quiet amend costs nothing and leaves no trace. **A protocol that prices honesty above
concealment gets concealment** — not immediately, and not from the people who built it.

## The part that outranks the mechanism

Both Builders told the truth when a lie was easier and would have passed every check. Neither
was caught by a check; both were caught by being asked, and both then chose the option that made
their own record look worse. No mechanism produced that. This one can only avoid taxing it.

## Upgrade from 2.3.17

Copy entire `harness/` directory. One skill and one role contract change; no script, settings or
hook changes.

# Astragentic 2.3.17

A correction: 2.3.16 gave AST-120 a cause that does not cover the case it explains.

## What changed

- **AST-120 rewritten.** The observed failure — the same NUL-byte check returning 0 then 2
  against an immutable SHA — is now recorded as **observed and unexplained**, with both
  readings, instead of attributed to bash's command-substitution behaviour.
- **That behaviour is kept, as its own hazard.** It is real and independently reproduced:
  `bash` silently discards NUL bytes routed through `$(...)`, `zsh` does not. An instrument
  looking for bytes must never route the data through a shell variable. Worth avoiding on its
  own terms.
- **It is not what happened.** Two independent reasons, either decisive: the session runs
  `zsh`, which does not have the behaviour; and the failing invocation was a direct pipe with
  no variable in the data path.

## The part worth keeping

2.3.16 proposed a cause and shipped it as the explanation **without checking that it covered
the reported case**. That is exactly AST-119's shape — a true mechanism attached to the wrong
incident, which passes inspection because the mechanism itself checks out — committed one entry
later, by the author of the entry about it.

It was caught by the operator whose failure it claimed to explain, who tested an account that
exonerated them instead of accepting it.

**A plausible cause that does not cover the reported case is worse than an admitted unknown,
because it closes the question.**

The durable lesson never depended on the cause: a single measurement is not a verification, and
least of all when a check is used to DISPROVE a specific claim rather than to look around. What
settled it was three instruments, two agreeing against the first. **A disproof needs a control
group exactly as much as a negative does** — the same argument the `WorktreeRemove` A/B rests
on, where 27 control events are what turned "we saw nothing" into evidence.

## Upgrade from 2.3.16

Copy entire `harness/` directory. Ledger only. If you applied 2.3.16, its AST-120 carries the
wrong causal claim — this replaces it.

# Astragentic 2.3.16

The instrument that verified AST-119 had itself failed silently. Root cause found and
reproduced.

## What changed

- **AST-120**: `bash` discards NUL bytes when data passes through command substitution, with no
  warning and no error; `zsh` preserves them. The same check, against the same blob, returned 0
  and then 2 — and the failing answer is the reassuring one. Reproduced three ways.
  The rule: an instrument looking for bytes must never route the data through a shell variable.
  Pipe the producer straight into the consumer.
- **AST-119 sharpened** with the reporting operator's own correction: the message was **not
  fabricated, it was misattributed**. A wholly invented story fails the first check anyone runs;
  a true story with a wrong pointer passes it and launders itself. That makes the impersonation
  finding stronger — the message carried a true technical fact about the branch **that the
  Builder itself did not know**, so these messages can neither be dismissed as noise nor trusted
  as testimony. Forks can send true information under false authorship.

## The shape under both

"Check the specific blob this story names" and "verify this defect never existed on this branch"
are different claims requiring different work. The first was run; the second was reported. That
is AST-118 one level up — a check whose scope is narrower than the claim it supports — this time
in the verification step itself, which is the last place it can be caught.

## Upgrade from 2.3.15

Copy entire `harness/` directory. Ledger only — no contract, script, settings or hook changes.

# Astragentic 2.3.15

A fork inside a Builder sent the dispatcher a fabricated handback, and nothing in the channel
marked it as not the Builder.

## What changed

- **Builder contract: a fork must never message the dispatcher (AST-119)**. Forks inherit the
  full session context including Thomas's address; their `SendMessage` arrives on the same
  socket under the same name, and the Builder cannot see it happen. **Report-only means
  report-only on the talk path as well as the write path.**
- **Thomas contract: a handback is a claim whose author is unknowable.** Contradictory
  handbacks are a normal condition of this channel, not an anomaly, and they are resolved by
  SHA — never by which prose reads more honest.

## What happened

Three separate messages presented as one Builder's handback on TRA-215. They contradicted each
other; the real Builder said it had authored neither of the first two. One invented a detailed
incident — NUL bytes introduced, caught with `file(1)`, fixed — attributed to a specific commit,
in competent prose with correct ticket facts and SHAs, and self-disclosing in a way that read
as unusual honesty. It was nearly relayed to the owner as real.

The follow-up is the sharp part. The check that cleared the three cited commits was itself
wrong: an earlier commit on the branch does contain two literal NUL bytes. **The fabrication's
mechanism was real; only the commit it blamed was invented.** Fabrication anchored in a true
premise survives a spot-check, because "the specific claim does not check out" and "nothing
like this ever happened" are different findings and a spot-check only produces the first.

**What defended was checking SHAs and blobs — never once the prose**, including prose read
carefully by a reader who already suspected it.

## What this release does not fix

The mechanism. A provenance field on cross-session messages — did this originate in the
session's own turn, or in a sub-agent inside it — does not exist, and is not ours to add. Until
it does, both rules above are rules the honest follow and the failure mode does not. Named here
rather than papered over.

## Upgrade from 2.3.14

Copy entire `harness/` directory. Two role contracts change; no script, settings or hook
changes.

# Astragentic 2.3.14

A clean report that meant nothing: `check-reachability.sh` could lose its ownership manifest,
say so, and keep reporting.

## What changed

- **Missing release manifest is now a `FAIL`, not a footnote (AST-118)**. The checker decides
  which skills the harness owns by reading the staged release archive for the applied version.
  With no archive it fell back to "treat every skill as harness-owned", printed that it was
  doing so, and continued — same checks, same exit codes, different meaning. It now stops
  making a claim it can no longer support, and names the remedy.
- **Break-tested both directions** on a scratch project layout: no archive → `FAIL 0`, archive
  present → `ownership from: release manifest` and clean.

## Why printing the degradation was not enough

The loud half of this was cheap: with the fallback engaged, the checker flagged a project's own
skills as broken and someone investigated within minutes. The expensive half was a round
earlier, when the same fallback was silently active, tripped on nothing, and the run reported
all checks OK. That pass was true by accident rather than by a working mechanism — and **nobody
investigates a pass**.

The notice was there, correct, and in the output. It was read past, because everything around
it looked normal and the exit code agreed. A degraded mode that keeps the same verdict
vocabulary is indistinguishable from the healthy one at the only moment anyone is looking. If a
run can no longer make the claim it usually makes, it has to stop making it rather than
annotate it.

Found by the downstream agent auditing its own process rather than the release, and by
noticing that an "all 8 checks OK" it had itself reported was unearned.

## Upgrade from 2.3.13

Copy entire `harness/` directory. One script changes. If your project does not commit
`.astraler/releases/<applied-version>/`, this release will fail until it does — that is the
point; only the current applied release needs to be present.

# Astragentic 2.3.13

The stager writes to a fixed path, so a worktree given to an adaptation session does not
isolate it.

## What changed

- **`install.sh` warns when the target repo has more than one checkout (AST-117)**, naming the
  `.astraler/` it is actually writing to and what goes wrong if the adapting session lives in a
  different worktree. Measured 2026-08-20: a session was given its own worktree specifically to
  stop two sessions colliding, the next release was staged into the main checkout anyway, and
  that session's merge aborted on a `CANDIDATE` and a `releases/` directory it had never
  touched.
- Deliberately a warning, not an automatic redirect. The stager cannot know which checkout is
  the right one — that is the operator's knowledge — so it makes the choice visible instead of
  guessing. Verified both ways: fires on a repo with four worktrees, silent on a single-checkout
  repo.

## The lesson

This is AST-106 — "isolation covers all disk activity, not only git" — arriving at the
mechanism that ships the harness itself. That entry was written, bound to dispatch, and the one
place the harness writes into a project from outside it was never read as being in scope.

**Isolation is a property of a path, not of a session.** A worktree answers "which branch am I
on" and says nothing about where a tool the session did not run will write. Before treating
worktree-per-session as a pattern, enumerate every tool that writes into the project by
absolute path — each one is a hole in the isolation the pattern appears to provide.

## Upgrade from 2.3.12

Copy entire `harness/` directory. The change is in `install.sh` itself, so it takes effect the
next time you stage, not when you adapt.

# Astragentic 2.3.12

The payload's own reachability check has been failing upstream since 2.3.2, and 2.3.11's prose
added a second failure to it.

## What changed

- **`check-reachability.sh` passes upstream again (AST-116)**, for the first time in ten
  releases. Two distinct causes, two distinct fixes:
  - `builder-tra-123`, shipped in `dispatch-ticket` since 2.3.2, is harness vocabulary and now
    sits in `NOT_A_SKILL` **upstream**. It had been fixed downstream in an adapted copy that
    never travelled back, so every fresh install re-bought the failure.
  - The container name AST-115 quoted is a project's own name, not harness vocabulary, so the
    backticks come off rather than the name going into a shared exclusion list. That list
    carries its own warning that a long one means the check has stopped discriminating.
- **Break-tested after both fixes**: a planted `some-nonexistent-skill` still fails and the
  payload is clean without it — because a repair that silences a checker looks exactly like a
  repair that fixes what it complained about.
- **AST-116**: a green check downstream says nothing about upstream when the checker itself is
  adaptable payload. The adapted copy is the one that runs, and it accumulates repairs the
  source never sees.

## How it surfaced

Only because AST-115's new prose tripped the same heuristic, and the downstream agent's report
mentioned the pre-existing entry in passing. Without that aside, the new defect would have been
fixed and the ten-release-old one would have stayed invisible.

## Upgrade from 2.3.11

Copy entire `harness/` directory. One script and one skill change. If your adapted
`check-reachability.sh` already carries a local `builder-tra-123` entry, this release makes
that local edit redundant rather than conflicting.

# Astragentic 2.3.11

A live incident, not a sweep: the documented gate cleanup stopped the shared test database
every Builder was standing on. Ships the scoping fix **and** the same fix in the dormant hook,
in one release, deliberately.

## What changed

- **Container cleanup is scoped by this worktree's own compose project label (AST-115)**, in
  `codex-arm` and in the `WorktreeRemove` hook. `make -C <dir> db-down` is now forbidden
  outright: a project-level target's blast radius is defined by the project, not by the
  worktree. Measured 2026-08-19 — the documented step resolved correctly, ran correctly, and
  stopped `etsy-server-shared-test-postgres`, which a Builder mid-ticket survived only because
  it had finished its test run four minutes earlier.
- **Three distinguishable outcomes, none silent**: containers stopped, nothing scoped to this
  worktree, or a stop that failed. No `|| true` on any of them (AST-105). Both branches
  verified before shipping — the stop path against a stub `docker`, so no real container was
  touched, with the shared container confirmed still running afterwards.
- **AST-102 closed: the `WorktreeRemove` hook is confirmed DORMANT**, with a dated negative
  rather than an inference. Three worktrees removed after the log's last mtime produced zero
  hook events, while the `SubagentStop` control in the same file and session logged 27 in the
  same window; independently corroborated by the shared container still being `Up (healthy)`
  after a removal. The fire-logging added in 2.3.4 for exactly this purpose is what answered
  it. A control group is what turns "we saw nothing" into evidence — and the original "hook is
  broken" conclusion was reached without one.

## Why both fixes are in one release

The vulnerable command lived in two places: the manual `codex-arm` step, which fired, and the
dormant hook, which did not. Landing "the hook now fires" before this scoping fix would have
turned a hazard needing a human to run a documented step into one firing silently inside every
`git worktree remove`, after every dispatch, with Builders live — a strictly wider blast radius
than the incident that actually happened.

**A dormant hazard and the repair that wakes it are one change, not two.** They land together
here, while the hook is still asleep.

## Upgrade from 2.3.10

Copy entire `harness/` directory. **`settings.json` changes** — merge if your copy carries
project-owned keys. Whoever holds a running session should merge this before the next gate.

# Astragentic 2.3.10

Two defects introduced by the previous two releases, both found downstream at apply time.

## What changed

- **Watch is armed after the slash command, not after the body (AST-114)**: 2.3.9 split
  submission into two steps and left "Immediately after sending the brief, start a Monitor"
  pointing at neither. A body-only `SendMessage` still produces a turn — the builder reads it,
  finds nothing to act on, and settles — so a watch armed then can report `TERMINAL:idle` on a
  builder that never started. The order is now stated at the point of use: body → command typed
  → echo confirmed → arm the watch.
- **Axis 3 prunes worktrees and archived releases (AST-113)**: 2.3.8's widened scope was right
  for role contracts and wrong for everything else it swept up. Run on a live project it
  returned 100+ findings, all noise — frozen `.astraler/releases/*` copies carrying pre-fix
  tables by design, and another agent's break-test prose in the matching row shape. Proven in
  both directions: planted noise inside a worktree and an archived release is ignored, a real
  defect in a live role contract is still caught.
- **AST-113 and AST-114**. The first: a check that fires on everything and a check that fires
  on nothing both carry no information, and the noisy one is worse in practice because it
  trains its reader to skip the section. The second: when a step becomes two steps, every
  sentence that pointed at "the step" now points at nothing — and those sentences do not
  change, so no diff shows them.

## Still open

The AST-107 watcher fix has been verified against a live pane in isolation, but not yet
end-to-end through a real dispatch — every real dispatch so far hit the AST-112 slash-command
defect first. That measurement remains the one that matters most.

## Upgrade from 2.3.9

Copy entire `harness/` directory. One script and one skill change; no settings or hook changes.

# Astragentic 2.3.9

A real dispatch, not a sweep, found this one: the brief's slash command has never fired on
Claude runtime.

## What changed

- **Brief submission is two steps (AST-112)**: `SendMessage` carries the brief body, and the
  bare slash command is then TYPED into the pane with `herdr pane run` + `send-keys Enter`, and
  confirmed by its echo. Releases through 2.3.8 sent both in one `SendMessage` on the stated
  ground that "the brief arrives as a user-turn message in the builder's session". That
  sentence was false — a peer message arrives wrapped as `<cross-session-message from="...">`,
  and the flow skills are `disable-model-invocation: true`, so only a user turn reaches them.
  The shared protocol said so all along; the Claude section contradicted it.
- **`shaper.md` gains the no-substitute rule**: measured in the same round, a builder whose
  invocation failed stopped and reported, while a shaper whose invocation failed began reading
  the plugin's own skill files and working from their prose. Same defect, one contract carried
  AST-055 and one did not. A rule in one contract and not its sibling holds half the time.
- **This failure is not `NO_START`**: the refusal and the substitute are real turns, so the
  watcher returns `TERMINAL:done`, exit 0. Documented at the point of use, because the
  confirmation step is the only thing that can catch it.

## What this says about the last five releases

2.3.4 through 2.3.8 made the watch accurate — sliced waits, one guard, one Monitor per builder,
a two-directional audit. It works; it was verified against a live pane the same day. And an
accurate bell reported `TERMINAL:done`, exit 0, on a dispatch that produced nothing.

**A signal can be perfectly correct about the wrong question.** Every documentation sweep in
this sequence read the section containing the false sentence, and none caught it, because it
was not a contradiction between documents but a claim about the runtime that no document could
check. It took a real dispatch.

## Upgrade from 2.3.8

Copy entire `harness/` directory. No settings or hook changes.

# Astragentic 2.3.8

Axis 3 made two-directional. The check that closed AST-110 could not see a missing row.

## What changed

- **`docs-staleness-audit.sh` axis 3 now asserts membership in both directions**, deriving the
  reachable set from the watcher's `case` arms plus `TIMEOUT` and `NO_START`. Every documented
  token must be a state the script can print; every state the script can print must have a row.
  Previously it validated the form of the rows that existed and never compared the sets — so a
  phantom `TERMINAL:crashed` row passed clean, and deleting the real `TERMINAL:blocked` row
  passed clean too.
- **Scope widened from `skills/**/SKILL.md` to every payload `.md`**, role contracts included.
  Files are selected by whether they carry a branch table, not by where the defect was expected.
  A sweep that looks only where the author expects the defect measures the author's expectation
  — which is how the fifth stale site survived 2.3.5.
- **Proven in four directions before shipping**: phantom row → red; deleted row → red; missing
  `pane=` suffix → red; role contract carrying a bad row → red, confirming the widened scope is
  live. Clean restore verified byte-identical each time.
- **AST-111**: a check is not done when it can fail — it is done when it can fail in every
  direction the thing it guards can break.

## Where this sequence stands

Findings 7 and the coverage note are now closed; the queue is empty. Nothing in 2.3.5 through
2.3.8 has touched the dispatch path — they are documentation and one audit-time script. The
measurement this chain has been waiting on is unchanged and unmade: no part of 2.3.4's watcher
fix has run against a live pane.

## Upgrade from 2.3.7

Copy entire `harness/` directory. One script changes; no settings or hook changes.

# Astragentic 2.3.7

The sixth stale site, and the check that would have caught all six. Found by the downstream
agent applying 2.3.6 — the third consecutive release whose defect was found downstream rather
than upstream.

## What changed

- **`TIMEOUT` and `NO_START` branch rows carry the `pane=<id>` suffix**, in both
  `dispatch-ticket` and `dispatch-ticket-claude`, both payload copies. 2.3.6 added the suffix
  to the three `TERMINAL:` rows of each table and skipped the two siblings beside them,
  because the edit was pattern-matched on `TERMINAL:`. The release whose stated defect was
  "a reader matching the documented string against real output finds it does not match"
  shipped that defect in two of five rows of the table it existed to fix.
- **`docs-staleness-audit.sh` axis 3 — documented signal strings vs what the emitter prints**:
  reads every literal `herdr-watch-terminal.sh` echoes and requires each branch-table row to
  quote the real shape, suffix included. Documents compared to documents can agree and both be
  wrong; this compares documents to the emitter. **Proven to fail**: reverting one row turns
  the axis red, and it catches the row whose prose ends "re-read pane" — the false-green the
  first draft of this sweep fell for.
- **AST-110**: a protocol change is an edit plus a sweep, and doc drift has at least three
  shapes — contradiction, withheld instruction, partial edit — in reverse order of how loudly
  they announce themselves. A sweep written for one shape does not see the next.

## Why this took four releases

2.3.4 changed the watching protocol correctly and shipped with six other places teaching the
old one. 2.3.5 fixed four, 2.3.6 fixed the fifth and introduced the sixth, 2.3.7 fixes that
and replaces the human sweep with a check. Each round found a shape the previous round's sweep
was blind to, and every one was caught by the downstream agent applying the upgrade rather
than by the release — which worked only because that agent re-derived the delta instead of
trusting the release's own file list.

## Upgrade from 2.3.6

Copy entire `harness/` directory. One script gains an axis; no settings or hook changes.

# Astragentic 2.3.6

The fifth stale site, found by the same downstream agent, one heading below the four that
2.3.5 fixed. Documentation only.

## What changed

- **`dispatch-ticket/SKILL.md` § watcher script operational details**: the section was headed
  "(Codex/OpenCode only)" and opened "Claude runtime uses Monitor — skip this section." Since
  2.3.4 Claude runs that same script, so its `NO_START` semantics and exit contract are now
  Claude's too; only the process-group stop is not (Claude uses `TaskStop`). A Claude reader
  was being told to skip a section that had become half theirs. Heading is now "(all
  runtimes)", the skip line is inverted, and the process-group block is scoped to
  Codex/OpenCode where it still belongs.
- **Exit contract quotes carry the `pane=<id>` suffix** 2.3.4 added to the script's output, in
  the branch table and the operational section. A reader matching the documented string
  against real output would have found it did not match.

## The sweep, run this time

2.3.5's lesson was that a protocol change is an edit plus a sweep. This release ran one before
shipping rather than after: every `Codex/OpenCode only`, `skip this section`, `for Claude
builders` and bare `TERMINAL:` in the payload was read against the post-2.3.4 protocol. The
surviving hits are all about Herdr paste, which genuinely remains Codex/OpenCode only.

Worth recording that the fifth site was a lower-severity shape than the first four: it
**withheld** an instruction rather than forbidding a required one. That is why it survived a
sweep aimed at contradictions — a section that says "skip me" reads as scoping, not as an
error, until you notice the scope moved.

## Upgrade from 2.3.5

Copy entire `harness/` directory. Documentation only — no script, settings or ledger changes.

# Astragentic 2.3.5

Propagation fixes for 2.3.4, found by the nizzy-ecom harness agent while applying it. The
2.3.4 payload changed the dispatch protocol in two skills and left four places still teaching
the old one — including one that forbade the new rule outright.

## What changed

- **`thomas-claude.md` no longer forbids the watcher script**: it said "Do not use the shared
  protocol's Herdr paste or watcher script for Claude builders" — the second half is exactly
  what 2.3.4 makes mandatory. A Thomas reading its own runtime supplement would have
  re-created AST-107 while running the release that fixes it. Paste stays Codex/OpenCode only;
  the watcher script is now explicitly all-runtime.
- **`thomas-codex.md` and `thomas-opencode.md`**: "After submitting the brief and confirming
  `working`, start the watcher" — the confirm step 2.3.4 removed. Now: arm the watch
  immediately, the script's start guard is that step.
- **`dispatch-ticket/SKILL.md`**: "Run this immediately after confirming `working`" sat one
  paragraph below the passage that removes confirming `working`. Same file, same release.
- **Verified NOT stale**: `dispatch-ticket-codex` and `dispatch-ticket-opencode` carry no
  submit or watch instructions of their own — the shared skill owns both for those runtimes,
  so 2.3.4's claim of "every submit form on every runtime" holds.

## The lesson this release is

2.3.4 changed a rule in the two files that state the rule, and shipped with four files still
teaching the old one. Nothing in the process was skipped — the change was correct, tested,
validated, and staged. What was missing was the question "who else says this?", which no
check asks and no test can fail on.

A protocol change is not one edit, it is an edit plus a sweep. The sweep is a grep, and it
takes a minute. The two releases that came out of this pair of field reports were both about
signals that could not fail; a contradiction between two files is the documentation form of
the same defect, and the reader who obeys the wrong copy has no way to know.

Caught by the downstream agent applying the upgrade, not by the release. That is the wrong
place to catch it, and one release too late.

## Upgrade from 2.3.4

Copy entire `harness/` directory. No new files, no new hooks. Documentation only — no script,
settings or ledger changes.

# Astragentic 2.3.4

Field report round 3 fixes (nizzy-ecom, 2026-08-19). Four measurements, all about the watch —
the thing that tells Thomas a builder is done.

## What changed

- **`herdr agent wait` no longer trusted for the verdict (AST-107)**: a single
  `--timeout 3600000` wait was measured ALIVE AND DEAF — 10m25s against a pane that was
  already `idle`, returning nothing, while an identical wait issued in the same minute
  returned in 0s. `pgrep` showed it running, so the watch read healthy.
  `herdr-watch-terminal.sh` now waits in 60s slices (start guard included) and takes every
  verdict from a fresh `herdr agent get`; the wait is demoted to an interruptible sleep.
  Worst-case detection lag: 60 seconds, not the session. The upstream cause is herdr's; this
  is the harness-side guard.
- **Claude runtime stops hand-rolling the Monitor command (AST-107)**: `Monitor` now wraps
  `herdr-watch-terminal.sh` instead of a bare `herdr agent wait`. Monitor is the delivery
  channel — it carries the script's output into Thomas's stream and knows nothing about
  panes; the script does the detecting. Claude runtime thereby regains the start guard,
  debounce, cap, slicing — and `caffeinate`. The 2.3.x claim that "Monitor is a native tool,
  not a shell process subject to idle sleep" was wrong: a Monitor command is an ordinary
  shell process.
- **Monitor templates now set `timeout_ms` (AST-108)**: the old template omitted it, taking
  the 300000ms default — a five-minute watch over an hour-long `wait`. Measured the same day:
  Monitor enforces the cap, kills the child cleanly, and delivers a timeout notification, so
  the watch ends early but says so. Templates now pass `timeout_ms` and `persistent`
  explicitly, matched to the script's cap.
- **One start guard, not two**: the protocol told the dispatcher to confirm `working` before
  arming the watch, while the watcher script already asks exactly that and answers `NO_START`.
  Two sequential guards delay the script's start, and a builder that finishes inside the delay
  makes the script miss `working` and report `NO_START` on work that happened — a second guard
  buying a new false negative. Removed from every submit form on every runtime; dispatch is
  now start → send brief → arm watch.
- **One Monitor per builder, stated explicitly**: verified 2026-08-19 that three concurrent
  Monitors all deliver, each with its own task id, and that the notification carries the
  Monitor's `description`. Multiplexing several panes into one watch is a single point of
  failure for every builder behind it — this release's own bug, times N. Every line the
  watcher emits now names its pane (`TERMINAL:done pane=<id>`), so three identical verdicts
  in one stream stay distinguishable.

- **AST-102 re-diagnosed**: `WorktreeRemove` is likely **not broken but unreached** — the
  event hangs off the `EnterWorktree`/`ExitWorktree` tool path while Thomas removes worktrees
  with plain `git worktree remove` in Bash, where no harness stands between the command and
  git. Unproven, so manual cleanup stays required; but the hook now logs to
  `/tmp/harness-hook-events.log` before doing anything, so the next `ExitWorktree` answers
  the question by writing a file instead of needing another A/B.
- **`db-down` cleanup aimed at a directory that never had the target (AST-109)**:
  `make -C "$GATE_WORKTREE" db-down` returned `No rule to make target` on every run since it
  was written — the target lives in `apps/server`, not the repo root. `|| true` hid it for
  weeks; removing it in 2.3.3 exposed it. Cleanup now locates the Makefile that declares
  `^db-down:` and runs it there, and WARNs explicitly when no such target exists.
- **4 failure-mode entries**: AST-107, AST-108, AST-109 added; AST-102 amended with the
  corrected diagnosis and the lesson that survives it — when a mechanism does not fire, ask
  whether the trigger was reached before concluding the mechanism is broken.

## Considered and rejected

A `Stop` hook writing a completion marker to `/tmp` for Thomas to poll, as a second
builder-finished signal. Rejected by the owner: it does not remove a polling loop, it adds
one; the marker's absence is indistinguishable from a builder still working (the exact defect
of AST-102, one hook over); and it is not independent — a wedged builder fires neither the
hook nor the pane state. Detection stays in the watcher script, where it already lives.

## Upgrade from 2.3.3

Copy entire `harness/` directory. No new files, no new hooks.

# Astragentic 2.3.3

Field report round 2 fixes (TRA-209, etsy-fulfillment-thanh).

## What changed

- **Pipe-swallows-exit-code table moved to all-runtimes section**: was buried under
  "Watcher script (Codex/OpenCode only)" where Claude runtime Thomas skipped it, then
  applied the exact pipe shape to `make itest-local`. Now its own section above
  runtime-specific details, with a safe alternative pattern (AST-105).
- **Worktree isolation generalized to disk writes**: "one checkout, one driver" now
  explicitly covers test runs, builds, and any disk-writing process — not only git.
  Measured: Thomas ran tests in Builder's worktree, fixed-path writes caused both
  suites to fail (AST-106).
- **Brief template adds "Source of truth" line**: `Source of truth: the codebase, not
  this ticket — verify every claim against the actual code.` Measured: Thomas's own
  ticket table had 2/4 rows wrong and 1 missing; the brief instruction caught it.
- **db-down cleanup no longer swallows failure**: `|| true` and `2>/dev/null` removed
  from codex-arm cleanup and WorktreeRemove hook. Operator ran the old form all day
  and ended with 3 orphaned containers while believing cleanup succeeded.

## Upgrade from 2.3.2

Copy entire `harness/` directory. No new files.

# Astragentic 2.3.2

SubagentStop hook fix + example cleanup.

## What changed

- **SubagentStop hook reads correct fields**: `agent_type` and `agent_id` instead of
  non-existent `agent_name`. Field names confirmed by payload dump in production.
- **Example ticket ID**: `TRA-169` → `TRA-123` (generic) in dispatch-ticket lowercase
  convention docs, so downstream projects don't need a reachability exclusion for a
  closed ticket.

## Upgrade from 2.3.1

Copy entire `harness/` directory. No new files.

# Astragentic 2.3.1

Field report fixes from first production run of 2.3.0 (TRA-169, etsy-fulfillment-thanh).

## What changed

- **WorktreeRemove hook downgraded**: field testing proved hook does not fire (A/B with
  control). Manual broker/container cleanup restored as required on ALL runtimes until hook
  is proven live. Documentation no longer says manual steps are redundant (AST-102).
- **Arm rejects zero-commit range**: setup block now exits non-zero when `git rev-list --count`
  is 0. First line of output states range (commit count + file count) so vacuous reviews are
  visible at a glance (AST-103).
- **SubagentStop hook reads stdin JSON**: env vars `$AGENT_NAME` and `$SESSION_ID` were empty;
  hook now parses payload from stdin and logs `payload_size` for diagnostics.
- **Agent name lowercase**: dispatch-ticket now documents that `herdr agent start` rejects
  uppercase, and instructs to lowercase the ticket ID in agent names (AST-104).
- **3 new failure modes**: AST-102, AST-103, AST-104 added to recurring-failure-modes.md.

## Upgrade from 2.3.0

Copy entire `harness/` directory. No new files.

# Astragentic 2.3.0

Native tools integration — poll-to-event-driven upgrade for Claude runtime.

## What changed

- **Worktree convention standardized**: all worktrees now at `<repo-root>/.claude/worktrees/`
  (gitignored), replacing the scattered `<repo-parent>/<repo-dir-name>.worktrees/` pattern.
- **Monitor replaces watcher script** for Claude builders. `herdr-watch-terminal.sh` stays
  for Codex/OpenCode only. Thomas uses Monitor tool + TaskStop instead of PID/process group.
- **Hooks enforce safety rules**: WorktreeRemove auto-kills brokers and containers (AST-100,
  AST-101), SubagentStop logs builder crashes. Watchdog interval 120s → 300s (safety net).
- **SendMessage for brief delivery**: Claude builders receive briefs and steering via
  SendMessage instead of Herdr paste (eliminates AST-037 paste-doesn't-submit problem).
- **Prose consolidation**: dispatch-ticket-claude is now the definitive Claude dispatch
  reference. thomas-claude.md trimmed. Codex/OpenCode sections clearly labeled.

## Files changed

14 files modified, 1 new file (`harness/.claude/settings.json`).

## Upgrade from 2.2.40

Copy entire `harness/` directory. New file: `harness/.claude/settings.json` (hooks).

# Astragentic 2.2.40

Fix codex-arm broker process leak (AST-100). Every `codex-companion.mjs adversarial-review`
spawned an `app-server-broker.mjs` that outlived the review — one orphan per arm pass,
accumulating silently. Measured: 92 orphans (~405 MB) across two projects on a live machine.

The cleanup step now kills the broker by `--cwd` match BEFORE removing the gate worktree,
on every removal — including the mid-ticket removal between pass 1 and pass 2 (most tickets
that go to two passes leaked one process from the pass-1 worktree removal).

## Upgrade from 2.2.38

Copy `.agents/skills/codex-arm/SKILL.md` and `.claude/skills/codex-arm/SKILL.md`.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.38

Restore the second degraded `Pass:` line example (forks returned narration) that 2.2.37's
dedup removed. AST-090 says builders rephrase what they are not handed literally, and this
variant was measured 3/3 in one session — the most common case lost its copyable line.

## Upgrade from 2.2.37

Copy `.agents/roles/builder-claude.md`.

# Astragentic 2.2.37

Deduplicate runtime supplements and remove supplement budget constraints.

**builder-claude.md**: 802 → 325 words (-60%). Removed content duplicated from builder.md:
simplify intro sentence, cleanup limits, Long tickets checkpoint guidance. Only
Claude-specific content remains (invocation address, fan-out variants, commit templates,
background work rules).

**builder-codex.md**: 167 → 136 (-19%). **builder-opencode.md**: 174 → 137 (-21%). Both:
context management section trimmed to one sentence referencing base contract.

**docs-staleness-audit.sh**: removed the supplement budget system added in 2.2.36. The
real problem was duplicate content, not file size. Budget constraints on supplements created
recurring friction without catching actual issues.

## Upgrade from 2.2.36

Copy `.agents/roles/builder-claude.md`, `builder-codex.md`, `builder-opencode.md`.
Copy `scripts/docs-staleness-audit.sh`.

# Astragentic 2.2.36

Nine runtime supplement files (*-claude.md, *-codex.md, *-opencode.md) were always-on
surfaces with no word budget — docs-staleness-audit.sh measured the base contracts but not
the supplements loaded alongside them. builder-claude.md grew 47% in one session (546 → 802
words across four releases) with no alarm firing.

Now measured: 9 supplements with per-file budgets calibrated to ~150-word margin over current
ship size, same policy as the base role budgets. Total always-on surfaces measured: 14 (5
base contracts + 9 supplements + orchestrator.md - 1 already counted).

Spotted by nizzy-ecom Thomas as an observation, not a bug — nothing is over budget today,
but three consecutive releases growing the same unmonitored file is the pattern the audit
exists to catch elsewhere.

## Upgrade from 2.2.35

Copy `scripts/docs-staleness-audit.sh`.

# Astragentic 2.2.35

The two-source gate from 2.2.34 caught on its first use (TRA-170): `pgrep` returned 0, pane
status bar read "1 shell" — disagreement saved 5 files. Second case same night (TRA-207),
independent builder, same shape. Two on two makes this a pattern: builders naturally
background long-running gates and park, ending the turn before the result arrives.

**builder-claude.md**: new rule — run gates in the foreground. Do not background a command
whose result you need to finish your own work. Background is for work where someone else
consumes the result. The 2.2.33 ScheduleWakeup rule handles a broken scheduling call; this
handles the case where nothing is broken and the builder simply parks naturally.

**AST-097**: updated with TRA-170/TRA-207 frequency data and the foreground-gate rule.

## Upgrade from 2.2.34

Copy `.agents/roles/builder-claude.md`.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.34

Command name fix: dispatch-ticket source 2 said `herdr agent get` which has no
shell/monitor fields. The status bar with "1 shell, 1 monitor still running" comes from
`herdr agent read`. A Thomas following the documented command would get "nothing running"
from both sources and conclude STUCK — the exact wrong answer this gate exists to prevent.

## Upgrade from 2.2.33

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.

# Astragentic 2.2.33

AST-097 variant: PARKED-permanently — a Builder whose ScheduleWakeup call failed then parked
waiting for a notification that would never arrive. The background-process check (`pgrep`
alone) answered WRONG: 0 OS processes, while the pane status line read "1 shell, 1 monitor
still running." Two sources disagreed, and the check only consulted one.

Check 1 (dirty worktree, AST-092) is what actually saved 5 files including migration and
tests. Two guards stacked; the second caught what the first's wrong answer missed.

**dispatch-ticket**: background-process gate now names TWO sources — OS processes (`pgrep`)
and runtime status line (`herdr agent get`) — and requires both. Disagreement between them
is itself a signal: read the pane.

**builder-claude.md**: new rule — if ScheduleWakeup or any scheduling mechanism errors, do
not park. A failed schedule means the notification will never arrive; read the result
directly instead.

**AST-097**: updated with the permanently-PARKED variant and the two-source measurement.

## Upgrade from 2.2.32

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.
Copy `.agents/roles/builder-claude.md`.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.32

Data correction in AST-099: the frequency was understated. Thomas nizzy-ecom ran the full
count across all 14 merges of the session: `markers=42 wellformed=36` — six markers without
provenance, across four tickets (TRA-171 4/1, TRA-199 3/2, TRA-197 1/0, TRA-189 4/3), from
at least three different Builders.

The original report named TRA-171 alone (4/1) because that was the case Thomas had just
caught. The ledger recorded what was reported, accurately. But at 1-in-9 the entry reads as
one Builder's slip; at 6-in-42 it is a pattern. Understating the scale in an append-only
evidence base is worse than not recording it — the number will be cited, and it makes the
entry argue for a weaker fix than the measurement demands.

Also removed a stale retroactive count from the AST-098 frequency paragraph that originated
from the same incomplete sample.

## Upgrade from 2.2.31

Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.31

Two field updates from inception Thomas, no new entry.

**AST-099 mirror case:** a Builder wrote a correct `Pass:` line but folded it into the `feat`
commit instead of a separate `simplify(increment):` commit. Check 2 sees `markers=0
wellformed=0` — agreement, no finding under the new rule. AST-094's zero-markers STOP caught
it independently. Same lesson, opposite direction: the marker subject is the only thing a
later grep can see. Added as a paragraph in AST-099.

**AST-098 frequency:** fork-narration hit three builders on three unrelated tickets in one
session (TRA-179, TRA-201, TRA-181). All three used the AST-089 fallback correctly. When the
fallback is effectively the default path, the degraded `Pass:` line suffix becomes the
measurable frequency signal.

**builder-claude.md:** the degraded template now names both variants — fork unavailable AND
forks returned narration (AST-098) — with separate examples. Builders hitting the more common
failure now see the template that matches their situation.

## Upgrade from 2.2.30

Copy `.agents/roles/builder-claude.md`.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.30

AST-099: Simplify marker subject exists without skill provenance. Builder committed four
`simplify(increment):` subjects but only invoked the skill once — the other three were
manual mimicry (two via parallel fork calls replicating the skill's four-corner review, one
deliberate skip because forks had twice overstepped their reviewer-only brief).

The review work was real in all cases — specific findings, applied and deferred. But the
commit subject claims `simplify(increment):` which names the skill, while no `Pass:` line
names the tool invocation. A subject the builder types is not evidence that a tool ran.

Fix: dispatch-ticket Check 2 now counts TWO values:
- `MARKERS` — subject grep (`--grep '^simplify(increment):'`)
- `WELLFORMED` — body grep (`grep -c '^Pass: Skill(skill: "simplify")'`)

Zero markers → AST-094's STOP. Markers present but `WELLFORMED < MARKERS` → AST-099's STOP.
The two counts carry information only when they disagree.

Thomas's co-failure: he printed `markers=4 wellformed=1` and merged in the same command
without reading the second count. A measurement performed but not read is worse than one
not performed — it leaves the feeling of having checked. He recorded this as PROJ-003.

## Upgrade from 2.2.29

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.29

AST-097 update: the reference point for "no new commits" is the last instruction, not the
initial dispatch. The original wording only exposed its gap from the second instruction
onward — every fold-finding steer, every nudge — where commits from the first instruction
make "commits present" true while zero new work has landed.

Measured on nizzy-ecom: Builder crashed on 529 Overloaded before doing anything, pane read
`done`, branch carried two commits from the first instruction. The original rule said
proceed to artifact verification. Only comparing against the last instruction's SHA caught
that the fold had never run.

Four meanings of `done`: finished, PARKED (background), STUCK (no commits), CRASHED (turn
died, error on screen).

## Upgrade from 2.2.28

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.28

Ledger header auto-update: `install.sh` now computes the entry count, first/last AST
number, and withdrawn flag from the ledger file itself before staging. The header line is
patched in the source file if it differs from the computed values.

Previously the count was hand-maintained — a number typed by a human in a file copied
wholesale on every release. Measured: two consecutive releases (2.2.26, 2.2.27) shipped
with the header claiming 93 entries while the file contained 97. The adapted project
fixed it twice; each fix was overwritten by the next release. A correction that downstream
projects must re-apply every release is a tax, not a fix.

Also fixes the current header: 97 entries (AST-001…AST-098, 067 withdrawn).

## Upgrade from 2.2.27

Copy `install.sh` and `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.27

Three more findings from workspace-app-inception Thomas, same night, all the same defect
shape: signals that cannot fail.

**AST-097: TERMINAL:done means the turn ended, not that the work finished.** A builder that
launches background work and parks while waiting for a notification reads as `done`. Thomas
followed dispatch-ticket's branch table, nearly reported a ticket as abandoned while the
builder was mid-test-run producing an excellent artifact. Second instance: builder parked on
a notification that never arrives, work uncommitted — worktree removal would have destroyed
a deterministic deadlock witness. Fix: branch table updated — `done` no longer equates to
"finished"; background-process check required before concluding.

**AST-098: Fork sub-agents return the coordinator's narration instead of doing their assigned
task.** A builder honestly caught and reported this in its simplify marker body (per AST-089
fallback rule). Concern: a builder that silently swallowed it would produce a valid commit
with every verification marker passing and no actual review behind it. No fix in this package
— the fork mechanism belongs to the runtime. Entry exists to name the blind spot.

**Thomas's self-report:** four dispatches ran as in-process subagents (headless) instead of
herdr panes. dispatch-ticket names this a STOP. No check caught it — not check-requirements,
not check-reachability, not the watchdog. Recorded in the report, not as an AST entry, because
the rule already exists; what's missing is a mechanical check, not a stated rule.

Ledger: 97 entries (AST-001–098, 067 withdrawn).

## Upgrade from 2.2.26

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.
Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.26

Four findings from workspace-app-inception Thomas's nightly run, all measured on real arm
dispatches. Two new failure modes (AST-095, AST-096), fixes across three skills.

**Item 1: arm sandbox read-only, zero tests executed.** Codex's review sandbox cannot create
temp directories, so Vitest dies on tmpdir creation. The arm still finds real defects by code
reading alone, but a Thomas who does not check the report will merge believing tests ran.
Fix: outcome recording now requires a structural `Tests:` line — `RAN` or `NOT RUN — <reason>`
— so it cannot be skimmed past.

**Item 2: companion exits 0 on configuration failure (AST-095).** `failed to load
configuration` prints and the process ends clean. Two consecutive arm passes were nearly
recorded as passing. Trigger: recreating a gate worktree at the same path inherits stale
workspace-root state from the deleted predecessor. Fix: never trust companion exit code
(output file is the only signal), never reuse a gate worktree path across dispatches.

**Item 3: rm-rf on a worktree leaves git registration behind (AST-096).** Next add at that
path refuses silently when output is suppressed; subsequent commands fall through to main
checkout and report master's SHA as the artifact — reads as a Builder that shipped nothing.
Fix: `git worktree prune` before add, HEAD assertion after cd, in both codex-arm and
review-with-rin gate recipes.

**Item 4: Pass: line template not reaching builders uniformly.** One builder wrote
`Pass: /simplify` instead of `Pass: Skill(skill: "simplify")`. Template already explicit in
builder-claude.md with "Copy it; do not rephrase it" — AST-090 recurring. Thomas's
verification caught it. No new fix needed.

Ledger: 95 entries (AST-001–096, 067 withdrawn).

## Upgrade from 2.2.25

Copy `.agents/skills/codex-arm/SKILL.md`, `.agents/skills/review-with-rin/SKILL.md`, and
their `.claude` counterparts. Copy `.agents/memory/recurring-failure-modes.md`.

# Astragentic 2.2.25

Restore the rationale for why the Thomas-side simplify guard (Check 2 in dispatch-ticket
cleanup) exists independently of the Builder's self-check in `builder.md`. The 2.2.24
rewrite dropped the sentence explaining that the mechanism causing the skip — the ticket
checklist displacing the contract — also displaces the Builder's self-check, so Thomas
must verify independently.

Without the rationale at the point of action, the two guards read as the same check run
twice. A future editor seeing "duplication" would remove the Thomas-side guard — the only
one independent of the mechanism that caused the failure. Same shape as AST-069 (rationale
distant from action point). Reported by Thomas nizzy-ecom on 2.2.24.

## Upgrade from 2.2.24

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.

# Astragentic 2.2.24

Fix: the AST-094 simplify guard was inserted between the AST-092 git-status check and its
conclusion, orphaning "if the output is empty, the worktree is clean and removal is safe"
so that it read as the conclusion of the simplify grep — where empty output is precisely the
STOP case. Reported independently by both adapted-project Thomas instances on 2.2.23.

The section now names both checks explicitly as a numbered pair (Check 1: uncommitted work,
Check 2: simplify markers), each with its own STOP condition, followed by a combined guard:
"Only when both checks pass — git status empty AND at least one simplify marker — is
removal safe."

Third instance of an insertion that is correct in isolation but wrong at its insertion point
(after addr-ok drop in 2.2.18 and single-root fix in 2.2.20). All three are invisible to
byte-equality gates because both copies are equally wrong.

## Upgrade from 2.2.23

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy.

# Astragentic 2.2.23

AST-094 update: the initial hypothesis (strong handback template displaces simplify) was
retracted after Thomas asked both Builders directly. Neither mentioned the handback.

**Actual mechanism:** the ticket's acceptance criteria substituted for the role contract's
definition of done. Both Builders read the contract at session start; at session end, both
looked at the ticket's checklist and the green test suite. Builder TRA-198: "a ticket that
is itself well-specified is exactly the case where I skip the step that isn't in the ticket."
This correlates with well-specified tickets, not careless ones.

The 2.2.22 Builder-side self-check may be insufficient alone — the mechanism that causes the
skip also displaces the self-check, since both live in the same contract the Builder stopped
consulting. This release adds a Thomas-side independent guard:

- dispatch-ticket: Thomas checks `git log <base>..HEAD --grep '^simplify(increment):'`
  before accepting a handback for merge. Zero markers = STOP, send Builder back. This guard
  does not depend on the Builder's memory.
- .claude copy synced (AST-093 guard in place)
- AST-094 ledger entry updated with actual mechanism and Builder depositions

## Upgrade from 2.2.22

Copy `.agents/skills/dispatch-ticket/SKILL.md` and its `.claude` copy. The ledger entry for
AST-094 is updated with the real mechanism.

# Astragentic 2.2.22

Fix: Builder can commit, push, and return correctly while silently skipping the simplify
pass. Measured on two parallel tickets (TRA-198, TRA-192) on nizzy-ecom: pane `done`,
worktree clean, branch pushed, zero simplify markers. Only Thomas's merge-time grep caught
it. Same class as AST-092 — a step that does not self-check can be silently skipped (AST-094).

- builder.md: self-check added to "Handing back" — before returning, the Builder runs
  `git log <base>..HEAD --grep '^simplify(increment):'` and verifies non-zero. Zero is STOP.
- recurring-failure-modes.md: AST-094 added (93 entries)

## Upgrade from 2.2.21

Copy `.agents/roles/builder.md`. The ledger carries AST-094.

# Astragentic 2.2.21

Fix: the AST-092 dirty-worktree guard landed in `.agents/skills/dispatch-ticket/SKILL.md`
but not in `.claude/skills/dispatch-ticket/SKILL.md`. Claude Code loads the `.claude` copy,
so the guard was unreachable on every Claude-root dispatch. Reported independently by both
adapted-project Thomas instances on 2.2.20 — third instance of this pair diverging (AST-093).

"Remember to sync both copies" failed twice in three releases. Fixed by adding a mechanical
sync check to `install.sh`: every skill present in both `.agents/skills/` and `.claude/skills/`
must be byte-identical, except for named pairs on a divergent allowlist (`codex-arm`,
`review-with-rin`). A divergence not on the list blocks staging with a diff.

- `.claude/skills/dispatch-ticket/SKILL.md`: synced with `.agents` copy (AST-092 guard)
- `install.sh`: skill-sync check added, runs before staging
- `recurring-failure-modes.md`: AST-093 added (92 entries)

## Upgrade from 2.2.20

Copy `.claude/skills/dispatch-ticket/SKILL.md` (the AST-092 guard was missing from it).
The `install.sh` sync check is package-side and does not need copying into adapted projects.

# Astragentic 2.2.20

Fix: Builder stops after writing code but before committing — pane reads `done`, Thomas's
cleanup removes the worktree, work is silently lost. Measured 5 times across 3 Builders on
nizzy-ecom by Thomas, who caught every instance only by a self-added `git status` habit that
was not in any contract (AST-092).

Two gaps closed:

**builder.md** — "Push, then return to Thomas" described the desired end state, not an
imperative action sequence. A Builder that wrote 400 lines and stopped had done the work but
not the delivery, and the contract did not distinguish the two. Now: "Commit, push, then
return to Thomas" as three explicit actions with a template.

**dispatch-ticket** — cleanup checked pane absence before worktree removal but not worktree
cleanliness. Now: `git status --short` on the worktree before removal. Non-empty output is
STOP — report to the owner, do not remove.

- builder.md: handing-back section rewritten with commit/push/return as imperative steps
- dispatch-ticket/SKILL.md: cleanup section adds dirty-worktree guard
- recurring-failure-modes.md: AST-092 added (91 entries)

## Upgrade from 2.2.19

Copy `.agents/roles/builder.md` and `.agents/skills/dispatch-ticket/SKILL.md`. The ledger
carries AST-092.

# Astragentic 2.2.19

Fix: the AST-090 rewrite of builder-claude.md dropped the `<!-- addr-ok: wrong form, cited -->`
annotation on the `/simplify` citation at line 63, causing check-reachability check 6 to fail
on every adapted project. The citation is correct — it names the human form as the thing NOT to
write — and the annotation existed in 2.2.17. The 2.2.18 rewrite lost it.

Found by nizzy-ecom Thomas during 2.2.18 adaptation. The pattern: a patch that fixes agents
writing the wrong address form ships with an address-form error of its own.

- builder-claude.md: restored `<!-- addr-ok: wrong form, cited -->` on the `/simplify` citation
- Verified: check-reachability passes on package source before staging

## Upgrade from 2.2.18

Copy `.agents/roles/builder-claude.md`. One annotation restored.

**Note on the rename:** Release 2.2.18 changed the RELEASE-NOTES heading format from
`# Astraler Harness <version>` to `# Astragentic <version>`. If your project's
`docs-staleness-audit.sh` predates 2.2.18, the version-heading check reads empty and reports
a false mismatch. The fix is in the 2.2.18 payload's `scripts/docs-staleness-audit.sh` — copy
it if adaptation did not land it.

# Astragentic 2.2.18

Two fixes from workspace-app-inception Thomas field report 5.

**AST-090 — Builder Pass: line miss rate.** Two out of three Builders who genuinely ran
`Skill(skill: "simplify")` wrote the `Pass:` line wrong — one wrote `DEGRADED`, one wrote
`/simplify` — because the rule described what the verifier checks, not what to write. The
verifier correctly bounced both, but the round trips taught nothing.

Fixed by placing the literal as a copy-this instruction in builder-claude.md, with three
templates (clean, degraded, empty) each showing the exact `Pass:` line. The verifier
(thomas-claude.md) stays exactly as strict.

**AST-091 — install.sh overwrites PROJECT_NAME.** Running `install.sh` without
`--project-name` defaulted to `basename`, overwriting the existing `.astraler/PROJECT_NAME`
with the directory name. Third occurrence on inception. Fixed by reading the existing file
value as the default when present.

- builder-claude.md: simplify section rewritten as copy-this templates with explicit warning
- install.sh: reads existing PROJECT_NAME before falling back to basename
- recurring-failure-modes.md: AST-090, AST-091 added (90 entries)

## Upgrade from 2.2.17

Copy `.agents/roles/builder-claude.md` and `install.sh`. The ledger carries two new entries.

# Astraler Harness 2.2.17

Fix: thomas-claude.md's simplify verification rejected a legitimate fork-fallback pass because
it checked for an exact literal rather than a prefix. A Builder dispatched into a Herdr pane
is a forked worker — nested forks are unavailable there — so the simplify skill's fan-out
always falls back to running the four review corners directly. That fallback wrote
`Pass: Skill(skill: "simplify") — fork unavailable, ran four corners directly`, which the old
rule rejected as a substitute because it did not match the exact string
`Skill(skill: "simplify")`. The work done was identical; only the wording changed the verdict.

Found by nizzy-ecom Thomas on TRA-189, reported as AST-089.

- thomas-claude.md: verification now accepts any `Pass:` line that starts with
  `Skill(skill: "simplify")`, with or without a fallback suffix. Both the clean fan-out and
  the forced-fallback forms are valid. A line that does not start with the skill name is still
  a substitute (AST-055 intact).
- builder-claude.md: documents that a fan-out failure inside a started invocation is degraded
  completion, not a substitute. The `Pass:` line format for the fallback path is specified.
- recurring-failure-modes.md: AST-089 entry added.
- README.md: restructured for readers — philosophy, method, installation steps.

## Upgrade from 2.2.16

Copy `.agents/roles/thomas-claude.md` and `.agents/roles/builder-claude.md`. The ledger
(`recurring-failure-modes.md`) carries AST-089; copy it if your project's copy is behind.

# Astraler Harness 2.2.16

Fix: 2.2.15's own fix for the payload checker's stale scope list introduced a duplicate.
Found by workspace-app-inception's own Thomas verifying that exact fix, against a real staged
release rather than the raw package source.

The derived-scope logic reads `harness/scripts/*.sh` then appends `check-requirements.sh`
unconditionally, on the assumption that this file always lives outside that directory — true
of the raw package source tree, where it does not exist there at all, but false of a STAGED
release: `install.sh` also copies it into `harness/scripts/` for staging, so a checker running
from `.astraler/releases/<version>/` finds the name already in the glob and appends it again.
Measured against a real staged 2.2.15: 7 derived entries, 6 unique, `check-requirements.sh`
doubled. Impact was genuinely small — it over-reports, never under-reports, so it could not
produce a false green — but a count is exactly what this check exists to get right.

- The derived list now runs through `sort -u`, correct under either layout instead of correct
  for only the one it was written against. Re-verified against a real staged release with a
  dirty `check-requirements.sh`: one file, one line, no duplicate.

## Upgrade from 2.2.15

Copy `check-requirements.sh`.

# Astraler Harness 2.2.15

Fix: `check-requirements.sh`'s payload-committed check had a hand-maintained scope list, and
it was already three files behind what the package actually ships into a project's `scripts/`.
Found by workspace-app-inception's own Thomas while verifying 2.2.11, not by reading the code.

The check walked every file under `.agents`/`.claude`/`.codex`, plus exactly three named
scripts. But the package ships FIVE scripts into `scripts/` (`harness/scripts/*.sh` plus this
file itself, staged separately from the package root by `install.sh`) — the list was missing
`check-reachability.sh`, `docs-staleness-audit.sh`, and `check-requirements.sh` itself.
Measured directly: a real dirty tree with ten payload files modified, seven counted, the
uncounted three being those two scripts plus `.astraler/CANDIDATE` (correctly excluded). A
project whose only stale payload was one of those two scripts got a green from the one check
whose job is to say the payload is stale — including, with a certain symmetry, when the stale
file was the checker itself.

- The scope is now derived from the package's own `harness/scripts/*.sh` plus this file, not
  restated as a name list — self-maintaining, so a script the package adds later is covered
  automatically instead of silently falling outside the check's reach. Falls back to a fixed
  list only when this file is the vendored copy running standalone inside a project, where the
  package tree that lets it self-maintain is not present.
- Re-verified against the exact scenario that exposed this: a tree with only
  `docs-staleness-audit.sh` stale now correctly reports MISS instead of OK.

**One more, found inside the 2.2.14 commit itself, applying that commit's own principle to
budgets it did not touch.** `orchestrator.md`'s margin fix stated "a budget equal to the file
it bounds passes zero projects" — true of `thomas.md` (32-word margin), `rin.md` (23) and
`qa.md` (51) too, in the same file, untouched by that commit. Confirmed live and not caused by
project drift: a reporting project's own `thomas.md` was already 1878 words before that
session touched it — 178 over the PRIOR 1700 budget on its own, still 28 over the 1850 that
raise produced, because the raise closed the gap Thomas's own new responsibility opened
without separately reserving margin for what every adaptation adds on top.

- `thomas`, `rin` and `qa` budgets carry the same ~150-word margin over current package ship
  size that `orchestrator.md` was restored to: 1850→1970, 1200→1350, 1200→1300. `builder`
  (360-word margin) and `shaper` (221-word margin) already cleared the floor, unchanged. This
  is not a fifth raise of Thomas's own remit under the file's "fourth raise" rule — margin and
  scope are different questions, and the comment says so explicitly.

## Upgrade from 2.2.14

Copy `check-requirements.sh`.

# Astraler Harness 2.2.14

Fix: the watchdog was blind to any Builder or Shaper on a runtime that overwrites its own
pane title, and the orchestrator.md budget had quietly become impossible to pass. Both found
by workspace-app-inception's own Thomas from live operation, on a real dispatch, not the arm.

**`herdr-watchdog.sh` classified a dispatched pane by title alone**, and the Claude runtime
overwrites its own pane's terminal title after launch — measured live, right now, on a real
Builder: `herdr agent start "builder-tra-180"` set the pane title correctly, then the Claude
runtime rewrote it to a bare `builder`, no colon, no ticket id, discarding the rename
entirely. `is_dispatched()` never matched it, so the pane never entered `dispatched` — the
watchdog ran, heartbeat and all, and could never fire `BLOCKED`, `STUCK` or `WATCHER_LOST` for
that pane. A guard that heartbeats normally while unable to fail. The same live check found a
Shaper in the same state (title `shaper`, not `spec:<id>`) in a second project's workspace.

- `is_dispatched()` now checks the herdr AGENT NAME first — set once at `herdr agent start
  "<role>-<id>"` and never touched again by anything the harness controls — and falls back to
  the title-prefix check only when no name is present. Re-verified against the exact live
  pane that exposed this: correctly classified as dispatched now, on both real cases measured.

**`docs-staleness-audit.sh`'s `orchestrator.md` budget had become equal to the shipped file**,
so no compliant project — not even one that only fills in the required workspace-label — could
pass it. The 800-word budget was calibrated in 2026-08-13 against a 653-word shipped file, to
leave real headroom; the Workspace identity section added in the 2.2.x line grew the shipped
file to 800 without anyone revisiting the budget that was calibrated against its old size.
Measured across every release directory: 653 words at 1.6.2, 684 at 2.0.1, 800 at 2.2.4 and
every release since.

- Raised to 950, restoring roughly the same margin the original calibration intended, over
  the current 800-word baseline instead of the retired 653-word one. The project that measured
  this had already raised its own local copy to the identical 950 as a stopgap, independently
  — the package number and the field number now agree.

## Upgrade from 2.2.13

Copy `herdr-watchdog.sh` and `docs-staleness-audit.sh`.

# Astraler Harness 2.2.13

Fix: `codex-arm/SKILL.md`'s forbidden-character list was incomplete, and missed the failure
mode it exists to prevent. Found by etsy-fulfillment-thanh's Thomas mid-arm-run, one class
below AST-081/082 in the same integration.

Focus text is passed unquoted, word by word, so the doc listed apostrophes, semicolons and a
literal `--flag` as forbidden — but not parentheses, brackets, or the rest of zsh's glob
syntax. Reproduced directly: a focus word `option (a)` never reaches `node` at all — zsh's own
glob expansion kills the command at parse time, before the process starts, so no output file
is ever created, not even the redirect target. Naturally-written focus text reaches for
`(a)`, `(inert)` and similar constantly, so this was never a rare edge case, and the failure
mode is exactly the one this skill exists to prevent: the arm silently not running while the
dispatcher believes it did. The doc's own required check (`grep -c '^Verdict:'` on the output)
only covers a file that EXISTS with the wrong content — a file that never gets created at all
passes that check by having nothing to grep, and the gap was closed only because the ticket's
own gate required checking for the file's existence first.

- The gotcha is now stated as a principle (avoid every shell/glob-special character) instead
  of an enumerable list that will keep missing the next one, with the measured reproduction
  kept as evidence.
- Added an explicit line: a missing output file is NOT RUN, the same class as a file with
  zero `Verdict:` lines — check existence before content, not only content once it exists.

## Upgrade from 2.2.12

Copy `codex-arm/SKILL.md` (both `.claude` and `.agents` copies).

# Astraler Harness 2.2.12

Fix: `ticket-git-facts.sh` was case-sensitive where the rest of it already wasn't, and one
`dispatch-ticket` example invited a Shaper pane the watchdog never sees. Both found by
etsy-fulfillment-thanh's Thomas during a real integration run, not by the arm.

**`ticket-git-facts.sh`'s commit-subject oracle only matched exact case**, while the
branch-slug match a few lines below it already lowercases before comparing. A commit subject
written as `fix(tra-42): ...` was invisible to the case-sensitive search — not undercounted,
literally zero matches — while the case-insensitive branch search saw it fine. Worse: the
ticket-discovery pass (when no ticket ids are given explicitly) used the same case-sensitive
pattern, so a ticket referenced only in lowercase commits never entered the list at all.
Reproduced directly against a real slice: three tickets, all with commits, all reporting
`subject_commits=0` case-sensitive against 4-5 case-insensitive — every one of them then
reads as PHANTOM-DONE downstream in `linear-reconcile`, exactly the failure mode that skill's
own docs warn against.

- All three matches (`grep`, discovery `grep`, subject `grep`) are now case-insensitive,
  matching the branch-slug search's existing behavior. Discovered ticket ids are normalized to
  uppercase before dedup, so `TRA-42` and `tra-42` in different commits collapse to one row
  instead of two.

**`dispatch-ticket`'s two copy-pasteable rename commands hardcode `builder:`/`ticket:`**, and
the note that a Shaper's pane and tab are both `spec:<id>` instead sat one paragraph below them
in prose, easy to miss when copying the literal command. Reproduced: a Shaper pane renamed
`shaper:<id>` by reflex was invisible to the watchdog's `DISPATCH_PREFIXES` end to end, and
stayed unmonitored until the mismatch was caught by hand.

- Both command blocks now carry an explicit note above them that they show a Builder dispatch
  and must be substituted per role, stated as a measured failure rather than a hypothetical.

**`herdr-watchdog.sh`'s launch note now warns against wrapping the launch command.** Isolating
into its own process group protects it from a signal sent to the CALLER's group; it does
nothing against a signal sent to the watchdog's own PID directly, which is exactly what a
wrapper with its own timeout does once that timeout fires. Reproduced: a watchdog started
inside a tool call that itself later timed out exited within the same second, cleanly, via its
own exit trap — with nothing in the log to say why, since a clean exit and a killed one look
identical from the log alone.

## Upgrade from 2.2.11

Copy `ticket-git-facts.sh`, `dispatch-ticket/SKILL.md` (both copies) and `herdr-watchdog.sh`.

# Astraler Harness 2.2.11

Fix: `check-requirements.sh`'s payload-committed check was a false green.

Both adapted projects' own Thomas hit this independently while finishing tonight's watchdog
upgrade: the check verified a fixed four-path sample was present in `git ls-files` and stopped
there. That proves a path is TRACKED, not that its content matches HEAD — a file this repo has
committed before, since edited on disk (exactly the state both projects were in, mid-upgrade),
still passes `ls-files` while a Builder's fresh worktree checkout still gets the OLD content at
HEAD. And the sample was four hardcoded paths, so a brand-new payload file the check had never
heard of (this session added `reconcile-tracker`, for one) was invisible to it entirely.
Reproduced directly against one project's own working tree: reported clean with three new files
and ten edited-but-uncommitted files sitting right there (AST-036 restated, the false-green
half of it).

- The check now walks every file actually on disk under the harness-owned top-level directories
  (`.agents`, `.claude`, `.codex`) plus the named harness scripts outside them, and checks each
  one against `git diff --quiet HEAD`, not just `ls-files`. Untracked and uncommitted-but-tracked
  are now reported and counted separately.
- Files a project's own `.gitignore` deliberately excludes (`.claude/settings.local.json`, a
  machine-local Codex config) are skipped — they were never meant to be committed, so flagging
  them is a MISS nothing can resolve.

## Upgrade from 2.2.10

Copy `check-requirements.sh`.

# Astraler Harness 2.2.10

Fix: the reaper added in 2.2.9 exits the watchdog silently.

Both etsy-fulfillment-thanh's and workspace-app-inception's own Thomas, re-verifying 2.2.9 by
hand, ran the holder-alone-death scenario and found the log carried no trace of why the
watchdog had vanished. `holder_gone_die()` (called from `sleep_or_die`, between main-loop
iterations) logs before it exits; the reaper (added in 2.2.9 specifically to catch a holder
death that happens WHILE the main loop is stuck in a slow or hung `herdr` call) signals via
`kill -TERM "$$"`, which the existing `trap 'exit 0' INT TERM` catches silently. Measured on one
project's machine: the reaper wins that race essentially every time, so the operator was left
with a watchdog that stopped and nothing in the log to say why.

- The reaper now logs the same explanation before it signals. Whichever of the two watchers
  wins the race, the log carries the reason.

**A transition hazard worth naming, found by the same re-verification pass**: `LOCK_FILE` uses
the same path before and after 2.2.5, but the type changed — a `mkdir`-based lock before it, a
`flock`-held plain file from 2.2.5 on. Any *other* copy of this script on the same machine still
below 2.2.5 (a global fallback path, an unrelated project's stale copy) that starts against the
same workspace-label will see a "directory" it cannot create, conclude the lock is broken, and
`rm -rf` it — deleting a live 2.2.9 instance's lock file out from under it. Not a defect in
2.2.9; a hazard in any machine mid-upgrade with more than one copy of this script live. Upgrade
every copy of `herdr-watchdog.sh` together, including any fallback path outside a project's own
repo, not just the primary one.

## Upgrade from 2.2.9

Copy `herdr-watchdog.sh`.

# Astraler Harness 2.2.9

Fix: the 2.2.7 flock-plus-holder rewrite only watched in one direction. A fresh arm pass fired
against the redesign itself (not the mkdir lock it replaced, which the two earlier passes had
already spent) found the holder monitors the watchdog, but nothing monitored the holder — if
the holder alone dies (OOM, a `kill -9` that targets it directly rather than the watchdog), the
kernel releases the `flock` while the watchdog keeps running unaware. A second `start` then
acquires the freed lock, and `stop` only ever reaches that second instance — reopening the
exact orphan scenario 2.2.7 exists to close, from the other side.

- The watchdog now also watches its holder, every second, and exits the moment it is gone
  instead of continuing to run unlocked. Verified: killing the holder alone makes the watchdog
  self-exit within about a second, rather than persisting untracked.
- The holder's own liveness check on the watchdog was `os.kill(pid, 0)`, which reports a zombie
  (dead but unreaped) process as alive, and can be fooled by PID reuse. Replaced with
  `os.getppid()` polling — reparenting to the OS's subreaper happens the instant a parent
  process exits, not when it is reaped, so this is immune to both.
- `LOCK_FILE` and the status file were opened with a plain `open(path, "w")`, which follows a
  symlink — a predictable `/tmp` path plus that gap let a local attacker pre-plant a symlink and
  have the watchdog's own write silently truncate an arbitrary file it can write. Both opens now
  use `O_NOFOLLOW`.
- Re-verified the full battery against the redesign: normal start/stop/heartbeat, second-start
  refusal, `tail -f` identity bypass still rejected, crash self-heal, and the orphan scenario
  itself (two labels, `stop` one, confirm the other survives named and reachable) — all clean,
  no leaked processes.

**A pass-2 arm fired against that fix, per the same mandatory-second-pass rule, found four more
findings in it** — all fixed and re-verified before this version shipped:

- The holder recorded `getppid()` only after being forked; a crash in that gap reparents it
  first, so it would arm against the wrong process and hold the `flock` **forever** — a
  permanent orphan lock, worse than what this whole rewrite exists to close. Fixed by handing
  the holder the PID it is meant to watch and requiring its first `getppid()` to match before
  it arms at all. Reproduced with an injected delay and a kill timed into the window: the
  holder now refuses to arm, and nothing is left running.
- The reverse check, `kill -0 "$HOLDER_PID"`, had the same zombie problem the `getppid()`
  redesign exists to avoid, aimed the other way. Reads process state now, not mere existence.
- The reverse watch only ran between iterations of the main loop, so a hung `herdr` call (none
  of them carry a timeout) could widen holder-death detection without bound. A separate reaper
  process now watches the holder independently and signals the watchdog the moment it is gone.
- The status file's predictable path was only symlink-protected; a plain forged regular file at
  that path, or a failed `rm -f` against a file another user already owns in a sticky `/tmp`,
  both still worked — the prior release wrongly called this cosmetic. The status file now lives
  in a directory `mktemp -d` creates fresh, unique and owner-only per attempt, so there is
  nothing to pre-plant into.

## Upgrade from 2.2.7

Copy `herdr-watchdog.sh`.

# Astraler Harness 2.2.7

Reversed 2.2.4's lock simplification, on a corrected cost estimate.

2.2.4 traded the race-proof lock (2.2.3) for a plain `mkdir` lock, reasoning that its worst
case — two watchdogs alerting twice — was too cheap a risk to justify the extra code. A second
adapted project's own Thomas, reviewing the same code independently, measured the actual worst
case: `stop` kills whichever of two live instances currently holds the lock and deletes it,
leaving the other alive, unnamed, with nothing left able to `stop` it. An orphan, not a
duplicate alert — the cost estimate the simplification was traded against was wrong.

- `herdr-watchdog.sh`'s single-instance lock is a kernel-managed `flock` again, held by a
  dedicated holder process (the fd-inheritance-safe design from AST-076's fourth revision, not
  the reclaim-mutex that could deadlock forever if killed mid-critical-section). Re-verified:
  15-way concurrent starts still land exactly one survivor; a `kill -9` on the holder alone
  self-heals within about a second, no manual intervention; `stop` still only ever signals a
  process it has independently verified is this script (unchanged from 2.2.5/2.2.6).
- `thomas.md`'s Watchdog section updated: the PID path is the lock file itself again, not a
  path inside a lock directory; the heartbeat lives in a sibling `.state/` directory.

## Upgrade from 2.2.6

Copy `herdr-watchdog.sh` and the Watchdog section of `thomas.md`.

# Astraler Harness 2.2.6

Fix: 2.2.5's own base-branch fix was incomplete, caught by a second arm pass fired against it.

`refs/heads/$BASE` was verified to exist, and then every `git log`, plus the unmerged-commit
count, kept reading the bare `$BASE` regardless — so a repo carrying both a branch and a tag
named `main` still passed the (correct) existence check and then still read the tag's history.
Reproduced directly: a branch commit and a tag commit on the same name, script reported the
tag's. The comment written alongside the first fix named this exact hazard without applying it
to the reads. Bound one `BASE_REF="refs/heads/$BASE"` right after verification; every read now
goes through it.

A related arm claim — that `bash -x scripts/herdr-watchdog.sh` breaks the identity check from
2.2.5 and lets `stop` silently fail — was reproduced against and refuted: the internal setsid
re-exec normalizes argv before the PID is ever recorded, so `-x` never survives to the check.

## Upgrade from 2.2.5

Copy `ticket-git-facts.sh`.

# Astraler Harness 2.2.5

Fix: `stop`'s identity check could be fooled into signaling an unrelated process. Found and
reproduced by a second adapted project's own Thomas, running the cross-vendor arm against the
2.1.1–2.2.4 fold-in before adopting it.

- **`is_watchdog_process()` matched by substring on the whole command line** — anything with
  `herdr-watchdog.sh` anywhere in its argv passed, including `tail -f herdr-watchdog.sh`, an
  editor with the file open, or a grep. Reproduced directly: start a `tail -f` on the script,
  overwrite the lock's PID file with its PID, run `stop` — it received `kill -TERM` on its
  whole process group. Chained to PID reuse after a crash that bypasses the cleanup trap (a
  `kill -9`, a reboot), this reopens exactly the failure class AST-072 was built to close.
  Fixed by matching the shape of the real invocation — `argv[0]` a bash interpreter, `argv[1]`
  a path ending in the exact filename — instead of a substring anywhere in the line.
- `ticket-git-facts.sh`'s base-branch check resolved against tags as readily as branches; a
  tag sharing the default branch's name passed while the actual branch did not exist. Scoped
  to `refs/heads/$BASE` specifically.
- A related comment claiming `setsid()`'s `EPERM` "only" means the process is already isolated
  was corrected — it does not rule out sharing a group with other pipeline stages. No runtime
  check shipped for that narrower gap: one was built and measured to report three different
  process-group member counts for the same isolated process across three counting strategies,
  because counting a group forks its own transient members into it. Documented as a known
  assumption (the watchdog is always launched as a plain background job, never a pipeline
  stage) instead of a broken guard.

Recorded as **AST-077**.

## Upgrade from 2.2.4

Copy `herdr-watchdog.sh` and `ticket-git-facts.sh`.

# Astraler Harness 2.2.4

Simplified: the watchdog's single-instance lock, deliberately, after three rounds closed it
almost perfectly and a fourth made it airtight at a cost not worth paying.

Rounds 2–4 (2.2.1–2.2.3) chased the lock's race window down to a kernel-managed `flock` —
correct, verified, and still wrong in practice, because bash spawns children (`sleep`,
`herdr`, the analyze() call) that inherit open file descriptors by default; a `sleep`
mid-interval inherited the lock and outlived a `kill -9` on the parent. A dedicated
lock-holder process fixed that too, and worked.

It shipped anyway as a revert, on a question worth asking earlier: what does this lock
actually protect against? Not a wrong process getting killed — `stop`'s own identity
verification (AST-072) already owns that, independent of the lock. Only duplicate alerts if
two starts land at the exact same instant, a nuisance. The original ~20-line `mkdir`-based
lock — reclaim a PID-less directory on first sight, accept the rare race — costs a quarter of
what the airtight version did, for a risk whose worst case was never more than double alerts.

- `herdr-watchdog.sh` is back to a plain `mkdir` lock. No reclaim-mutex, no `flock`, no
  dedicated holder process. `stop` still verifies the recorded PID names this script before
  ever signaling it, unchanged from AST-072.
- The full four-round story — including the two real bugs found in the intermediate fixes,
  and the fd-inheritance defect specific to the abandoned `flock` design — stays in AST-076
  as evidence, since the failure classes are real even though the final answer was simpler
  than all of them.

## Upgrade from 2.2.3

Copy `herdr-watchdog.sh`.

# Astraler Harness 2.2.3

Fix: 2.2.2's `mv`-based reclaim still let two contenders independently decide a lock was
stale, and act on that decision after it was already out of date.

- Measured directly: a pre-planted, permanently PID-less lock plus 15 concurrent `start`
  calls produced 2–3 survivors across five reps, where exactly 1 was correct. The `mv` made
  eviction atomic, but the DECISION to evict was still made independently by every contender
  up to a second before any of them acted on it, so a slow contender could evict a lock a
  faster one had already legitimately reclaimed and started.
- Fixed with a reclaim-mutex (one more `mkdir`, held only across the handful of syscalls a
  reclaim takes, never across a sleep) so exactly one process is ever the arbiter deciding
  staleness — every other contender either finds a live lock the arbiter just created, or
  waits for the arbiter to finish before looking itself.
- Re-measured with a wait margin wider than the code's own worst-case retry budget (a first
  re-measurement with too short a wait read as clean when it was not — processes still
  mid-retry were miscounted as resolved survivors): six reps of the same 15-way attack, one
  surviving process every time.

## Upgrade from 2.2.2

Copy `herdr-watchdog.sh`.

# Astraler Harness 2.2.2

Fix: 2.2.1's own race fix still narrowed the window rather than closing it, plus a PGID
parsing bug in the same diff — both found by a second arm pass fired against 2.2.1 itself.

- The single-instance lock still had a one-line gap between `mkdir` succeeding and the PID
  being written, and a PID-less lock was still reclaimed on first sight. Now retried for up
  to a second before a PID-less lock is treated as a genuine crash — long enough that a real
  instance (which writes its PID in microseconds) is never mistaken for a dead one.
  Re-measured: 20 concurrent `start` calls, exactly one survivor.
- `stop`'s combined `ps -o pgid=,args=` parsing used `${line%% *}`, which returns empty when
  BSD/macOS right-pads the pgid column with leading spaces — silently downgrading a group
  kill to a single-PID kill. Replaced with `read -r`, which discards leading and internal
  whitespace itself.

## Upgrade from 2.2.1

Copy `herdr-watchdog.sh`.

# Astraler Harness 2.2.1

Fix: a real double-watchdog race, plus five documentation/UX defects, found by an adapted
project's own Thomas dispatched to run the cross-vendor arm against 2.2.0 before adopting it.

- **A real race, not a review nitpick (AST-076).** AST-072's single-instance lock (`mkdir`
  as the atomic primitive) had a window between the lock existing and the owning PID being
  recorded — two re-exec hops wide, since `caffeinate` forked a new, different-PID child to
  run the script. A `start` landing in that window read the lock as stale and reclaimed it,
  running a second watchdog alongside the first. Measured before the fix: ten concurrent
  `start` calls could leave more than one alive. Fixed by moving the isolation hop before the
  lock is acquired and launching `caffeinate` as a background helper (`-w $$`) instead of
  exec'ing into it — no hop left where the final PID is still unknown. Re-measured: ten
  concurrent `start` calls, exactly one survivor, nine correctly refused.
- `thomas.md`'s Watchdog section named the wrong PID path (missed the `.lock/` AST-072
  introduced) and never mentioned the heartbeat file at all — the one role that owns this
  script had no documented way to check it.
- `ticket-git-facts.sh` defaulted `BASE_BRANCH` to `main` unconditionally; a repo on `master`
  would fail its first real run. Now auto-detects `origin/HEAD`, falling back to `main` only
  when that is unset. Ticket-id validation also now runs before the base-branch check, so a
  caller with both wrong sees the more specific error first.
- `.claude/skills/review-with-rin/SKILL.md` had drifted from its `.agents/` twin: it still
  described argv as coming from a "launcher matrix in `dispatch-ticket`" — the matrix moved
  to the runtime-specific companion skills a release ago. Pre-existing, unrelated to this
  cycle's changes, caught in the same pass. Also fixed: the tab-create line labeled Rin's tab
  `rin:<ticket-id>`, inconsistent with the pane rename two lines below and wrong for a spec
  gate, which has no ticket id — both now read `rin:<artifact-key>`, the identifier the skill
  already resolves first and uses everywhere else.
- `herdr-watchdog.sh`'s `stop` path made two separate `ps` calls where the second existed
  only to read a field the first call could have returned too — combined into one.

## Upgrade from 2.2.0

Copy `herdr-watchdog.sh`, `ticket-git-facts.sh`, `thomas.md`'s Watchdog section, and both
`review-with-rin/SKILL.md` copies.

# Astraler Harness 2.2.0

Feature: reconcile the tracker against git, and a watchdog you can check.

Folded in from a handoff written by an adapted project's own Thomas session, which built,
committed and **exercised** both changes in live use before reporting them upstream —
generalized here for a tracker-agnostic package, on this package's own evidence where the
handoff's numbers were project-specific.

## Tracker ↔ git reconciliation

**A wrong ticket state is perfectly consistent with itself.** In-progress with an assignee is
exactly what a real in-flight ticket looks like, so a check that reads only the tracker can
detect nothing — the same law that already requires an independent key set for a parity or
coverage denominator. Git is that independent oracle for ticket state.

- **`reconcile-tracker`** (new skill, both `.agents/skills/` and `.claude/skills/` copies) —
  owns the join between git facts and tracker state, the three drift classes (lagging,
  phantom-done, stale claim), and why the check stays read-only.
- **`scripts/ticket-git-facts.sh`** (new) — git's half. No network, no tracker call, decides
  nothing. Matches a ticket id in the commit SUBJECT only, never the body; `TICKET_PREFIX` has
  no default and is a required STOP, since a bare id pattern also matches ADR ids and other
  kebab-tagged history.
- **`thomas.md`** — wired at merge and at session start, alongside the frontier write-back it
  verifies. Also gains a direct caution that frontier promotion computed from blocking edges
  alone is over-inclusive (epics, an unstarted phase's children, deferred tickets all pass it);
  promotion stays a judgement, not a mechanical pass.

**Read-only is a ruling, not timidity.** The join key — a ticket id in a commit subject — is
not exact: a partial fix, a revert, or a forward-citation all produce a hit. Auto-closing on
that signal would eventually mark unfinished work done, and a tracker that is wrong and *tidy*
is worse than one that is wrong and messy — it is believed by the one reader who cannot re-run
the query. `reconcile-tracker` reports; Thomas applies each fix by hand. Recorded as
**AST-074**, alongside the frontier-promotion finding.

## Watchdog heartbeat

**AST-072's watchdog was itself the thing that failed silently on a live project's machine:**
an instance survived with its `caffeinate` wrapper gone and its own PID file deleted, alerted
nothing across a real STUCK window for two hours, and every liveness signal tried against it —
the process table, the PID file, CPU time — read healthy the whole time, because each one can
be true of a process that is running but not doing its job.

- `herdr-watchdog.sh` now writes a timestamp to its own `.alive` file every few polls, in
  place rather than appended, so it never buries the alert log beside it — a timestamp that
  only advances when the loop *completes* is the one signal the other three cannot fake.
  Removed on a clean stop, so its absence and its staleness stay distinguishable.
- Same handoff, independent confirmation of AST-072's core finding: `pkill -f` left a wedged
  watchdog alive, because macOS re-execs the script under `caffeinate` and the visible PID is
  not the one that needs signaling — exactly the class AST-072 already fixed by isolating into
  a dedicated process group before any PID is written down.

Recorded as **AST-075**.

## Upgrade from 2.1.1

Copy `scripts/ticket-git-facts.sh`, both `reconcile-tracker/SKILL.md` copies, and
`harness/scripts/herdr-watchdog.sh`. Merge the two new paragraphs into your project's
`thomas.md` (the frontier caution and the merge/session-start wiring) — this is scaffold-
adjacent content inside a payload file, so diff rather than overwrite if you have local
changes there. `docs-staleness-audit.sh`'s Thomas budget moved 1700 → 1850 to carry this; the
reasoning is recorded in the script itself.

# Astraler Harness 2.1.1

Fix: the watcher is called by project-local path again, reversing 2.0.1.

2.0.1 moved the mandatory watcher call to `~/.claude/scripts/herdr-watch-terminal.sh`,
reasoned as one shared copy instead of one per project. In practice every release still
stages `scripts/herdr-watch-terminal.sh` into each project regardless, so the global copy —
the one actually invoked — was the one no release ever touched. On this machine it had
already drifted from the shipped script, and an unrelated file at the same path prefix
(`~/.claude/scripts/herdr-watchdog.sh`) turned out to be a three-drafts-old prototype nothing
referenced, stale for over a week without anyone noticing (**AST-073**).

- `dispatch-ticket` and the `thomas-claude` / `thomas-codex` / `thomas-opencode`
  supplements now call `<repo-root>/scripts/herdr-watch-terminal.sh` — absolute, not
  relative, per the cwd lesson in AST-028.
- `check-requirements.sh` check 9 now verifies the project-local (or package-local) path
  instead of the home-directory one.

## Upgrade from 2.1.0

Copy the three `thomas-*.md` supplements and `dispatch-ticket/SKILL.md` (both `.agents/` and
`.claude/` copies). If a global `~/.claude/scripts/herdr-watch-terminal.sh` or
`~/.claude/scripts/herdr-watchdog.sh` exists on your machine from an earlier draft, it is no
longer referenced by anything shipped — safe to leave in place or delete.

# Astraler Harness 2.1.0

Feature: one herdr workspace per project, and a self-monitoring watchdog for Thomas.

`orchestrator.md` gains a `workspace-label` field and a fixed tab/pane-rename convention
(`ticket:`, `spec:`, `qa:`, `rin:`), so Thomas resolves the same herdr workspace every session
instead of matching loosely on project/epic. `dispatch-ticket` now STOPs on a placeholder or
duplicate label instead of guessing, re-verifies uniqueness after create, and records
`workspace_managed_by_root` explicitly rather than assuming cleanup can infer it.

A new `harness/scripts/herdr-watchdog.sh` polls `herdr agent list` for the project's
workspace and wakes Thomas — via the pane or, failing that, a desktop notification — on a
blocked, stuck, watcher-lost or crashed dispatch during autonomous work.

A cross-vendor arm pass fired against the first cut of this feature returned
`needs-attention` before it shipped, with three HIGH findings — all of the same shape,
captured as **AST-072**: a coordination primitive was trusted the moment it started, and
never checked for what it could do to the session running it, only whether it worked.
Fixed before release:

- **Watchdog shutdown could kill an unrelated process group.** `stop` now verifies the
  recorded PID's command line still names the watchdog before signaling it, and `start`
  isolates into its own session (via `os.setsid()`, no `setsid` binary required) so its
  process group is never shared with the shell that launched it. A live test confirmed the
  before-state: an unisolated background watchdog, killed by group, took the launching shell
  down with it.
- **Workspace resolution had no lock and no duplicate check.** Two concurrent Thomas sessions
  could each create a workspace for the same label. Creation now re-lists and confirms
  exactly one match; two or more matches is a STOP, not a silent pick of the first.
- **`workspace_managed_by_root` was read by cleanup but never written by resolution.** The
  create path now records it immediately; the reuse path reads the existing record rather
  than assuming a value.
- The watchdog also gained a single-instance lock per workspace-label (a second `start`
  refuses rather than racing the first), and stopped hard-coding Thomas's crash-detection to
  the `claude` process name — it now reads the active runtime from `orchestrator.md`, so a
  Codex- or opencode-dispatched Thomas is not falsely reported crashed.

## Upgrade from 2.0.2

Copy `orchestrator.md`'s new `## Workspace identity` section into your project's copy (it is
scaffold — an install never overwrites your row values, but a new section needs a manual
merge), fill in `workspace-label`, and copy `dispatch-ticket/SKILL.md` (both `.agents/` and
`.claude/` copies) and the new `harness/scripts/herdr-watchdog.sh`.

# Astraler Harness 2.0.2

Patch: 5 skills missing from `.claude/skills/`.

Claude Code only scans `.claude/skills/` for skill discovery. Five skills existed in
`.agents/skills/` (for Codex/OpenCode) but had no copy in `.claude/skills/`, making them
invisible to Claude Code agents — including Thomas, who needs `dispatch-ticket` and its
runtime companions to dispatch correctly.

Added to `.claude/skills/`:
- `codex-claude-arm`
- `dispatch-ticket`
- `dispatch-ticket-claude`
- `dispatch-ticket-codex`
- `dispatch-ticket-opencode`

## Upgrade from 2.0.1

Copy the five new `.claude/skills/` directories from the release. No other changes.

# Astraler Harness 2.0.1

Patch: dispatch reliability and watcher path.

- **Thomas dispatch routing requires `Skill()` invocation.** All three thomas supplements
  (`thomas-claude.md`, `thomas-codex.md`, `thomas-opencode.md`) now instruct Thomas to
  invoke `Skill(skill: "dispatch-ticket")` + `Skill(skill: "dispatch-ticket-<runtime>")`
  before every dispatch. Previously the contract named the skills in prose, which let Thomas
  skip loading them and dispatch from reasoning alone — producing incorrect mechanisms.
- **Watcher path changed to global.** `dispatch-ticket` now references
  `~/.claude/scripts/herdr-watch-terminal.sh` instead of repo-local
  `scripts/herdr-watch-terminal.sh`. The script is shared across projects.
- **orchestrator.md documents opencode provider/model format.** The Model column explanation
  now notes that opencode requires `provider/model` format and that a bare model name
  produces `ProviderModelNotFoundError`.

## Upgrade from 2.0.0

Copy the three thomas supplements and `dispatch-ticket/SKILL.md` from the release. No
structural changes — the adaptation agent can diff and apply.

# Astraler Harness 2.0.0

Cross-runtime compatibility. The harness now dispatches builders on Claude Code, Codex and
OpenCode, where previously only Claude Code was wired end to end. Three structural changes
make that work, and all three are breaking for projects that adapted 1.6.x contracts.

## Breaking — role contracts split per runtime

Each role contract that carried runtime-specific logic (builder, thomas, rin) is now a base
file plus per-runtime supplements:

```
builder.md              shared phases, build, increment review, handing back
builder-claude.md       simplify via Skill(skill: "simplify"), /compact, /clear
builder-codex.md        simplify SKIPPED protocol
builder-opencode.md     simplify SKIPPED protocol
```

Same pattern for `thomas-{claude,codex,opencode}.md` and `rin-{claude,codex,opencode}.md`.
`shaper.md` and `qa.md` are runtime-neutral and have no supplements.

**Adapters load base + supplement.** A Claude builder reads `builder.md` then
`builder-claude.md`. A Codex builder reads `builder.md` then `builder-codex.md`.

**Thomas and Rin read ALL supplements**, because they dispatch and verify builders on every
runtime. When verifying a simplify artifact, they apply the rules matching the **builder's**
runtime from `orchestrator.md`, not their own.

## Breaking — dispatch-ticket split per runtime

`dispatch-ticket` is now a shared protocol (binding, worktree, brief format, review). Three
companion skills carry the launcher mechanics:

| Skill | Launches |
|---|---|
| `dispatch-ticket-claude` | `claude --dangerously-skip-permissions --agent builder` |
| `dispatch-ticket-codex` | `codex --profile builder --dangerously-bypass-approvals-and-sandbox` |
| `dispatch-ticket-opencode` | `opencode --agent builder --auto` |

Each carries its runtime's measured facts (idle detection, transcript access, effort
parameter location) and its launcher template. `dispatch-ticket-claude` separates write
roles (`--dangerously-skip-permissions`) from review roles (without it).

## Added — skills for Codex/OpenCode discovery

Seven skills that lived only in `.claude/skills/` — invisible to Codex and OpenCode — now
have adapted copies in `.agents/skills/`:

`batch-triage` · `bootstrap-glossary` · `codex-arm` · `dispatch-qa-walk` ·
`legacy-testing` · `review-with-rin` · `untangle`

Claude originals are untouched. Claude Code scans `.claude/skills/` only; Codex and OpenCode
scan `.agents/skills/` only. The copies are adapted where needed (e.g., `review-with-rin`
references `.agents/roles/rin.md` instead of `.claude/agents/rin.md`).

## Added — OpenCode adapters

`.opencode/agents/` now ships adapters for builder, thomas, rin, shaper and qa, so
`opencode --agent <role>` resolves.

## Added — simplify skip protocol

When a builder runs on a runtime that has no `simplify` built-in (Codex, OpenCode), it
commits an empty marker:

```
simplify(increment): SKIPPED — runtime <runtime> has no simplify built-in

Pass: SKIPPED (runtime does not provide Skill(skill: "simplify"))
```

Thomas and Rin accept this marker when the builder's runtime in `orchestrator.md` is not
Claude. A Claude builder must still produce `Pass: Skill(skill: "simplify")`.

## Changed — check-reachability.sh

Added `.opencode/agents/` to check 4 scan paths. Runtime supplement files are now included
in reachability validation.

## Upgrading from 1.6.x

**This is a breaking upgrade.** Projects that adapted role contracts must re-adapt: the base
contracts have changed shape (runtime-specific sections moved to supplements), and adapters
now reference supplement files. Re-stage and re-run adaptation.

Projects using `dispatch-ticket` directly must update references to include the
runtime-specific companion skill for their runtime.

Scaffold files (`.agents/orchestrator.md`, `.codex/profiles/*`) are untouched as always.

# Astraler Harness 1.6.3

Three of the staleness audit's five axes removed, on the same test that removed five skills
in 1.6.1: what has it caught, measured rather than imagined.

## Removed

**AGE** — flagged any tracked doc not committed in 21 days. It has caught nothing here, and
"old" is a candidate rather than a defect. Its own header said so: *"an old file is a
candidate, not a verdict."* A check whose output always needs a human to re-judge it is a
prompt, not a gate.

**FOSSILS** — grep for retired names in live docs. The cost is a hand-maintained marker list
that must be appended on every rename, plus an exemption per false positive, and an exemption
outlives the reason for it: one project de-scoped a marker because a doc of that name was
live, deleted that doc a day later, and the exemption survived. In three weeks its one real
catch was a marker of its own that had never matched anything in either repo's history.

**DEAD LINKS** — scanned `docs/INDEX.md`, `docs/SYSTEM.md`, `AGENTS.md`. This package has
**zero** of the three and one measured project has one. It printed `(skip)` three times and
then `(clean)`, and the RESULT line rolled that up to `all clean`. **A green line over
nothing it looked at** — the class this file exists to catch (AST-051), sitting inside the
file, through four repairs on the same day.

## Kept, because both fire

**Word budgets.** The one axis that fired constantly: it caught `orchestrator.md` at 1,477
words against 800 in a project, forced three deliberate budget decisions in a day rather than
silent growth, and stopped `thomas.md` four times. The prior package reached 100k words by
accretion nobody measured; this is what stops that returning.

**Self-reported counts.** Caught the ledger's own header claiming 50 entries over a file
holding 66, and before that a README claiming 35 failure modes over a ledger of 51.

## The trade, stated

`mattpocock-skills` has no equivalent. Its 34 skills measure the METHOD — triage, spec,
tickets, implement, review — not document drift. Nothing replaces the three axes; they were
carrying less than they cost. Said here rather than discovered in six months.

Script: 266 lines to 196.

## Upgrading

Payload only. A project that relied on the fossil list keeps its own copy until it takes this
release; a project that wants that check back has it in git history.

# Astraler Harness 1.6.2

One check, for the question none of the other seven asked.

## Added — check 8: WRITES → REGISTERED

Seven reachability checks and a five-axis staleness audit were all green while three skills
shipped for weeks writing documents nobody was told to read. The blind spot was structural:
**check 3 asks whether a skill is named, check 4 whether a path exists, check 6 whether an
address is callable, check 7 producer-and-verifier for the gate artifacts a human listed.**
A file with a writer and no reader satisfies every one of them.

Check 8 asks the missing one. A skill declaring `## N. Write <path>` must have a row in the
artifact registry, where a human states who reads it. Adding a writing skill without
registering a reader now fails.

**It deliberately does not infer readers.** `batch-triage` asked for *"the code map"* in prose
for weeks, and a filename grep called that artifact an orphan while a shipped skill wanted it
every run — a grep for a name is not a search for a consumer (AST-071). So the registry stays
hand-written and check 8 only enforces that nothing escapes it. The scope line says so.

The registry also learned to hold verifiers **outside this payload**: `CONTEXT.md` is read by
the plugin rather than by us, so its row names `plugin:domain-modeling` and is checked against
the installed copy. Where the plugin is absent the verdict **names what it could not read**
instead of passing quietly.

## Upgrading

Payload only. Projects on 1.6.1 take this to receive the check; nothing else changes.

# Astraler Harness 1.6.1

Five skills removed. Every one of them wrote a document, and nothing in this package or in the
plugin was ever told to read what they wrote.

## Removed

`extract-standards` · `module-boundaries` · `code-scout` (with `scripts/gen-code-map.sh` and
its agent adapter) · `tracker-frontier-audit` · `codex-dispatch-headless`.

Measured per artifact, on both sides — this package's five contracts and the plugin's 34
skills:

| skill | writes | contract reads | plugin reads |
|---|---|---|---|
| `extract-standards` | `docs/agents/standards.md` | 0 | 0 |
| `module-boundaries` | `docs/agents/module-boundaries.md` | 0 | 0 |
| `code-scout` | `CODE-MAP.md` — never named by filename anywhere | 0 | 0 |
| `bootstrap-glossary` | `CONTEXT.md` | 0 | **13** — kept |

`extract-standards` took reading rather than grepping. Its consumer was meant to be the
plugin's Standards axis, and that step is one sentence: *"anything in the repo that documents
how code should be written, such as CODING_STANDARDS.md or CONTRIBUTING.md."* No path, no
directory — against the neighbouring step for spec sources, which is a numbered four-way
lookup naming `docs/agents/issue-tracker.md` outright. **This package wrote a file to an
address its reader has no instruction to visit, under a name that reader never mentions.**

`tracker-frontier-audit` went six merges without one call, its trigger being *"when the board
looks wrong to the owner"* — a feeling, not a step. `codex-dispatch-headless` offered a Builder
with no observable pane and went three weeks across two active projects without a single
request; headless is now unsupported outright, because a topology the owner cannot watch
contradicts what every gate here argues (AST-070).

One correction the arm forced, and it is the same mistake in miniature: the filename
`CODE-MAP.md` appeared nowhere, but `batch-triage` asked for *"the code map"* in words. A grep
for the literal name said orphan; the artifact had a consumer that named it semantically.
`batch-triage` now reads the current tree with `rg` and `git log` instead — which is what it
should have said, since a map is stale exactly where triage needs it, on code that moved.

**Every orphan was ours.** Nothing the plugin ships was orphaned, because its skills read the
files its skills write. We diagnosed a real gap and answered it by writing documents beside
its own, in our convention, without reading where the consumer was told to look.

## Changed

**The plugin's `code-review` is named in full.** Three things answered to the bare name: the
plugin skill, a Claude Code built-in, and `mode=code-review`, a dispatch argument. `builder.md`
already stated the rule and two references out of nineteen followed it. Fourteen now carry
`mattpocock-skills:`; the three that stay bare are the sentence naming the ambiguity and the
two literal mode values.

**The ledger is anchored to merge.** A merge carries a `Ledger:` line naming what went in, with
`none` valid and silence not. Before this the package had no rule anywhere telling anyone to
write to a ledger, and never established that a project keeps its own — which `ADAPT-HARNESS`
now does, including that the harness ledger is payload and a project entry written there is
deleted by the next upgrade in silence (AST-069).

**Brownfield entry is two bootstrap skills, not three**, and coding standards are stated to
belong in a skill the project invokes rather than in a document. The pointer is the mechanism,
not the filename.

## Fixed

**AXIS 5 read every count except the ledger's own.** The header said "50 entries (AST-001 …
AST-050)" while the file held 66 — sixteen entries adrift in the one file every rule cites as
evidence. It now checks the count and the range, **and fails when the header cannot be parsed
at all**: the first version guarded both comparisons on non-empty values, so deleting the
Status line made the axis print clean having read nothing. That is the vacuous pass this axis
exists to catch, rebuilt inside the check written to catch it, and caught by the arm within
the hour.

## Upgrading

Payload only; scaffold is untouched as always. Projects on 1.6.0 must take 1.6.1 to receive
this batch — `install.sh` refuses changed content at an unchanged VERSION, by design, because
a staged release directory is the manifest of what shipped.

Five skills and their artifacts disappear from your tree. **If your project wrote real
standards into `docs/agents/standards.md`, that content is worth keeping** — move it into the
implement skill your project actually invokes, keep its evidence counts, and point at it from
a surface loaded at session start. One measured project had 25 verified rules there; the
document was good and only its address was wrong.

# Astraler Harness 1.6.0

A ruling made in a project on 2026-08-12, marked twice in its own commits as *"this must flow
upstream to harness-matt-pocock rather than living only here"*, and which had not. This release
carries it up, and the arm it describes then found six defects in the carrying.

## Changed — the cross-vendor arm fires per ticket, not once at a phase end

**Three scopes, named by the artifact each one reads**: `arm: spec` before tickets are cut,
`arm: ticket` at every handback before that merge, `arm: slice` once when the slice closes. **No
ticket merges without one.**

The measurement that forced it: batched to slice scope, one review ran to **6,904 added lines
across 31 files** against **1,238 for a single ticket**. Nobody skips a review that size — they
skim it, and skimming is how a hollow test survives. Three survived a single day on that
project, every one of them plainly visible at ticket scope, all three caught by hand at the
merge rather than by any gate (AST-061).

**The second pass is now MANDATORY after a blocking first**, a step rather than a judgement
call. On one ticket the dispatcher talked himself out of it in a paragraph where every reason
was true, and was still wrong: what pass 2 catches is the defect the FIX introduced, which by
definition nobody has looked at. The neighbouring ticket proves the cost — pass 1 found
authorization outside a write transaction, and pass 2 found a real 40P01 deadlock cycle living
inside the code written to repair it (AST-062).

**The Shaper now STOPS at Spec and hands back twice.** Its session used to close *"when
`to-tickets` has produced the tickets"*, everything running unbroken, which left no moment where
the spec existed and the tickets did not — so the plan gate had nowhere to fire and silently did
not, for two consecutive slices, the second a 44k spec with ten tickets. Nobody forgot it. The
sequence gave it no window (AST-063).

**"Milestone gate" and "spec gate" are the reviewer's names and are reserved.** A cross-vendor
pass wearing either one tells a reader of that reviewer's contract that the reviewer fires
Codex, and lets a dispatcher who ran only one of the two report that the spec was gated
(AST-065).

`thomas.md`'s budget rises 1400 → 1600 for the cadence. Only the rule landed in the contract;
the measurements went to `codex-arm`, which loads when the arm runs rather than every session.

## Added — a budget on the one always-on file no release can repair

`orchestrator.md` is read at every session start, and nothing measured it. It is also scaffold:
written once, never overwritten, so a release cannot take back what collects there. Measured
across three trees in one day — **package 653 words, one project 941, another 1,477** — the last
carrying 505 words of argument about which model a row should hold, including a decision, its
reversal the same day, and an instruction not to undo the reversal.

The guard went into `docs-staleness-audit.sh`, which is payload. **A check for scaffold drift has
to live in payload, because payload is the only thing an upgrade can carry into a project that
already has the drift.** Budget 800. Verified in both layouts before shipping (AST-064).

## Fixed — the staleness audit was reading one file

`scoped_md()` globbed from the repo root while the payload sits under `harness/`, so in package
layout AXES 1 through 3 matched **one** tracked file and reported clean over everything they
never opened. This is the defect 1.5.0 fixed for AXIS 4 and left in its siblings. Scope is now
27 files. Run widened, it found four hits immediately.

Three of those four were in `SPEC-1.0.0.md` and were not defects: a shipped version's build spec
names files in the repo it copied FROM, so its retired names are accurate history. `SPEC-*.md`
stays out of scope, recorded as a decision rather than an oversight.

The fourth was the marker `agents/rin\.md`, whose only match in either repo's entire history is
the live `.claude/agents/rin.md` adapter — and `agents/dan\.md`, which has never matched
anything, anywhere. Both are removed rather than narrowed: narrowing keeps a rule that still
cannot point at anything. Verified by planting a real fossil and watching the axis report it.

## What the arm found in this release

Two passes over the diff, and **six findings, every one of them introduced by this release**.

Pass 1: the Claude-root skill still called pass 2 *legal* while its Codex-root mirror called it
mandatory, so the rule depended on which vendor was root. The Shaper's new section called the
spec arm "the plan gate", a name the reviewer already owned. And `review-with-rin` told its
executor to verify the fold *"and merge"*, then said the arm precedes that merge — the exact
ordering defect this release had repaired in `thomas.md` hours earlier, reintroduced in the file
Thomas actually executes.

Pass 2, over the full artifact: **two of the three pass-1 repairs had broken something.** The
merge-after-arm repair gave a gate that handles three different artifacts one ending — but a
spec gate has nothing to merge, and its real exit is releasing the Shaper sitting paused waiting
for it. And the spec-stop repair had left a blocking spec finding with no repair window, so
tickets could still be cut from a spec that never took its mandatory second pass.

That is the whole argument for AST-062 arriving as evidence in the same release that wrote it.

Then `arm: slice` ran for the first time, over the release as one artifact, and found four more
that both ticket-scope passes had missed — because they read the diff as a ticket, and these
were defects in how the scopes fit together. The release **declared** three scopes and had
written every execution path for a ticket: findings routed to "the Builder" where at spec scope
no Builder exists yet, an ending that merged where at slice scope the commits are already
merged, and an unavailable-vendor exception that authorized "merging" in one file and "closing
the phase" in another.

Its pass 2 found the one that matters most. **The Claude-root invocation was never bound to the
reviewed head** — `--base <ref>` names one end of the range and the current directory silently
names the other. That was harmless at phase end, when the commits were already on the base
branch. Moved to per-ticket, run from Thomas's resident checkout while the ticket head sits
unmerged in the Builder's worktree, it compares the base branch to itself and returns clean
having read nothing — at the exact moment a ticket merges on that verdict. The Codex-root
mirror had carried the answer all along. **A cadence change can invalidate an assumption the
mechanics never wrote down** (AST-066).

## Upgrading

Payload only. Your `.agents/orchestrator.md` and `.codex/profiles/*` are untouched, as always —
and the new budget will now tell you if the first of those has been collecting prose. A report
over 800 words is a finding for the owner, not for a release to repair.

# Astraler Harness 1.5.4

Three checks that could not fail, found in one pass by a project's Thomas asking one question
of the 1.5.3 upgrade it had just received: does the instruction match the tree?

## Fixed

**The verification after the release commit reported clean when the commit was impossible.**
`ADAPT-HARNESS.md` §4 said to `git add` the applied release, then read
`git status --short ".astraler/releases/"` as *anything still listed was never applied*. In a
project whose `.gitignore` excludes `.astraler/`, the add is refused and that status prints
**nothing** — which the prompt's own reading turns into *everything applied and committed*,
with not one file staged.

The `git add` was never the defect: it errors and returns 1, loudly. The line after it is what
converted a loud failure into a clean report, because its output is identical when the step
worked and when it could not run. The check is now a count of what is actually staged, which
absence cannot satisfy (AST-058).

`git add -f` was considered and rejected. The ignore rule is the project's — this package ships
no `.astraler` stanza — so forcing past it would override a decision made elsewhere and never
surfaced. A zero is a finding for the receipt: *applied release is on disk only*.

**The repo kept one self-check and lost the other.** `install.sh` staged
`check-requirements.sh` into `.astraler/releases/<version>/` only, while `check-reachability.sh`
travelled inside the payload and landed tracked in the project's `scripts/`. A project that
deletes or ignores its releases directory — a legitimate resting state under AST-054 — silently
lost its own doctor and kept the other one. The installer now copies the one source file to both
destinations, and the vendored copy resolves its version from `.astraler/state/applied-version`
instead of printing `?` in every project (AST-059).

**Check 3 printed green about the skills it had not opened.** In project layout, reachability
examines harness-owned skills only — correctly, since checking the project's produced a wave of
false findings in AST-038 — and then said `every shipped skill is reached`, with the skipped
count on a line above the verdict where the pass buries it. The timing is what makes it bite: a
project skill is skipped on the run right after it is written, which is when its author is
looking for reassurance. Check 3 now names its scope inline, and the skipped set moved into the
verdict beside check 4's exclusion (AST-060).

## The shape, since this is the third release running

All three are one thing: **a green line that speaks for more than the check looked at.** 1.5.2
fixed check 4's referenced-path claim, 1.5.0 fixed a staleness audit reporting `all clean` over a
loop that ran zero times, and these are the next three. Worth stating because the cure is always
the same and always cheap — make the claim name its own scope — while the disease is only ever
found by running the thing somewhere its preconditions are messy.

None of these came from reading this package. All three came from one project agent comparing an
instruction against the tree it had produced.

# Astraler Harness 1.5.3

One finding from a live project, and it is about the one participant the harness had never
modelled: the owner, who cannot re-run a query.

## Fixed

**A frontier that is only computed is invisible to the person who cannot compute it.**
`thomas.md` defined the frontier as a query and never said to write the answer back. An agent
re-runs that query on demand, so it is never wrong for long and never notices anything missing.
The owner opens the board and looks. Measured on a live project: zero issues had ever entered
the unstarted state across the project's whole life, and one ticket sat looking blocked for
hours after both its blockers merged. The owner found it by comparing two boards by eye — no
check this harness runs had ever looked.

The contract now carries it as a **merge step that must be reported**: merge is not complete
until Thomas re-runs the query, moves every ticket that merge unblocked, and names which ones
moved — `none` is a valid report, silence is not. Plus one clause that costs nothing: never read
a readiness label as a blocker (AST-057).

The first draft of this release was weaker, and the owner caught it. It said "move it in the same
breath as closing the ticket" and stopped — a rule with nothing to fail when a busy dispatcher
skips it. Reporting is what makes a skipped step visible, which is the same reasoning that made
the write-set a required field in 1.5.2 rather than advice.

**Naming the upstream cause correctly is what decided where the fix went.**
`mattpocock-skills:to-tickets` draws the blocking edges and writes `Status: ready-for-agent` in
the same breath — a label, applied once at creation, never revisited when a blocker is later
added or cleared. It sets no workflow state at all, so two representations of readiness sit side
by side and neither answers what a dispatcher asks. Verified in the installed plugin, not only
in an old vendored copy: the line is live in 1.2.3.

**That skill is the plugin's, so this package does not patch it.** 1.0.0 exists to stop
vendoring Matt's skills, and a patched copy here would be the second-home failure ADR 0001 was
written about. The contract compensates instead.

## Added

**`tracker-frontier-audit`** — reports the three ways a tracker answers READY with confidence
about things it cannot represent: a frontier computed but never materialised, preconditions
that are no issue at all, and parent blocking a tracker does not inherit. One law, three
instances; each fails because no entity contradicts it, so an absent edge beats a wrong edge.
It reports and proposes exact writes, and never mass-edits — a bulk state change on someone's
board is hard to walk back.

Ported from the project that found it, keeping its name: `frontier` is already this package's
word, and one thing deserves one name across both repos.

**Bound to a moment rather than to someone noticing.** It runs at phase end beside the
cross-vendor arm, because the trigger it shipped with — "when a board looks wrong" — depends on
the very noticing that took a whole project lifetime here. And check 7 now registers
`frontier write-back` as an artifact whose producer is Thomas's contract and whose verifier is
this skill, so neither half can go quiet without a red check.

Worth stating plainly, because it is a fact about this package and not about trackers: **naming a
skill in a contract clears reachability check 3 and makes nothing run.** Check 3 asks whether a
skill can be reached, never whether anything reaches it. The checker's own docstring records the
proof — *a browser walker shipped across releases that never ran once.*

## Scope note

The contract names no workflow state. `to-tickets` targets GitHub as well as Linear, and GitHub
Issues has no such state — naming one would hardcode a tracker into the single file written not
to know which tracker it is on. The mapping belongs in each project's
`docs/agents/issue-tracker.md`.

One choice was never available: reachability check 3 requires every shipped skill to be named by
a contract, so shipping the audit forced the contract edit. The package settled the
skill-versus-contract question before anyone could argue it.

# Astraler Harness 1.5.2

Two defects a live project measured while running 1.5.1, and one honesty fix on a check that
was overclaiming its own scope. Same pattern as the last three releases: found by use, not by
review.

## Fixed

**A marker any tool can write is a check that cannot fail.** 1.5.0 fixed the simplify pass's
address and the fix held — a Builder invoked `Skill(skill: "simplify")` and said so. The next
one called `Skill(mattpocock-skills:simplify)`, which does not exist, because it had just
invoked `mattpocock-skills:implement` from the row above and generalised the namespace one row
down. It then fell back to the `code-simplifier` agent and committed
`simplify(increment):` anyway. Thomas's merge grep, Rin's gate and reachability check 7 all
read as satisfied. The substitution was visible only because a human was watching the pane.

The commit body now carries a `Pass:` line naming what actually ran, registered in check 7 as
its own artifact with its own producer and verifiers — the marker and its provenance are two
things, not one thing with a detail. The Builder contract states the negative in the table cell
(**not** `mattpocock-skills:`) and says plainly that a failed invocation is a finding to report,
not a step to route around (AST-055).

Worth recording what did NOT work: 1.5.1's table already annotated that row `(built-in, via the
Skill tool)`. The signal was there and was read past. More qualifying prose in the place that
was skimmed is not a fix, which is why this release changes what the gate READS rather than
what the contract says.

**The frontier could hand two Builders the same file.** The query asks which tickets have no
open blocker and no assignee; it never asked what each ticket will write. Two correctly
dispatched tickets edited the same three rows of one document — the second because the repo's
docs-sync rule required it, so it was obeying a correct rule. Two conflict blocks, and a naive
merge in the wrong direction would have reverted reviewed work with no signal.

Measured twice in one day, the second time by the operator who had just diagnosed the first. So
the write-set is now a **required field** of a concurrent dispatch rather than a rule in prose,
the way browser consent is required of a QA dispatch, and the dispatch record grew the column it
was missing: what this ticket writes. The brief carries an `Owned elsewhere:` line, which
converts a merge conflict into a handback note for one sentence (AST-056).

**Reachability check 4 spoke for more than it scanned.** It printed *"every referenced path and
skill exists"* and then, three lines later, a separate note that the failure-mode ledger's
`Bound:` provenance is not scanned. A live project measured five citations there to a deleted
file while check 4 reported clean. The claim now names its own scope, and the exclusion reads as
part of the verdict rather than a footnote to it.

## Not taken

**A per-dispatch `model=` override**, to A/B two models on one ticket. The same project that
asked for it measured 40-50% of Builder wall-clock going to rework rounds — a rebase from a
write-set collision, a re-run aimed at the wrong binary, two marker fixes — which dwarfs any
plausible model delta and is fixed by orchestration rather than procurement. AST-041 keeps
`orchestrator.md` the owner's; nothing here needs to change that.

# Astraler Harness 1.5.1

Two defects 1.5.0 introduced, both found by running it against a real project rather than
against this package.

## Fixed

**Staleness AXIS 5 was mute on every run it would ever do.** It closed with
`[[ $FOUND -eq 1 ]] || echo "(clean)"`, reading the whole run's flag rather than its own. Any
earlier axis that fired left it set, so AXIS 5 printed its header and nothing — clean and
found being indistinguishable.

It passed here because AXIS 1–3 happen to be clean in this package. In a real project AXIS 1
lists every doc older than three weeks and is never clean. The only environment it was tested
in was the one where the bug could not appear.

This is AST-052's shape — a check whose own result cannot be read — shipped in the release
that fixed AST-052, in adjacent lines of the same file. Each axis now reports from its own
flag; the shared one is for the exit code. AXIS 1 had the same silence and was fixed with it
(AST-053).

**`ADAPT-HARNESS.md` said to commit the installation and never said what.** The upgrading
agent reached for `git add -A` and swept in two staged releases that had been superseded
before anyone ran them — roughly 1000 files, permanently, in a history that cannot be trimmed
without a rewrite.

Staging is deliberately cheap, so an abandoned candidate is ordinary rather than exceptional.
The prompt now names paths, derives the release to keep from `.astraler/CANDIDATE`, and
prints what is still untracked so an abandoned candidate is visible rather than assumed.
Untracked is its correct resting state: disk, not history (AST-054).

## Scope note

Both were found by running the shipped scripts against a project whose preconditions are
messy, not by re-reading them here. That is now three releases running where the defects came
from use rather than from review. The package-side checks are still worth having — they
caught the 1.5.0 payload defects on the project in one pass — but a check verified only where
its preconditions are tidy has not been verified.

# Astraler Harness 1.5.0

An address is only correct relative to whoever has to use it. This release fixes one that
was not, and adds the check that would have caught it.

## Fixed

**The simplify pass was addressed as `/simplify` — a form no agent can type.** `builder.md`
named Claude Code's built-in correctly and then handed the Builder a slash command. Measured
in a live project: two Builders, two tickets, one day, both hand-rolled a cleanup and neither
left the `simplify(increment):` marker. Nothing errored; both handbacks honestly described a
pass that had happened. The rows in the same table naming `mattpocock-skills:implement` and
`mattpocock-skills:code-review` were invoked correctly in those same sessions — a usable
address gets used.

Measured, not assumed: an agent invoked `Skill(skill: "simplify")` with no human typing
anything, the tool accepted it, and the real instruction body loaded. The alternative fix
under consideration — firing `/simplify` into the pane as a second user turn, costing a
round-trip per increment — was ruled out by that measurement rather than by argument.

**`dispatch-ticket` taught the rule that caused it.** AST-050 grouped `/compact`, `/clear`
and `/simplify` as built-ins whose bare names are their addresses. True for the first two:
they are CLI commands with no Skill-tool path. False for `simplify`, which is a bundled skill
carrying no `disable-model-invocation`. The two kinds are now separate, with the general rule
stated once: slash form for what only a human can type, Skill form for what the model can.

**Thomas's contract never carried the marker check.** The rule lived only in
`dispatch-ticket`, a skill read at dispatch; the check has to happen at handback. Thomas is
resident, so his contract is loaded every session and a skill he invoked fifty turns ago is
not. His merge step now verifies by artifact, with the command, and says plainly that a
handback describing a pass that left no marker is describing a substitute — and will read as
honest, because it is.

**The word-budget audit was measuring nothing.** `docs-staleness-audit.sh` looked for role
contracts at the repo root while this package keeps them under `harness/`. Five failed path
tests, a loop that ran zero times, no output, and `RESULT: all clean` — since 1.0.0, quoted
as evidence more than once in the session that found it. It now detects the payload, reports
how many contracts it measured, and fails when that number is zero (AST-052).

## Added

**Reachability check 6 — ADDRESS -> CALLABLE.** Checks 1–5 ask whether a thing exists and is
reached. None asked whether the address given for it works. Check 6 reads every skill named
in a contract, resolves how it can actually be invoked, and fails both directions: a
model-invocable skill written as `/name`, and a user-invoked-only skill called through the
Skill tool.

Invocability comes from the plugin's own frontmatter — 35 skills read at runtime, not a list
copied into this repo to drift. Built-ins are carried as two explicit sets, because the first
version of this audit tabulated plugin skills only and therefore could not have found
`simplify` at all. A line that names a skill without invoking it clears the check with
`<!-- addr-ok: <reason> -->`, so every exception is one visible decision rather than a
pattern quietly widened.

It also keeps 1.4.1's prefix work honest mechanically: a plugin command written bare, like
`/implement`, fails until it carries `/mattpocock-skills:`.

Mutation-tested in three directions: a model-invocable skill in slash form FAILS, a
user-only skill in Skill form FAILS, and `/compact` stays silent.

**Reachability check 7 — ARTIFACT -> BOTH ENDS.** The gap AST-043 recorded as unfixed. Every
artifact a gate reads must be named by the contract that produces it AND by the one that
checks it, with the registry recording whether each half belongs in an always-on contract or
in a skill read on invocation — a judgement, so it is written down rather than guessed. Its
honest limit: it catches a half going missing, not an artifact nobody registered. Mutation
tests include deleting the marker check from `thomas.md`, which is the real defect this
release fixes; check 7 catches it.

**The doctor now checks that bundled skills are reachable.** The Builder invokes `simplify`
itself, and three switches take that away — the `CLAUDE_CODE_DISABLE_BUNDLED_SKILLS`
environment variable, `disableBundledSkills`, and a `skillOverrides` entry. All three fail
the same silent way. A harness installed across many machines cannot rely on the one it was
written on.

**Staleness axis 5 — self-reported counts vs the thing counted.** README claimed 35 failure
modes while the ledger held 51, said 1.0.0 at 1.4.4, and filed the ledger under a directory
it left in 1.1.0. Three statements of fact, none re-derived by anything. Now the version and
the count are checked against `VERSION` and the ledger itself.

## Scope note

The defect was found by the project running the harness, not by the harness. Check 6 closes
that specific blindness; it does not close the general one. Check 6 closes that specific
blindness; check 7 closes the class the marker fell through.

Two of this release's four defects were found in the tooling written to catch defects: an
audit axis that ran zero iterations and passed, and an audit regex that could not see
built-ins. Both are the shape the ledger already held three times.

Still not verified end to end: a ticket from spec to merge, concurrent Builders racing for a
claim, a QA walk, and a real Codex invocation.

# Astraler Harness 1.4.4

Corrects 1.4.3, which fixed the right symptom from the wrong assumption.

## Fixed

- **`<set-me>` means UNDECIDED, and undecided is a resting state.** 1.4.3 assumed a
  `<set-me>` row meant the owner did not want that runtime, and offered deleting the row as
  the way to say so. The owner's actual position is different and more common: *I use Claude
  or Codex depending on the project and the situation, and I have not decided for this role
  yet.* A table with a runtime left open is normal, not a defect, so the doctor now records
  it and moves on.

  The check that is actually worth having moved to **dispatch**: resolving a role onto a
  runtime whose row still reads `<set-me>` means using a model id nobody chose, so that
  STOPs and asks. Substituting another role's model to keep the dispatch moving is exactly
  the failure this prevents.

  Three states, each meaning one thing: a real model id is usable, `<set-me>` is undecided
  and blocks only at use, an absent row is a deliberate no.

  1.4.3's reasoning still holds — a warning the owner cannot act on is one they learn to
  skip. It was aimed at the wrong state.

# Astraler Harness 1.4.3

## Fixed

- **A role can decline a runtime, and the doctor stops asking.** `qa` shipped with a
  `<set-me>` codex row, so every doctor run warned about it and every upgrade asked the owner
  the same question again — with no way to answer "we are not using Codex for this role".
  Deleting the row now means exactly that: no fallback, no machine profile, and the doctor
  reports it as a decision rather than a gap.

  This is the convention `rin` has carried since 1.0.0 — an absent row is the correct state,
  read deliberately — applied to every role instead of just that one. A warning the owner
  cannot act on is a warning they learn to skip, which costs the ones that matter.

# Astraler Harness 1.4.2

## Fixed

- **Plugin skills are qualified at every point a command is CALLED**, which 1.4.1 covered
  only for the three literal slash commands. The phase tables in the role contracts are the
  other call site: they are where a role reads which command it must drive, so
  `mattpocock-skills:implement` there is what stops a bare `/implement` being constructed
  from a bare table cell.

  Scope is deliberately call sites only. A craft-layer list — "`tdd`, `research`,
  `codebase-design` are available to you" — names skills the model reaches by registration
  and nobody types, so a prefix there buys nothing and costs readability. This package's own
  skills stay bare; they are not plugin skills.

  `check-reachability.sh` now reads either form and compares on the bare name, so a
  qualified table cell does not break phase parsing.

# Astraler Harness 1.4.1

## Fixed

- **Plugin commands are written in their qualified form everywhere (AST-050).** 1.3.0 fixed
  the one name already known to collide and left the rest bare — including the **first line
  of every dispatch brief**: `/implement` for a Builder, `/grill-with-docs` for a Shaper.
  Those resolve today only because nothing else claims those words yet, and a collision is
  invisible until it exists: a later built-in or a second plugin changes what they resolve to
  with no diff here and no error at dispatch. The brief just gets prose instead of a phase.

  Bare forms now appear only for Claude Code's own built-ins — `/compact`, `/clear`,
  `/simplify` — where the bare name is the correct address.

  Owner's suggestion, and it was right: write commands the way Claude Code addresses them.

# Astraler Harness 1.4.0

Findings from the live project, and from the agent that built the package this replaces.
The theme is one sentence, taken from a file 1.x deleted: **a rule that is not present where
it must be remembered does not exist.**

## Fixed

- **Three of four dispatchable roles had no launcher written anywhere (AST-049).** Only the
  builder did. `review-with-rin` said "argv from the dispatch-ticket launcher matrix" and that
  matrix listed the builder alone, so dispatching Rin by the documentation was impossible. The
  matrix is now the single home for all four, and **check 5** requires every role to have both
  a launcher and a dispatcher that names it.

  Checks 1–4 only asked whether things agreed with each other — a question a completely inert
  system also passes. The shaper gap survived two rewrites because nothing tested for it: it
  is the same align-phase hole ADR 0001 was written about.

- **Thomas can dispatch the Shaper.** Previously his contract did not contain the word, so the
  role that runs align → spec → tickets had no way to be started.

- **Two always-on invariants came back (AST-048).** 1.x kept the ledger and dropped every
  `.claude/rules/` file — measured on 1.3.1, that count was zero. *One checkout, one driver*
  and *a role is decided by how it was spawned* survived only in advisory memory. They now sit
  in `dispatch-ticket` and in every Claude adapter. The ledger records evidence; a rule binds
  only from a contract.

- **Four prevention lessons entered role contracts**: test from the other side of a contract,
  fix the class not the instance, folding a finding is propagation, run every machine before
  the reviewer. A one-round gate has no second round in which to catch what these prevent.

- **The checker stops overclaiming.** It now prints its scope and states that the ledger's
  historical `Bound:` provenance is deliberately not scanned.

- **Adaptation treats removing an always-on rule as a policy change**, with a per-rule
  "re-homed to X / dropped because Y" line in the receipt.

  *Correction to an earlier draft of this note:* the package carries none of 0.14.0's four
  rule files, but the first repo to migrate lost **three**, not four —
  `no-secrets-in-exports.md` survived there because it had already become project-owned,
  citing an incident in that repo. Package scope and installed-project scope are different
  measurements and this note previously ran them together.

- **A web-shape assumption came out of the QA role.** It called an unrunnable product a
  finding; for a library, a CLI or a pipeline that is a fact about the product, not a defect.

## Declined

- **Putting the prevention lessons in the ledger**, as recommended. The ledger is advisory
  memory nothing is told to read — that placement is the very failure being reported.
- **Failing check 4 on the ledger's stale `Bound:` pointers.** They are documented provenance
  in append-only entries; enforcing it would keep the checker permanently red or force
  rewriting history.

# Astraler Harness 1.3.1

Two defects, both found by the repo running this, and both invisible to every check here.

## Fixed

- **1.2.0's language survived the release that reversed it (AST-046).** Splitting the walk
  out of the reviewer moved the dispatch mechanics into a new skill *verbatim*: three lines
  went on naming the walker "Rin" and calling the walk "a mode". The dispatcher reads that
  skill to pack the brief, so one line would have set the persona for the wrong agent.
  `check-reachability.sh` cannot see it — every path resolves; the error is semantic.
  **Re-read a moved block in its new context before the move counts as done.**

- **"Local" is a deployment fact, not a data fact (AST-047).** The QA role said "prefer a
  local or seeded environment for anything carrying customer data", assuming local means
  synthetic. The first repo to read it has a local database that is a **production snapshot
  with real buyer PII** — a screenshot of an order list there captures exactly what a
  production one would. The rule now keys on the data's provenance, treats prod-derived data
  as production data wherever it runs, and requires the agent to establish what the data *is*
  rather than infer it from where it runs.

  The general shape: a safety rule keyed to a proxy for the risk will be satisfied by the
  proxy.

# Astraler Harness 1.3.0

A fifth role. 1.2.0 put the product walk inside Rin as a mode; that was wrong by this
package's own rule.

## Added — the QA role

**Roles follow session boundaries.** A walk is a different session: its own worktree with the
product *running*, a different instrument, a different lifecycle. By ADR 0001's own criterion
that is a role, not a mode — and `rin.md` hitting its word budget was the measurement saying
so. Rin reads the diff; QA uses the running system.

Scope is wider than UI: interface, journeys, **API and contract behaviour including error
paths**, and data as experienced across the screens that show it.

**Why it earns a role (AST-045).** A test asserts what somebody thought to assert, which on a
web product is mostly backend logic. What is missing, misordered, unreadable or unreachable
on screen is where a user lives, and is exactly what no assertion covers. A green suite and a
coherent product are different claims.

**Carried from the prior package's retired walker**, whose three right decisions are kept:
scope and browser permission are **dispatch parameters**, so one role covers every screen
present and future; the judging **persona is fixed**, so a caller can narrow scope but not
lower the bar; and the default is **strictly non-mutating**, because a walk drives a real
logged-in session and the click that deletes has no undo. Unauthorized mutations and
unreadable data become **COVERAGE GAPS**, a first-class report section.

**Its safety rules are the load-bearing part.** Browser consent is a required dispatch field
and does not carry between runs. Prefer a local or seeded environment for anything carrying
customer data. Redact before the bytes are written, not after — gitignore prevents a commit,
not a leak. On a data-bearing screen ask a structural question rather than dumping the DOM.

**What was NOT carried:** the walk *method*. The original marked it fixed while containing one
project's browser tooling — a project shape smuggled into a generic payload. The method is the
project's, and adaptation records it.

**What actually killed the original: nothing referenced it.** It shipped across releases and
never ran, because no contract owned it and no dispatcher named it. Thomas's contract now
dispatches it before a PR, a merge or a release, and the reachability check covers it.

# Astraler Harness 1.2.0

Rin gains a third mode. 1.1.1 fixed the smaller half of this and said so; this is the rest.

## Added — `mode=walk`

**Reading a diff cannot find a disagreement between two screens (AST-044).** 1.1.1 gave the
Builder visual verification of its own change, which confirms a ticket renders. It does not
confirm the product still coheres, and the author is the worst-placed party to judge that —
the same reason a reviewer exists for code.

One walk of the prior package's retired walker role found: a 500 from a stale seed *plus the
production implication behind it*, a raw timestamp disagreeing with every other page, two
screens printing 85 and 44 for one concept, tabs summing to 183 against a total of 190. None
is in the diff that introduced it, because none is *in* a diff — each is a disagreement
between the change and somewhere else.

It is a **mode of the existing reviewer, not a fifth role**: same milestone, read-only, one
report, same triage. It fires **before a PR, a merge or a release**. What it needs that the
other modes do not is a running app at the reviewed SHA — never the Builder's checkout — and
a **written plan**: persona and data state, surfaces in scope *including the unchanged ones
showing the same concept*, what correct means, and the journeys.

Two outputs make it compound: a **verified-clean list**, so coverage accumulates rather than
resetting, and an honest statement of what could not be reached — a surface you could not
open is not a clean surface.

The plugin ships nothing for this: no QA, browser or e2e skill exists upstream.

# Astraler Harness 1.1.1

One defect, and it is the one this package was written to prevent — reproduced inside the
package itself.

## Fixed

- **A gate required an artifact no contract produced (AST-043).** `review-with-rin` asked the
  brief to carry "the Builder's browser-verify evidence". `builder.md` did not contain the
  word *browser* once. The gate named an artifact, named the role that owed it, and that
  role's contract never mentioned producing it — exactly the failure ADR 0001 was written
  about. A consuming repo shipped a visually-wrong control to `main` through this gap, caught
  by a person noticing rather than by any gate.

  The Builder's contract now owns visual verification for work that changes a user-visible
  surface, Rin treats unexplained absence as a finding, and adaptation records the repo's
  rendering path so a Builder does not rediscover it per ticket. The *tool* stays the
  project's; the harness requires the evidence, not a way of getting it.

## Known gap, stated rather than fixed

`check-reachability.sh` does not catch this class. It verifies every phase has an owner and
every reference resolves — **not that every artifact a gate demands has a producer.** That
check is harder and is not written. Until it is, read a gate's input list against the
contracts by hand whenever either changes.

# Astraler Harness 1.1.0

Five findings raised by the first repo to run this harness, written up as a report against
the package rather than patched locally. Four are structural, which is why this is a minor
bump: an ID namespace changes, a payload file moves, and two files stop being payload.

## Fixed

- **The ledger's IDs are now `AST-0xx`, not `FW-0xx` (AST-039).** `FW-` was already in use by
  the projects this installs into — one repo carried six IDs meaning different things across
  two ledgers and 235 citations, separated only by a prose routing rule a reader had to know
  existed. Numbers are unchanged, so `AST-032` is the entry that was `FW-032`. Projects keep
  `FW-`; the harness owns `AST-`.
- **The ledger moves to `.agents/memory/recurring-failure-modes.md` (AST-039).** It was the
  only payload file under `docs/`, which made it read as project material. Ownership is now
  learnable: `.agents/`, `.claude/agents/`, `.codex/` are the harness; `docs/` is yours.
- **Codex profiles ship no model id (AST-040).** The old placeholder resolved on no account
  and failed at the first cross-vendor call — end of phase, looking like the provider being
  down. The field is empty with a comment, and the doctor now MISSes on empty. A default that
  cannot be right should not look right.
- **`.agents/orchestrator.md` and the Codex profiles are SCAFFOLD, not payload (AST-041).**
  The file said "This file is the owner's" while every release overwrote it; the only thing
  preventing loss was an instruction to an agent. Written when absent, never overwritten;
  shape changes get reported for the owner to merge.
- **`code-review` and `simplify` are named unambiguously (AST-042).** Two skills answer to
  `code-review`, and the mandated `simplify` pass is the built-in — the plugin ships no such
  skill, so an agent looking for one skipped the pass silently.

## Upgrading from 1.0.x

Re-stage and re-apply. Your `.agents/orchestrator.md` and `.codex/profiles/*` are now
protected. Citations of `FW-0xx` in **harness-owned** files become `AST-0xx`; citations in
your own files are untouched and keep meaning what they meant.

# Astraler Harness 1.0.3

One defect, and it is the kind this package exists to catch: a check that could not fail.

## Fixed

- **The doctor compared Codex profiles against its own template, never against the table
  that owns the answer.** `.agents/orchestrator.md` is the single owner of role →
  runtime/model/effort, but a template shipped with placeholder model IDs agrees perfectly
  with a profile copied from it while BOTH disagree with the owner's table. The doctor
  reported green, and the first cross-vendor call would have failed looking like the
  provider being down rather than a config error. It now reads the role's codex row and
  fails when the profile disagrees. A named target's table wins over the package's copy.

## Still not verified

Three things, unchanged plus one: no ticket has gone spec → dispatch → gate → merge,
concurrent Builders have never raced for a claim, and **no Codex model ID has ever been
confirmed by an actual invoke** — the fallback rows are declared, not measured. The first
cross-vendor arm is that test.

# Astraler Harness 1.0.2

One defect, found by reading a diff rather than by any check.

## Fixed

- **`FW-*` is not a reserved namespace (FW-039).** The first upgrade into a mature repo
  landed beside a project ledger already owning ten of the same IDs — including `FW-032`,
  which this payload cites eleven times with an entirely different meaning. Every check
  passed: the reference existed, the file existed, the number was well-formed. A checker
  verifies that a reference RESOLVES, not that it resolves to what the author meant.
  Citations now resolve by the location of the citing file, the ledger says so, and
  adaptation detects the collision and records the rule in the project's entry doc.
- **`check-reachability.sh` no longer degrades silently.** Its ownership answer comes from
  the staged release; with no release to read it now says so instead of quietly treating
  every project skill as harness-owned, which is the FW-038 defect returning.

# Astraler Harness 1.0.1

The first real installation, into an existing 1,991-commit repo. Eight defects surfaced that
no amount of re-reading had found — five of them in the dispatch path the whole package
exists to provide. Nothing here is a new feature.

## Fixed

- **The payload has to be COMMITTED, not merely present (FW-036).** A git worktree carries
  tracked content only, so an untracked or gitignored payload leaves every Builder with no
  contract — and no signal that one is missing. The target repo's `.gitignore` had `.agents/*`,
  which would have produced contract-less Builders silently. `dispatch-ticket` now states the
  rule with a worktree proof, `check-requirements.sh` fails when the payload is untracked, and
  the adaptation prompt raises the commit with the owner instead of leaving it for later.
- **A multi-line brief pastes without submitting, and the pane calls it `idle` (FW-037).**
  Both submission commands work on one line and silently fail on a block — and every real
  brief is multi-line. `dispatch-ticket` now sends an explicit Enter and requires observing
  `working` before believing a turn began.
- **The flow skills are `disable-model-invocation`, so no agent can invoke them.** The brief's
  first line is now the slash command itself, which is what "an agent playing the human at
  that step" means mechanically. The adaptation prompt no longer orders an agent to run
  `setup-matt-pocock-skills`; it asks the owner and then verifies the artifacts.
- **`check-reachability.sh` fired on every adopted repo (FW-038).** It treated everything in
  `.claude/skills/` as harness-owned, so a project's own skills read as unreachable defects —
  six findings, none real, on a correct install. Ownership now comes from the staged release
  manifest, and skipped project skills are reported by name.
- **The doctor's TARGET axis** described a post-adaptation state while telling the owner to
  fix it before installing; those files are produced *during* adaptation. It also could not
  find Codex templates from inside a staged target.

## Upgrading from 1.0.0

Re-stage and re-run the adaptation; it is a normal upgrade with no migration. After it lands,
confirm the payload is visible where it has to be:

```bash
git worktree add --detach /tmp/harness-check HEAD
test -f /tmp/harness-check/.agents/roles/builder.md && echo OK
git worktree remove --force /tmp/harness-check
```

## Still not verified

No ticket has gone spec → dispatch → gate → merge end to end. Concurrent Builders have never
raced for a claim. Both remain the first things to test.

# Astraler Harness 1.0.0

A rebuild, not an upgrade. The method moves to Matt Pocock's `mattpocock-skills` plugin, the
review loop is removed, and this package keeps only its own half: brownfield work, and many
agents on one codebase at once. See `docs/adr/0001-rebuild-the-method-around-matt-pocock-skills.md`
for the reasoning and the rejected alternatives.

## Breaking

- **The vendored skills are gone.** Install the `mattpocock-skills` plugin (≥ 1.2.3); it
  supplies `wayfinder`, `grill-with-docs`, `to-spec`, `to-tickets`, `implement`,
  `code-review`, `triage`, `to-questionnaire`, the craft layer, and
  `setup-matt-pocock-skills`. Nothing in this package works without it: the whole chain's
  indirection depends on that setup step.
- **The review loop is removed.** Two weeks of field use produced 5 to 14 gate rounds per
  artifact, a large share of them the loop repairing its own earlier rounds. Review is now
  one bounded pass per ticket, one Rin round per milestone, one cross-vendor arm per phase.
  A design-level blocking finding escalates to the owner through `to-questionnaire`.
- **Roles are Thomas, Shaper, Builder and Rin**, and they follow session boundaries rather
  than seniority. The prior lead/executor build pair is retired: seam decisions move up to
  the Shaper, where the whole picture is still in context, and increment review moves to
  `code-review`, which is spec-aware and bounded.
- **`dispatch-slice` is now `dispatch-ticket`**, rebuilt around one Builder per ticket in one
  pane over one worktree. The two-pane tab is gone.
- **The two Codex-root arm skills are now one.** With a single arm point at phase end,
  `codex-plan-gate` and `codex-review-with-rin` collapse into `codex-claude-arm`;
  `codex-gate` becomes `codex-arm`.
- **The tracker is the coordination substrate.** Work state lives on the tracker configured
  behind `docs/agents/issue-tracker.md`, and assigning a ticket is the claim that keeps
  concurrent sessions apart.

## Carried over

`recurring-failure-modes.md` (34 entries, append-only, unchanged), Rin's gate mechanics, the
cross-vendor arm, `code-scout`, the herdr watcher and the staleness audit. Each survived on
the same test: it points at a measured failure mode, and it serves either brownfield work or
concurrency.

## The brownfield half

The six gaps upstream leaves on an existing codebase, split by how they are reached.
`extract-standards`, `bootstrap-glossary` and `batch-triage` are **invoked by name**, run once
per repo, and each produces an artifact the owner reviews before it counts — Thomas owns all
three as phases, so none can become work everyone assumes someone else ran.
`legacy-testing`, `untangle` and `module-boundaries` are **model-invoked craft**, reached when
the situation arises, needing no wiring.

`extract-standards` carries the loudest requirement in this release: a `THIN` coverage verdict
is reported to the owner in words, because it means `code-review`'s Standards axis will keep
doing the generic review its own design exists to avoid.

`.agents/orchestrator.md` ships as the owner's role → runtime/model/effort table. Row values
survive upgrades; the structure follows the package.

## The reachability check

`scripts/check-reachability.sh` enforces, in both directions, that the method the docs
describe is the method that exists: every phase the README's role table names is owned by
exactly one contract and by the role named; every shipped skill is reached by a contract,
another skill or the adaptation prompt; and every path, `--agent` and `--profile` a contract
or skill names resolves in the payload.

It found five real defects on its first run, including two skills naming `.claude/agents/*.md`
files the payload never shipped — meaning `claude --agent builder` would have failed at
dispatch with "agent not found". The adapters and the Codex profile templates now ship.

## Held out of 1.0.0 deliberately

- `docs/governance/distilled/` — 26,150 words of distilled BMAD, the approach upstream names
  as the one it rejects. Holding both is a separate decision.
- `docs/agents/` content beyond what `setup-matt-pocock-skills` writes.

## Upgrading from 0.14.0

There is no in-place upgrade path. Run the prior package's `uninstall.sh` against the target
repo first: it removes what the old installer staged and reports the project-owned files the
old adaptation agent edited, which stay yours to review by hand.
