---
name: dispatch-ticket-agy
description: "Agy (Antigravity CLI) dispatch protocol for Orca and Herdr hosts: resolves argv via scripts/astra-launch.py, keeps host commands literal, delivers briefs by file, isolates lane state from dispatch-record.json, and separates readiness, turn-end, and retirement. Pair with dispatch-ticket."
---

# Dispatch a ticket — Agy runtime

**Read `dispatch-ticket` for the shared protocol** (binding identity, worktree law, brief
contents, cleanup order). Use this skill whenever `.agents/orchestrator.md` sets a role's
`Runtime` column to `agy`. Builders load `.agents/roles/builder-agy.md` alongside
`.agents/roles/builder.md`.

## 1. Resolve argv and verify pre-dispatch

Resolve runtime argv from `.agents/orchestrator.md` using `scripts/astra-launch.py`; **keep
host commands (`orca`, `herdr`) literal**, never wrapped:

```bash
python3 scripts/astra-launch.py <role> --workspace <abs-worktree-path> --argv-only  # exact argv (starts with `agy`)
python3 scripts/astra-launch.py <role> --workspace <abs-worktree-path> --dry-run --json
```

Agy trusts folders by exact path, so each new worktree asked for trust again. With
`--workspace`, when that worktree's main checkout is already trusted, the argv gains
`--settings <file>` trusting the worktree for that session only (never saved to Agy's settings).
A worktree of an untrusted repository gets nothing and still asks.

Verify tracked payload exists in the new worktree before launching:

```bash
test -f <abs-worktree-path>/.agents/agents/<role>/agent.md || { echo "STOP: Agy adapter missing"; exit 1; }
test -f <abs-worktree-path>/.agents/roles/builder-agy.md   || { echo "STOP: builder-agy supplement missing"; exit 1; }
```

## 2. Launch and readiness (one host per session)

Create the worktree with `git worktree add -b <ticket-branch> <abs-worktree-path> <base>`
(**never** `orca worktree create` or `orca worktree activate`).

**Orca** (`ORCA_PANE_KEY` set; never run `herdr`):

```bash
orca terminal create --worktree "path:<base-checkout>" --title "<tab>" --json \
  --command "cd <abs-worktree-path> && <runtime-argv from scripts/astra-launch.py>"
# Record literal result.terminal.handle (e.g. term_...) — never $(...) at close time
orca terminal wait --terminal <handle> --for tui-idle --timeout-ms 60000 --json
```

If readiness returns `blockedReason: "agent-trust-workspace"` or `satisfied: false`: **STOP**
and ask the owner to trust the workspace/worktree before sending any brief.

**Herdr** (`HERDR_ENV=1`; never run `orca`): open a fresh tab/pane at `<abs-worktree-path>`,
pass the cwd gate (`herdr pane get <pane-id>`), then launch with `--kind agy` and only the
**flags after `agy`** following `--` (never repeat `agy`):

```bash
herdr agent start "<role>-<id-lowercased>" --kind agy --pane <pane-id> --timeout 60000 \
  -- <runtime-flags-after-agy>
herdr agent wait <agent-name> --timeout 60000
herdr agent read <pane-id>   # confirm state is `idle` or `ready` — NEVER `blocked`
```

`herdr agent wait` can return early on `blocked` (workspace trust or approval prompt); confirm
`idle` or `ready` before sending the brief, and STOP if `blocked`.

## 3. Brief delivery (brief-by-file)

Write the full brief OUTSIDE the worktree (e.g. `<repo-root>/.astraler/state/briefs/<id>.md`)
so `git status` stays clean and cleanup cannot erase it. Instruct the pane to read
`.agents/skills/astra-implement-with-tdd/SKILL.md` (or the phase's `SKILL.md` path) directly
by name or by file read (the slash first line is run by the Claude mod only), plus `.agents/roles/builder-agy.md` (for Builders),
`.astraler/project/overlays/<role>.md`, and the handback file path.

```bash
# Orca: two calls (text then Enter) to avoid >1,260-char drop and agent_prompt_blocked
orca terminal send --terminal <handle> --text "Read <brief-path> completely and carry it out." --json
orca terminal send --terminal <handle> --enter --json
# Herdr: single prompt call once readiness is confirmed idle/ready
herdr agent prompt "<role>-<id-lowercased>" "Read <brief-path> completely and carry it out."
```

## 4. State isolation, turn-end, retirement and recovery

- **State isolation:** **NEVER write to `.astraler/state/dispatch-record.json`** (Claude mod
  owns it). Record each Agy lane in `.astraler/state/lanes/<id>.md` (role, `agy`, host, literal
  handle or workspace/tab/pane IDs, worktree, branch, brief path, handback path, `write_set`).
  For Claude Thomas on Orca, before sending each brief write separate literal lines
  `runtime: agy`, `host: orca`, `dispatcher: <original ORCA_PANE_KEY>` and
  `handback: <absolute path in .astraler/state/lanes/>` in the lane. Use a fresh
  `<id>-r<N>-handback.md` per turn. Publish atomically. The 30 s bell signals a file, not success.
- **Separate three gates:** (1) **Readiness** (`--for tui-idle` satisfied / Herdr `idle` or
  `ready`, not `blocked`); (2) **Turn-end bell** (Orca `--for tui-idle`, Stop hook / `turn-end.sh`,
  or Herdr `scripts/herdr-watch-terminal.sh` / `herdr agent wait` + `blocked` check — a bell
  means paused, not done); (3) **Retirement** only after reading the verified handback, checking
  `git -C <abs-worktree-path> rev-parse HEAD` and `git status --short`, and confirming merge or
  owner-approved abandonment.
- **Retire in order:** close pane (`orca terminal close --terminal <literal-handle> --tab --json`
  or `herdr tab close <tab-id>` per `dispatch-ticket/CLEANUP.md`), run
  `scripts/release-worktree-resources.sh <abs-worktree-path>`, `git worktree remove <abs-worktree-path>`,
  `git branch -d <ticket-branch>`, `git worktree prune`, and delete `.astraler/state/lanes/<id>.md`.
- **Crash/cancel recovery:** inspect pane (`orca terminal show` / `herdr agent read`) and git
  state (`status --short`, `log --oneline <base>..HEAD`). Commits survive a crashed TUI: reopen
  a pane in the existing worktree with an updated brief naming `HEAD` and remaining criteria,
  updating `.astraler/state/lanes/<id>.md`. On cancel, run `scripts/release-worktree-resources.sh`
  before removing the worktree and releasing the tracker claim.
