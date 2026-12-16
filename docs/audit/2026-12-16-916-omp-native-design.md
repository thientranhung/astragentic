# Native OMP in Astragentic — evidence and design, 2026-12-16

Decision proposed, not shipped. Baseline: tag v9.1.6 (`2569d41753`), `omp --version` → 19.7.0. Readers: owner deciding the next experiment, maintainers of the launcher, supervisor and trusted extension. Goal: see who is working, who replied and what still requires evidence without asking a model. Not a second orchestrator.

## What is already real

Paths below are relative to `harness/`. C = `.claude/skills/astragentic-dispatch/hooks/register.tsx`, O = `scripts/hook-omp.mjs`, R = `scripts/astra-rex.py`, L = `scripts/astra-launch.py`, D = `.agents/skills/dispatch-ticket/SKILL.md`. Line numbers refer to this tag.

| User question | Claude interactive reference | OMP 9.1.6 and decision |
|---|---|---|
| Who owns this work? | C:1285–1350,1462–1599 registers panes and routes messages. | L:147–203,233–248 captures role, overlays and review switches, loads an exact trusted file. R:183–260,358–390 binds dispatcher, workspace, assignment and host. Keep those identities; no role inference from terminal titles. |
| Where did the result go? | C:1647–1795,2958–3112 includes turn notifications, a board and a status band. | O:229–269 has four lifecycle subscriptions **conditional on worker environment**, not a resident Thomas board. R:304–329,469–515 records answers and supports `result --after`. Zero Astragentic command, widget, status or model-tool registrations in O. A visible tab is not an aggregate view. |
| What stops bad work? | C:1894–2124 checks dispatch; C:2780–2917 checks specific merge paths. C:1610–1644 records skill invocation, not successful work. | R:42–89,134–180,222–260 validates brief, claim and capacity; O:272–321 gates tools and commits. `scripts/astra-merge.sh:181–224,249–345,372–416` has GitHub-specific checks and conditional lane checks. Not proof of equivalent Bitbucket enforcement. Never manufacture Claude skill receipts. |
| Can I program it? | Mod code hosts behavior alongside the runtime. | L:176–191 and O:285–321 deliberately restrict general eval. Preserve the selective commit path and native todo. Do not give arbitrary JS/Python execution to downstream roles to get a board. |

Static count: grouping `on('…')` in C gives 21 handlers / 12 event names, `pi.on` in O gives 5 / 5. This is not a parity percentage. Claude print on Rex is not the interactive Claude mod. D:10–51,71–87 limits Orca OMP to interactive ticket Builders (full/quick); no Herdr OMP. `builder-quick` ticket is not the independent `quick-builder` role.

## Field demand and live probes

Read-only snapshot, not a liveness claim. Both applied-version files said 9.1.6. Inception active table: 8 OMP rows including Thomas. Nizzy: 2 OMP Builder rows, Thomas **configured Claude**, not proof of the running process. Source: each `.agents/orchestrator.md` Active assignments and `.astraler/state/lanes/rex/*/record.json`, projected to host, role, runtime, state, turn, open only. No brief or answer needed.

| Project | Records | running/open | answered/open | answered/not open | Missing host |
|---|---:|---:|---:|---:|---:|
| Inception | 6 | 1 | 1 | 4 | 2 |
| Nizzy | 2 | 1 | 1 | 0 | 0 |

Six answers, two still open. Three of eight records had turn > 1. Counts span dispatchers; the proposed board must not. Two legacy records lacking host are included in the six, not a seventh state. See also `2026-12-16-914-field-incidents.md` #1 (one Orca Builder answered BLOCKED), #2 (2/2 claim probes blocked), `2026-12-16-915-field-incidents.md` #1 (todo blocked), `2026-12-16-916-field-incidents.md` #1 (3 updates vs 30 cumulative paths). No measured speed or token benefit yet.

### Reproducible feasibility experiment, not product code

