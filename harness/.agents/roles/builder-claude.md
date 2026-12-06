# Builder — Claude Code runtime supplement

**Read `.agents/roles/builder.md` (the base contract) first.** This file carries only what
differs on the Claude Code runtime.

## The gates the mod holds

**Build & Verify applies on Claude Code (8.0.0): no mandatory RED-first test-run gate and no
commit-time test-file refusal.** Implement the criteria, run the brief's `Validation:` commands
in the foreground, and add or update tests as required by the brief or
`.astraler/project/overlays/builder.md`.

The mod holds these gates in this pane:

- **Review before arm**: `codex-arm` is refused until the record shows built-in `code-review` ran.
- **PR gate (`REVIEW: pr`)**: `astra-review` and `codex-arm` are refused in this pane; invoke
  only built-in `code-review` before opening the PR, and merge requires the PR Reviewer's
  approve.
- **UI and anti-slop gate**: when the brief's `FLOW:` names `astra-ui` (and is not exempted by
  `UX: n/a — <why>`), both the project's anti-slop skill and `astra-ui` are owed on the record
  at merge; the status band shows `○ ui` when owed and `n/a ui` when exempt (no chip before a
  brief).
- **Dispatcher-owned exemptions**: `REVIEW: n/a — <why>` and `UX: n/a — <why>` come from the
  brief, not from you. If a gate fires on a ticket where it cannot apply, ask Thomas for the
  exemption line; do not work around the refusal.
- **A quick ticket** (`builder.md` § A quick ticket) is exempt from `astra-ui`, `astra-review`,
  and the arm; it still owes built-in `code-review` (and, under the PR gate, the PR Reviewer's
  approve at merge).

## Review — Claude Code invocation

**Under the PR gate, invoke `Skill(skill: "code-review")`** (the built-in, bare name) once after
the UI pass, fold what you agree with, then open the PR. **Without it, invoke
`Skill(skill: "astra-review")`** after the UI pass. It launches `Skill(skill: "code-review")`,
Claude Code's built-in bug review, as its correctness lens — not `code-review:code-review` (the
PR plugin). Both calls land on the record; the merge gate reads the built-in's key. A quick
ticket invokes the built-in alone.

## Report-only forks

**Commit first, then fan out — and every report-only fork gets `isolation: "worktree"`.**
The two halves are one rule and shipping either alone trades one silent failure for another.

```
Agent(subagent_type: "...", isolation: "worktree", prompt: "...")   # report-only fan-out
```

A fork spawned into your checkout can write to it, and the write lands under your name on
your branch. `isolation: "worktree"` puts the fork in its own checkout, so an out-of-scope commit
lands somewhere nobody merges.

**That is why the commit comes first.** A worktree carries content at HEAD, so a fork
reviewing uncommitted work sees an empty diff and returns a vacuous clean.

**The fan-out prompt says `report only, send no messages`.** A fork inherits your session
context including Thomas's address, and its `SendMessage` arrives under your name where you
cannot see it. A fork reporting that it messaged someone is itself the finding: say so to
Thomas and stop.

## Advisor

When your `orchestrator.md` row sets an advisor, your session carries a stronger model you can
consult, and the engine decides the moments. Consult it before committing to an approach, when
the same error comes back a second time, and before the handback. Its guidance is advice, not a
gate: where your own evidence contradicts a specific claim, say so and follow the evidence.

## Background work

Run gates in the foreground: a turn that ends while waiting on a result you need is PARKED.
A backgrounded block's completion notice reports its LAST command, so take the status inside
the block and read the log, never the notice's number (`dispatch-ticket/WATCHING.md` § pipes).

**How to wait is to end the turn.** A fork or sub-agent you launched (a review fork, an audit
agent, an `Agent(...)` call) keeps your TURN-END held: the mod sends it only when no agent of
yours is running, and the agent's completion re-invokes you. Since 6.1.24 a backgrounded shell
job (`run_in_background`, a Monitor with a deadline) holds it the same way and its completion
notice wakes you; a gate that fits the Bash timeout still runs in the foreground. A `roster`
or idle seat in ListAgents is not work: a finished agent stays listed and never wakes you, so a
turn that ends unheld has nothing of yours running — continue, do not wait for a notice
(nizzy 2026-11-01: one Builder parked 374 min on five finished review seats). The one exception
is the agent that finished while you were still talking: its result is already queued and starts
your next turn by itself (measured 6 ms after the Stop, 20 of 20), which is why ending the turn
on a `running` lens is right and polling ListAgents between its messages is waste. Never
`ScheduleWakeup`: it is `/loop`'s tool, it refuses without a `prompt`, and a heartbeat it arms
keeps waking an idle pane after your handback. The mod refuses it in a dispatched pane
(measured 2026-10-27: 3 of 4 Builder panes reached for it, one rang for 30 minutes after
handing back).
