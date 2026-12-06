# Builder — Codex runtime supplement

**Read `.agents/roles/builder.md` first.** This file carries only what differs when a Builder
runs on Codex (`codex`). It is self-contained for Codex sessions.

## Brief and skills

- **The brief arrives by file outside the worktree.** Read the brief file named in your launch
  prompt and fetch the ticket before opening or editing source files.
- **Read flow skills directly from disk.** Flow skills set `disable-model-invocation: true`, so
  Codex will not expand them automatically from a slash line. Read
  `.agents/skills/astra-implement-with-tdd/SKILL.md` directly at session start (and
  `.agents/skills/astra-ui/SKILL.md` when the brief's `FLOW:` names a UI pass).
- **Load the project overlay yourself.** If `.astraler/project/overlays/builder.md` exists, read
  it at session start; it adds project-specific rules without overriding `.agents/roles/builder.md`.

## Permissions and git

- Codex `"workspace-write"` sandbox mode blocks `.git/index.lock` and git commits in linked
  worktrees. Run only with the owner-authorized permission mode passed by dispatch; if a git
  write is refused by sandbox policy, stop and report the block to Thomas rather than working
  around it or editing user-level Codex config.
- Check `git branch --show-current` before every commit; you are the sole writer in your
  worktree.

## Pre-PR self-review

Before running `gh pr create` (or handing back without the PR gate), commit your changes and run
Codex's built-in review engine against the ticket's base:

```bash
codex review --base <base>
```

- Fold every verified finding, re-run the brief's `Validation:` commands, and commit before
  pushing.
- **Do not fan out three internal review lenses with `spawn_agent`.** Under the PR gate, the PR
  Reviewer runs in its own separate pane over the opened pull request.

## Handback

- **Commit and push before ending your turn** (and run `gh pr create` on first handback under the
  PR gate). Uncommitted work disappears when the worktree is removed.
- **Write the structured handback file** to the exact path named in your brief: PR number (when
  PR gate is on), branch, final SHA, acceptance criteria results, `Validation:` commands and
  outputs, `codex review` summary, browser evidence or named skip, `Junior:` line, and anything
  reported rather than changed.
- **Never touch `.astraler/state/dispatch-record.json`.** Never manufacture external dispatch
  state, skill invocation receipts, review verdicts, or completion markers.
