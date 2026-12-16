# Set up the staged Astragentic release

This is the common install/update entrypoint for the agent currently helping the
owner. Continue the requested setup after staging; do not ask the owner to copy
another prompt or select a CLI flag when the session already identifies its runtime.

Read the project's active instructions and Git status. Resolve the release from
this document's directory, check its VERSION and the project candidate pointer,
and read the relevant release notes (including skipped migrations on upgrade).
If the candidate changed since this prompt was issued, report that mismatch before
applying. Preserve project changes, owner configuration and the other runtime.

Select from your actual session identity, not from installed binaries, existing
Claude files, model names or the tool used to launch a terminal:

- **Claude Code:** read `ADAPT-HARNESS.md` beside this file and execute its existing
  workflow. No changes to the Claude adaptation contract are implied by this router.
- **OMP (Oh My Pi):** use the shared release, not the Codex adapter. Follow the
  OMP steps below, even if the project still assigns every role to Claude.
- **Codex:** from the target Git root, run the selected release's `install.sh` with
  the target root and `--runtime codex` to stage its Codex candidate. This flag is
  an internal adapter detail, not an extra step for the owner. Read the resulting
  `ADAPT-HARNESS-CODEX.md` and execute it. Do not load the Claude adaptation or role
  contracts. Keep legacy applied-version untouched; Codex has separate file and
  semantic adaptation receipts.
- **Agy (Antigravity CLI):** uses the same default staged release under
  `.astraler/releases/<version>/` (`bash install.sh <target> --apply`, no separate
  runtime flag). Read `RELEASE-NOTES.md` and `ADAPT-HARNESS.md` beside this file for
  project adaptation, preserving owner files (`.agents/orchestrator.md`,
  `.claude/settings.json`) and project overlays (`.astraler/project/overlays/`).
  Run Agy-appropriate prerequisite checks (`agy --version` and
  `.astraler/astragentic.sh doctor`, verifying `.agents/agents/<role>/agent.md` and
  `.agents/skills/`) rather than failing on the Claude CLI check inside
  `check-requirements.sh --adapted` on an Agy-only machine. Never write Claude-only
  dispatch mod receipts (`.astraler/state/dispatch-record.json`).
- **Another runtime:** inspect whether this release ships a self-contained adapter
  for that runtime. If absent, report that gap and leave the installed harness
  intact. A portable update skill does not make unsupported runtime contracts work.
  If identity genuinely cannot be established, ask only which runtime is intended.

The shared `astragentic-update-install` skill is shipped in the selected payload.
Ensure it is installed/discoverable through the runtime's supported skill location.
Newly installed skills may need a new session. Finish with the selected release,
actual changes, preserved choices, validation results, report path and remaining
steps. A download or successful file copy alone is not completed adaptation.

## OMP setup

1. Work from the target Git root. Read `ADAPT-HARNESS.md` beside this file for
   the shared project and tracker requirements, three-way decisions, project
   plugs, Git hooks, worktree visibility and artifact checks. These OMP steps
   override its Claude-specific instructions and historical runtime migrations.
   Preserve existing role/runtime/model/effort/advisor rows, Junior, review arms,
   overlays, Claude settings and Codex state. Report hook gaps or schema changes
   for an owner decision. Installing from OMP does not switch roles or hosts.
2. Set `release=".astraler/releases/$(cat .astraler/CANDIDATE)"` after verifying
   its version. Unless already applied, run `bash "$release/install.sh" . --runtime omp --plan`,
   review local differences and skipped migrations, then, for an authorized install
   or upgrade, `bash "$release/install.sh" . --runtime omp --apply`. Never retry
   without the flag. Exit 3 or `.astraler/state/apply-incomplete` means partial
   apply: reconcile each conflict against both releases before completing the file
   apply. Stop on unresolved conflicts; never stamp over them.
3. Complete project integration and run `.astraler/astragentic.sh doctor --runtime omp`,
   `python3 scripts/check-reachability.py .` and
   `bash scripts/check-requirements.sh . --runtime omp --adapted`. Use the same
   runtime flag for prerequisite checks before adaptation. Keep the shared gates:
   missing evidence, including a required Claude-only check, remains blocking for
   the operation it guards. Do not launch Claude, forge dispatch, skill, review
   or merge receipts, or treat a Rex answer as a gate pass.
   Verify `/.astraler/state/lanes/rex/` is ignored and untracked per ADAPT-HARNESS before dispatch.
4. `applied-version` is the shared **file** baseline, not adaptation proof. Keep
   that baseline after a clean copy. Record actual decisions and checks in
   `.astraler/state/ADAPTATION-REPORT.md` per §7. Mark unresolved checks `PENDING`;
   only report successful adaptation after validation. Ask before committing or
   dispatching. An uncommitted payload is not available in new worktrees.
   For an owner-approved OMP Thomas commit, follow `astragentic-update-install` § OMP Thomas:
   upgrade commit. Rerun `--adapted` after committing; never waive the committed-file check.
