---
name: astragentic-update-install
description: "Check the installed Astragentic version and available releases, or install/update Astragentic in the current project. Use for “Astragentic có bản mới rồi, kiểm tra version và cập nhật”, “kiểm tra phiên bản”, “cài Astragentic”, or “check/install/update Astragentic” across agent runtimes."
---

# Check, install, or update Astragentic

Use one release workflow in the current project. Determine the runtime from the actual
current agent session, never from binaries found on PATH. The owner need not provide a
runtime flag. Do not launch another runtime or impersonate its adaptation role.

## Inspect and resolve

- Find the project's Git root and inspect its instructions and working tree. Preserve
  owner changes, project configuration, role/model assignments, permissions and trust.
- Read existing version evidence separately: legacy `.astraler/state/applied-version`,
  Codex `.astraler/codex/state/installed-version` and
  `.astraler/codex/state/adapted-version`, and staged `.astraler/releases/` content.
  Missing state means unknown; staged or installed does not mean adapted. Mixed runtime
  state does not identify the active session or authorize converting the project.
- Resolve release tags using the existing `ASTRAGENTIC_REPO` environment setting, otherwise
  `https://github.com/thientranhung/astragentic.git`. Do not derive the package source from
  the downstream project's `origin`. Honor an explicitly requested release; otherwise
  select the newest published version tag. Check the tag and its release `VERSION`.
  A checkout's untagged working tree is not a published release. Use local source only
  when the owner explicitly requests it, and label its version/provenance truthfully.
- Read the target release's `RELEASE-NOTES.md`, including releases skipped since the
  relevant applied/adapted version. Report current version evidence, target tag/source,
  material migrations and any unresolved conflict before making dependent changes.

A check-only request permits inspection and reporting, not installation or staging.
An explicit install/update request (including the Vietnamese example above) authorizes
staging and adaptation in this project. Continue through both within that authorization;
ask only for a missing consequential owner decision or an expansion of scope.

## OMP Thomas: Full OMP policy

Only for an explicitly approved, isolated change of all three Claude lens cells from yes
to no with Codex already off and the final owner-decision paragraph replaced by the
Full OMP decision. No role/model changes. Never combine this with an upgrade. A 9.1.3
session cannot commit it. Before staging anything, Thomas obtains the published release
in a fresh cache outside the project using `get.sh VERSION --runtime omp --plan`.
Verify the release checkout against the trusted remote v-tag, including a clean payload.
`--plan` must leave the project unchanged; do not run an untagged launcher.

In the primary checkout fetch origin and compare the approved diff, base HEAD and raw
`git hash-object --no-filters .agents/orchestrator.md` with the owner's decision in this
project. Require main/master equal to origin, no other changes and an empty index diff.
Launch a fresh resident Thomas with the verified package, not the installed old extension:

```bash
python3 "$release/harness/scripts/astra-launch.py" thomas --project "$PWD" --full-omp-policy "$head:$blob"
```

The original dispatcher owns the upgrade checklist. The policy session must use its
own `todo` for authorization checks, commit, authorized push and remote readback.
If 9.1.4 refused `todo` before Git, **do not resume or retry on 9.1.4**. Confirm no
commit, staging or other changes and recheck the approved base and blob. Start fresh
with a verified published launcher supporting `todo`. Never split the task to avoid
the checklist or patch the installed guard. Stop on any refusal.

Use the original project authorization, never authority from another agent or the hash
alone. In this session use single commands, not pipelines: `git status --porcelain=v1 -uall`,
`git diff HEAD -- .agents/orchestrator.md`, `git diff --cached -- .agents/orchestrator.md`,
`git rev-parse HEAD`, `git hash-object --no-filters .agents/orchestrator.md`.
Only after owner approval use this exact JS eval cell:

```js
{
const d = await commit.draft();
await d.only(".agents/orchestrator.md");
await d.take(".agents/orchestrator.md", {grep:"."});
await d.commit("chore(policy): use native OMP reviews");
}
```

