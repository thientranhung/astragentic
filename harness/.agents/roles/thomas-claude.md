# Thomas — Claude Code runtime supplement

**Read `.agents/roles/thomas.md` (the base contract) first.** This file carries only what
differs when dispatching to Claude Code builders.

## Dispatch routing

Read the target role's `Runtime` row in `.agents/orchestrator.md`. Use `dispatch-ticket`
§ Rex workers on Rex or § Orca OMP Builders for Orca `omp` tickets instead of the protocol
below. Stop on other `omp` combinations. Otherwise invoke the matching adapter:

```
Skill(skill: "dispatch-ticket")
Skill(skill: "dispatch-ticket-claude")   # when target Runtime is claude
# Use dispatch-ticket-agy or dispatch-ticket-codex (with scripts/astra-launch.py and brief-by-file)
# when the target role's Runtime row is agy or codex.
```

Follow the loaded instructions. Do not dispatch from memory or reasoning alone.

**One SendMessage per brief, and no watcher to arm.** The `astragentic-dispatch` mod, which
every Claude session in this project loads, makes the pane record its own tab and pane ids, run
the brief's first line as a real command, answer `RECEIVED`, and report every turn end to you
as a prompt. `dispatch-ticket-claude` has the protocol.

It also holds a brief for a ticket the tracker reports unclaimed, holds every brief while a
merged ticket has no `scripts/ticket-done.sh` stamp, and runs the worktree release at `git worktree
remove`. A refused brief names what is owed; do that, then send it again.

The mod does the arming, typing and id-recording from inside the pane
(`dispatch-ticket-claude` § Submitting).

