---
name: astra-implement-with-tdd
description: "Build and verify one ticket in a Builder pane (Thin Harness, Native Engine): read ticket criteria, Must not change, Validation, and project overlay, implement cleanly using native strengths, add or update tests as required, run Validation green, run native pre-PR review, then commit and push."
---

# Build & Verify (Thin Harness, Native Engine)

On Claude Code the brief's first line is `/astra-implement-with-tdd <ticket>`; on Agy or Codex
the brief file instructs you to read this file directly. Fetch the ticket from the tracker (or
read the brief's pasted sections), state its title, and read **What to build, Criteria, Must not
change, `Validation:`**, `GLOSSARY.md` (or `CONTEXT.md` if present), the project overlay
(`.astraler/project/overlays/builder.md`), and for a UI ticket **Glance and States**, before
editing any file. The ticket distills the spec; open
the spec only for a seam or FR the ticket cites. Ambiguous ticket: hand back, do not guess.

## Build cleanly

Implement the ticket using your runtime's native strengths (code navigation, edits, typecheck,
scoped verification) without ceremonial overhead.

- Stay inside the ticket's scope. Respect every **Must not change** line and every `Owned
  elsewhere:` path in the brief; report cross-lane notes in your handback rather than editing
  files owned by another active ticket.
- Verify `git branch --show-current` matches your dispatched branch before committing.
- Commit clean logical increments and push at phase boundaries so work survives pane restarts.

## Automated tests and seams

Add or update automated tests as required by the ticket brief, its acceptance criteria, or
`.astraler/project/overlays/builder.md`. Red-first is encouraged for bug reproductions and
tricky seams, and is never a mandatory commit blocker.

- **Seams:** test behaviour through the public boundary agreed in the spec or module contract,
  never private methods, internal collaborators, or side channels (a raw `SELECT` after
  `createUser` instead of `getUser`). If no agreed seam observes a required behaviour, test at
  the nearest public interface and note the module-shape finding in your handback.
- **Test quality:** each test reads like its criterion, survives behaviour-preserving refactors,
  uses independent expected values (literals, worked examples, spec values — never recomputed
  the way the code computes them), and mocks only at system boundaries (external APIs, time,
  randomness; prefer a real test database over a mocked one). A mock, fixture or seed holds only
  what the real writer produces: take its shape from that code path, a recorded response or the
  type, and never add or drop a field to turn a test green.
- **Never weaken a test to pass:** no `skip`, `fixme`, expected-failure marks, loosened
  assertions, raised timeouts, or mocks that fake the system under test's success. If a test
  disagrees with a criterion, fix the code; if the criterion is ambiguous, stop and hand back.

## Validate, review, commit and push

1. **Run `Validation:` green.** Run every command listed in the brief's `Validation:` line in
   the foreground and verify every one passes. An unregistered, filtered, skipped, or disabled
   test counts as missing.
2. **Judge the full diff, not your memory.** Inspect the full diff since `Base:` (untracked
   files included). Confirm every criterion passes, every **Must not change** invariant still
   holds, and for a UI ticket every Glance and States line was rendered and verified (plus
   `astra-ui` when the `FLOW:` names it).
3. **Run your runtime's native pre-PR review.** Follow the review step in your runtime
   supplement (`.agents/roles/builder-<runtime>.md`), fold every finding you agree with, and
   record any dispute in writing.
4. **Sync base, commit, and push.** Commit all verified changes, run `git fetch origin && git merge origin/<base>`
   (resolving any conflicts and re-running `Validation:` if base moved), push the ticket branch to
   origin, and under the PR gate open or update the pull request (`gh pr create`) with `## Summary`
   (smallest visual), `## Evidence` (`Before:`/`After:` + validation outputs), and `## Merge Danger`
   (`Door: one-way|two-way`, `Blast Radius:`) before handing back.

## Stop and hand back, do not guess, when

- the work needs a dependency the project does not have;
- the same test or build failure repeats three times without a clear root cause;
- the ticket left out something the owner would notice (a state, an actor, or an edge the
  criteria do not cover): write the gap as a question and hand back;
- a criterion and the codebase disagree in a way only the owner can settle.
