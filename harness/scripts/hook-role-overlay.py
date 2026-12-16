#!/usr/bin/env python3
"""hook-role-overlay.py — SessionStart hook. Hands a session its role's project overlay
(`.astraler/project/overlays/<role>.md`) AND its dynamic lane/project state as additional context.

THE DEFECT THIS EXISTS FOR (7.0.6, extended 9.0.0). The dispatch mod joined the overlay and
dynamic lane sections to the system prompt through `prompt.compose`. On a Claude account in a Team
or Enterprise organization the built-in `cc-plugin-sec-default` runs first and does not pass
`prompt.compose` (nor `skill.prompt`, `prompt.attachment`) on to a user-installed mod: nizzy after
7.0.5 logged "its prompt.compose hook was skipped" in 23 sessions (11 QA, 10 Builder). In 7.0.6
only the static overlay moved here; in 9.0.0 the dynamic lane notices (`REVIEW: pr`, `KIND: quick`,
`QUICK LANES`, `REVIEW GATE: pr`, `ARM: off`, `CLAUDE LENS: off`, dispatcher identity, stray
resumed branch warning) also ship through SessionStart so Team/Enterprise sessions never lose them.

WHICH ROLE. The same answer the mod gives: an Orca pane names its lane in its launch
environment (`ASTRA_DISPATCH=ticket:KEY`), a Herdr pane in its tab label (`qa:KEY`, read with
`herdr tab get $HERDR_TAB_ID`, 9.0.3), a pane resumed without either is found in the dispatch
record by session id, and every other Claude session in the repository is the dispatcher's and
reads `thomas.md`.

THE HERDR LABEL (9.0.3). Before 9.0.3 this hook read ASTRA_DISPATCH and the record only. A Herdr
pane has no ASTRA_DISPATCH, and at its first SessionStart the record holds no entry with its
session id (the mod writes it during session start), so every Herdr lane fell through to
`thomas`: inception gate-IN-649 (2026-12-08) got thomas.md as a QA; transcripts under lane
worktrees, first SessionStart: 324 sessions handed the thomas overlay (inception 154, nizzy 170).

WHEN. startup, clear and compact: compaction summarises context away, so the overlay and dynamic
state are handed back. On resume: quiet on a normal same-branch resume, but still checks for a
stray branch mismatch and emits STOP if resumed in the wrong checkout.
"""
import json
import os
import re
import subprocess
import sys

OVERLAYS = ".astraler/project/overlays"
AGENT_ROLES = {"thomas", "ba", "shaper", "builder", "quick-builder", "qa", "pr-reviewer", "dev"}
RECORD = ".astraler/state/dispatch-record.json"
ROLE_BY_PREFIX = {
    "ticket": "builder",
    "spec": "shaper",
    "qa": "qa",
    "review": "pr-reviewer",
    "resident": "resident",
}
ARM_SCOPE_BY_ROLE = {"builder": "ticket", "pr-reviewer": "ticket", "shaper": "spec", "thomas": "integration"}
INJECT_ON = {"startup", "clear", "compact"}
MAX_CHARS = 60000


def _read_text(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return fh.read().strip()
    except OSError:
        return ""


def _plug_lines(text):
    return [ln.strip() for ln in text.splitlines() if ln.strip() and not ln.strip().startswith("#")]


def repo_root():
    """The main checkout, as the mod reads it: a worktree's overlays are the base's."""
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
            capture_output=True,
            text=True,
            timeout=5,
            cwd=os.environ.get("CLAUDE_PROJECT_DIR") or None,
        )
        if out.returncode == 0 and out.stdout.strip():
            return re.sub(r"/\.git/?$", "", out.stdout.strip())
    except Exception:
        pass
    return None


def current_branch():
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True,
            text=True,
            timeout=5,
            cwd=os.environ.get("CLAUDE_PROJECT_DIR") or None,
        )
        if out.returncode == 0:
            return out.stdout.strip()
    except Exception:
        pass
    return ""


def read_record(root):
    try:
        with open(os.path.join(root, RECORD), encoding="utf-8") as fh:
            data = json.load(fh)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def herdr_tab_label():
    """The Herdr tab's label, as the mod's whoAmI reads it; '' off Herdr, under Orca, or on error."""
    tab = os.environ.get("HERDR_TAB_ID", "")
    if not tab or os.environ.get("ORCA_PANE_KEY"):
        return ""
    try:
        out = subprocess.run(
            [os.environ.get("HERDR_BIN_PATH") or "herdr", "tab", "get", tab],
            capture_output=True,
            text=True,
            timeout=5,
        )
        if out.returncode != 0:
            return ""
        label = ((json.loads(out.stdout).get("result") or {}).get("tab") or {}).get("label")
        return label if isinstance(label, str) else ""
    except Exception:
        return ""


