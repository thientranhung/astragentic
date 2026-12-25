# Adapt the Astraler harness into this project

You are the semantic installer for the release staged inside this repository. `install.sh`
changed nothing outside `.astraler/`. Your job: understand this project, integrate the
candidate, verify the result **by artifact**, and leave an auditable receipt.

**In OMP**, use the OMP route in `ADAPT-RUNTIME.md` beside this file. Its commands,
owner protections and validation rules supersede Claude-specific steps below.

Work autonomously where the evidence is sufficient. Take a genuine ownership conflict to the
owner rather than resolving it with an overwrite.

The payload also ships `astragentic-update-install`, the shared skill for future
version checks, installs and upgrades from the owner's natural-language request.
Keep its `.agents` and `.claude` copies identical when installing the payload.

## 1. Resolve the installation state

1. Read `.astraler/CANDIDATE` — call its value `<candidate>`.
2. Read `.astraler/releases/<candidate>/RELEASE-NOTES.md` **first — but only this release's
   section**: the file is ~97k words and 205 version headings, and reading it whole costs
   ~150k tokens of history that no role contract ever reads. `awk '/^# Astragentic <candidate>$/{f=1} f&&/^# Astragentic /&&!/<candidate>/{exit} f'`
   gets the section that owns this release's semantic intent, breaking changes and migration
   guidance — headings are LEVEL ONE (`# Astragentic 2.7.0`), which an earlier `## ` recipe
   here matched zero times, handing the agent an empty section and sending it back to the whole
   file. **Read further back whenever you are skipping releases**: migration steps accumulate,
   so an upgrade from 2.3.x to 2.7.0 must collect them from every heading in between. Only a
   single-step upgrade can stop at one section. Then its `VERSION`, `README.md`,
   the role contracts under `harness/.agents/roles/`, and the skills the contracts name.
   Load a skill's body when you need its contract, rather than preloading all of them.
3. Read `.astraler/state/applied-version` when present. A named `<previous>` makes this an
   upgrade: read that release's notes and use `.astraler/releases/<previous>/` as the
   baseline for a three-way comparison. No applied version means a fresh install. After an
   apply, `.astraler/astragentic.sh update` is the project's own answer to "which release is
   installed, which is newest, what changed" — point the owner at it rather than at this file.
4. **Read the live project before planning**: root instructions, existing agent
   configuration, dependency manifests, build and test commands, docs, git status, and any
   existing harness-derived files. Live project truth is evidence, not disposable output.

## 2. The three project documents — written with the owner, and verified

**Since 5.0.0 this package ships its whole method as `astra-*` skills** (`astra-grill-with-docs`,
`astra-ux`, `astra-to-spec`, `astra-to-tickets`, `astra-implement-with-tdd`, `astra-ui`,
`astra-review`); no external plugin is required or read. What a project still has to supply
before any phase runs are two documents the contracts read at session start:

1. **`docs/agents/issue-tracker.md`** — which tracker, and the pointer half (site, key, prefix);
   the adapter half lives in the shipped `github-` / `jira-` / `linear-issue-tracker` skill
   (step 7). Thomas's frontier query and every claim read it.
2. **`docs/agents/triage-labels.md`** — the label vocabulary a ticket carries. At least:
   `needs-triage` and `ready-for-agent` (readiness, Thomas promotes), `quick` and `full` (the
   kind, 4.6.0, the Shaper writes with three evidence lines).
The project's vocabulary is `GLOSSARY.md` (§ 5 seeds it), with `docs/adr/` and the PRD
(`docs/prd.md`) beside it; roles read those directly. `docs/agents/domain.md` is no longer
required (9.0.3: no role read it); an existing one can stay or go.

**Write them with the owner, in the pane where the owner speaks** (the BA's or Thomas's), from
what the tracker and the repo already show; ask only what neither shows. A project upgrading
from 4.x already has the three from the plugin's setup step: keep them, and add the
`quick`/`full` and readiness labels where missing.

4. **Verify the two files exist, by reading them.** A step that reported success and a
   step that produced files are different claims, and only the second one is checkable:

   ```bash
   ./check-requirements.sh .        # MACHINE + TARGET axes, exit 0 = both clean
   ```

   Or directly: `docs/agents/issue-tracker.md` and `docs/agents/triage-labels.md`.
   **A missing file after a step that reported success is the
   finding**; a tracker pointer must name a tracker that answers (step 6), so write it from
   what the tracker shows and read it back.

5. **Record the tracker's ticket prefix** in the instructions this project loads at session
   start (`AGENTS.md` or `CLAUDE.md`), beside its tracker pointer.
   `scripts/ticket-git-facts.sh` requires it and refuses to guess. Declare it once; where the
   project keeps both files, the other one points at it.

6. **Confirm the tracker is reachable** using whatever `issue-tracker.md` names, and that a
   ticket can carry an **assignee** and **blocking edges**. Those two fields are the
   coordination substrate: assignee is the claim that keeps concurrent Builders apart, and
   blocking edges are what the frontier query reads. A tracker missing either one is a
   finding for the owner, because the concurrency model rests on them.

   `.agents/tracker-contract.md` states all five requirements and what each tracker charges
   for them. Read it when the answer is not obvious.