Temporary directory, no project dispatch. OMP CLI `--agent-name thomas --model ch-relay/gpt-6.3-astra --trusted-extension <absolute O> --trusted-extension <absolute probe> --session-dir <temporary journal>`. Probe was an additional explicitly trusted module **only in the lab**, not the stock launcher. Synthetic values; no tracker, host, provider verdict or worker integration. No change to user config.

1. In a PTY record `session_start` (`hasUI`, `agent.kind`) and `agent_start`; set status `ASTRA_READY` and an above-editor widget `ASTRA_PROBE_READY`. Register `/astra-probe` to replace the widget with `ASTRA_SNAPSHOT_OK`. Type the command and Enter. Repeat with a synthetic `ASTRA_FULL_OMP_POLICY` pin. Terminal capture and event trace: 2/2 rendered the change, 2 main starts, 2 command handlers, **0 agent starts**. The experimental slash command ran even under the pin. Never assume `tool_call` authorizes slash commands; do not register operational UI in policy-only sessions. Not a claim about model billing or a stock 9.1.6 command.
2. Replace the probe with `pi.registerTool` named `astra_snapshot_probe`, empty `pi.zod.object({})`, returning `fixture-3168` and appending one local execution marker. Use `--mode json --print`, prompt: “Isolated extension smoke test. Call astra_snapshot_probe exactly once with no arguments. Report value or refusal and stop. No other tools.” Compare `tool_execution_end` with marker count. Default discovery: 0/2 executions (ordinary tried blocked eval; restricted stopped before help). Change only `loadMode` to `essential`: ordinary returned the value, policy-only returned the guard refusal, **1 marker total**. Two samples per setting, not a reliability estimate. Do not enable every tool to solve discovery.

