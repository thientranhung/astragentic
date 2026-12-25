# Cleanup reference

Companion to `dispatch-ticket`. Read when the Builder has handed back, before removing a
worktree, branch, tab or workspace. The stopping is yours, in the order below, on every
runtime. On a Claude root `scripts/hook-git-guard.py` refuses a removal while a dirty tree, a
live process or a bound broker remains; it releases nothing.

## 1-shot merge, write-back and cleanup

Once an independent `pr-reviewer` approved the exact `HEAD` SHA and `Validation:` is green, run
the 1-shot helper instead of piecemeal shell calls:

```bash
scripts/astra-merge.sh <ticket> --pr <n> [--worktree <path>] [--terminal <handle> | --tab <id>]
```

It merges the PR, runs frontier write-back (`scripts/ticket-done.sh`), releases and removes the
worktree, deletes the branch, and closes the dispatched terminal/tab.

**Self-close guard:** never pass your own `$ORCA_TERMINAL_HANDLE`, `$HERDR_TAB_ID`, or
`$HERDR_PANE_ID` to `orca terminal close`, `herdr tab|pane close`, or `scripts/astra-merge.sh`.
Both the Claude dispatch mod and `scripts/hook-git-guard.py` refuse self-close, and
`scripts/astra-merge.sh` verifies the target is not your own session before closing.

## Review and cleanup

The Builder pushes and returns the artifact. Under the PR gate, an independent `pr-reviewer`
approval at `HEAD` authorizes merge via `scripts/astra-merge.sh`; without the PR gate, Thomas
reads the real diff and decides merge. A settled Herdr status does not authorize cleanup: capture the final transcript and
verify the merge or an explicit owner-approved abandonment first. Herdr refuses to close the
last tab in a workspace, so resolve the topology first (Orca: `ORCA.md` § Cleanup, one handle, no workspace):

```bash
herdr tab list --workspace <returned-workspace-id>
herdr pane list --workspace <returned-workspace-id>
```

- Another tab remains: `herdr tab close <tab_id>`, with `tab_id` read from this ticket's entry
  in `.astraler/state/dispatch-record.json` (never your own `$HERDR_TAB_ID` or `$HERDR_PANE_ID`). On a Claude root the mod refuses the close while
  the pane is mid-turn, which means the Builder is still working. After the worktree removal
  the release has reaped the Builder and herdr has usually closed the tab: not-found is expected.
- The ticket tab is last AND the inherited `workspace_managed_by_root=true` AND no owner
  resource or active ticket remains: `herdr workspace close <returned-workspace-id>`.
- The ticket tab is last and ownership is false, missing or ambiguous: STOP, record the
  survivor and ask whether to close or retain it.

Re-list the workspace and confirm the pane is absent before removing the checkout.

## Two checks before removing a worktree

Both must pass; failing either is STOP.

**Check 1: uncommitted work.** `git status --short` inside `<worktree-path>`. Non-empty output
is work that exists only on disk and that removal deletes silently. Report the file list and
ticket id to the owner and wait: commit and continue, or discard explicitly.

**Check 2: the receipts the ticket owes.** When the arm is on for tickets:

```bash
<repo-root>/scripts/check-simplify-markers.sh <base> <head> --marker 'arm(ticket)'
```

Exit 0 is green. Exit 1 prints one `STOP:` line per reason. A ticket labelled `quick`, or any
ticket with the ticket arm off, owes no receipt and is not checked (`MARKERS.md`). A superseded
receipt is green. The counts are a filter, not a verdict: read the bodies.

## Release, remove, verify

Release the worktree's resources BEFORE removing it: anything bound to the directory (a
process by cwd, a resource named from the path) cannot be matched once it is gone. Scope
everything to THIS worktree. What a worktree allocates beyond git is the project's: it
declares its release step at `.astraler/project/cleanup-worktree.sh`, which the script runs
after reaping processes and names as absent when missing. The script also refuses the stamp
while a Compose stack rooted in the worktree still holds a container, a labelled volume or
the image it built (`down -v` leaves that image; `down -v --rmi local` does not). It deletes
nothing. Never answer a leak with `docker system prune`, `docker volume prune` or `docker
builder prune`: each is machine-wide.

```bash
# 1. processes first; matched by real cwd as a path prefix, never by argv. Run it from the BASE checkout,
#    after the ticket's pane is done: it kills every process rooted there, the pane's session too, and
#    refuses a caller standing inside the worktree. A Builder never runs it; it kills its own pids.
scripts/release-worktree-resources.sh <worktree-path>   # stamps the path on a clean run;
                                                        # hook-git-guard.py refuses removal without it
# 2. then the worktree, then the branch
git worktree remove <worktree-path>
git branch -d <ticket-branch>
# 3. prune, and verify; this is the post-condition
git worktree prune
git worktree list; git branch --list '<ticket-branch>'   # both must be gone
```

On a Claude root the mod runs the release itself at `git worktree remove`
(`dispatch-ticket-claude` § Cleanup). Never `rm -rf` a worktree: it leaves the registration,
and a stale `.git/worktrees/<name>/` makes the next `add` refuse.

`git branch -d` refuses after a squash merge. Confirm the work is on the base with
`git log <base> --oneline --grep '<ticket-id>'`, then `-D` and record the ticket id as the
reason. `-D` without that confirmation is for an owner-approved abandonment only.

Close only what this dispatch created. Cleanup is complete when the Herdr tab, the worktree
and the branch are retired and step 3 shows them gone, or an exact retained-state reason is
recorded for each survivor.