7. **Keep `issue-tracker.md` to the pointer half; the adapter half is a shipped skill.**
   Freeform prose is where tracker mechanics accumulate: two projects moved tracker on the same
   day and each hand-wrote its own operating manual, independently, sharing nothing.

   Three adapters ship with this harness: `github-issue-tracker`, `jira-issue-tracker`,
   `linear-issue-tracker`. Where the project runs one of them, **keep the mechanics out of
   `issue-tracker.md` and leave the pointer set**:

   | Stays in `docs/agents/issue-tracker.md` | Moves to the adapter |
   |---|---|
   | which adapter to load · site, `cloudId`, repo or project key · the ticket prefix · the status→label or status→state map · what came from where and when · this project's own decisions | how to write a status · how to create an edge · which id an API wants · every trap that is the same for every project on that tracker |

   A shrunk file should read as WHY and WHERE with no commands in it. One measured example
   runs to 56 lines against a 227-line adapter.

   **Say in the file that the mechanics live in the named adapter**, so a later hand edit that
   re-expands the prose reads as the regression it is.

   Where the project runs a tracker no adapter covers, leave the freeform prose alone — that
   path exists for exactly this case.

## 3. Build an integration map

Classify candidate material before editing anything:

- **Reusable harness runtime** — role contracts, skills, scripts. Add or
  upgrade these.
- **Project-owned truth** — `AGENTS.md`, `CLAUDE.md`, `docs/` content, domain docs, ops
  skills, environment and deployment instructions. These stay the project's; wire them to
  harness context with a small marked reference where one is needed.
