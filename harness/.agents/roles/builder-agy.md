# Builder — Antigravity (Agy) runtime supplement

**Read `.agents/roles/builder.md` first.** This file carries only what differs when a Builder
runs on the Antigravity CLI (`agy`). It is self-contained for Agy sessions.

## Brief and skills

- **The brief arrives by file outside the worktree.** Read the brief file named in your launch
  prompt and fetch the ticket before opening or editing source files.
- **Read flow skills directly with `read_file`.** Flow skills declare `disable-model-invocation:
  true`, so Agy will not auto-expand them from a slash line. Read
  `.agents/skills/astra-implement-with-tdd/SKILL.md` directly at session start (and
  `.agents/skills/astra-ui/SKILL.md` when the brief's `FLOW:` requires a UI pass). Do not rely on
  global `mattpocock-*` skills; use the project's `.agents/skills/` copies.
- **Load the project overlay yourself.** If `.astraler/project/overlays/builder.md` exists, read
  it with `read_file` at session start; it adds project verification rules without overriding
  `.agents/roles/builder.md`.

## Build and verify

- Implement every acceptance criterion cleanly, run the brief's `Validation:` commands via
  `run_command`, and add or update tests requested by the brief or project overlay.
- Check `git branch --show-current` before every commit; you are the sole writer in your
  worktree.

## Pre-PR self-review

Agy 1.5.24 has no built-in review CLI command. Before running `gh pr create` (or handing back
without the PR gate):

1. Commit your current implementation so `git diff <base>...HEAD` reflects the full change.
2. Run a read-only `research` subagent via `invoke_subagent` to inspect `git diff <base>...HEAD`
   against the ticket's acceptance criteria, edge cases, leftovers/dead code, and `Validation:`
   results — or perform that structured diff check directly if subagent invocation is unavailable.
3. Fold every verified finding, re-run the brief's `Validation:` commands, and commit before
   pushing.

## Handback

- **Commit and push before ending your turn** (and run `gh pr create` on first handback under the
  PR gate). Uncommitted work disappears when the worktree is removed.
- **Write the structured handback file** to the exact path named in your brief: PR number (when
  PR gate is on), branch, final SHA, acceptance criteria results, `Validation:` commands and
  outputs, pre-PR review summary, browser evidence or named skip, `Junior:` line, and anything
  reported rather than changed.
- **Never touch `.astraler/state/dispatch-record.json`.** That state file is owned externally;
  never fabricate review receipts, skill invocation records, or completion markers.

## Runtime boundaries

- Agy has no Advisor consultation and no `isolation: "worktree"` fork syntax. Stay within Agy's
  native tools (`read_file`, `write_file`, `edit_file`, `run_command`, `search_web`,
  `manage_task`, `invoke_subagent`) and end your turn cleanly once pushed and handed back.