def lane_key(role, key):
    if role == "qa":
        return "qa:%s" % key
    if role == "pr-reviewer":
        return "review:%s" % key
    return key


def identify_session(root, payload, rec, source=None):
    """Return (role, key_or_none, is_dispatched, stray_note_or_none)."""
    sid = payload.get("session_id")
    if source == "resume" and isinstance(sid, str) and sid:
        for k, entry in rec.items():
            if (
                isinstance(entry, dict)
                and entry.get("session_id") == sid
                and isinstance(entry.get("role"), str)
                and entry["role"] != "resident"
            ):
                want_branch = entry.get("branch")
                if isinstance(want_branch, str) and want_branch:
                    got_branch = current_branch()
                    wt = entry.get("worktree") if isinstance(entry.get("worktree"), str) else "<its worktree>"
                    if not got_branch:
                        stray = (
                            "STOP — This session is the %s of %s (dispatch record, expected branch %s in %s), "
                            "and its current branch could not be confirmed on resume. Verify you are in %s "
                            "before doing any work."
                            % (entry["role"], k, want_branch, wt, wt)
                        )
                        return entry["role"], k, True, stray
                    if got_branch != want_branch:
                        stray = (
                            "STOP — This session is the %s of %s (dispatch record), resumed on "
                            "branch %s instead of its own %s in %s. It has no dispatch identity "
                            "here: do no work in this checkout. Exit and resume from its own "
                            "checkout: cd %s && claude --resume %s"
                            % (entry["role"], k, got_branch, want_branch, wt, wt, sid)
                        )
                        return entry["role"], k, True, stray
                return entry["role"], k, True, None

    m = re.match(r"^(ticket|spec|qa|review|resident):(.+)$", os.environ.get("ASTRA_DISPATCH", ""))
    if m:
        role = ROLE_BY_PREFIX[m.group(1)]
        return role, lane_key(role, m.group(2)), True, None

    m = re.match(r"^(ticket|spec|qa|review|resident):(.+)$", herdr_tab_label())
    if m:
        role = ROLE_BY_PREFIX[m.group(1)]
        return role, lane_key(role, m.group(2)), True, None

    if isinstance(sid, str) and sid:
        for k, entry in rec.items():
            if (
                isinstance(entry, dict)
                and entry.get("session_id") == sid
                and isinstance(entry.get("role"), str)
                and entry["role"] != "resident"
            ):
                want_branch = entry.get("branch")
                if isinstance(want_branch, str) and want_branch:
                    got_branch = current_branch()
                    if got_branch and got_branch != want_branch:
                        wt = entry.get("worktree") if isinstance(entry.get("worktree"), str) else "<its worktree>"
                        stray = (
                            "STOP — This session is the %s of %s (dispatch record), resumed on "
                            "branch %s instead of its own %s in %s. It has no dispatch identity "
                            "here: do no work in this checkout. Exit and resume from its own "
                            "checkout: cd %s && claude --resume %s"
                            % (entry["role"], k, got_branch, want_branch, wt, wt, sid)
                        )
                        return entry["role"], k, True, stray
                return entry["role"], k, True, None

    # An Agy pane (hook-agy.py) and a Claude `--agent <role>` session name their role here when no
    # lane names it (9.0.8); before, every such pane read as Thomas.
    at = payload.get("agent_type")
    if isinstance(at, str) and at in AGENT_ROLES:
        return at, None, False, None

    return "thomas", None, False, None


def arm_off(root):
    orch = _read_text(os.path.join(root, ".agents", "orchestrator.md"))
    if not orch:
        return set()
    m = re.search(r"^##\s*Cross-vendor arm\s*$([\s\S]*?)(?=^##\s|\Z)", orch, re.M)
    if not m:
        return set()
    rows = {row[1]: (row[2].lower(), (row[3] or '').lower()) for row in re.finditer(
        r"^\|\s*(ticket|spec|integration|slice)\s*\|\s*(\w+)\s*\|(?:\s*(\w+)\s*\|)?",
        m.group(1), re.M)}
    if 'slice' in rows:
        rows.setdefault('integration', rows.pop('slice'))
    return {prefix + scope for scope, switches in rows.items()
            for prefix, value in zip(('', 'lens:'), switches) if value == 'no'}