- **Project plugs — the project's answers, at a path no release writes.** `.astraler/project/`
  is project-owned and tracked in git; `install.sh` never touches it, so an upgrade cannot
  overwrite what the project declared. The harness states an obligation and the moment; the
  plug is the project's answer. Ten plugs are asked for (the last two only of a project with a
  user-visible surface):
  - **`cleanup-worktree.sh <worktree-path>`** — *what does a worktree allocate in this project
    beyond git, and what releases it?* A database, a port registration, a container, a broker,
    a lease on something shared. Write the release for THIS worktree only, never a
    project-level teardown (AST-115), and print what was released. A Compose stack is released
    with `down -v --rmi local`: `down -v` leaves the image the stack built, measured at 99
    images and ~48 GB on one machine, and `release-worktree-resources.sh` now refuses the stamp
    over it (AST-155). Never a machine-wide prune — build cache and anonymous volumes no
    worktree owns are the owner's to clear, so report them and leave them. A Compose stack
    every worktree shares (one test database all Builders use) carries the working_dir label
    of whichever worktree last started it, and the release would read it as that worktree's:
    list its project name, or a shell glob, one per line in
    `.astraler/project/shared-compose-projects`, and the release leaves it alone. A project whose worktrees
    allocate nothing writes one that says exactly that — an absent plug is reported as an
    empty socket by `scripts/release-worktree-resources.sh`, and an empty socket on a project
    that does allocate is the gap that produced 43 orphaned processes and 3,405 leftover
    databases in one night downstream. Make it executable. Record the answer in the receipt.
  - **`setup-worktree.sh <worktree-path>`** — *what must exist in a fresh worktree that git does not
    check out?* Installed dependencies, a virtualenv, generated code. The dispatch mod runs it after
    each `git worktree add`. The worktree sits under the base checkout, so a module lookup that misses
    in it can resolve upward to the base's copy: the tests then run the base's code and pass
    (measured 2026-12-25, a workspace monorepo). Prove it once: in a new worktree, resolve one internal
    package and read that its real path is inside that worktree. Exit non-zero on a partial install.
  - **`tracker`** (one line, not a script; 4.4.0) — *is this project's tracker one the package
    reads itself?* `jira <PROJECT-KEY>` makes `scripts/tracker.sh` read Jira through `twg`
    (the Teamwork Graph CLI, logged in once per machine) for every caller below, so a Jira
    project writes neither `tracker-state.sh` nor `tracker-status.sh`, and should delete the
    `unreachable -` plugs it wrote before 4.4.0: a plug wins over the declaration. Measured
    2026-10-24: `twg jira workitem get` 1.5 s, a 22-ticket JQL count 5.4 s, both native, no
    Rovo credit. `twg` absent or logged out reads as `unreachable`, exactly as before. Any other
    tracker writes the two plugs below and no declaration.
  - **`tracker-state.sh <ticket-id>`** — *how is this project's tracker read from a shell?*
    Print one line, `<state> <assignee-or-dash>` (e.g. `closed -`), using whatever reaches
    the tracker here: `gh issue view --json state,assignees` on GitHub, a Jira or Linear CLI
    or API token elsewhere. This is the tracker half of `scripts/ticket-done.sh`; without it
    the write-back after a merge is on the agent's word alone, which is exactly the half that
    drifted downstream (two tickets merged, still open, still assigned — found only because
    the owner asked). Where nothing in the shell can reach the tracker, write one that prints
    `unreachable -` and say so in the receipt. The state is ONE word: the consumers split on
    whitespace, so a status name with a space (`To Do`) must be mapped, not printed. On a Claude root the dispatch mod asks the same
    plug before every brief and refuses one for a ticket reported with assignee `-`, or state
    `closed` or `unclaimed`. A project whose claim is a status or a label prints `unclaimed`
    until it is set. `unreachable` and a failing plug skip the check rather than refuse.
  - **`ticket-done.sh <ticket-id>`** — *what does this project owe when a ticket closes?* A
    deploy trigger, a changelog line, a notification, a cache to invalidate. Nothing is a
    valid answer, written down. Runs from `scripts/ticket-done.sh` after the two checks above.
  - **`tracker-status.sh`** (no arguments) — *what does this project's pipeline look like right
    now, in a few lines a person can read?* Print a small table or a short list: open, in
    progress, whatever this tracker calls waiting-on-the-owner. `scripts/hook-tracker-status.py`
    runs it at session start and injects the output, so the counts are in context before anyone
    asks. On a Claude root the dispatch mod also puts its first table, as one line, on the
    dispatcher's band, read at session start, after a delivered Builder brief, after a merge,
    and on `/tracker-refresh`, never on the band's 30 s tick (owner's ruling, 2026-10-24). So
    `status-line.sh`, which does run every 30 s, should not query the tracker at all. Read-only: a session-start hook fires on every session with nobody watching, so it is
    the wrong place to push a board mirror — if this project needs a sync, its contract tells a
    role to run it. Keep it under a page; the hook truncates and says so, and a count that was
    cut off is worse than none. This plug serves requirement 5 of `.agents/tracker-contract.md`
    — the surface the OWNER reads without running a query — which is the requirement every
    project meets last, because no agent ever feels it missing.
  - **`not-a-skill.txt`** (a list, not a script) — *which skill-shaped words in this project's
    own documents are not skills?* One token per line, `#` comments allowed. Every project has
    them: a container name, a queue, a feature flag, written in backticks in a contract.
    `scripts/check-reachability.py` check 4 reads this file and adds it to the payload's own
    vocabulary; it never replaces it, so a project cannot silence the harness's words with it.
    Before 2.10.0 the only place to put such a token was the payload set inside that script,
    which the next release overwrites — the project redid the work every upgrade, and the
    error text told it to (`AST-132`). Absent is an empty socket. Measured on the first real
    project to run check 4: one Docker container name kept its reachability gate permanently
    red, and a gate that cannot go green is a gate people stop reading.
  - **`work-in-flight.sh`** (no arguments) — *is something heavy running right now?* Exit 0
    while a test suite, a build or a migration this project runs is in flight, 1 when nothing
    is; read a lock, a token, or `pgrep` for this project's runner. `scripts/herdr-watchdog.sh`
    asks before it sends `STUCK`: a pane that started a suite in the background and ended its
    turn reads `done` while the box burns, and pane state cannot tell that from a stall —
    seven false alerts in one shift downstream. Any exit other than 0 or 1 reads as in flight.
    Absent, `STUCK` fires on pane state alone; a project with no long-running verification
    declines it in the receipt.
  - **`design-spine`** (a list, not a script; 5.1.0) — *where is this project's written design
    standard?* One repo-relative path per line to the design philosophy files (a `DESIGN.md`,
    a token contract, a component guide), each committed on the base. The dispatch mod refuses
    a UI brief (one whose `FLOW:` names `astra-ui`) while the list is missing or a path is not
    on `HEAD`; `astra-ui` judges each surface against these files; `astragentic.sh doctor`
    counts the paths it finds. A project with no user-visible surface writes neither this nor
    the next plug and says so in the receipt. First adopters at this release: one project had
    two candidates (1211 and 235 lines, both under `docs/`) and none declared; the other had
    no design document at all.
  - **`anti-slop-skills`** (a list, not a script; 5.1.0) — *which skill does a Builder read
    before writing UI code?* One skill name per line; at least one must resolve to a
    `SKILL.md` under the project's `.claude/skills`, `.agents/skills` or the user's
    `~/.claude/skills`. The brief names it before `astra-ui` on the `FLOW:` line, the names that
    resolved are stamped on the record at the send, the pane records the call, and the merge
    gate refuses a UI ticket whose record carries the stamp and lacks the call. A lane dispatched
    before the plug existed carries no stamp and is not judged on it. The owner's
    house skill is `astraler-ui-anti-slop` (his my-skills repo, symlinked under
    `~/.claude/skills`); a project with its own rules names its own. Measured before this plug:
    a prose rule asking for the same read ran on 1 of 14 UI merges.
- **Runtime-specific** — every role runs on Claude Code, so Claude Markdown/YAML agents and
  skills stay Claude-native. The one other runtime is the optional junior under the Builder
  (`.agents/roles/junior-<runtime>.md`, `dispatch-junior`), named in `orchestrator.md`.
  **`.claude/skills/astragentic-dispatch/` is a Claude Code mod, not a skill**: it has a
  `.claude-plugin/plugin.json` and no `SKILL.md`. It is reusable runtime, so it lands at exactly
  that path and is committed. A worktree loads the copy on its own branch, and a pane with no
  mod is neither recorded nor watched. It has no `.agents/` twin and needs none: only Claude
  loads it.