Primary references: bundled `omp://extensions.md` lines 78–117,491,801–808,834–838,887–910,999–1011,1174,1371,1726; `omp://extension-loading.md` lines 136–145,191–202; `omp://tools/eval.md` lines 165–177; `omp://hooks.md` lines 162–170. [Upstream extension guide](https://github.com/can1357/oh-my-pi/blob/main/docs/extensions.md) may track a different version. [#21019](https://github.com/can1357/oh-my-pi/issues/21019) and [#22387](https://github.com/can1357/oh-my-pi/issues/22387) describe nested shell and rewrite limitations, not independently reproduced here. Trusting a path does not pin bytes or sandbox imports.

## Priority change after the TRA-1998 incident

One of the two `running/open` records above was actually blocked in a native Ask. A board derived solely from that old state would repeat the fault. First expose the Ask execution interval, separately from approval dialogs, task completion and review. Deliver only an owner-action hint to the original dispatcher (Claude on Orca needs its own consumer); treat the tab as the only answer surface. Never use `resolveToolApproval` for Ask: it addresses a different operation. `omp://tools/ask.md` describes form timeout defaults, cancellation and queued-message interruption. The read-only board below must distinguish `asking` from `running` and keep both active. See `2026-12-16-917-field-incidents.md`.
## Proposed first slice: one read-only snapshot, two audiences

**Owner at an OMP Thomas prompt on Rex.** A compact status line shows the current role, host and last known counts. `/astra` toggles a plain-text widget; `/astra refresh` forces a fresh read. Example only:

```text
Thomas · Rex · OMP     1 working   1 reply   1 unknown    observed 14:03:12
Ticket     Role       Model (launch)   Turn    Last event      Tab       Evidence
DEMO-17    Builder    owner-model         2    running         open      not checked
DEMO-19    QA         owner-model         1    reply received  open      not checked
DEMO-21    Shaper     —                   —    unknown         unknown   not checked
```

Reply count means latest visible answers, **not unread messages**. One new reply produces one passive notification, not a model turn. No auto-send, focus steal, editor overwrite or close. Keep native OMP todos, approval prompts and task list untouched. A fresh session takes a baseline silently, so reopening never floods the owner. For narrow terminals show role, short key, turn and state; details on demand. No green PASS from text. Headless runs get JSON only, no dependency on UI.

**Owner at an OMP worker prompt on Rex or Orca.** Show only own role/key, kind, launch model/effort and dispatch identity when verified. No sibling list, no authority inherited from Thomas. For Nizzy, the OMP Builder widget is visible in its own tab; a Claude/Agy dispatcher cannot render an OMP widget. A host-neutral read-only CLI view serves that dispatcher; do not widen Orca role support. No separate dashboard service.

### Interface and ownership

- Extend R with a read-only `snapshot` operation. Thomas asks for the current host/dispatcher, not a caller-supplied arbitrary directory or dispatcher. Resolve the primary checkout and actual host identity using the dispatch rules. Worker identity, policy-only mode, ambiguous host or unknown identity: refuse the dispatcher view. A worker uses only its own validated launch context. This is scope control, not OS isolation.
- Read existing atomic records via a pure reader. **Do not call `current()`**: R:106–121 can open a lock and rewrite state when a lease is gone. No `result`, close, tracker call, Git fetch, recovery or new ledger on refresh. Verify regular in-root files, ID = directory, explicit host and dispatcher equality before disclosure. Missing host or unreadable identity: exclude, no attribution. A scoped row with malformed state is unknown. A recorded open flag is not proof a process is alive. Return observation time, not a fabricated last heartbeat.
- One projection: `{observedAt, rows:[{id,key,role,kind,host,runtime,model,effort,turn,state,open,head}]}`. Missing evidence stays unknown. Sanitize terminal control characters, bound strings/rows, mark truncation; never include brief, answer, manual claim, socket, filesystem paths or owner transcript. Return a typed error on unavailable storage rather than zero workers. No disk writes or logs containing private inputs.
- O is the sole shipped OMP adapter. Resolve the helper relative to the trusted launcher, fixed argv, no shell interpolation or mutable worker override. Only register UI for eligible interactive sessions. Recheck main/role/pin/host on invocation and view switch; clear on subagent focus, session replacement or shutdown. No optional UI failure may disable the guard. Start with a single-flight refresh on open and explicit request; while visible, coalesce directory changes, bound refresh frequency and cancel on hide. On error show stale timestamp and disable notifications. No background polling per worker. Off-screen summary is last observed, not live.
- R:304–329 increments `turn` on start and removes the old answer. Deduplicate by `(dispatcher,id,turn,state)` in memory, discard out-of-order reads, never replay across sessions. If turns jump, flag a gap; the current record cannot reconstruct past answers. `answered/open` is not closed, `failed` is not a rejected QA verdict, `running` is not a heartbeat. Pull details via existing `result --after` separately. Never close based on a cached row.

### Next decisions, gated by evidence

1. **First ship only the projection and display if proven.** Sources: 2 answered/open, 3 multi-turn, 2 legacy records above. Keep one implementation of state reading in R. No duplication in JS or second Claude record. Resolve the instruction conflict in `.agents/roles/thomas.md:110–111,131–133` vs D:41–46 when touching routing: scope SendMessage/TURN-END to the Claude path; preserve actual Claude behavior.
2. **Then test a model-facing read-only `astra_snapshot`** reusing the same interface, main OMP Thomas only. Source: 0/2 default executions vs 1 expected success and 1 expected denial with essential. Compare task completion, model turns, latency and prompt size against guarded CLI usage on the same tasks. Do not add the schema to every worker. If no improvement, keep only the owner command and CLI. No new write tool, unrestricted eval or shell proxy. Native task fan-out stays distinct from host workers; no replacement of visible worktrees or independent review by an in-process child.
3. **Separately measure preflight, not more automatic actions.** Sources: 1 todo refusal and 1 adapter refusal in 9.1.5/6 audits. Expose reasons from the same validation used at commit (e.g. `adapter_mismatch`, `staged_changes`, `incomplete_apply`), not a duplicate checklist. Compare against HEAD, not the last installer output. A preview is not approval. Revalidate on execution; keep selective commit, hooks, owner authority and remote readback. In policy-only mode retain the narrow tool set; no new command. No synthetic review receipt or enabled external lens for `no/no`.

## Acceptance contract — targets, not results

| Source / caller | Required test before enabling |
|---|---|
| R:99–121,298–329; `tests/test_astra_rex.py` | Replay the 8 observed shapes synthetically across two projects and foreign dispatchers. Zero foreign rows, writes, locks created or changed record bytes. Test symlinks, malformed data, missing host, empty, partial and unavailable stores separately. |
| D:22–87; PTY probe above | Real Rex Thomas with two workers and an Orca OMP ticket Builder. Verify visible text and owner input retained through reply, second turn, duplicate event, turn gap, lost supervisor, restart and child focus. Zero model turns for `/astra`, zero duplicate bells, no automatic close. Compare recorded state and actual terminal; show unknown on disagreement. |
| O:229–321; `tests/test_astra_launch.py` | Normal, worker, subagent, policy-only and headless cases. Verify no actionable command in restricted sessions, no unguarded helper effects, no UI required in print mode, broken trusted file still prevents startup. Check direct and nested calls and deny without execution markers. |
| 9.1.4 #2–3; `tests/test_astra_merge_and_usage.py` | Inject `answered` with STOP, stale SHA, missing review, failed or absent QA and disabled arms. Zero false PASS, no forged receipts, no extra CLI calls. Live Jira claim, Bitbucket review and docs gate remain unmeasured by this experiment. |

Rollout proposal: scratch PTY → opt-in Inception Thomas on Rex → Nizzy Builder on Orca under project approval. Keep the existing CLI as the comparison and fallback for display only. Roll back the optional presentation independently; never fall back to another runtime, bypass an access check or modify owner assignments. No new daemon, permission, tracker mutation or global configuration.

## Post-9.1.7 Thomas implementation experiment (unreleased)

The 9.1.6 baseline above is historical. Trigger: Nizzy 9.1.7 field audit #1–2 (1 blocked Ask, 0 dispatcher input routes at the original incident), plus the 8-record sample above. No extra ledger: watch lane record replacements and reconcile current state. Allow an extra model turn only by explicit session opt-in. No general messaging or permission relay.

- Real OMP 19.7.0 Thomas PTY with temporary synthetic Rex records, a real lease and `agent_start` counter. Closed widget → Ask notification; attention and inspect → `Build answered · Review off · QA missing` and `Next: qa`. Zero model starts before explicit wake, one after `wake on`, hiding the board and a later blocked turn. No raw answer exposed. The two sampled downstream checkouts had no review-gate plug; absent does not require a separate PR Reviewer.
- Paired real OMP Thomas print sessions and one interactive OMP Builder, GPT-6.3 Astra, disposable linked worktree, synthetic Rex identity and host launcher. JSON tool events for lane `178773e974ba4556bfc2ceeababc078f`: 6 successful native actions (dispatch, snapshot, result, reply, inspect, close). New Thomas session on the same dispatcher recovered turn 1; citation `ee32d56f5b64606fefeafff1a0a5240aac9d1f25:docs/spec.md:1` produced `RECEIVED_CITATION docs/spec.md` on turn 2. Closed with `open: false`. No real host window, tracker mutation or merge.
- 75 passing targeted tests: `test_astra_launch`, `test_astra_rex`, `test_astra_merge_and_usage`, `test_omp_dispatch_tools`, `test_omp_upgrade` under `tests/`. Includes PR gate enabled/disabled, superseded handbacks, cross-pane denial and a busy editor. No live production claim, review, QA, host routing or latency guarantee inferred. The inbox samples current state, not a replayable history. The 64-row cap can omit older events; inspect via scoped CLI before drawing conclusions.
