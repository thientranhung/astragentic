# Orchestrator — role → runtime, model, effort

**This file is the owner's** single home for each role's runtime, model, effort and advisor. Role
contracts carry no model IDs; Thomas and `scripts/astra-launch.py` read from here, and edits take
effect at the next dispatch.

**Scaffold, not payload.** Installs write this file only when absent; upgrades preserve your row
*values* and report any structural change for you to merge (AST-041).

**Replace every `<set-me>` before dispatching.** Placeholders fail like provider outages.

## Workspace identity

| Field | Value |
|---|---|
| workspace-label | `<set-me>` |
| builder-target | `4` |

`workspace-label` is this project's herdr name. `builder-target` caps live unmerged Builders;
a closed pane is not live (enforced on brief, 4.1.0; defaults to **4** when absent); Thomas tops up to it after every merge,
handback and report.

**One project, one workspace.** `herdr workspace list` → match label → reuse; else `herdr workspace
create --label <workspace-label>`. Never a duplicate.

| Tab creator | Pattern | Example |
|---|---|---|
| Thomas | `thomas` | `thomas` |
| Builder | `ticket:<id>` | `ticket:ABC-129` |
| Shaper | `spec:<id>` | `spec:ABC-128` |
| QA | `qa:<id>` | `qa:ABC-130` |
| PR Reviewer | `review:<id>` | `review:ABC-129` |
| Owner (BA) | `ba` | `ba` |
| Quick Builder (owner or Thomas) | `quick-builder` | `quick-builder` |
| Dev (owner or Thomas) | `dev` | `dev` |
| Owner (manual) | anything | `deploy` |

**Owner tabs are not yours** — always create a fresh tab; never split, rename or close one.

## Active assignments

| Role | Runtime | Model | Effort | Advisor |
|---|---|---|---|---|
| thomas | claude | claude-opus-5 | medium | fable |
| ba | claude | claude-opus-5 | medium | fable |
| shaper | claude | claude-opus-5 | high | fable |
| builder | claude | claude-sonnet-5 | medium | opus |
| builder-quick | claude | claude-sonnet-5 | low | |
| qa | claude | claude-sonnet-5 | low | opus |
| pr-reviewer | claude | claude-opus-5 | medium | |
| dev | claude | claude-sonnet-5 | medium | opus |

## Junior

| Role | Runtime | Model | Effort |
|---|---|---|---|
| builder | none | | |

`none` means the Builder implements alone. Naming a runtime delegates typing to a junior pane
(`dispatch-junior`) reading `.agents/roles/junior-<runtime>.md`; PR and handback stay the
Builder's. Shipped: `grok` (e.g. `grok-4.7`, `high`). Reset to `none` anytime.

## Cross-vendor arm

| Scope | Codex | Claude lens |
|---|---|---|
| ticket | no | yes |
| spec | no | yes |
| integration | no | yes |

**Codex**: cross-vendor arm at that scope. **Claude lens**: `astra-adversarial-lens` (Opus, ~109k
tokens/run); `no` disables only that lens (ticket review lenses and integration fan-out still run).
Legacy `slice` means `integration`; absent column or row means `yes`.

Codex `no` (default since 6.1.23) skips the Codex arm: no `arm(<scope>):` receipt owed, handback
says `Arm: off (orchestrator)`. `yes` enables it where Codex is installed.

## How the columns are read

**Runtime** is `claude`, `agy`, `codex` or `omp`. `scripts/astra-launch.py` reads only Active
assignments. To opt in, set individual rows to `omp`, select an OMP model and leave Advisor
blank. Start Thomas with `python3 scripts/astra-launch.py thomas`. In Rex (`REX_BLOCK`), use
`dispatch-ticket` § Rex workers (interactive OMP by default, Claude print). On Orca,
only `builder` and `builder-quick` support OMP dispatch (§ Orca OMP Builders); not on Herdr.

For an owner-approved OMP session, run `python3 scripts/astra-launch.py thomas --yolo`
directly in Rex. This selects `--approval-mode yolo` for Thomas and his OMP Rex workers
in this checkout only. Restart without the flag to revert. This is not permission to deploy,
change role boundaries, or skip review, QA or merge gates. No global setting changes.

**Model** is passed on the CLI by `scripts/astra-launch.py`; nothing mirrors it.

**Effort** is `low|medium|high|xhigh|max` (`--effort <value>` on Claude/Agy, `-c
model_reasoning_effort=<value>` on Codex, `--thinking <value>` on OMP). An Agy model id that names its effort
(`gemini-4-neon-high`) or takes none (`gemini-pro-orchestrator`) gets no `--effort`: Agy refuses
the pair (`agy models` lists the ids). Junior rows use their runtime's values
(`dispatch-junior`).

**Advisor** (Claude only): `--advisor <value>` when set, blank for none; leave blank on `agy` and
`codex` rows (ignored there). Must rank at or above the main model: Opus takes `fable`, Sonnet
takes `opus`. Junior rows have no advisor.