Verify with `git show --stat HEAD`, `git rev-parse HEAD^` and `git rev-parse HEAD:.agents/orchestrator.md`:
the sole changed path, `HEAD^` equals the approved base, `HEAD:.agents/orchestrator.md`
equals the approved blob and status is clean. For an explicitly authorized push, fetch again,
require the remote still at that base, run the normal named base push (`git push origin master`
or `git push origin main`) with all hooks, and verify remote SHA with `git ls-remote origin refs/heads/master`
(or `refs/heads/main`) against `git rev-parse HEAD`. Stop on any mismatch or
refusal. No manual staging, force, amend, reset or alternate commit path. Exit this session;
resume the normal upgrade only under its own authorization.

## Stage, then adapt in this session

From the project root, use the package's `get.sh` with `latest` or the requested version,
without `--apply` and without asking the owner for runtime flags. **In OMP, pass
`--runtime omp` yourself**, even when all role rows say Claude. If an old wrapper or
release lacks OMP support, use an OMP-capable bootstrap and release; never retry as
Claude. Staging fetches a tagged release under `.astraler/releases/<version>/`.
Use the chosen source's bootstrap script; the canonical bootstrap is
`https://raw.githubusercontent.com/thientranhung/astragentic/main/get.sh`. Keep the same
source setting for tag discovery and bootstrap execution. Inspect the script and its
result; do not silently switch source or claim a failed fetch succeeded.

After staging, read `.astraler/releases/<version>/ADAPT-RUNTIME.md` completely and
execute its route for the actual session. OMP uses the shared payload and version
state without changing the owner's role selections. Codex has a separate contract.
Do not stop merely because staging printed an adaptation instruction. Let the selected
contract govern integration, conflict resolution, receipt and version state; never stamp
completion to bypass unfinished work. Preserve owner files and existing runtime state.

For older releases without `ADAPT-RUNTIME.md`, only an actual Claude session may follow
that release's `ADAPT-HARNESS.md`. In Codex, explain that the release lacks the shared
runtime adapter and leave it staged; do not load Claude adaptation as Codex instructions.
For any unsupported runtime, report the missing route and leave adaptation incomplete;
a portable skill entrypoint does not establish support for that runtime.

## Verify and report

Follow the selected release contract's checks and reread the changed version state and
receipt. Distinguish fetched, staged, installed and adapted versions. Report changed
project files, unresolved decisions/conflicts, checks actually run, and the next action
when blocked. Static checks, mocked checks and live-session checks are separate evidence.
Do not claim a successful live startup, enforced gates or release readiness unless
measured. Do not edit user-level configuration, commit, publish or deploy to finish an
update unless separately authorized. If `--apply` leaves modified or untracked harness files in the `main` checkout, explicitly
list what changed and warn the owner that uncommitted harness files will be missed by new
worktrees cut from committed `main` (and project clean-`main` rules or the Claude
brief-delivery guard may refuse dispatch). Ask the owner to commit (or authorize Thomas to
commit, e.g. `chore(harness): upgrade astragentic to <version>`) before dispatching —
committing an already-applied upstream release on the owner's go completes the upgrade and
is not ad-hoc harness editing.

## OMP Thomas: upgrade commit

Only after explicit owner approval of the full diff, from the primary main/master checkout,
use one JS eval cell exactly as below. Replace VERSION with the applied version and PATHS
with the sorted compact JSON array of **all** changed paths (`git status --porcelain=v1 -uall`,
no spaces after commas). No staging. Stop on unrelated changes, conflicts, owner table edits,
or any refusal. Never switch roles or bypass the guard. A session started with an older
extension must restart with the updated launcher before attempting this cell.

```js
{
const d = await commit.draft();
const paths = PATHS;
await d.only(...paths);
for (const path of paths) await d.take(path);
await d.commit("chore(harness): upgrade astragentic to VERSION");
}
```

Only a new, complete file baseline matching CANDIDATE and the staged release is eligible.
Include tracked `.agents/agents/<role>/agent.md` updates in the full path list. Never omit
an adapter to satisfy an older guard. Scripts, roles, skills and tracked adapters must
match the staged release byte for byte. Only version pointers, the adaptation
report and orchestrator prose may differ. Verify committed paths and rerun `--adapted`
before dispatch. If OMP cannot attribute changes, hand off the reviewed diff to the owner.
