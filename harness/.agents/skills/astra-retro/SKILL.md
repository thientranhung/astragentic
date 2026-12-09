---
name: astra-retro
description: "Run an environment retrospective when a unit of work closes (Thomas, at the integration review, over the merged range) or when the owner asks for one. Turns mechanical failures into deterministic checks (linters, hooks, CI) and routes judgement calls to the project's coding-standards home (CODING_STANDARDS.md or stack playbooks) for Reviewers instead of bloating Builder prompts or overlays."
---

# Environment Retrospective

Improve the **environment** agents work in so the same friction does not recur. Do not patch feature
code in a retro pass.

## When to run

- **Thomas, when a unit of work closes**: at the integration review, over the same merged range.
  Read every lane in the range; refusals, retries and review rounds are on their record entries.
- **The owner, whenever he asks for one** (`astra-retro` by name): over the session or range he names, else the
  current session.

Not per merge: nizzy 542 merges / 28 integration reviews and inception 340 / 11 in 30 days; one
lane is rarely enough to show a pattern. The earlier trigger ("after friction, or ~1 in 5 lanes")
fired 0 times in the first day of 9.x over 22 tickets.

## Steps

1. **Read primary evidence.** Inspect the target lane's actual trail: `.astraler/state/dispatch-record.json`
   (refusals, review rounds), PR review comments, `git log` for the ticket, `~/.local/state/astragentic/harness-hook-events.log`,
   and the session transcript if available. Never guess from a summary alone.

2. **Classify candidates across six levers (ordered by leverage):**
   - **Automated checks (default for mechanical violations):** fixed syntactic patterns, banned APIs,
     import shapes, file-location rules, or existing lint/typecheck/test scripts that sit unwired.
     Build or wire a deterministic check (linter rule, pre-commit hook, CI job, or project plug)
     instead of adding prose rules. A repo with no automated guardrail is itself a top finding.
   - **Coding standards (judgement calls only):** cross-file consistency or style choices no linter
     can check belong in the project's **existing coding-standards home** — check first for
     `CODING_STANDARDS.md` or stack playbooks/project skills (for example `*-implement`) that
     Reviewers already read (`pr-reviewer` / `astra-review`). Route new judgement-call rules to that
     existing home instead of duplicating them into a new `CODING_STANDARDS.md`, and **never** into
     Builder prompts or overlays. Propose creating `CODING_STANDARDS.md` only when the repo has no
     existing standards home (and ask approval first).
   - **Navigation & context pointers:** when a lane burned turns hunting for a file, command, or
     convention, add a one-line context pointer naming the exact trigger branch — do not inline the
     document.
   - **Overlay & memory sediment:** audit `.astraler/project/overlays/*.md` (soft budget <=1,500
     words), `AGENTS.md`, `CLAUDE.md`, and `THOMAS-RESUME.md` for stale, contradictory, or no-op
     rules. Rewrite prohibitions as positive targets; date every claim and cite `as of <sha>` for
     claims about code; mark replaced rules `superseded`.
   - **Tool economy & information access:** streamline noisy commands or grant read-only access to
     missing diagnostics (dev logs, test DB, browser screenshots).
   - **Causes, not workarounds:** when a lane worked around a broken convention or script, propose
     fixing the convention before the next ticket.

3. **Present ranked candidates** (highest severity/leverage first). For each candidate state:
   - **Evidence:** ticket/lane, observed friction or refusal, exact file/log citation.
   - **Lever:** automated check / coding standard / pointer / sediment trim / tool-info / root-cause fix.
   - **Change:** exact target file or check and whether it is a one-way or two-way change.

4. **Apply only approved changes** (directly via Quick Builder for small project-plug fixes, or file
   a ticket for larger linter/CI/codebase work).

## Load-bearing principle

**Implementation carries the highest context pressure** (exploration, editing, debugging);
**Review carries the lowest** (a focused diff). Put mechanical rules in automated checks and
judgement-call standards in Review — keep `AGENTS.md`, `CLAUDE.md`, and Builder overlays lean.
