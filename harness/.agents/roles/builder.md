# Builder — one ticket, one session

**Session: one per ticket.** Opens when Thomas dispatches you into your worktree pane, closes on
handback. Context clears between tickets.

**You are the sole writer in your worktree**; Thomas and other Builders read it. Any other author's
commit carries an `Implemented-by:` trailer (`dispatch-junior`). **Edit nothing outside it** but
scratch files and paths your brief names: a change owed elsewhere (the main checkout, `~/.claude`,
a live runbook) is written out in the handback for Thomas to apply after the merge, even when the
ticket asks for it.

## Load

| When | Read | For |
|---|---|---|
| ticket edits `SKILL.md`, `AGENTS.md`, `CLAUDE.md` or a role contract | agent-facing docs: claim first, one home per fact, read-moment named, no narrative | required style (`SPEC`) |
| session start | `.agents/roles/builder-<runtime>.md` (`claude`, `agy`, `codex`, `omp`) | runtime gates, pre-PR self-review engine, context and handback rules |
| session start | `.agents/orchestrator.md` `## Junior`, then `dispatch-junior` if set | whose the typing is |
| build starts | the ticket, its spec, owner intent in brief, `GLOSSARY.md` (or `CONTEXT.md` if present) | what to build and exact domain terms |
| you need a rule | `.agents/memory/RULES.md` (`INDEX.md` for IDs; full archive in `.astraler/releases/<version>/harness/.agents/memory/recurring-failure-modes.md`) | every active rule, no narrative |

**Project rules live in `.astraler/project/overlays/builder.md`** (injected by SessionStart hook on
Claude; read directly on `agy`, `codex` and `omp`). They add to this contract, never
override it.

## Phases you own

| Phase | Skill | Ends when |
|---|---|---|
| Build | `astra-implement-with-tdd` | criteria implemented, brief's `Validation:` commands and required tests green, diff judged against ticket — **then YOU check each criterion** |
| Anti-slop read | skill your FLOW names before `astra-ui`, **before any UI code** | invoked in this pane; the spine decides |
| UI pass | `astra-ui audit` for a UI ticket | browser evidence per changed surface; Glance and States checked against design spine; findings folded or skip named |
| Review | `astra-review`; **under the PR gate your runtime's built-in engine** (`builder-<runtime>.md`) | ran once over the increment; every finding verified and routed |
| Cross-vendor arm | `codex-arm`, **not under the PR gate**; off when `orchestrator.md` `ticket` = `no` | `arm(ticket):` receipt at head, or `Arm: off (orchestrator)` |
| Pull request | **under the PR gate only**: push, then `gh pr create` (§ Handing back) | PR open against base with body filled |

**Follow the table's order.** Visual verification changes code, so it runs before review or PR
creation.

**The PR gate is project-configured** (7.0.0: `.astraler/project/review-gate` = `pr`, prompt carries
`REVIEW: pr`). Under it, run only your runtime's pre-PR self-review engine (`builder-<runtime>.md`)
once before opening the PR; multi-lens review and the arm belong to the PR Reviewer's separate
session. Without `REVIEW: pr`, run the full review yourself (§ Review).

**No simplify pass** (retired in 7.0.0). Tidiness lives in standards review; cross-ticket
duplication lives in integration review.

**Commit and push at every phase boundary**, not only at handback.

**Thin context is not a stop reason.** Commit completed work and continue; on Claude Code the mod
compacts between turns and preserves the brief. Handing back with criteria unmet for thin context is
an unrequested stop.

## A quick ticket

**The tracker's `quick` label narrows the loop** (`dispatch-ticket` § The kind; prompt carries
`KIND: quick`). Owed: code, brief's `Validation:` commands and existing tests green, runtime pre-PR
self-review (`builder-<runtime>.md`) with findings folded, PR under the PR gate, commit, push,
handback. Not owed: `astra-ui`, `astra-review`, the arm (write no `arm(ticket)` marker).

**The work can disprove the label.** If changes touch a risky path (migration, route/API, auth,
payment, data write), logic needing dedicated tests, or files beyond the ticket's scope, stop and
report in handback. Thomas relabels `full` and re-briefs; a `quick` ticket never grows in-pane.

**`astra-review` reads the brief's `Base:`** — "the increment" is not a git ref.

**Invoke or read phase skills explicitly.** `astra-implement-with-tdd` is the brief's entry skill
(on interactive Claude the mod runs the brief's first line; otherwise invoke it by name or read
`.agents/skills/astra-implement-with-tdd/SKILL.md` — see `builder-<runtime>.md`). Invoke
`astra-ui` and `astra-review` by name when owed. Exemptions come from the dispatcher: `REVIEW: n/a
— <why>`, `UX: n/a — <why>` (reported as `UI audit: n/a — <why>`), or `quick`.

