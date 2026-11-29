#!/usr/bin/env python3
"""hook-role-overlay.py — SessionStart hook. Hands a session its role's project overlay,
`.astraler/project/overlays/<role>.md`, as additional context.

THE DEFECT THIS EXISTS FOR (7.0.6). The dispatch mod joined the overlay to the system prompt
through its `prompt.compose` hook. On a Claude account in a Team or Enterprise organization the
built-in `cc-plugin-sec-default` runs first and does not pass `prompt.compose` (nor
`skill.prompt`, `prompt.attachment`) on to a user-installed mod: nizzy after 7.0.5, the runtime's
own notice "its prompt.compose hook was skipped" in 23 sessions (11 QA, 10 Builder), so a
project's own rules (27k for Thomas, 14k for the Builder) never reached those panes. Settings
hooks are not fenced: the git guard refused BA commands on the same account the same day.

ONE PATH, NOT TWO. The mod no longer adds the overlay file itself (its dynamic sections stay
there), so an account where both run reads the overlay once.

WHICH ROLE. The same answer the mod gives: a dispatched pane names its lane in its launch
environment (`ASTRA_DISPATCH=ticket:KEY`), a pane resumed without it is found in the dispatch
record by session id, and every other Claude session in the repository is the dispatcher's and
reads `thomas.md`.

WHEN. startup, clear and compact: compaction summarises context away, so the overlay is handed
back. Not resume: the resumed conversation already carries it.
"""
import json
import os
import re
import subprocess
import sys

OVERLAYS = ".astraler/project/overlays"
RECORD = ".astraler/state/dispatch-record.json"
ROLE_BY_PREFIX = {"ticket": "builder", "spec": "shaper", "qa": "qa", "review": "pr-reviewer",
                  "resident": "resident"}
INJECT_ON = {"startup", "clear", "compact"}
MAX_CHARS = 60000


def repo_root():
    """The main checkout, as the mod reads it: a worktree's overlays are the base's."""
    try:
        out = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
                             capture_output=True, text=True, timeout=5,
                             cwd=os.environ.get("CLAUDE_PROJECT_DIR") or None)
        if out.returncode == 0 and out.stdout.strip():
            return re.sub(r"/\.git/?$", "", out.stdout.strip())
    except Exception:
        pass
    return None


def role_of(root, payload):
    m = re.match(r"^(ticket|spec|qa|review|resident):(.+)$", os.environ.get("ASTRA_DISPATCH", ""))
    if m:
        return ROLE_BY_PREFIX[m.group(1)]
    sid = payload.get("session_id")
    if isinstance(sid, str) and sid:
        try:
            with open(os.path.join(root, RECORD), encoding="utf-8") as fh:
                rec = json.load(fh)
            for entry in (rec or {}).values():
                if isinstance(entry, dict) and entry.get("session_id") == sid \
                        and isinstance(entry.get("role"), str) and entry["role"] != "resident":
                    return entry["role"]
        except (OSError, ValueError):
            pass
    return "thomas"


def main():
    try:
        payload = json.loads(sys.stdin.read() or "{}")
    except ValueError:
        sys.exit(0)
    if not isinstance(payload, dict):
        sys.exit(0)
    source = payload.get("source")
    if source is not None and source not in INJECT_ON:
        sys.exit(0)
    root = repo_root()
    if not root:
        sys.exit(0)
    role = role_of(root, payload)
    if not re.fullmatch(r"[a-z][a-z0-9-]{0,40}", role):
        sys.exit(0)
    rel = "%s/%s.md" % (OVERLAYS, role)
    try:
        with open(os.path.join(root, rel), encoding="utf-8") as fh:
            body = fh.read().strip()
    except OSError:
        sys.exit(0)
    if not body:
        sys.exit(0)
    if len(body) > MAX_CHARS:
        body = body[:MAX_CHARS] + "\n\n[cut at %d characters by hook-role-overlay; read %s for the rest]" % (MAX_CHARS, rel)
    text = ("The project's own rules for the %s role (`%s`, outside the harness payload, so a "
            "release never overwrites them). They add to the role contract; where they say "
            "they override it, they do.\n\n%s" % (role, rel, body))
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "SessionStart",
                                             "additionalContext": text}}))


if __name__ == "__main__":
    main()
