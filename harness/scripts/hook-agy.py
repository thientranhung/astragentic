#!/usr/bin/env python3
"""The Claude-lane hooks, run for an Agy (Antigravity CLI) pane.

Agy 1.5.28 runs hooks listed in a custom agent's frontmatter (`hooks: [hooks.json]`), so each role
adapter under .agents/agents/<role>/ carries one that calls this script with its role. Measured on
a scratch workspace (9.0.8): PreToolUse fires for `run_command` with `toolCall.args.CommandLine`
and `cwd` = the workspace; the hook's own cwd is the agent's folder; HERDR_PANE_ID reaches it;
`{"decision":"deny","reason":…}` blocks the call; ANY other stdout, `{}` included, also blocks
(empty reason), so an allow prints nothing; a crash or a non-zero exit lets the call run
(fail-open); a SessionStart `injectSteps` systemMessage reaches the model.

Before 9.0.8 an Agy pane ran with none of this: no git guard, no project overlay (nizzy
2026-12-10, Thomas and Builder on Agy; on Claude the guard denied 35 lines there in 7 days).

  PreToolUse run_command  -> hook-git-guard.py with the Claude payload shape, agent_type = role
  PreToolUse write/edit   -> refused for pr-reviewer (Claude launches it with
                             --disallowedTools Edit,Write; on Agy --yolo has no tool denial)
  SessionStart            -> hook-role-overlay.py; its additionalContext becomes a systemMessage

Usage (from .agents/agents/<role>/hooks.json): hook-agy.py --role <role>
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
NO_WRITE_ROLES = {"pr-reviewer"}


def claude_hook(script, payload, cwd):
    try:
        r = subprocess.run([sys.executable, os.path.join(HERE, script)], input=json.dumps(payload),
                           capture_output=True, text=True, timeout=25, cwd=cwd if os.path.isdir(cwd) else None)
        return json.loads(r.stdout) if r.stdout.strip() else {}
    except (OSError, ValueError, subprocess.SubprocessError):
        return {}


def deny(reason):
    print(json.dumps({"decision": "deny", "reason": reason}))
    sys.exit(0)


def main():
    role = sys.argv[sys.argv.index("--role") + 1] if "--role" in sys.argv[:-1] else ""
    try:
        d = json.load(sys.stdin)
    except ValueError:
        sys.exit(0)
    if not isinstance(d, dict) or not role:
        sys.exit(0)
    ev = d.get("hookEventName")
    cwd = d.get("cwd") or os.getcwd()
    sid = "agy-%s" % (d.get("conversationId") or "")
    if ev == "PreToolUse":
        call = d.get("toolCall") or {}
        name = call.get("name")
        if role in NO_WRITE_ROLES and name in ("write_file", "edit_file"):
            deny("a %s pane never edits files: a finding goes on the PR as a comment, and the Builder "
                 "changes the code (astragentic hook-agy)." % role)
        if name != "run_command":
            sys.exit(0)
        cmd = str((call.get("args") or {}).get("CommandLine") or "")
        out = claude_hook("hook-git-guard.py", {"hook_event_name": "PreToolUse", "tool_name": "Bash",
                                                 "tool_input": {"command": cmd}, "cwd": cwd,
                                                 "agent_type": role, "session_id": sid}, cwd)
        hso = out.get("hookSpecificOutput") or {}
        if hso.get("permissionDecision") == "deny":
            deny(str(hso.get("permissionDecisionReason") or "refused by hook-git-guard"))
        sys.exit(0)
    if ev == "SessionStart":
        out = claude_hook("hook-role-overlay.py", {"hook_event_name": "SessionStart", "source": "startup",
                                                    "cwd": cwd, "agent_type": role, "session_id": sid}, cwd)
        ctx = (out.get("hookSpecificOutput") or {}).get("additionalContext")
        if ctx:
            print(json.dumps({"injectSteps": [{"systemMessage": {"systemMessage": ctx}}]}))
        sys.exit(0)


if __name__ == "__main__":
    main()