- **Three advisory personas are payload.** `agents/astra-ui-lens.md`,
  `astra-slice-reviewer.md` and `astra-test-architect.md` under the dispatch plugin declare
  read-only subagent types reached from `astra-ui`, Thomas's slice gate and `test-design`. They
  add a read and never replace a step of the method; nothing to wire.
- **5.0.0 renames every flow skill.** A project coming from 4.x has the old names in its own
  layer: overlays (`.astraler/project/overlays/*.md`), `AGENTS.md`/`CLAUDE.md`, project rules.
  `mattpocock-skills:implement|tdd|code-review|grill-with-docs|to-spec|to-tickets` →
  `astra-implement-with-tdd` (one skill for implement and tdd), `astra-review`,
  `astra-grill-with-docs`, `astra-to-spec`, `astra-to-tickets`; `bmad-ux` → `astra-ui`;
  `astragentic-dispatch:bmad-sally|reviewer|murat` → `astra-ui-lens`, `astra-slice-reviewer`,
  `astra-test-architect`; `bmad-party`, `bmad-john|mary|winston|paige`, the plugin's `triage`,
  `wayfinder`, `to-questionnaire`, `ask-matt`, `research` have no replacement (0 calls measured).
  `.astraler/astragentic.sh doctor` lists every file in the project layer that still carries an
  old name, and exits 1 until none does. **Apply between lanes**: a Builder mid-ticket keeps the
  old brief prefix, which the 5.0.0 mod no longer recognises as a Builder brief, so finish or
  re-brief live lanes first. Then **turn the old plugin off for this project only**: `"enabledPlugins": {
  "mattpocock-skills@mattpocock": false }` in the project's `.claude/settings.json`; plugins are
  user-scoped and another project may still run on it, so never uninstall it machine-wide. The
  doctor (5.0.1) does not read that key as a retired name.
- **`.astraler/project/` is the project's layer, and a release never writes into it.** The
  plugs (`tracker-state.sh`, `cleanup-worktree.sh`, `work-in-flight.sh`, `tracker-status.sh`,
  `ticket-done.sh`, and since 2.20.0 `status-line.sh`, `watchdog-probe.sh`,
  `marker-kinds.json`, `marker-output-check.sh`, `marker-evidence-paths.txt`,
  `role-budgets.txt`) are the project's answers to questions the payload asks. Since 2.18.0 the
  same directory holds **overlays**: `overlays/<role>.md` is appended to that role's system
  prompt by the dispatch mod on every Claude session in the project, and
  `overlays/dispatch-brief.md` is appended to every brief the mod sends. A project's own rules
  — its test rhythm, its merge gate, its brief lines — belong there, so that no payload file has
  to be edited in place and the drift manifest can read empty. An overlay adds to the contract
  and never contradicts it; where it would, the contract wins and the conflict goes upstream.
  A junior pane loads no mod and reads no overlay.
- **Scaffold — written once, never overwritten.** `.agents/orchestrator.md` carries the owner's
  runtime and model choices. Write it on
  a FRESH install only. On an upgrade, leave the values alone and report any change in the
  table's shape for the owner to merge. A release that overwrites them silently reverts
  tuning the owner made deliberately, and the first sign is a dispatch failing on a model id
  they never chose (AST-041).
- **`.claude/settings.json` — owner-owned, but its HOOK SET is not tuning.** `install.sh`
  writes this file only when absent, because it carries owner-tuned Claude settings. The
  hooks inside it are a different thing: they are safety machinery the release ships, and a
  project that keeps its own copy silently keeps the hook set it had on the day it was
  installed. Measured 2026-09-02 on a 2.7.10 project: the release shipped four hook events,
  the project had three, `install.sh` printed `owner (kept — yours)`, and nothing anywhere
  said a hook was missing. So on an upgrade: **preserve every owner key and every hook the
  project added, and merge in any hook EVENT the release ships that the project has no entry
  for.** Report each one merged in the receipt. Never replace the file wholesale — that is
  how the owner's `enabledPlugins` and permission tuning would be reverted. Since 2.21.5
  `install.sh --apply` merges an event the project has never had by itself and names it; what
  it leaves you is an event a previous release shipped and the project lacks, which may be a
  deliberate removal — decide it, and **do it yourself**: a merge handed back to the owner as a
  to-do is the step that gets skipped (measured on a greenfield install, 2026-10-10).
- **Role contracts and their adapters** — `harness/.agents/roles/{thomas,shaper,builder,qa}.md`
  are runtime-neutral and are the single home for each role's phases. Role →
  runtime/model/effort/advisor lives in the owner-editable `.agents/orchestrator.md`; contracts carry
  no model IDs. On upgrade, preserve the owner's tuned row values and merge new rows or
  columns.