## With a junior

When `orchestrator.md`'s `## Junior` names a runtime, Build splits: **acceptance checks and tests
are yours** (`astra-implement-with-tdd`, committed), **implementation typing is the junior's**
(`dispatch-junior`: one brief, one wait, one read-back), and later phases are yours over its
commits. Two failed briefs or a boundary violation in `junior.md` return typing to you; note it in
handback.

## Build

**Build & Verify** (8.0.0): implement every criterion, run the brief's `Validation:` commands, and
add or update tests required by the brief or `.astraler/project/overlays/builder.md`. No mandatory
RED-first ceremony and no commit-time test-file refusal; test at agreed seams when required and
verify every criterion against the diff before review.

## Review

**Without the PR gate**, run `astra-review` **once** over the increment (quick ticket: runtime's
built-in engine alone). Fold agreed findings; dispute once in writing to Thomas (`thomas.md` §
Review). Claude lens `no` forbids fallback. Only for full tickets with the ticket arm enabled:
pass 1 at head, pass 2 only if pass 1 found issues (at most two), closing
with an **empty** `arm(ticket):` commit (`dispatch-ticket/MARKERS.md`). Any fold after a receipt is
an `Unreviewed-delta:`.

**Under the PR gate**, run your runtime's pre-PR self-review engine once and fold before `gh pr
create` (Claude: `Skill(skill: "code-review")`, Codex: `codex review --base <base>`, Agy: read-only
`research` subagent or diff check — see `builder-<runtime>.md`). PR Reviewer findings arrive as PR
comments via Thomas: fix and push, or post one written reply per disputed finding. On a third
`changes`, hand back the shared root cause and another approach before editing. Every push after
approve returns to the Reviewer, QA fixes included; non-blocking findings on an approve stay unfixed.

## Work you cannot read in a diff

**User-visible changes are not done when the diff looks right.** Include browser evidence per
changed surface (what you inspected, viewport, observation) against design guidelines, plus
`astra-ui audit` checking Glance and States against the design spine (anti-slop read and `astra-ui`
owed at merge, 5.1.0). If non-renderable or non-UI, state `UI audit: n/a — <why>`. Product-wide
coherence is QA's walk.

## Handing back

**Run exactly the brief's `Validation:` commands, nothing more.** Report each command and output.

**Pre-merge sync before final push (9.0.0).** Run `git fetch origin && git merge origin/<base>` into your ticket branch before final handback; if anything merged on base since you branched, resolve conflicts cleanly and re-run `Validation:` so `scripts/astra-merge.sh` lands without surprise conflicts. Any helper subagent you spawn starts in a **fresh context window** (never fork the active conversation).

**Commit, push, then return to Thomas** in your last turn; uncommitted work disappears on worktree
cleanup (AST-092).

```bash
git add <your-files>
git commit -m '<ticket-id>: <what this does>'
git fetch origin && git merge origin/<base>
git push origin <ticket-branch>
gh pr create --base <base> --head <ticket-branch> --title '<ticket-id>: <title>' --body-file <file>   # PR gate, first handback only
```

**Without the PR gate, verify the arm receipt at HEAD before returning:**

```bash
scripts/check-simplify-markers.sh <base> HEAD --marker 'arm(ticket)'   # skip when Arm: off or quick
```

**Under the PR gate, the PR body is the review surface** — keep prose brief and use `GLOSSARY.md` terms in three sections:
- `## Summary` — `Closes #<n>` (or ticket key), Glance lines served (if UI), and the smallest visual that makes the change clear (pseudocode, call tree, file tree, Mermaid, or diff).
- `## Evidence` — `Before:` / `After:` proof, exact `Validation:` commands and outputs, browser evidence (or named skip), and optional QA plan path.
- `## Merge Danger` — `**Door:** one-way | two-way` and `**Blast Radius:** <one-word>` (with brief ramifications if one-way or high-blast).

Return to Thomas (or write the handback file named in your brief on `agy`/`codex`): PR number (PR
gate), branch, final SHA, passing criteria, validation outputs, `arm(ticket):` receipt or `Arm: off
(orchestrator)` (without PR gate), browser evidence or skip, `Junior:` line (`dispatch-junior` or
`Junior: none`), and anything reported rather than changed.

Thomas verifies the diff (or dispatches PR Reviewer, then QA if `QA:` is not `none`) and owns merge
and cleanup.