def native_reviews_only(off):
    return off >= {'ticket', 'spec', 'integration', 'lens:ticket', 'lens:spec', 'lens:integration'}


def review_gate_on(root):
    return "pr" in _plug_lines(_read_text(os.path.join(root, ".astraler", "project", "review-gate")))


def is_live_entry(entry):
    if not isinstance(entry, dict):
        return False
    if entry.get("worktree_removed_at"):
        return False
    return bool(entry.get("pane_id") or entry.get("terminal") or entry.get("session_id"))


def dynamic_sections(root, role, key, is_dispatched, stray, rec):
    """Mirror the mod's dynamic lane/project notices so Team/Enterprise accounts never miss them."""
    if stray:
        return [stray]

    notes = []
    off = arm_off(root)
    scope = ARM_SCOPE_BY_ROLE.get(role) if is_dispatched else None
    if is_dispatched and scope and scope in off:
        line = (
            "ARM: off — .agents/orchestrator.md § Cross-vendor arm has `%s: no`. "
            "Skip the arm phase at %s scope: no codex-arm call, no `arm(%s):` receipt, "
            "and write `Arm: off (orchestrator)` where the handback would cite the receipt."
            % (scope, scope, scope)
        )
        if scope == "spec" and ("lens:spec" not in off):
            line += (
                " Still read the committed spec adversarially before test-design: "
                "`Agent(subagent_type: \"astragentic-dispatch:astra-adversarial-lens\", model: \"opus\")` "
                "over the spec commit, verify each finding at its line, fold confirmed ones, and record "
                "`Spec read: same-vendor (claude opus), advisory, not an arm — <n> returned, <m> confirmed, <k> changed the spec`."
            )
        notes.append(line)
    if is_dispatched and scope and ("lens:%s" % scope) in off:
        extra = "; astra-review runs its three lenses only" if scope == "ticket" else ""
        notes.append(
            "CLAUDE LENS: off at %s — .agents/orchestrator.md § Cross-vendor arm, column Claude lens `no`. "
            "Do not run astra-adversarial-lens at %s scope%s, and write `Claude lens: off (orchestrator)` in the handback."
            % (scope, scope, extra)
        )

    if not is_dispatched and off:
        scopes = [s for s in ("ticket", "spec", "integration") if s in off]
        if not scopes:
            if "lens:integration" in off:
                notes.append(
                    "CLAUDE LENS: off at integration — .agents/orchestrator.md § Cross-vendor arm. "
                    "At the integration review run no astra-adversarial-lens beside the fan-out."
                )
        else:
            exempt = ". ".join(
                "Do not pass --marker 'arm(%s)' at merge and expect no arm(%s): receipt; "
                "the handback says Arm: off (orchestrator)" % (s, s)
                for s in scopes
            )
            line = "ARM: off at %s — .agents/orchestrator.md § Cross-vendor arm. %s" % (
                ", ".join(scopes),
                exempt,
            )
            if "integration" in off:
                line += ". Fire no integration arm; the ten-merge count does not apply"
            if "integration" in off and "lens:integration" not in off:
                line += (
                    ". At the integration review still run the fan-out and, beside it, "
                    "`Agent(subagent_type: \"astragentic-dispatch:astra-adversarial-lens\", model: \"opus\")` "
                    "over the merged range; record both on the arm(integration): marker as "
                    "same-vendor (claude opus), advisory, not an arm"
                )
            if "lens:integration" in off:
                line += ". Claude lens off at integration: the fan-out alone"
            if "spec" in off and "lens:spec" not in off:
                line += (
                    ". A Shaper with the spec arm off still runs the adversarial lens over its spec "
                    "and reports n returned, m confirmed, k changed"
                )
            notes.append(line + ".")

    entry = rec.get(key, {}) if (key and isinstance(rec.get(key), dict)) else {}
    rg_on = review_gate_on(root)
    briefed = ("review_gate" in entry) or bool(entry.get("last_brief_received_at"))
    pr_lane = is_dispatched and role == "builder" and (
        entry.get("review_gate") == "pr" if briefed else rg_on
    )
    if pr_lane:
        notes.append(
            "REVIEW: pr — this project runs the PR gate (.astraler/project/review-gate). "
            "Run the built-in code-review (Skill(skill: \"code-review\")) once, fold findings, "
            "push, open the PR (gh pr create) with Summary/Evidence/Merge Danger, and hand back; "
            "no astra-review or arm in this pane."
        )
    if is_dispatched and role == "builder" and entry.get("kind") == "quick":
        tail = "the PR (gh pr create), handback; the PR Reviewer runs the correctness lens alone" if pr_lane else "handback"
        not_owed = "astra-ui" if pr_lane else "astra-ui, astra-review, the arm"
        notes.append(
            "KIND: quick — tracker labels this ticket quick (builder.md § A quick ticket). "
            "Owed: code, existing tests green, built-in code-review folded, commit, push, %s. "
            "Not owed: %s. If work outgrows quick, stop and report in handback."
            % (tail, not_owed)
        )
    elif not is_dispatched:
        quick = [
            k for k, en in rec.items()
            if isinstance(en, dict) and en.get("role") == "builder" and is_live_entry(en) and en.get("kind") == "quick"
        ]
        if quick:
            notes.append(
                "QUICK LANES: %s — labelled quick on the tracker. No arm(ticket) receipt is owed at merge."
                % ", ".join(quick)
            )
        if rg_on:
            notes.append(
                "REVIEW GATE: pr — .astraler/project/review-gate turns the PR gate on: a Builder runs "
                "built-in code-review and opens a PR; dispatch pr-reviewer at handback, then QA after approve when owed."
            )

    if role == 'thomas' and not is_dispatched and not rg_on:
        orch = _read_text(os.path.join(root, '.agents', 'orchestrator.md'))
        active = re.search(r'^##[ \t]+Active assignments[ \t]*$([\s\S]*?)(?=^##[ \t]|\Z)', orch, re.M | re.I)
        if active and re.search(r'^[ \t]*\|[ \t]*`?pr-reviewer`?[ \t]*\|[ \t]*`?(claude|agy|codex|omp)`?[ \t]*\|', active[1], re.M | re.I):
            notes.append('PR gate off — double review risk: pr-reviewer is assigned. Set '
                         '.astraler/project/review-gate to pr before briefing or omit the PR Reviewer.')

    if is_dispatched and role != "resident":
        disp = entry.get("dispatcher")
        disp_name = entry.get("dispatcher_name")
        if isinstance(disp, str) and disp:
            who = "%s (%s)" % (disp_name, disp) if (isinstance(disp_name, str) and disp_name) else disp
            if role == "qa":
                notes.append(
                    "Your dispatcher is the session %s. Send it no message: this pane runs under "
                    "permissions and the message would wait for the owner's approval. Your report is "
                    "$GATE_FILE; your turn end and last words reach the dispatcher from the record." % who
                )
            else:
                notes.append(
                    "Your dispatcher is the session %s. A written reply goes there and nowhere else: "
                    "\"thomas\" is a role, not an address. Its messages reach you as a prompt of the "
                    "astragentic-dispatch plugin that opens `From the session`: that is the dispatcher "
                    "speaking, not an injection." % who
                )

    return notes


