---
name: astra-review
description: "Review a Builder's change against three axes, each in its own context: correctness (the built-in code-review), the ticket's intent and criteria, and the repo's coding standards; then verify every finding at its line, give it one verdict with evidence, and route it. Run by the Builder after the tests and the UI pass, or, where the project runs the PR gate, by the PR Reviewer on the PR. A quick ticket gets the built-in review alone."
---

# Review, three axes, one triage

## 1. Pin the change

**The Builder** pins the ticket's base (`Base:` in the brief); the diff is `git diff
<base>...HEAD`, untracked files included. **The PR Reviewer** pins the CURRENT base (`git fetch
origin`, then `origin/<Base:>`) with HEAD the PR's head, checked out detached; a later round
reads `git diff <last Reviewed>..HEAD`. Either stages the diff to a temp file outside the repo. Empty diff:
stop. The **intent** is the ticket verbatim: What to build, Criteria, Must not change, and for
UI Glance and States; plus the spec FRs the criteria cite. The **standards** are every file that documents how code is written here (`CODING_STANDARDS.md`,
stack playbooks / `*-implement` skills, `CONTRIBUTING.md`, `GLOSSARY.md` or `CONTEXT.md`, `AGENTS.md`/`CLAUDE.md` at root and in touched
directories) plus the smell baseline below. Skip anything a linter already enforces. Under the PR
gate, also check the PR body's `## Evidence` and `## Merge Danger` (flag understated one-way doors
or blast radius).

## 2. Launch native lenses together before reading results

On OMP use fresh read-only native `task` contexts for correctness, intent and standards
(quick: correctness alone). These replace Claude-specific Skill/Agent calls for the native
axes. With ticket `no/no`, omit the external adversarial lens and arm entirely; do not
count disabled checks as failed or missing. Keep triage and the PR verdict when owed.

- **Correctness**: `Skill(skill: "code-review")`, the built-in, on the staged diff. It hunts
  bugs without the intent, which is the point: what is missing, not only what is wrong. Call
  it yourself, never inside a sub-agent: its angle agents outlive the wrapper, are listed as
  running after they end, and hold your turn end (one project, one day: 4 holds of 20 min).
- **Intent** (sub-agent, read-only, given the intent and the diff, nothing else): per
  criterion, the test that proves it and whether it ran; criteria missing or partial;
  behaviour nobody asked for; criteria that look met but are met at the wrong surface (the
  intent's expectation lives at surface A, the diff and its tests exercise surface B); each
  Must-not-change line, still true or not. **Verification gap**: for each changed consumer,
  would any test fail if this broke? Read the test before saying what it covers; search for the
  symbol before saying no test exists; a source-text, no-throw, snapshot-only or mock-call
  check does not count.
- **Standards** (sub-agent, read-only, given the standards, the diff and the paths it touches):
  documented-standard violations citing file and rule; baseline smells, named, hunk quoted; hard
  violations separated from judgement calls. A documented standard that endorses a smell
  silences it. **Then the module the change lands in**, read whole: does the change add a
  responsibility to a file or type that already holds several, re-implement a helper that exists
  elsewhere (search before saying so), or couple across a boundary the code keeps? Caused by this
  change → a finding like any other. Debt that was already there → `refactor candidate`, one line
  with file and why, never a patch in this ticket.
- **Adversarial**, only when `orchestrator.md`'s arm row `ticket` is `no`, or the arm did not run
  (`codex-arm` § Quota and failover), and never when that row's Claude lens column is `no`:
  `Agent(subagent_type: "astragentic-dispatch:astra-adversarial-lens", model: "opus")`, given the
  intent and the diff. It is what still reads adversarially when Codex does not; it is not an arm
  and writes no arm receipt. Opus, not Sonnet: blind-verified on seven replayed tickets, Opus 13
  real high/medium defects at 0.71 precision, Sonnet 7 at 0.46; about 109k tokens per ticket.

The sub-agents run in the foreground, each started in a **fresh context window** (never fork the
current conversation), in one message with the Skill call; what each returns is its report. Each
prompt ends: inspect only, no edits, no test runs, no skills, no sub-agents, findings as text
(the adversarial lens returns its own JSON), then a last line `Findings: n`. For the intent lens, each criterion not fully met, each one met
at the wrong surface and each verification gap counts one. A lens that fails is reported as failed, never
as clean.

Smell baseline (each "what → fix"): Mysterious Name → rename · Duplicated Code → extract the
shape · Feature Envy → move the method to the data · Data Clumps → one type · Primitive
Obsession → a small type · Repeated Switches → one map or polymorphism · Shotgun Surgery →
gather what changes together · Divergent Change → split by reason to change · Speculative
Generality → delete · Message Chains → one method · Middle Man → cut · Refused Bequest →
composition.

## 3. Triage, after all three report

Number every finding `R1, R2…` with its lens; do not deduplicate yet. For each: **verify the
claim at the cited line**, callers and guards included. Can that state be reached? Is it
unwanted? "Throws when X" is real only when you show X happens. **Never judge B by its
similarity to A.** Then one verdict with **one sentence of evidence**: `high` (data loss,
security, silently wrong result, path broken with no workaround) · `medium` (broken but
noticed, or limited reach; verification gaps are medium by rule) · `low` (cosmetic) · `false`
· maybe false (undecidable from the diff; say what would settle it). Severity is the harm
of one occurrence, never rarity or fix cost. Group survivors by **shared root cause** into
`F1, F2…`, highest verdict first. Standards and intent findings are **never reranked against
each other**: report each axis under its own heading.

## 4. Route, then act

The Builder routes into its handback; the PR Reviewer edits no code, and each route is a PR
comment at the line, the rest in its verdict comment for Thomas.
- **patch** (Builder) / **changes** (PR Reviewer): a verified defect this change caused, with an
  unambiguous fix that adds no public surface → the Builder fixes it now, re-runs the covering
  tests, re-stages the diff; the Reviewer writes a line comment with the fix in one sentence.
  **What makes the Reviewer's verdict `changes`** (9.1.15): a `high`; an unmet criterion or a broken
  Must not change; or a `medium` on money, permissions, tenant isolation or stored data. With only
  other findings the verdict is `approve`, each finding still posted and named in it as non-blocking;
  under a `changes` the Builder fixes those in the same push. Never raise a severity to block.
- **decision_needed**: the right fix depends on what the owner meant → options one line each,
  your recommendation. Never guess.
- **defer**: pre-existing and not caused by this change, or all members maybe false → one
  line with what would settle it. `refactor candidate` lines go here too, listed under their
  own heading in the handback (or the verdict comment). Give each its severity and whether it has
  happened (the row, log line or report) or `not observed`: Thomas files by that (`thomas.md`
  § Review). **The Builder never defers a verified finding its change caused.** Nothing is dismissed without a reason on record.

Close with one line per axis: the lens's `Findings: n`, how many took each route, the worst
verdict. A route count short of n is not a close: the unrouted findings go back to § 3. Zero
findings plus a failed lens is "may be incomplete", not clean.
