---
name: codex-astra-review
description: "Review an Astragentic full-ticket increment for correctness, owner intent and project standards, then verify and route each finding."
---

# Three review axes

Commit first, then pin base/head/tree; review a committed head. Read the full ticket intent and applicable
project standards. Do not hide untracked or unstaged changes. Save the report and check the
reviewed artifact matches.

The Builder spawns `astragentic_reviewer` three times with `spawn_agent` from its own session, one
lens each, all three before reading any result, and collects them with `wait_agent`. A lens is a
helper, not a Herdr pane, and Thomas is not in the loop. If `spawn_agent` fails, write the exact
error and record coverage as incomplete. A local inspection never substitutes for a required lens.
Correctness is the built-in review: its message starts `Use $review-agent to review <base>..<head>`.
Intent maps every criterion and Must-not-change to actual test and behavior coverage.
Standards cites applicable project rules, excluding issues already enforced by lint, then reads
the module the change lands in whole: a responsibility added to a file or type that already holds
several, a helper re-implemented that exists elsewhere (search first), coupling across a boundary.
Caused by this change → a finding; pre-existing debt → a `refactor candidate` line (file, why),
deferred, listed under its own heading in the handback.
Helpers inspect only: no edits, no test runs, no recursive delegation. Each lens report ends
with `Findings: n`; for intent, each criterion not fully met, each one met at the wrong surface
and each verification gap counts one. If a required
lens cannot run, report incomplete coverage; do not label the result clean.

## On Orca: a lens is a child process

An Orca dispatched worker's preamble reads "Do only this task, yourself: no subagents or helper
workers unless the task asks" and defines helpers as `orca orchestration worker-start`. Under that
text this model emitted no `spawn_agent` call in 10 of 10 sessions (2026-11-10: 4 field workers on a Codex
project incl. a fresh 6.1.2 probe, 6 fixture runs), 4 of 4 without it the same hour; a task line
or an AGENTS.md rule saying the task asks for native sub-agents lifted it 0 of 4. So on Orca each
lens is one `codex exec` child run through `exec` from the worktree, all three started before any
report is read, the `-o` file being the lens artifact. The argv is encoded, never concatenated:

```python
argv = ["env", "-u", "ORCA_PANE_KEY",               # 6.1.4: the child must not wear the parent's pane, see below
        "codex", "exec", "--cd", worktree, "--model", model,
        "-c", 'model_reasoning_effort="' + effort + '"', "-c", "notify=[]",
        "-o", report_path, lens_message]            # lens_message as above, e.g. "Use $review-agent to review <base>..<head> …"
if permission_mode == "yolo":                       # the parent's recorded owner selection
    argv.insert(5, "--dangerously-bypass-approvals-and-sandbox")
```

`env -u ORCA_PANE_KEY` is not optional. The child inherits the parent's Orca hook variables, and
Orca's Codex hook (`~/.orca/agent-hooks/codex-hook.sh`, keyed on `ORCA_PANE_KEY`) then posts the
child's SessionStart, prompt and Stop as the parent pane's: on a Codex project (2026-11-10, 6.1.3)
three children ending at 08:06:12/27/41Z while the parent kept working to 08:09:36Z produced two
"Worker stopped without reporting" escalations whose last output was a child's review report.
Measured on a fixture with a fake hook port: child with the inherited key, 3 POSTs (`SessionStart`,
`UserPromptSubmit`, `Stop`); child under `env -u ORCA_PANE_KEY`, 0 POSTs, same READY answer.

Measured on a fixture under the full preamble (2026-11-10): 2 of 2 children answered; 1 of 1
`$review-agent` child pinned base and head and named a planted defect at `stats.py:3`. A child
reaches the provider itself: measured under `danger-full-access` only; a `network_access: false`
sandbox is chưa đo. A child that exits non-zero or writes no report is a failed lens: quote its
stderr, record coverage as incomplete.

Number findings by lens. Verify each at its line, including callers/guards and whether
the unwanted state is reachable. Assign high (data loss/security/silently wrong result),
medium (broken behavior or verification gap), low, false, or undecidable with needed
evidence. Severity is impact, not fix cost. Group surviving shared root causes while
keeping per-axis verdicts. Missing-test claims require searching and reading tests.
For removed tests, independently reconcile the behavior-retirement inventory against
production behavior and replacement assertions. For validation, compare actual command
receipts to the BASE-owned scoped obligation map; do not infer a required guard ran
because a nearby lint command passed. For interface changes inspect executable wiring
and generated consumers, not only the package that declares the interface.

Route unambiguous in-scope defects to patch and rerun covering checks; ambiguous owner
intent to decision_needed; pre-existing or undecidable findings to explicit defer, each with its
severity and whether it has happened (the row, log line or report) or `not observed`.
Do not defer a verified defect introduced by this change. Record every disposition.
Finish with, per axis, the lens's `Findings: n` and how many took each route (a count short of n
goes back to triage), and artifact identity. Quick tickets
need correctness review only. A failed lens is not zero findings.