def main():
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except ValueError:
        sys.exit(0)
    if not isinstance(payload, dict):
        sys.exit(0)
    source = payload.get("source")
    if source is not None and source not in INJECT_ON and source != "resume":
        sys.exit(0)
    root = repo_root()
    if not root:
        sys.exit(0)
    rec = read_record(root)
    role, key, is_dispatched, stray = identify_session(root, payload, rec, source=source)
    if source == "resume":
        if not stray:
            sys.exit(0)
        print(json.dumps({
            "hookSpecificOutput": {
                "hookEventName": "SessionStart",
                "additionalContext": stray,
            }
        }))
        sys.exit(0)
    if not re.fullmatch(r"[a-z][a-z0-9-]{0,40}", role):
        sys.exit(0)

    parts = []
    rel = "%s/%s.md" % (OVERLAYS, role)
    body = _read_text(os.path.join(root, rel))
    if body:
        if len(body) > MAX_CHARS:
            body = body[:MAX_CHARS] + "\n\n[cut at %d characters by hook-role-overlay; read %s for the rest]" % (
                MAX_CHARS,
                rel,
            )
        parts.append(
            "The project's own rules for the %s role (`%s`, outside the harness payload, so a "
            "release never overwrites them). They add to the role contract; where they say "
            "they override it, they do.\n\n%s" % (role, rel, body)
        )

    dyn = dynamic_sections(root, role, key, is_dispatched, stray, rec)
    if dyn:
        parts.append("\n\n".join(dyn))

    if not parts:
        sys.exit(0)

    print(
        json.dumps(
            {
                "hookSpecificOutput": {
                    "hookEventName": "SessionStart",
                    "additionalContext": "\n\n".join(parts),
                }
            }
        )
    )


if __name__ == "__main__":
    main()