For an upgrade, compare previous upstream → live project → candidate:

- live matches previous upstream → safe to replace with the candidate;
- live diverged for project reasons → preserve the intent and merge the candidate's new
  behaviour semantically;
- the candidate supersedes a harness-owned file → remove it once you have confirmed the live
  file holds no unique project value and no references remain;
- ownership genuinely ambiguous → record the conflict and ask.

**Retiring an always-on rule is a POLICY change, not housekeeping.** Where an upgrade removes
a file the project loads every session — `.claude/rules/*.md` and anything equivalent — the
receipt gets an explicit line per rule: **re-homed to X**, or **dropped because Y**. Removing a
persona or a skill is housekeeping; removing an invariant is a decision, and one that reads as
a tidy-up in a diff. When 1.x dropped 0.14.0's rule tier, two invariants went
unnoticed until a project measured it — and a third survived only because that project had
already adopted it as its own (AST-048).

**Check for an ID-namespace collision.** This package's failure-mode ledger uses `FW-0xx`,
and that prefix is not reserved — a mature repo often keeps its own ledger using the same
shape. Grep the project's docs for `FW-0` and compare the IDs against
`.agents/memory/recurring-failure-modes.md`. Where any ID appears in both with
different meanings (one measured install collided on ten, including the payload's
most-cited `AST-032`), the numbers alone are ambiguous and the project's entry doc probably
routes all of them to one place.

Resolve it **by location, not by renumbering** — the ledger is append-only: record in the
project's entry doc that a citation resolves in the ledger belonging to the material that
carries it, harness citations in the harness ledger and project citations in the project's.
Report the collision and the rule in the receipt (AST-039).

**The project keeps its own ledger, and this is where it gets established.** Two ledgers is
the design, not drift: `.agents/memory/recurring-failure-modes.md` is PAYLOAD and a release
overwrites it whole, so a project entry written there is deleted by the next upgrade, in
silence. Confirm the project has a ledger of its own outside the payload — a mature repo
usually does — and if it does not, create one and name its path in the project's entry doc
beside the tracker and standards pointers.

**Then say which one is written to, in a file the agent loads at session start**, not in a
document it opens on demand. Read resolves in either; **writing is always the project's.** An
instruction that lives only in a load-on-demand doc is skipped, and only the owner notices
(AST-069) — a measured project ran a whole harness generation with the rule in place, in the
wrong file, and added zero entries.

Produce a concise map — add, update, merge, preserve, remove, and the questions that truly
block safe integration — before you edit.

## 4. Apply

**Before overwriting anything, list the payload paths the project has already written to.**
A project can author a file at a path the payload only starts shipping later — measured: a
project wrote its own `scripts/ticket-git-facts.sh`, the first payload carrying that path
arrived nine hours afterwards, and a bulk adaptation the next day replaced the file with a
version whose calling contract differed. The commit message named the script zero times, a
second adaptation passed over it undetected, and the failure surfaced twenty-two hours later
as a refused command. Neither side could see the collision when it was created: the project
checked for a payload owning that path and there was none yet. **The adapter is the only place
both files exist at once**, which makes this the only place the check can run.

```bash
CAND="$(cat .astraler/CANDIDATE)"; PAY=".astraler/releases/$CAND/harness"
( cd "$PAY" && find . -type f ) | sed 's|^\./||' | while read -r P; do
  [ -f "$P" ] || continue                    # new path, nothing to overwrite
  cmp -s "$P" "$PAY/$P" && continue          # identical, nothing to say
  echo "DIFFERS: $P"; git log --oneline -2 -- "$P"
done
```

Every `DIFFERS` line is decided and recorded in the receipt — taken, merged or preserved. The
list is short in practice (one measured project: eight paths, all owner-tuned — its
`orchestrator.md` and its role overlays, exactly the AST-041 set nothing else watches). A path
that appears here and is copied over without a receipt line is the defect above.

Integrate the smallest coherent result.

1. Keep project instructions and system truth intact. Mature project docs stay; harness
   content is referenced from them rather than replacing them.
2. Adapt generic placeholders to this project's real commands and boundaries **in
   project-owned files only**. The reusable payload stays generic.
3. Preserve runtime separation and the project's existing custom agents and skills. Merge
   upstream changes rather than multiplying near-duplicate files.
4. This run installs the operating harness. Product behaviour stays as it is, and pushing,
   merging or changing external services waits for the owner to ask.

Keep `/.astraler/state/lanes/rex/` out of Git for both Rex and Orca supervisor sessions.
Check `git ls-files -- .astraler/state/lanes/rex` is empty and `git check-ignore -q -- .astraler/state/lanes/rex/` succeeds.
If missing, propose this exact directory in `git rev-parse --git-path info/exclude` or the
project ignore rules; do not hide the whole state tree. Escalate tracked briefs or records
for owner review, never silently remove them. Rerun `--adapted` before dispatch.

**The installation has to be COMMITTED before any Builder can be dispatched**, and this is
the one commit to raise with the owner rather than leave for later. A git worktree contains
only tracked content, so an uncommitted payload is invisible inside every Builder worktree —
including the role contract its adapter tells it to read first (AST-036). Check the repo's
ignore rules for `.agents/` or `.claude/` patterns that would exclude the payload, propose
allow-list entries where needed, and prove the result:

```bash
# A worktree holds exactly HEAD's tree, so "visible in a worktree" is "in HEAD's tree"; no
# throwaway worktree (on a Claude root the mod refuses a /tmp worktree remove in a chained call)
git cat-file -e HEAD:.agents/roles/builder.md && echo OK || echo "PAYLOAD NOT VISIBLE"

# Every payload file, not one. A project that ignores `.agents/*` and un-ignores each skill by
# name swallows a skill the release adds for the first time, silently: it is on disk here and
# absent from every worktree. One file proves nothing about the others (measured downstream on
# a 76-file payload under exactly that allowlist).
CAND="$(cat .astraler/CANDIDATE)"
# A path through a symlinked skill directory is skipped: check-ignore refuses it outright, and
# its target is checked under `.agents/skills/` anyway.
( cd ".astraler/releases/$CAND/harness" && find . -type f ! -name .DS_Store ) | sed 's|^\./||' \
  | while read -r P; do [ -L "$(dirname "$P")" ] || echo "$P"; done \
  | git check-ignore --stdin --no-index && echo "IGNORED: the paths above never reach a worktree"
```

Report the outcome in the receipt. `PAYLOAD NOT VISIBLE` after the commit is a blocker, not a
detail: it means dispatch will silently produce contract-less Builders.

**Commit the applied release and the payload — not every release sitting under
`.astraler/releases/`.** Staging is cheap and abandoning a candidate is normal: a release can
be staged, superseded before anyone runs it, and never applied. `git add -A` sweeps those in,
and a project that upgrades often accrues megabytes of releases nobody ever ran, permanently,
in a history that cannot be trimmed without a rewrite. Measured once: two superseded
candidates, ~1000 files, entered history in a single upgrade commit.

So add paths, and know which release you are keeping:

```bash
CAND="$(cat .astraler/CANDIDATE)"
git add .agents .claude scripts .astraler/state .astraler/CANDIDATE .astraler/project
git add ".astraler/releases/$CAND" || true          # may be refused; the next line decides
git diff --cached --name-only -- ".astraler/releases/$CAND" | wc -l
```

**That count is the check, and it must be non-zero.** The obvious version of this step —
`git status --short ".astraler/releases/"`, reading "anything still listed was never
applied" — cannot fail: where a project's `.gitignore` excludes `.astraler/`, `git add`
refuses the path and `git status` then prints **nothing**, which reads as *everything
applied and committed* while not one file was staged. Measured on a real upgrade. A check
whose output is identical when the step worked and when it was impossible is AST-032, and
this file has now carried two of them.

**A zero is a finding, not a failure to route around.** Do not reach for `git add -f`: the
ignore rule is the project's, and forcing past it overrides a decision this package did not
make and does not ship. Record the outcome in the receipt instead — *applied release is on
disk only, excluded by the project's ignore rules* — so the owner can decide whether to
carve an exception. What must not happen is the receipt implying it was committed.

An unapplied release left untracked is the correct resting state — it costs disk, not
history, and the next run either applies it or the owner deletes the directory. **An
applied one left untracked is a different thing**: the notes and the prompt describing what
this upgrade meant to do exist on one disk and nowhere else.

**Upgrading to 3.0.0 or later: the fifth role is retired.** A row for it in `orchestrator.md`
(Active assignments and Fallback providers), its adapter files under `.claude/agents/`,
its tab-label convention and any `review-with-…` skill
copy the project kept are deleted, not merged; its spec gate is the arm the Shaper fires and its
slice gate is the arm plus the adversarial fan-out Thomas fires (`thomas.md` § Slice gate). Say
so in the receipt.

**Upgrading to 2.18.0 or later: the Active assignments table gains an `Advisor` column.** The
file is scaffold, so add the column yourself, keeping every existing cell: header `Advisor`,
then per row the release default (`fable` for an Opus row, `opus` for a Sonnet row), and report the rows in the receipt for the owner to retune. Until
the column exists the dispatch mod refuses every brief and `check-requirements.sh` reports
MISS; the cells themselves are never judged.

**Historical migration only — retiring the old Codex and OpenCode role layer.**
Apply only to confirmed legacy payload files and retired assignments, never active runtime
choices (including OMP), owner files or the separate Codex installation. Legacy paths:
`.codex/profiles/`, `.codex/agents/`, `.codex/hooks.json`,
`.opencode/`, the `-codex` and `-opencode` role supplements, the `dispatch-ticket-codex`,
`dispatch-ticket-opencode` and `codex-claude-arm` skills, and any `<role>.config.toml` (with its
copy under `$CODEX_HOME`) a pre-2.12.0 adaptation left behind. Confirm a replacement with the
owner for retired assignments and record the decision. The Codex
CLI stays: `codex-arm` still uses it.

## 5. Brownfield entry

On a repo with existing code, **two adoption-time skills** run once and each produces an
artifact the **owner reviews before it counts**. They are not in the payload: they ship beside
this file, in `adoption-skills/<name>/SKILL.md` of this release directory
(`.astraler/releases/<version>/`, `prompts/adoption-skills/` in the package), so no session
loads them after adoption. Read the file and follow it; do not copy it into `.agents/skills/`.
Thomas owns both as phases; run them in this order, because the first feeds the second:

1. **`adoption-skills/bootstrap-glossary`** → `GLOSSARY.md`, seeded from the terms the code
   already uses, every term citing the file it was read from and marked `UNREVIEWED` until the
   owner confirms it. The plugin reads this file from thirteen places, which is why it is the
   one bootstrap artifact that survived the 1.6.1 cull: everything else this package wrote had
   a producer and no reader.
2. **`adoption-skills/batch-triage`** — only where the repo arrives with an existing backlog.
   Its closures wait for the owner; its live tickets carry labels and blocking edges, which is
   what makes Thomas's frontier query meaningful on day one.

**Coding standards are the project's own, and they belong in a skill the project invokes** —
its implement playbook, or a sibling per language — not in a document. This package used to
write `docs/agents/standards.md` and shipped `extract-standards` to produce it. Both are gone
(AST-069's class): the plugin's Standards axis is told to find *"anything in the repo that
documents how code should be written"*, with no path and no directory, so a file written to
this package's own convention had no instruction pointing at it. **Where the repo has
standards, make sure something the reviewer loads points at them** — that pointer is the
mechanism, not the filename.

**Name the repo's rendering path, or record that it has none.** The Builder's contract
requires browser evidence for work that changes a user-visible surface, and QA's walk checks
for it, but the *tool* is the project's — a browser skill, a preview or dev command, a
storybook. Find what this repo already uses and **record it in the project's entry doc**
(`AGENTS.md` or `CLAUDE.md`), beside the tracker pointer — its readers are the Builder per
ticket and `dispatch-qa-walk`, and they load the entry doc, not a state file. A repo with a
UI and no way to render it is a finding worth stating plainly: every visual defect there
will reach the owner's screen first.

**Name where verification runs, and what is off limits, in the same entry doc.** Which stack an
agent verifies on — a local or per-worktree stack, and the command that says it is healthy —
and which environment is the customer's. Downstream, a walk pressed a button on production's
live provider account before any such rule existed; the owner's ruling afterwards was that
production is touched only after the same journey passed locally AND with permission for that
run, never carried from an earlier yes. Put it in `AGENTS.md` or `CLAUDE.md`, not only in
`.claude/rules/`: that directory is loaded by Claude Code alone, so a rule there binds the
Claude panes and no junior pane (AST-138).

**The standards pointer and the rendering path live in the entry doc**, for the same reason
the ticket prefix does: a fact goes where its reader already is. The glossary and triage
counts go to the owner in your handback; they have no later reader and do not need a file.

## 6. Validate by artifact

Run checks proportional to what changed:

- `git diff` — confirm unrelated project work is untouched;
- `bash -n` on shell scripts. **`scripts/check-reachability.py` is
  Python despite its extension** — `bash -n` on it exits 2 with `import: command not found`;
  run `python3 scripts/check-reachability.py .` instead;
- **`./check-requirements.sh . --adapted` passes both axes.** The `--adapted` flag is what
  makes the two `docs/agents/*.md` files REQUIRED rather than expected-absent; without it a
  repo with no harness at all still reports "All required checks passed";
- **`scripts/check-reachability.py` exits 0.** It enforces that every phase the method names
  is owned by exactly one contract, that every shipped skill is reached by something, and
  that every path, agent and profile a contract or skill names actually exists. A contract
  naming a file that does not exist is how the prior package failed, so this is a hard
  failure rather than a warning;
- **Populate the payload-drift manifest, then install the hook without destroying what is
  there.** Two failures were possible in the version of this step that named only a `>` write.
  `check-payload-drift.sh` exits 0 when `.agents/payload-drift-manifest.json` is absent, so a
  hook installed before the manifest exists watches nothing while looking installed — record
  every project-authored file at a payload-owned path FIRST, and prove the hook rejects a known
  drift before believing it. And a bare `>` replaces whatever `.git/hooks/pre-commit` the
  project already had: its linting, its secret scanning. Read the file before writing it, chain
  rather than overwrite, and where the project uses a hook manager (husky, lefthook, pre-commit)
  add an entry there instead of touching `.git/hooks` at all.

  **CHECK `git config core.hooksPath` FIRST — before husky, before lefthook, before anything.**
  It is the redirect git itself ships, it overrides `.git/hooks` ENTIRELY, and naming three
  third-party managers while omitting it is how a downstream agent installed a hook, proved it
  rejected drift, and had installed one git would never run. The project's real hook then
  refused the commit, which is the only reason anyone noticed. That is AST-102's shape —
  a mechanism that looks installed and is unreached — committed while installing the guard
  against it.

  **And where the project put its drift watcher somewhere the payload does not own, leave it
  there.** This payload keeps the watcher at `scripts/` and the manifest at `.agents/`, both
  payload-owned paths, so a release adaptation can replace the very mechanism that detects
  release adaptations overwriting things. One project moved both to `tools/` for exactly that
  reason and was right to. Adopt its layout rather than adding a second mechanism beside it.

  `.git/hooks` is not committable, so whatever you install repeats on every fresh clone. Say so
  in the project's entry doc. A project that declines the mechanism records that instead — an
  honest decline beats a hook that watches an empty manifest;

- **Wire the push gate as git's pre-push hook.** `scripts/pre-push-ticket-done.sh` refuses a push
  that lands a ticket's merge on the base branch without its ticket-done stamp. It is the gate;
  `hook-git-guard.py`'s push rule is an early reminder that does not read a line holding a heredoc,
  a `$(...)` or a `( ... )` (26% of one downstream day's commands). Resolve the hooks directory the
  same way as for pre-commit above, `core.hooksPath` first, and chain into an existing pre-push
  rather than replacing it: `scripts/pre-push-ticket-done.sh "$@"` with the hook's stdin. Prove it
  refuses: on a scratch clone, push an unstamped `Merge ABC-1: x` and watch it fail.
  `check-requirements.sh --adapted` reports the hook as MISS until it is wired. Two traps, both
  silent, found wiring it beside an existing pre-push gate. **Git sends the ref list on stdin
  once**: a second gate chained after one that read it gets nothing, refuses nothing, and the
  name-grep in `check-requirements` still passes. Read stdin once into a variable and feed each
  gate from a heredoc, not a pipe, because an `exit 1` inside a piped `while` only leaves the
  subshell. Run the gate that needs no network first, because a gate that exits 0 early when
  `gh` is missing skips everything after it. **An absolute `core.hooksPath` pointing at the
  main checkout makes every worktree run main's hooks**, so the gate takes effect only once it
  is merged to main, and one place can disable it for all;
- **A project that gitignores `.astraler/` must say so here.** `check-reachability.py` reads
  its ownership manifest from the staged release and hard-fails at check 0 when that
  directory is absent — so on a fresh clone of such a project the gate can never pass. Either
  commit `.astraler/state/applied-version` (it is one line and names no secret), or record in
  the project's entry doc that reachability runs only where the release is on disk. Leaving
  both unstated is the state that fails silently on someone else's machine;
- **`.astraler/CANDIDATE` and `.astraler/state/applied-version` agree**, or the difference is
  stated. CANDIDATE is written on every stage and applied-version only on a completed apply,
  and nothing compares them — so a staged-but-unapplied release, or an apply that stopped on
  conflicts, looks identical to a clean install from the outside. `cat` both; where they differ
  the project is mid-upgrade and must say which release its contracts actually are;
- **`scripts/docs-staleness-audit.sh` and `scripts/ledger-index.sh`**, in the same breath as
  the check above, whenever this run edited a contract, a skill or the ledger. The first
  measures word budgets and re-derives every number a document states about itself; the
  second regenerates the ledger index. Run all three or none — they catch different classes
  and a release that ran only the first shipped defects of the other two;
- referenced files exist, and project-owned entry docs carry no leftover placeholders;
- `AGENTS.md`, `CLAUDE.md` and the project's docs still express this project's truth rather
  than package defaults.

**Verify by reading the artifact, not by reading a summary of it.** A report saying a file
was updated is not evidence the file changed.

## 7. Record the receipt

Only after validation succeeds:

1. Create `.astraler/state/` when needed.
2. Write `<candidate>` to `.astraler/state/applied-version`.
3. `.astraler/astragentic.sh update --apply` has already **overwritten**
   `.astraler/state/ADAPTATION-REPORT.md` with this run's header (version, from, counts,
   deleted-upstream paths); add your lines under that header, in the same file. Never carry
   the previous receipt over: it lives in git history, and a receipt that appends accretes
   forever — one measured project reached 3,000 lines nobody read (AST-129). If you applied
   without the script, write the header yourself. It records **exceptions only** — each `DIFFERS` path and its decision, every `PENDING`
   and why, ownership conflicts, defects found in the candidate, and validation failures.
   And one line per project plug under `.astraler/project/` — `cleanup-worktree.sh`, `setup-worktree.sh`,
   `tracker-state.sh`, `ticket-done.sh`, `tracker-status.sh`, `not-a-skill.txt`,
   `work-in-flight.sh`, `design-spine`, `anti-slop-skills` — written (what it does) or
   declined (why) — an unrecorded plug is an empty socket the next session cannot tell from a
   considered one.
   A clean upgrade produces a receipt of a few lines, and that is the correct output, not a
   thin one. What has a recurring reader — the ticket prefix, the standards pointer, the
   rendering path, the project ledger path — goes in the project's entry doc (steps 2.4, 3
   and 5), never here: this file is where decisions are auditable, not where facts are
   looked up.

Where validation fails or a real ownership conflict is unresolved, leave `applied-version`
where it is, record the blocker, and return `PENDING`.

Finish with `APPLIED` or `PENDING`, the candidate version, the most important integration
decisions, and exact artifact paths.


