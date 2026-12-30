#!/usr/bin/env python3
"""hook-git-guard.py — PreToolUse guard for Bash git commands.

WHY A SCRIPT, NOT AN INLINE HOOK COMMAND. The body this replaces was a single shell line
crammed into settings.json: unreadable, unrunnable by hand, untestable — and it sat dormant
across releases while looking installed (AST-102). This one runs standalone:

    echo '{"hook_event_name":"PreToolUse","tool_name":"Bash",
           "tool_input":{"command":"git add -A"}}' | python3 scripts/hook-git-guard.py

WHY .py AND NOT .sh. Until 3.1.0 `check-reachability` was Python behind a `.sh` name, and the
cost showed up twice: an adaptation step telling operators to run `bash -n` on it, and a
downstream merge gate that parsed it as shell and went red on every release fold. A file is
named for what runs it.

WHY TOKENS, NOT REGEXES. The first version matched regexes against the raw command string. A
cross-vendor pass proved that form is bypassable and over-broad in the same breath:
`/usr/bin/git add -A` and `git -c k=v add -A` slipped through, while
`printf '%s' "rm -rf .claude/worktrees/x"` was denied for containing the words. A guard that
misses the real thing AND blocks the harmless one teaches its operator to route around it,
which is worse than no guard. So: tokenize, split on shell operators, inspect argv. Quoted
data is an argument, never a command, and can no longer trigger a rule.

WHAT THIS GUARD DOES NOT DO — IT NEVER ACTS. A PreToolUse hook runs while permission is still
being decided, so anything it changes is a side effect of a command that may yet be refused.
The first version ran `git worktree prune` and killed brokers from here. It no longer does:
every rule below either denies with the exact command to run, or says nothing. The doing lives
in `dispatch-ticket/CLEANUP.md`, which is the contract on every runtime; this file is a second
layer under it on a Claude root.

AMBIGUITY IS NOT A FINDING. A token carrying an unresolved `$VAR` or a substitution cannot be
judged. Those are logged and allowed. A guard that fires on what it cannot resolve trains the
operator to disable it.

WHAT THIS GUARD CANNOT DO, STATED RATHER THAN DISCOVERED. It is an accidental-misuse lint, not
a boundary. Three adversarial gates each found a fresh way through, and the third concluded the
matcher was not converging; the answer was to shrink its claim rather than grow its rules. It
now recognises ONE shape — simple commands separated by unquoted operators — and stays silent
on anything containing a substitution, heredoc, comment, reserved word, wrapper or interpreter.
Silence there is the design, not a gap: a coverage claim that is not true is worse than none.

HOW MUCH THAT SILENCE COVERS, MEASURED. On one downstream day's log, 84 of 319 commands (26%)
held a heredoc, a $(...) or a ( ... ) and were not read at all, and the only push this guard
existed to stop went out inside a heredoc. "Lint" here means one command in four unseen, not
"catches most". So the push rule is no longer this file's: scripts/pre-push-ticket-done.sh runs
as git's pre-push hook and sees the exact refs. This guard still says it early, when it can.

That count read the raw line. A `(` inside a quoted string is data, not a subshell, and no
longer takes the line out of scope (`_outside_quotes`); measured on a hook log, 20 of 126 base
pushes were unjudged and 13 of the 20 carried only a `(` in an echo string. `$(` and backticks
inside double quotes still refuse the line, because they still execute.

That is why the contract is `dispatch-ticket/CLEANUP.md` and this file is a second layer under
it. Claude Code is the registered runtime (`.claude/settings.json`). A junior pane on another
runtime (dispatch-junior) is not covered: it sends a different tool name, so this hook never
sees its commands. Hooks may also be disabled or untrusted, so every Builder must still get
the ordering right. If a rule matters,
it belongs in the contract first and here second.

CONTRACT (verified against Claude Code hooks documentation, 2026-08-28):
  - settings.json `matcher` matches the TOOL NAME and is a string; filtering the command is
    this script's job.
  - The event arrives as JSON on STDIN, carrying `tool_name` and `tool_input.command`.
  - A deny is printed as
      {"hookSpecificOutput":{"hookEventName":"PreToolUse",
       "permissionDecision":"deny","permissionDecisionReason":"..."}}
  - Printing nothing and exiting 0 means "no decision": the normal permission flow runs.
"""

import hashlib
import json
import os
import posixpath
import runpy
import re
import shlex
import subprocess
import sys
from datetime import datetime, timezone

# ONE FILE PER MACHINE, OUTSIDE /tmp (6.1.8). /tmp is emptied at boot, so the log this package's
# counts are taken from began three minutes after the last restart. Every writer (this guard,
# the two SessionStart hooks, tracker.sh, the dispatch mod, the inline commands in
# settings.json) resolves this same path; HARNESS_HOOK_LOG overrides it, as selftest does.
LOG = os.environ.get("HARNESS_HOOK_LOG") or os.path.join(
    os.path.expanduser("~"), ".local", "state", "astragentic", "harness-hook-events.log")


def log(kind, cmd):
    """AST-102 is the entry about a hook that looked installed and never ran. Without a record
    of invocations, 'we saw nothing' and 'it never fired' are the same observation.

    One event is one line: newlines in the command are flattened (24,908 of 181,221 lines in one
    machine's log had no timestamp, most of them the tail of a command written raw). It cannot
    raise: a lone surrogate in the command is written escaped, not as a UnicodeEncodeError."""
    try:
        os.makedirs(os.path.dirname(LOG) or ".", exist_ok=True)
        with open(LOG, "a", encoding="utf-8", errors="backslashreplace") as fh:
            fh.write("%s hook-git-guard %s | %s\n"
                     % (datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                        kind, re.sub(r"[\r\n]+", " ", str(cmd))[:120]))
    except Exception:
        pass


def changed_paths(limit=20):
    """The paths `git status` reports changed or untracked, for a refusal that names what to
    stage instead. Measured downstream (4.1.0): 71 of 167 sweeping-add refusals were followed by
    the identical command, retyped; a refusal that lists the paths is one the next call can obey.

    The list is SHELL TEXT the agent will run, so every name is shell-quoted and the command
    carries `--`: a filename is not a flag and not code. The arm on 4.1.0 planted a file named
    `$(printf INJECTED)` and the unquoted form ran it (4.2.0). NUL-delimited porcelain, so a
    name with a newline or a quote survives the parse too."""
    try:
        r = subprocess.run(["git", "status", "--porcelain", "-z", "--untracked-files=all"],
                           capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.SubprocessError):
        return ""
    if r.returncode != 0 or not r.stdout:
        return ""
    paths = []
    fields = r.stdout.split("\0")
    i = 0
    while i < len(fields):
        rec = fields[i]
        i += 1
        if len(rec) < 4:
            continue
        status, name = rec[:2], rec[3:]
        if "R" in status or "C" in status:
            # a rename carries the ORIGINAL name as the next NUL field; the new name is `name`
            i += 1
        paths.append(name)
    if not paths:
        return ""
    quoted = " ".join(shlex.quote(p) for p in paths[:limit])
    more = "" if len(paths) <= limit else " … (+%d more)" % (len(paths) - limit)
    # `--literal-pathspecs`: a name is not a pathspec either. The arm's probe named a file
    # `:(glob)*` and `git add -- ':(glob)*'` expanded it over the whole tree (pass 2).
    return " Changed now: git --literal-pathspecs add -- %s%s" % (quoted, more)


# Git's global options before the subcommand, `-C <dir>` and `-c k=v` with their argument: a
# pattern that skipped only dash-words let `git -C /x push origin main` through a BA pane
# (planted 2026-11-26, 3 of 3 allowed).
GIT_PRE = r"\bgit\s+(?:(?:-C|-c)\s+\S+\s+|-[^\s]+\s+)*"
# Opening or driving another pane. Herdr and Orca both: a BA pane was allowed
# `orca terminal create` and `orca worktree create` (planted 2026-11-26) while herdr was refused.
# Messaging stays open: across 46 BA and Quick sessions in two projects (measured 2026-11-26),
# one BA sent and checked messages with `orca orchestration send|check`, the Orca SendMessage.
REX_DISPATCH = (r"\bastra-rex\.py\s+dispatch\b|\brex\s+(?:-\S+\s+\S+\s+)*"
                r"(?:window\s+new|new|run|split|send(?:-key)?)\b")
DISPATCH = (REX_DISPATCH + r"|\bherdr\s+(?:agent\s+start|pane\s+run|command\s+run)\b"
            r"|\borca\s+(?:terminal\s+(?:create|split|send)|worktree\s+create"
            r"|orchestration\s+(?:dispatch|worker-start|run-create|task-create))\b(?!\s+(?:--help|-h)\b)")
# 7.0.0: the PR Reviewer judges a Builder's PR and never writes the repository; `gh pr review`
# and `gh pr comment` (its verdict and its findings) are not in the forbidden list below.
READ_ONLY_ROLES = {"ba", "pr-reviewer", "qa"}
# 7.0.6: the words are matched as subcommands, not as text. A nizzy BA pane was refused
# `git merge-base --is-ancestor` (3 times, 2026-11-29) and `git worktree list` (3 times,
# 11-12..28), each refusal killing the whole script it sat in; the dev gate already read them
# as queries (5.x). `merge-tree`, `stash list|show`, `worktree list` and `tag -l|--contains`
# write nothing.
READ_ONLY_FORBIDDEN = re.compile(
    GIT_PRE + r"(?:add|rm|mv|restore|clean|switch|checkout|commit|push|merge(?![\w-])|rebase|cherry-pick|revert|am|apply|"
    r"stash(?!\s+(?:list|show)\b)|worktree(?!\s+list\b)|"
    r"reset|branch\s+-[dDm]|"
    r"tag(?!\s+(?:-l|--list|--contains|--no-contains|--points-at|--merged|--no-merged)\b))\b"
    r"|\bgh\s+pr\s+(?:create|merge|close|edit|ready)\b"
    r"|\b(?:ticket-done|astra-merge)\.sh\b"
    r"|" + DISPATCH)
ROLE_MARKER_DIR = os.environ.get("ASTRAGENTIC_ROLE_MARKER_DIR", "/tmp")

# THE QUICK BUILDER (4.3.0): an owner-opened pane for a small change on the owner's word, with
# no ticket and no loop. Measured downstream, 30 days: six commits to the catalog data files,
# each paid for as a full Builder ticket (median $19.5, 1.2 h of pane time) to run a tool that
# already existed. 4.4.0 dropped the declared write-set (`quick-paths`) on the owner's ruling
# (2026-10-24: too much ceremony; quick judges its input). What stays is the git shape: its own
# ops/* branch, a fast-forward onto main, no force, no rewrite, no dispatch.
# 4.6.0 renamed the agent `quick-builder` (the ticket kind `quick` took the bare word); the old
# name stays recognised, because an upgrade reports a dropped adapter and does not delete it.
QUICK_ROLES = {"quick", "quick-builder"}
QUICK_BRANCH = re.compile(r"^ops/[A-Za-z0-9._-]+$")
QUICK_FORBIDDEN = re.compile(
    r"\bticket-done\.sh\b"
    r"|" + DISPATCH +
    r"|\bgh\s+pr\s+(?:merge|create)\b"
    r"|" + GIT_PRE + r"(?:rebase|cherry-pick|revert|stash|am|apply|filter-branch|replace)\b"
    r"|" + GIT_PRE + r"reset\s+(?:-[^\s]+\s+)*--hard\b"
    r"|" + GIT_PRE + r"push\b[^\n;&|]*(?:\s--force\b|\s-f\b|\s--force-with-lease\b|\s--delete\b|\s-d\b|\s--mirror\b)"
    r"|--no-verify\b")
QUICK_UNREADABLE = re.compile(r"\bgit\s+(?:-[^\s]+\s+)*(?:commit|merge(?![\w-])|push|worktree|checkout|switch|branch|add|rm|mv)\b")


def quick_gate(cmd):
    """Deny (and exit) when a quick pane's command leaves its lane; return when it is fine."""
    hit = QUICK_FORBIDDEN.search(cmd)
    if hit:
        deny("a quick pane never runs `%s`: it commits on an ops/* "
             "branch, fast-forwards main, pushes, and stops. History rewrites, force pushes, "
             "PR merges, dispatch and ticket-done.sh are Thomas's or a ticket's." % hit.group(0).strip(), cmd)
    cmds = simple_commands(cmd)
    if OUT_OF_SCOPE and QUICK_UNREADABLE.search(cmd):
        deny("this line holds a heredoc, a substitution or a subshell around a git command, which "
             "this guard cannot read, and a quick pane is judged on every git command it runs. "
             "Write the git step as its own plain line (`git commit -F <file>` for a long message).", cmd)
    for argv in cmds:
        if not argv or posixpath.basename(argv[0]) != "git":
            continue
        # global options, remembering -C for the directory the command acts in
        i, gitdir = 1, None
        while i < len(argv) and argv[i].startswith("-"):
            if argv[i] == "-C" and i + 1 < len(argv):
                gitdir = argv[i + 1]; i += 2; continue
            if argv[i] in ("-c",) and i + 1 < len(argv):
                i += 2; continue
            i += 1
        if i >= len(argv):
            continue
        sub, rest = argv[i], argv[i + 1:]
        if sub == "merge":
            refs = [a for a in rest if not a.startswith("-")]
            if "--ff-only" not in rest or len(refs) != 1 or not QUICK_BRANCH.match(refs[0]):
                deny("a quick pane merges exactly `git merge --ff-only ops/<slug>`: one branch of its "
                     "own, fast-forward, so main never gains a merge commit or a branch the owner did not see.", cmd)
        elif sub == "push":
            words = [a for a in rest if not a.startswith("-")]
            remote = words[0] if words else "origin"
            refs = words[1:] if len(words) > 1 else []
            # THE BASE IS THE REMOTE'S HEAD, NOT THE WORD "main" (5.1.1). A master-based project's
            # quick pane could fast-forward master and never push it (inception, 2026-11-01: the
            # dispatcher pushed by hand). Same resolution as the ticket-done block below.
            rc, head = run(["git", "symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD"])
            base = head.split("/", 1)[1] if rc == 0 and "/" in head else "main"
            ok_ref = lambda r: r == base or QUICK_BRANCH.fullmatch(r) is not None
            if remote != "origin" or not refs or not all(ok_ref(r) for r in refs):
                deny("a quick pane pushes `git push origin ops/<slug>` or `git push origin %s` "
                     "(the fast-forward it just made; the base is origin's HEAD), nothing else." % base, cmd)
        elif sub in ("checkout", "switch", "branch"):
            flag = {"checkout": ("-b", "-B"), "switch": ("-c", "-C"), "branch": ()}[sub]
            if sub == "branch":
                names = [a for a in rest if not a.startswith("-")]
                if any(a in ("-d", "-D", "-m", "-M") for a in rest) and names and not all(QUICK_BRANCH.match(n) for n in names):
                    deny("a quick pane renames or deletes only its own ops/* branches.", cmd)
            else:
                for j, a in enumerate(rest):
                    if a in flag and j + 1 < len(rest) and not QUICK_BRANCH.match(rest[j + 1]):
                        deny("a quick pane creates branches named ops/<slug> only.", cmd)
        elif sub == "worktree":
            if rest and rest[0] == "add":
                b = [rest[j + 1] for j, a in enumerate(rest) if a in ("-b", "-B") and j + 1 < len(rest)]
                if not b or not QUICK_BRANCH.match(b[0]):
                    deny("a quick pane opens its worktree with `git worktree add -b ops/<slug> <path> main`.", cmd)


# THE INVESTIGATOR (`dev`, next batch after 6.1.28). A pane Thomas, the BA or QA ask a question
# of: it digs to the root cause and hands back a findings file. It may write code to
# investigate (a repro test, a script, a draft fix on dev/<slug> in its own worktree), never to
# ship. Measured downstream 2026-11-26: a project ran this role from prose alone, and this guard
# allowed a `dev` pane 7 of 7 git and dispatch lines (commit, push to main, merge, ticket-done.sh,
# herdr pane run, worktree add, branch). Three runs that day, 231 tool calls: 0 pushes, 0 commits, so a
# push is refused outright; a Builder reads dev/<slug> from the shared object store.
DEV_ROLES = {"dev"}
DEV_BRANCH = re.compile(r"^dev/[A-Za-z0-9._/-]+$")
# Judged per command (argv), not on the whole text: an investigator reads git history and gate
# scripts, and a text search refused `git merge-base`, `git stash list` and
# `grep -n ticket-done.sh` (planted 2026-11-26). The text is searched only on a line this guard
# cannot split, where these words around a git command mean it cannot be judged.
DEV_UNREADABLE = re.compile(
    r"(?:^|[;&|(\n]|\$\()\s*(?:(?:ba|z)?sh\s+)?(?:\S*/)?ticket-done\.sh\b"
    r"|" + DISPATCH +
    r"|\bgh\s+pr\s+(?:create|merge|close|edit|ready|review)\b"
    r"|\bgh\s+issue\s+(?:create|edit|close|reopen|comment|delete|transfer)\b"
    r"|" + GIT_PRE + r"(?:commit|push|merge(?![\w-])|rebase|cherry-pick|am|filter-branch|replace|"
    r"stash(?!\s+(?:list|show)\b))\b")
_HEREDOC = re.compile(r"(?m)^(?P<line>.*?<<-?\s*(?P<q>['\"]?)(?P<tag>[A-Za-z_][A-Za-z0-9_]*)(?P=q).*)$")


def _without_heredoc_bodies(cmd):
    """The line with every heredoc body dropped, unless a shell reads it: a body fed to
    python3, cat or a file is data, and a findings file that quotes `git push` is not a push."""
    out, lines, i = [], cmd.split("\n"), 0
    while i < len(lines):
        line = lines[i]
        out.append(line)
        m = _HEREDOC.match(line)
        i += 1
        if m and not re.search(r"(?:^|[\s;&|(])(?:bash|sh|zsh)\s*(?:-s\s*)?<<", line):
            while i < len(lines) and lines[i].strip() != m.group("tag"):
                i += 1
            i += 1
    return "\n".join(out)
DEV_GIT_REFUSED = {"push", "merge", "rebase", "cherry-pick", "am", "apply", "filter-branch", "replace"}
DEV_HERDR = re.compile(r"^(?:agent\s+start|pane\s+run|command\s+run)\b")
DEV_ORCA = re.compile(r"^(?:terminal\s+(?:create|split|send)|worktree\s+create|"
                      r"orchestration\s+(?:dispatch|worker-start|run-create|task-create))\b(?!\s+(?:--help|-h)\b)")
DEV_GIT_WRITES = {"commit", "reset", "clean", "restore", "checkout", "switch", "revert", "rm", "mv",
                  "add", "branch", "worktree", "tag"}
DEV_BRANCH_LIST = {"-a", "-r", "-l", "--list", "--all", "--remotes", "-v", "-vv", "--show-current",
                   "--contains", "--no-contains", "--merged", "--no-merged", "--points-at", "--sort",
                   "--format", "--column", "--no-column"}


def _dev_lane(d):
    """(own, branch) for the checkout at d: own when it is a linked worktree (never the main
    checkout, which is Thomas's) whose HEAD is detached or on dev/*."""
    rc, gd = run(["git", "-C", d, "rev-parse", "--absolute-git-dir"])
    rc2, cd_ = run(["git", "-C", d, "rev-parse", "--path-format=absolute", "--git-common-dir"])
    if rc != 0 or rc2 != 0:
        return False, None
    rc, br = run(["git", "-C", d, "symbolic-ref", "--quiet", "--short", "HEAD"])
    branch = br.strip() if rc == 0 else None
    linked = os.path.realpath(gd.strip()) != os.path.realpath(cd_.strip())
    return linked and (branch is None or DEV_BRANCH.match(branch) is not None), branch


def dev_gate(cmd):
    """Deny (and exit) when a dev pane's command leaves its lane; return when it is fine."""
    lane = ("a dev pane investigates and hands back a findings file: no push, merge, rebase, "
            "stash, pull request, tracker write, ticket-done.sh or dispatch. A draft fix stays on "
            "dev/<slug> in its own worktree, where a Builder can read it.")
    cmds = simple_commands(cmd)
    if OUT_OF_SCOPE:
        hit = DEV_UNREADABLE.search(_without_heredoc_bodies(cmd))
        if hit:
            deny("this line holds a heredoc, a substitution or a subshell around `%s`, which this "
                 "guard cannot read, and a dev pane is judged on every such command. Write it as "
                 "its own plain line (`git commit -F <file>` for a long message)." % hit.group(0).strip(), cmd)
        return
    for argv in cmds:
        exe = posixpath.basename(argv[0]) if argv else ""
        words = argv[1:]
        if exe in ("bash", "sh", "zsh") and words and not words[0].startswith("-"):
            exe, words = posixpath.basename(words[0]), words[1:]
        rest = " ".join(words)
        if (exe == "ticket-done.sh"
                or (exe == "herdr" and DEV_HERDR.match(rest))
                or (exe == "orca" and DEV_ORCA.match(rest))
                or (exe == "gh" and re.match(r"^(?:pr\s+(?:create|merge|close|edit|ready|review)"
                                             r"|issue\s+(?:create|edit|close|reopen|comment|delete|transfer))\b", rest))):
            deny("a dev pane never runs `%s %s`: %s" % (exe, rest[:40], lane), cmd)
        args = git_args(argv)
        if args and (args[0] in DEV_GIT_REFUSED
                     or (args[0] == "stash" and args[1:2] not in (["list"], ["show"]))
                     or "--no-verify" in args):
            deny("a dev pane never runs `git %s`: %s" % (args[0], lane), cmd)
    here = os.getcwd()
    for argv in cmds:
        if not argv:
            continue
        if argv[0] == "cd":
            if len(argv) > 1:
                here = os.path.normpath(os.path.join(here, os.path.expanduser(argv[1])))
            continue
        args = git_args(argv)
        if not args or args[0] not in DEV_GIT_WRITES:
            continue
        d = here
        for j, a in enumerate(argv[1:len(argv) - len(args)]):
            if a == "-C" and j + 2 < len(argv):
                d = os.path.normpath(os.path.join(d, os.path.expanduser(argv[j + 2])))
        sub, rest = args[0], args[1:]
        names = [a for a in rest if not a.startswith("-")]
        if sub == "worktree":
            if rest[:1] == ["add"]:
                b = [rest[j + 1] for j, a in enumerate(rest) if a in ("-b", "-B") and j + 1 < len(rest)]
                if (b and not DEV_BRANCH.match(b[0])) or (not b and "--detach" not in rest):
                    deny("a dev pane opens its own worktree: `git worktree add --detach <abs path> <sha>` "
                         "or `git worktree add -b dev/<slug> <abs path> <sha>`.", cmd)
            elif rest[:1] in (["remove"], ["move"], ["lock"], ["unlock"]):
                ops = [a for a in rest[1:] if not a.startswith("-")]
                if ops:
                    wt = os.path.normpath(os.path.join(d, os.path.expanduser(ops[0])))
                    if os.path.isdir(wt) and not _dev_lane(wt)[0]:
                        deny("a dev pane removes or moves only its own worktree (detached or on dev/*); "
                             "%s is another pane's or the main checkout." % wt, cmd)
            continue
        if sub == "tag":
            if names or any(a in ("-a", "-d", "-s", "-f") for a in rest):
                deny("a dev pane never tags.", cmd)
            continue
        if sub == "branch":
            if any(a in DEV_BRANCH_LIST for a in rest) and not any(a in ("-d", "-D", "-m", "-M", "-c", "-C") for a in rest):
                continue
            if not names:
                continue
            judged = names if any(a in ("-d", "-D", "-m", "-M", "-c", "-C") for a in rest) else names[:1]
            if not all(DEV_BRANCH.match(n) for n in judged):
                deny("a dev pane creates, renames and deletes dev/<slug> branches only.", cmd)
            continue
        own, branch = _dev_lane(d)
        create = [rest[j + 1] for j, a in enumerate(rest)
                  if a in ("-b", "-B", "-c", "-C") and sub in ("checkout", "switch") and j + 1 < len(rest)]
        if create and not DEV_BRANCH.match(create[0]):
            deny("a dev pane creates branches named dev/<slug> only.", cmd)
        if not own:
            deny("`git %s` here would change a checkout that is not this dev pane's: %s is %s. "
                 "Work in your own worktree (`git worktree add --detach <abs path> <sha>`), "
                 "never the main checkout or another pane's." % (
                     sub, d, "on " + branch if branch else "the main checkout or not a repository"), cmd)
        if sub == "commit" and not branch:
            deny("a dev pane commits on dev/<slug> only, and HEAD here is detached: "
                 "`git switch -c dev/<slug>` first.", cmd)


def pane_roles(payload):
    """The roles this call is judged by: `agent_type` when the payload carries it, and the
    marker hook-tracker-status.py wrote at SessionStart for this session_id when there is no
    agent_type or the call comes from a subagent (`agent_id` set).

    7.0.7: a subagent's call carries the SUBAGENT's agent_type, so a `general-purpose` subagent
    in a BA pane was judged as `general-purpose` and its `git commit` passed (stub, 2026-11-30;
    field: 9239 general-purpose and 76 `qa` subagent lines in nizzy+inception). The pane's role
    still binds its subagents; both roles' gates apply."""
    roles = []
    role = payload.get("agent_type")
    if isinstance(role, str) and role:
        roles.append(role)
    if not roles or payload.get("agent_id"):
        marked = marker_role(payload)
        if marked and marked not in roles:
            roles.append(marked)
    return roles


def marker_role(payload):
    sid = payload.get("session_id")
    if not isinstance(sid, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,80}", sid):
        return None
    try:
        with open(os.path.join(ROLE_MARKER_DIR, "astragentic-role-%s" % sid), encoding="utf-8") as fh:
            return fh.read().strip() or None
    except OSError:
        return None


def deny(reason, cmd):
    log("DENY", cmd)
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": reason,
    }}))
    sys.exit(0)


# ---------------------------------------------------------------------------------------
# SCOPE, AND WHY IT IS THIS SMALL.
#
# Three adversarial gates were run over this file. Each one found a fresh way through, and
# each fix bought one round: regex spellings, then newlines and subshells and wrappers, then
# quoted substitutions, reserved words, `env -u FOO`, and heredocs read as commands. Gate 3's
# verdict was that the matcher was not converging and should stop approximating shell grammar.
#
# It has stopped. This guard now recognises exactly ONE shape: a line made of simple commands
# separated by unquoted operators, containing no construct it cannot read with certainty. Meet
# anything else — a substitution, a heredoc, a comment, a reserved word, a wrapper, an `eval` —
# and it says NOTHING and records why.
#
# That is a deliberate downgrade from "boundary" to **accidental-misuse lint**. It catches the
# `git add -A` an agent reaches for by habit. It does not stop anyone who is routing around it,
# and it no longer pretends to. The previous version's wrapper handling was itself wrong
# (`env -u FOO git add -A` unwrapped to a command that was then allowed), which is the argument
# against the whole approach: coverage claims that are not true are worse than absent ones.
#
# The contract is `dispatch-ticket/CLEANUP.md`, on every runtime. This is a floor under it.
# ---------------------------------------------------------------------------------------

_OPS = ("|&", "&&", "||", ";;", ";", "|", "&", "\n")

# Any of these means the line has structure this guard cannot read. Presence is not suspicion —
# it is the guard declining to guess, which is the only honest response to a construct whose
# execution semantics it does not model.
_UNREADABLE = ("$(", "`", "<<", "#", "(", ")", "{", "}", "&>", ">(", "<(")
_RESERVED = {"if", "then", "elif", "else", "fi", "while", "until", "for", "do", "done",
             "case", "esac", "function", "select", "!", "time", "coproc",
             "eval", "exec", "source", ".", "bash", "sh", "zsh", "env", "xargs", "find",
             "command", "sudo", "doas", "nohup", "setsid", "timeout", "nice", "ionice",
             "stdbuf", "watch", "parallel"}


def _split_unquoted(cmd):
    """Split on operators outside quoting, or return None when the line is unreadable.

    Quote tracking exists so quoted data is never mistaken for syntax; the unreadable check
    exists because quote tracking alone is not enough — a shell runs `$(...)` inside double
    quotes, which this scanner would otherwise treat as inert text."""
    segs, buf, i, quote = [], [], 0, None
    while i < len(cmd):
        c = cmd[i]
        if quote:
            if c == "\\" and quote == '"' and i + 1 < len(cmd):
                buf.append(c); buf.append(cmd[i + 1]); i += 2; continue
            if c == quote:
                quote = None
            buf.append(c); i += 1; continue
        if c in ("'", '"'):
            quote = c; buf.append(c); i += 1; continue
        if c == "\\" and i + 1 < len(cmd):
            buf.append(c); buf.append(cmd[i + 1]); i += 2; continue
        matched = next((op for op in _OPS if cmd.startswith(op, i)), None)
        if matched:
            segs.append("".join(buf)); buf = []; i += len(matched); continue
        buf.append(c); i += 1
    if quote:
        return None                      # unterminated quote: unreadable
    segs.append("".join(buf))
    return [x for x in (seg.strip() for seg in segs) if x]


def _outside_quotes(cmd, fill=" "):
    """`cmd` with quoted spans and backslash-escaped characters blanked out.

    `readable()` used to scan the RAW line, so a parenthesis inside a quoted message,
    `echo "retire the pane (already closed)"`, read as a subshell and took the WHOLE line out
    of scope, including a `git push origin main` sitting at its head. Measured over one
    downstream hook log: of 126 pushes to the base branch, 20 were declared unreadable, and
    `(` was present in 13 of those 20 against `$(` in 5. The guard was blind to one push in
    six, and the usual cause was punctuation in an echo string.

    This is not the guard modelling more. Blanking quoted spans is what `_split_unquoted`
    right below already does to find operators; `readable` simply was not told. A real
    subshell, a real comment and a real substitution are still outside quotes and still
    refuse the line.
    """
    out = []
    quote = None
    i = 0
    while i < len(cmd):
        c = cmd[i]
        if quote:
            if c == "\\" and quote == '"' and i + 1 < len(cmd):
                out.append(fill * 2); i += 2; continue
            if c == quote:
                quote = None
                out.append(fill); i += 1; continue
            # The two quotes are not the same. Inside SINGLE quotes nothing expands, so every
            # character is inert. Inside DOUBLE quotes `$(...)` and backticks STILL RUN, so
            # `echo "x $(rm -rf y)"` executes: those two survive and keep refusing the line,
            # while parentheses, `#` and braces (literal there) are blanked.
            if quote == '"' and c == "$" and i + 1 < len(cmd) and cmd[i + 1] == "(":
                # `$(` must survive as a PAIR: emitting `$` and blanking `(` leaves `$ `,
                # which the token scan does not recognise and would pass a live substitution.
                out.append("$("); i += 2; continue
            out.append(c if (quote == '"' and c == "`") else fill)
            i += 1; continue
        if c in ("'", '"'):
            quote = c; out.append(fill); i += 1; continue
        if c == "\\" and i + 1 < len(cmd):
            out.append(fill * 2); i += 2; continue
        out.append(c); i += 1
    # An unterminated quote is handled by `_split_unquoted`, which returns None and logs
    # `unterminated-quote`. Returning the blanked text here keeps the two paths independent.
    return "".join(out)


def _data_quotes_filled(cmd, fill="_"):
    """`cmd` with quoted data replaced by a filler, up to the first double-quoted span that
    holds `$(` or a backtick; from that span on the line is returned as written, because
    quotes nested in a substitution cannot be paired by a flat scan."""
    out, i = [], 0
    while i < len(cmd):
        c = cmd[i]
        if c == "\\" and i + 1 < len(cmd):
            out.append(fill * 2); i += 2; continue
        if c not in ("'", '"'):
            out.append(c); i += 1; continue
        j = i + 1
        while j < len(cmd) and cmd[j] != c:
            j += 2 if (c == '"' and cmd[j] == "\\") else 1
        span = cmd[i:j + 1]
        if j >= len(cmd) or (c == '"' and ("$(" in span or "`" in span)):
            return "".join(out) + cmd[i:]
        out.append(fill * len(span)); i = j + 1
    return "".join(out)


def _quote_hides_code(cmd):
    """True when a double-quoted span holds `$(` or a backtick: text the shell still runs."""
    quote, i = None, 0
    while i < len(cmd):
        c = cmd[i]
        if c == "\\" and quote != "'" and i + 1 < len(cmd):
            i += 2; continue
        if quote:
            if c == quote:
                quote = None
            elif quote == '"' and (c == "`" or cmd.startswith("$(", i)):
                return True
        elif c in ("'", '"'):
            quote = c
        i += 1
    return False


def readable(cmd):
    """True only when every construct OUTSIDE QUOTES is one this guard models."""
    depth_free = _outside_quotes(cmd)
    for tok in _UNREADABLE:
        if tok in depth_free:
            return False
    return True


OUT_OF_SCOPE = []          # set by simple_commands, read by main for the log line


# A SWEEPING ADD IS JUDGED EVEN ON A LINE THIS GUARD CANNOT OTHERWISE READ (4.0.2).
# Measured on one downstream hook log (2026-10-15 -> 10-17): `git add -A && git commit -m "$(cat
# <<EOF ...` went through six times as no-opinion(unreadable-construct), while the plain
# `git add -A` was refused seven times. The heredoc carries the commit MESSAGE; the sweep sits
# before it in plain sight. Declining the whole line because its tail is unreadable is the
# honest answer for a rule that needs the parse (worktree paths, push refs) and the wrong one
# for a rule that needs two words. So this pre-scan reads the line with quoted spans and
# heredoc bodies blanked, and refuses `git add -A|--all|.` wherever it stands; everything else
# still goes through `simple_commands` and keeps its no-opinion boundary.
_HEREDOC_RE = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1[^\n]*\n(.*?)\n[ \t]*\2[ \t]*(?=\n|$)", re.S)
# One LINE at a time: `\s` would run a capture across a newline, so a two-line `git add -A` /
# `git commit …` (the shape Claude's Bash tool emits routinely) would read the second line as
# the first one's pathspec and pass the sweep.
_ADD_RE = re.compile(r"(?<![\w./-])git(?:[ \t]+-[cC][ \t]+\S+|[ \t]+--?\w[\w-]*(?:=\S+)?)*[ \t]+add((?:[ \t]+[^\s;|&()<>]+)*)")


def is_sweeping_add(args):
    """`args` are the words after `add`. A sweep is `.`/`./` anywhere in the pathspec, or
    `-A`/`--all` with NO pathspec. `git add -A -- apps/server` stages every change under one
    path and is the Builder limiting itself — measured downstream: about 100 of 163 refusals
    were that shape, each followed by the same files staged by name (4.0.2)."""
    flags, paths, seen_dd = [], [], False
    for a in args:
        if seen_dd:
            paths.append(a)
        elif a == "--":
            seen_dd = True
        elif a.startswith("-"):
            flags.append(a)
        else:
            paths.append(a)
    if any(p in (".", "./") for p in paths):
        return True
    return any(f in ("-A", "--all") for f in flags) and not paths


def sweeping_add_anywhere(cmd):
    """True when a sweeping `git add` stands outside quotes and outside heredoc bodies."""
    text = _HEREDOC_RE.sub(lambda m: m.group(0).replace(m.group(3), " " * len(m.group(3))), cmd)
    # A quoted pathspec (`-- "apps/server"`) is a path, not nothing: `_outside_quotes` blanks
    # the span to spaces, which would read as no pathspec and refuse what the main rule allows.
    # Stand a placeholder token where each quoted span was; `readable()` keeps its own view.
    blanked = _outside_quotes(text)
    text = "".join(("\x01" if (b == " " and c not in " \t\n") else b) for b, c in zip(blanked, text))
    for m in _ADD_RE.finditer(text):
        if is_sweeping_add(m.group(1).split()):
            return True
    return False


def simple_commands(cmd):
    """Top-level simple commands, or [] when the line is outside this guard's scope."""
    OUT_OF_SCOPE.clear()
    if not readable(cmd):
        OUT_OF_SCOPE.append("unreadable-construct")
        return []
    segs = _split_unquoted(cmd)
    if segs is None:
        OUT_OF_SCOPE.append("unterminated-quote")
        return []
    out = []
    for seg in segs:
        try:
            lex = shlex.shlex(seg, posix=True)
            lex.whitespace_split = True
            argv = list(lex)
        except ValueError:
            OUT_OF_SCOPE.append("untokenizable")
            return []                    # no opinion about the whole line
        if not argv:
            continue
        head = posixpath.basename(argv[0])
        # A reserved word, an interpreter or a wrapper means the real command is nested
        # somewhere this guard does not follow. Modelling that was tried and was wrong.
        # An assignment prefix (`FOO=bar git add -A`) hides the real command one token along.
        # The first version tested only argv[0][:1], which never matched, so these reached the
        # final `allow` log — recorded as examined-and-approved when nothing had been examined.
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", argv[0]):
            OUT_OF_SCOPE.append("assignment-prefix")
            return []
        if head in _RESERVED or argv[0] in _RESERVED:
            OUT_OF_SCOPE.append("reserved-or-wrapper:" + head)
            return []
        out.append(argv)
    return out


_REDIR = re.compile(r"(?<!\S)\d*(?:>>|>|<)[ \t]*(?:&\d+|[^\s;|&()<>'\"\\]+)(?=[\s;|]|$)")


def without_redirects(cmd):
    """`cmd` with its redirects blanked: they are the shell's, git never receives them. The push rule
    compares whole lists, so `git push origin <branch> 2>&1 | tail` read as another refspec and was
    refused as a forbidden push, three times running in one Builder (2026-12-25). Read outside quotes
    only: a quoted '>' is git's own argument, and dropping it would hide the word after it."""
    bare = _outside_quotes(cmd, "\0")
    if len(bare) != len(cmd):
        return cmd
    out = list(cmd)
    for m in _REDIR.finditer(bare):
        out[m.start():m.end()] = " " * (m.end() - m.start())
    return "".join(out)


def git_args(argv):
    """If argv invokes git, return its arguments with global options stripped, else None.
    Handles an absolute executable path and the global options that can precede a subcommand
    (`-c k=v`, `-C <dir>`, `--git-dir=`, `--work-tree=`)."""
    if not argv:
        return None
    if posixpath.basename(argv[0]) != "git":
        return None
    i = 1
    while i < len(argv):
        a = argv[i]
        if a in ("-C", "-c", "--namespace", "--exec-path") and i + 1 < len(argv):
            i += 2
            continue
        if a.startswith(("--git-dir=", "--work-tree=", "--exec-path=", "-c")):
            i += 1
            continue
        if a.startswith("-"):
            i += 1
            continue
        break
    return argv[i:]


def absoluteness(tok):
    """True, False, or None when the token cannot be judged. `~` expands to $HOME before git
    sees it, so it counts as absolute; a token carrying `$` or a substitution is unknown."""
    if "$" in tok or "`" in tok:
        return None
    return tok.startswith("/") or tok.startswith("~/") or tok == "~"


def first_operand(args, after):
    """The first non-flag token following a subcommand, skipping flags that take a value."""
    if after not in args:
        return None
    rest = args[args.index(after) + 1:]
    skip = False
    for t in rest:
        if skip:
            skip = False
            continue
        if t in ("-b", "-B", "--reason"):
            skip = True
            continue
        if t.startswith("-"):
            continue
        return t
    return None


def _inode(path):
    try:
        st = os.stat(path)
        return (st.st_dev, st.st_ino)
    except (OSError, ValueError):
        return None


def protected_dirs():
    """{inode: what it is} for the directories no recursive rm may name: this project's checkouts, its
    git dir, and every folder above them or above $HOME. By inode, because macOS ignores case: on
    2026-12-29 a Builder ran `rm -rf ".../2.PRIVATe"` to undo a mistyped path, and that spelling IS
    the folder holding every project of the owner's. Anchored on the project this script is installed
    in, not on the shell's cwd: a scratch repository's parent is ordinary cleanup."""
    here = os.path.dirname(os.path.realpath(__file__))
    found = {}

    def add(path, what, parents):
        path = os.path.realpath(path)
        key = _inode(path)
        if key:
            found.setdefault(key, what)
        while parents and os.path.dirname(path) != path:
            path = os.path.dirname(path)
            key = _inode(path)
            if key:
                found.setdefault(key, "a folder above " + what)

    add(os.path.expanduser("~"), "the home directory", True)
    code, common = run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=here)
    if code == 0 and common:
        add(common, "this repository's git directory", False)
    code, listing = run(["git", "worktree", "list", "--porcelain"], cwd=here)
    for line in listing.splitlines() if code == 0 else ():
        if line.startswith("worktree "):
            add(line[len("worktree "):], "a checkout of this repository", True)
    return found


def protected_rm_target(operands, cwd):
    """(operand, what it is) for the first operand that names a protected directory, else None.
    `dir/*` empties dir, so it counts as dir. A symlink named without a trailing slash is removed
    as a link, so it is not its target. An operand still carrying `$` is not judged."""
    dirs = None
    for op in operands:
        path = re.sub(r"^\$(?:HOME\b|\{HOME\})", "~", op)
        if "$" in path or "`" in path:
            continue
        path = os.path.expanduser(path)
        if not os.path.isabs(path):
            if cwd is None:
                continue
            path = os.path.join(cwd, path)
        bare = re.sub(r"/\*+$", "/", path)
        if bare == path and not path.endswith("/") and os.path.islink(path):
            continue
        key = _inode(bare)
        if key is None:
            continue
        if dirs is None:
            dirs = protected_dirs()
        if key in dirs:
            return op, dirs[key]
    return None


# Where the two release scripts leave their stamps. Overridable so nested selftests do not
# share evidence.
def _stamp_root():
    # The repository's git common dir, not /tmp: a reboot emptied /tmp, and every finished ticket
    # then read as unfinished here. HARNESS_STAMP_ROOT still overrides it for selftests.
    if os.environ.get("HARNESS_STAMP_ROOT"):
        return os.environ["HARNESS_STAMP_ROOT"]
    try:
        out = subprocess.run(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
                             capture_output=True, text=True, timeout=5)
        if out.returncode == 0 and out.stdout.strip():
            return os.path.join(out.stdout.strip(), "astraler-stamps")
    except Exception:
        pass
    return "/tmp"
STAMP_ROOT = _stamp_root()


def run(cmd_argv, cwd=None):
    try:
        r = subprocess.run(cmd_argv, cwd=cwd, capture_output=True, text=True, timeout=10)
        return r.returncode, r.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return 1, ""


# --- residency by REAL cwd (2.8) ------------------------------------------------------------
# ADOPTED FROM A DOWNSTREAM PROJECT, which measured the defect, wrote this, and caught two
# regressions of its own fix in review before it reached here. The rule is the one
# reap-worktree-processes.sh already carries: argv is a proxy for a working directory, not the
# working directory. A `ps | grep -- '--cwd <path>'` reported "none" for a real broker that
# had run three hours, while `lsof -a -d cwd` found it immediately; and the argv form
# mis-attributed processes to the wrong Builder the night it was replaced. `ps` has no cwd
# column at all. The three traps this closes, each found by a review pass downstream:
#   - lsof lists ITSELF, with cwd equal to this guard's cwd, which can legitimately be the
#     worktree under test — excluded by exact child pid, never by command name (a name filter
#     also hides every unrelated `lsof` someone left running in the worktree).
#   - lsof's columnar output splits on whitespace, so a cwd containing a space collapses and a
#     real resident silently drops out — `-F pcn` field mode is newline-delimited.
#   - dropping one malformed record yields a plausible table missing the one process that
#     mattered, indistinguishable from a clean listing — any malformed record rejects the
#     WHOLE listing, and the caller fails CLOSED on that.

def resolve_path(p):
    """Resolve symlink aliases (macOS `/tmp` is `/private/tmp`; lsof reports the resolved
    form). `os.path.realpath` keeps unresolvable components literally, so this works for a
    worktree mid-removal too."""
    if not p:
        return None
    try:
        return os.path.realpath(p)
    except OSError:
        return None


def cwd_matches(cwd, wt):
    """True iff `cwd` is `wt` or nested under it, with a '/' boundary — a substring test lets
    a sibling ("wt-2") match a prefix of "wt"."""
    if not cwd or not wt:
        return False
    return cwd == wt or cwd.startswith(wt.rstrip("/") + "/")


def _run_lsof_cwd():
    """`lsof -a -d cwd -F pcn` via Popen, so the child's OWN pid is known and can be excluded
    exactly. Returns (returncode, stdout, child_pid), or (1, "", None) if it could not launch."""
    try:
        proc = subprocess.Popen(["lsof", "-a", "-d", "cwd", "-F", "pcn"],
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    except OSError:
        return 1, "", None
    child_pid = str(proc.pid)
    try:
        out, _ = proc.communicate(timeout=10)
    except subprocess.SubprocessError:
        proc.kill()
        proc.communicate()
        return 1, "", child_pid
    return proc.returncode, out, child_pid


def lsof_cwd_table():
    """{pid: resolved_cwd} for every process lsof can see holding a cwd fd, or None on any
    enumeration failure. None is NOT "no processes": callers fail closed on it rather than
    fall back to argv matching. A near-empty listing is a partial one, not a quiet box."""
    rc, out, lsof_pid = _run_lsof_cwd()
    if rc != 0 or not out.strip():
        return None
    lines = out.splitlines()
    if sum(1 for l in lines if l.startswith("p")) < 10:
        return None
    return _parse_lsof_pcn(lines, lsof_pid)


def _parse_lsof_pcn(lines, exclude_pid):
    """Decode `-F pcn` lines into {pid: resolved_cwd}, excluding the enumerator's own pid, or
    None if any record is not exactly well-formed. Pure, so it can be asserted on hand-built
    input. First completed record per pid wins; realpath is cached per raw cwd."""
    table = {}
    resolved_cache = {}
    pid = cwd_val = None
    have_c = have_n = False
    for line in lines:
        if not line:
            continue
        tag, val = line[0], line[1:]
        if tag == "p":
            if pid is not None and not (have_c and have_n):
                return None
            if not val.isdigit():
                return None
            pid, cwd_val, have_c, have_n = val, None, False, False
        elif tag == "c":
            if pid is None:
                return None
            have_c = True
        elif tag == "n":
            if pid is None:
                return None
            cwd_val, have_n = val, True
        elif tag == "f":
            if pid is None:
                return None
        else:
            return None
        if have_c and have_n and pid != exclude_pid and pid not in table:
            if cwd_val not in resolved_cache:
                resolved_cache[cwd_val] = resolve_path(cwd_val)
            table[pid] = resolved_cache[cwd_val]
    if pid is not None and not (have_c and have_n):
        return None
    return table


def find_broker_pid(resident):
    """Among `resident` [(pid, cwd)] — already filtered to REAL cwd inside the worktree —
    return the pid that is the cross-vendor companion broker, or None. `pgrep -f` answers only
    the TYPE question here (a broker's argv reliably carries its program name; lsof's COMMAND
    column says `node`), never the WHERE question."""
    resident_pids = {pid for pid, _ in resident}
    if not resident_pids:
        return None
    rc, out = run(["pgrep", "-f", "app-server-broker"])
    if rc != 0 or not out:
        return None
    for pid in out.split():
        if pid in resident_pids:
            return pid
    return None


def check_self_close(cmds, cmd):
    """Defense-in-depth self-close guard (8.1.0, measured downstream 2026-12-06).
    Refuse any command segment that closes THIS session's own Orca terminal or Herdr tab/pane,
    for any role (resident or worker, even without the dispatch mod)."""
    my_orca = os.environ.get("ORCA_TERMINAL_HANDLE", "").strip()
    my_herdr_tab = os.environ.get("HERDR_TAB_ID", "").strip()
    my_herdr_pane = os.environ.get("HERDR_PANE_ID", "").strip()
    my_rex = os.environ.get("REX_BLOCK", "").strip()
    if not (my_orca or my_herdr_tab or my_herdr_pane or my_rex):
        return
    for argv in cmds:
        if not argv:
            continue
        exe = posixpath.basename(argv[0])
        words = argv[1:]
        if exe == "rex" and my_rex:
            for i, word in enumerate(words):
                if word == "kill" or words[i:i+2] == ["window", "close"]:
                    deny("a Rex session or window can contain the dispatcher; close only a verified worker block", cmd)
                if words[i:i+2] == ["block", "close"]:
                    targets = words[i+2:]
                    if len(targets) != 1 or targets[0].startswith("-") or my_rex.endswith(targets[0]):
                        deny("never close your own Rex block; name the worker block explicitly", cmd)
                    break
                if word == "--":
                    break
        elif exe == "orca" and my_orca:
            if any(words[i] == "terminal" and words[i + 1] == "close" for i in range(len(words) - 1)):
                handles = []
                i = 0
                while i < len(words):
                    w = words[i]
                    if w == "--terminal" and i + 1 < len(words):
                        handles.append(words[i + 1])
                        i += 2
                        continue
                    if w.startswith("--terminal="):
                        handles.append(w.split("=", 1)[1])
                    i += 1
                for h in handles:
                    if h == my_orca:
                        deny(
                            "refusing to close %s — that is THIS session's own "
                            "ORCA_TERMINAL_HANDLE. Closing it kills your own pane mid-command. "
                            "Read the worker's handle from .astraler/state/dispatch-record.json "
                            "(or .astraler/state/lanes/) and close only the worker's handle." % h,
                            cmd,
                        )
        elif exe == "herdr" and (my_herdr_tab or my_herdr_pane):
            for i in range(len(words) - 1):
                if words[i] in ("tab", "pane") and words[i + 1] == "close":
                    kind = words[i]
                    operands = [a for a in words[i + 2:] if not a.startswith("-")]
                    target = operands[0] if operands else ""
                    if kind == "pane" and my_herdr_pane and target == my_herdr_pane:
                        deny(
                            "refusing to close pane %s — that is THIS session's own "
                            "HERDR_PANE_ID. Closing it kills your own pane mid-command. "
                            "Read the worker's pane_id from .astraler/state/dispatch-record.json "
                            "(or .astraler/state/lanes/) and close only the worker's pane." % target,
                            cmd,
                        )
                    if kind == "tab" and my_herdr_tab and target == my_herdr_tab:
                        deny(
                            "refusing to close tab %s — that is THIS session's own "
                            "HERDR_TAB_ID. Closing it kills your own tab mid-command. "
                            "Read the worker's tab_id from .astraler/state/dispatch-record.json "
                            "(or .astraler/state/lanes/) and close only the worker's tab." % target,
                            cmd,
                        )
                    break


def worker_git_gate(roles, cmd, omp):
    """Judge the target checkout, not just the shell's starting branch."""
    workers = set(roles) & {"builder", "shaper", "junior", "quick-builder", "quick"}
    if not workers:
        return
    text = _without_heredoc_bodies(cmd)
    if re.search(r"\b(?:astra-merge|ticket-done)\.sh\b|\bgh\s+pr\s+merge\b|" + REX_DISPATCH, text):
        deny("Only the dispatcher integrates tickets or launches Rex workers.", cmd)
    if 'junior' in workers and re.search(DISPATCH, text):
        deny('Junior cannot dispatch.', cmd)
    if omp and re.search(r'\bastra-launch\.py\s+(?:ba|thomas|qa|builder|quick-builder|shaper|dev|pr-reviewer)\b', text):
        deny('Do not switch roles from a worker.', cmd)
    if workers & QUICK_ROLES and not omp:
        return  # Claude quick panes start at base; quick_gate owns their protocol.
    commands = simple_commands(cmd)
    if not OUT_OF_SCOPE:
        commands = simple_commands(without_redirects(cmd))
    if OUT_OF_SCOPE and re.search(GIT_PRE + r"(?:commit|push|merge|add|rebase|cherry-pick)\b", text):
        deny("Use a plain git command so the worker checkout can be verified.", cmd)
    here = os.getcwd()
    for argv in commands:
        if argv[:1] == ['cd']:
            here = os.path.realpath(os.path.join(here, argv[1] if len(argv) == 2 else '~'))
            continue
        args = git_args(argv)
        if not args or args[0] not in {'add', 'commit', 'push', 'merge', 'rebase', 'cherry-pick', 'am', 'revert'}:
            continue
        sub, rest = args[0], args[1:]
        target = here
        opts = iter(argv[1:-len(args)])
        for opt in opts:
            if opt == '-C':
                target = os.path.realpath(os.path.join(target, next(opts, '')))
            elif opt not in ('--literal-pathspecs', '--no-pager', '--no-optional-locks'):
                deny('Worker git writes cannot override repository or configuration.', cmd)
        if '--no-verify' in rest or sub in {'rebase', 'cherry-pick', 'am', 'revert'}:
            deny('Worker cannot skip hooks or rewrite the integration history.', cmd)
        if sub == 'push':   # output volume, never what is pushed
            rest = [a for a in rest if a not in ('-q', '--quiet', '-v', '--verbose', '--progress', '--porcelain')]
        if omp and sub in {'push', 'merge'} and 'builder' in workers and target != os.getcwd():
            deny('Builder cannot publish another checkout.', cmd)
        if workers & {'shaper', 'junior'} and sub in {'push', 'merge'}:
            deny('Shaper and Junior hand back locally; they never integrate or push.', cmd)
        if 'shaper' in workers and sub == 'commit':
            if omp:
                rc, status = run(['git', 'status', '--porcelain=v1', '-z', '--no-renames', '-uall'], cwd=target)
                if rc or any(not shaping_path(entry.lstrip().split(' ', 1)[-1])
                             for entry in status.split('\0') if entry):
                    deny('Only documentation may be dirty in a Shaper commit.', cmd)
            rc, changed = run(['git', 'diff', '--cached', '--name-only', '--no-renames'], cwd=target)
            if rc or any(not shaping_path(p) for p in changed.splitlines()) or any(
                    a in ('-a', '--all', '--amend', '--only', '--include', '--') for a in rest):
                deny('Shaper commits only spec, design and QA documentation.', cmd)
        if not omp and sub not in {'merge', 'push'}:
            continue
        rc, branch = run(['git', 'branch', '--show-current'], cwd=target)
        _, remote = run(['git', 'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD'], cwd=target)
        base = remote.removeprefix('origin/') or os.getenv('ASTRA_REX_BASE') or ('master' if branch == 'master' else 'main')
        if omp and (sub in {'add', 'commit'} or 'builder' in workers):
            rc, gitdir = run(['git', 'rev-parse', '--absolute-git-dir'], cwd=target)
            common_rc, common = run(['git', 'rev-parse', '--path-format=absolute', '--git-common-dir'], cwd=target)
            if rc or common_rc or gitdir == common or target != os.getcwd():
                deny('Use the assigned linked worktree for worker changes.', cmd)
        if workers & QUICK_ROLES and sub in {'merge', 'push'}:
            assigned = os.getenv('ASTRA_REX_BRANCH')
            if assigned and ((sub == 'merge' and rest != ['--ff-only', assigned]) or
                             (sub == 'push' and branch not in (assigned, base))):
                deny('Quick Builder may land only the assigned ops branch.', cmd)
            if rc or (branch != base and (sub != 'push' or not QUICK_BRANCH.fullmatch(branch))):
                deny('Quick Builder integrates from the base checkout only.', cmd)
            if sub == 'push' and branch == base:
                refs_rc, refs = run(['git', 'for-each-ref', '--points-at', 'HEAD', '--format=%(refname:short)',
                                     'refs/heads/ops/'], cwd=target)
                if refs_rc or not any(QUICK_BRANCH.fullmatch(ref) and (not assigned or assigned == ref)
                                      for ref in refs.splitlines()):
                    deny('Base HEAD must match the landed ops branch before pushing.', cmd)
            if sub == 'push' and rest not in (['origin', branch], ['-u', 'origin', branch]):
                deny('Quick Builder pushes only the current branch by name.', cmd)
            continue
        if rc or branch in {base, 'main', 'master'} or (not branch and 'shaper' not in workers):
            deny('Worker needs its own non-base checkout.', cmd)
        if workers & QUICK_ROLES and (not QUICK_BRANCH.fullmatch(branch) or
                                      os.getenv('ASTRA_REX_BRANCH', branch) != branch):
            deny('Quick Builder commits only on ops/<slug>.', cmd)
        if 'shaper' in workers and (branch.startswith(('dev/', 'ops/', 'builder/')) or
                                    os.getenv('ASTRA_REX_BRANCH', branch) != branch):
            deny('Shaper cannot commit on another worker branch.', cmd)
        if 'builder' in workers:
            expected = os.getenv('ASTRA_REX_BRANCH')
            if (expected and expected != branch) or branch.startswith(('ops/', 'dev/')):
                deny('Builder must stay on the assigned ticket branch.', cmd)
            if sub == 'push' and rest not in (['origin', branch], ['-u', 'origin', branch],
                                               ['--set-upstream', 'origin', branch], ['origin', 'HEAD']):
                deny('Builder pushes only its current ticket branch to origin. The accepted form is '
                     '`git push origin %s`.' % branch, cmd)
            # `--abort`: OMP's commit tool cannot conclude a conflicted merge (field: one Builder
            # left mid-merge, its dispatcher aborting in the worker's checkout).
            if sub == 'merge' and rest not in (['origin/' + base], ['--no-edit', 'origin/' + base], ['--abort']):
                deny('Builder may only sync origin/' + base + ' into the ticket branch.', cmd)


def shaping_path(path):
    return path in {'DESIGN.md', 'GLOSSARY.md', 'GLOSSARY-MAP.md', 'CONTEXT.md'} or (
        path.startswith('docs/') and path.endswith(('.md', '.mdx')))


def main():
    try:
        payload = json.load(sys.stdin)
    except (json.JSONDecodeError, ValueError):
        sys.exit(0)

    if payload.get("tool_name") != "Bash":
        sys.exit(0)
    cmd = (payload.get("tool_input") or {}).get("command") or ""
    if not cmd.strip():
        sys.exit(0)

    cwd = payload.get("cwd")
    if cwd and os.path.isdir(cwd):
        try:
            os.chdir(cwd)
        except OSError:
            pass

    # -- a read-only role (4.2.0) -----------------------------------------------------------
    # The BA talks with the owner and hands off; its contract says it never commits,
    # pushes, merges, opens a worktree or dispatches. Prose can instruct, only a hook can stop
    # (one downstream project wrote this role 2026-10-21 with the rule in prose and nothing
    # under it). Judged on the WHOLE text, heredocs and subshells included: a read-only pane
    # has no legitimate shape of these words, so the readability gate below does not apply.
    roles = pane_roles(payload)
    omp = payload.get('runtime') == 'omp'
    if omp and not payload.get('selective') and re.search(GIT_PRE + r'commit(?![\w-])', _without_heredoc_bodies(cmd)):
        deny('OMP role %s cannot commit through the shell. Use its selective commit only if authorized.'
             % ', '.join(roles), cmd)
    if omp and 'thomas' not in roles and re.search(r'\bastra-rex\.py\s+(?:close|dispatch)\b|\bastra-merge\.sh\b', cmd):
        deny('Only Thomas runs integration and controls Rex dispatches.', cmd)
    if omp and 'thomas' in roles:
        for argv in simple_commands(cmd):
            args = git_args(argv)
            if not args or args[0] not in ('merge', 'push'):
                continue
            _, remote = run(['git', 'symbolic-ref', '--quiet', '--short', 'refs/remotes/origin/HEAD'])
            _, current = run(['git', 'branch', '--show-current'])
            base = remote.removeprefix('origin/') or (current if current in ('main', 'master') else None)
            if not base or current != base or argv[1:] != args:
                deny('Thomas integrates from the base checkout.', cmd)
            if args not in (['merge', '--ff-only', 'origin/' + base], ['push', 'origin', base]):
                deny('Use the project merge gate. Only a base fast-forward or named base push is allowed.', cmd)
    if omp and set(roles) & (READ_ONLY_ROLES | {'shaper'}):
        # These roles use scoped file tools, not shell editors. This is a tool
        # guard, not a sandbox for arbitrary programs or application tests.
        # 9.1.13: read as syntax, not as text. 11 refusals in 3 QA sessions on 2 projects
        # (2026-12-17), 8 of them for a `>` or a verb inside quoted data: an arrow function,
        # a named capture, a selector, a search pattern, an SQL comparison. Quoted spans are
        # blanked first; a line whose quotes can carry code (an inner shell, `eval`, a
        # substitution inside double quotes) is still read whole.
        # One write is let through, for QA alone: `cp` into $TMPDIR. The role file sends an
        # upload as a copy there, and the rule refused that copy 2 times in one field run.
        text = _without_heredoc_bodies(cmd)
        if 'qa' in roles and not re.search(r'\bTMPDIR\+?=', text):
            text = re.sub(r'''(?x)(^|[;&|\n])(\s*)cp\s+(?:-[RrpafvnPLH]+\s+)*(?:"[^"`;&|<>\n-][^"`;&|<>\n]*"|[^\s"'`;&|<>()-][^\s"'`;&|<>()]*)(?:\s+(?:"[^"`;&|<>\n-][^"`;&|<>\n]*"|[^\s"'`;&|<>()-][^\s"'`;&|<>()]*))*?
                              \s+("?)\$(?:TMPDIR\b|\{TMPDIR\})(?![^\s"]*\.\.)[^\s"'`;&|<>()$]*\3(?=\s*(?:$|[;&|\n]))''',
                          lambda m: m.group(1) + m.group(2) + 'true', text)
        if not re.search(r'\b(?:ba|da|k|z)?sh\s+-\w*c\b|(?:^|[;&|\n({])\s*eval\b|\bxargs\b', text):
            text = _data_quotes_filled(text)       # a filler, so a quoted target still reads as one
        if re.search(r'(?:^|[;&|\n])\s*(?:rm|mv|cp|touch|tee|truncate|patch|sed\s+-\w*i\w*)\s|(?<![0-9=])>{1,2}\s*(?![\s>&]|/dev/(?:null|stdout|stderr)\b)', text):
            deny('Use scoped file tools for permitted reports or documentation, not shell writes.', cmd)
    if omp and 'thomas' in roles and re.search(r'\bgh\s+pr\s+merge\b', cmd):
        deny('Use scripts/astra-merge.sh for a gated PR merge.', cmd)
    worker_git_gate(roles, cmd, omp)
    if any(r in QUICK_ROLES for r in roles):
        quick_gate(cmd)
    if any(r in DEV_ROLES for r in roles):
        if re.search(REX_DISPATCH, cmd):
            deny("a dev pane never dispatches a Rex worker", cmd)
        dev_gate(cmd)
    role = next((r for r in roles if r in READ_ONLY_ROLES), None)
    if role in READ_ONLY_ROLES:
        hit = READ_ONLY_FORBIDDEN.search(cmd)
        if hit:
            deny("a %s pane is read-only on the repository: it never runs `%s`. %s Thomas "
                 "dispatches, merges and runs ticket-done.sh." % (role, hit.group(0).strip(),
                 "A finding goes on the PR as a comment; the Builder changes the code." if role == "pr-reviewer"
                 else "Write evidence outside the checkout." if role == "qa"
                 else "A proposal goes in the handoff file, or on a ticket the owner said yes to;"), cmd)

    if sweeping_add_anywhere(cmd):
        deny("this line stages with `git add -A|--all` and no pathspec, or `git add .`, which "
             "also sweeps in files other tickets own and anything untracked. Stage by path: "
             "`git add <file>...` or `git add -A -- <dir>`. "
             "(Judged before the readability gate: six sweeps went out unjudged inside "
             "`git commit -m \"$(cat <<EOF` lines on one project in two days.)" + changed_paths(), cmd)

    cmds = simple_commands(cmd)
    if OUT_OF_SCOPE:
        # NOT the same as approving it. A reader of this log must be able to tell a line this
        # guard examined from one it declined to have an opinion about.
        log("no-opinion(%s)" % OUT_OF_SCOPE[0], cmd)
        sys.exit(0)

    check_self_close(cmds, cmd)
    # Same simple-command boundary as the Git lint; use the dispatcher's policy,
    # never a potentially stale worker checkout. Mixed-runtime projects keep their CLIs.
    if omp and any(posixpath.basename(argv[0]) in ('claude', 'codex') for argv in cmds):
        scripts = os.path.dirname(os.path.realpath(__file__))
        root = os.path.dirname(scripts)
        overlay = runpy.run_path(os.path.join(scripts, 'hook-role-overlay.py'))
        if overlay['native_reviews_only'](overlay['arm_off'](root)):
            from pathlib import Path
            launcher = runpy.run_path(os.path.join(scripts, 'astra-launch.py'))
            rows = launcher['parse_active_assignments'](Path(root) / '.agents/orchestrator.md')
            if all(row['runtime'] == 'omp' for row in rows.values()):
                deny('Full OMP: external review CLIs are disabled; keep native review and QA.', cmd)

    rm_cwd = os.getcwd()                 # follows a literal `cd` on the line; None once it is unknown
    for argv in cmds:
        exe = posixpath.basename(argv[0]) if argv else ""
        if exe == "cd":
            to = os.path.expanduser(argv[1]) if len(argv) == 2 else None
            if to is None or "$" in to or to == "-" or (rm_cwd is None and not os.path.isabs(to)):
                rm_cwd = None
            else:
                to = os.path.join(rm_cwd or "/", to)
                rm_cwd = to if os.path.isdir(to) else rm_cwd     # a failed cd stays where it was

        # -- rm -rf on a worktree path (AST-096) -----------------------------------------
        # Directory removal is not registration removal: `.git/worktrees/<name>/` survives
        # and the next `git worktree add` refuses — silently whenever output was redirected.
        if exe == "rm":
            flags = "".join(a[1:] for a in argv[1:] if a.startswith("-") and not a.startswith("--"))
            recursive = "r" in flags.lower() or "--recursive" in argv
            operands = [a for a in argv[1:] if not a.startswith("-")]
            if recursive and any("worktrees/" in o or o.rstrip("/").endswith("worktrees")
                                 for o in operands):
                deny("rm -rf on a worktree path is refused (AST-096: removing the directory "
                     "leaves .git/worktrees/<name>/ registered, and the next 'git worktree "
                     "add' then refuses — silently, whenever its output was redirected). "
                     "Use: git worktree remove <path> && git worktree prune", cmd)
            # -- rm -rf on a folder the project lives in (9.1.16) --------------------------
            hit = protected_rm_target(operands, rm_cwd) if recursive else None
            if hit:
                deny("recursive rm on %s is refused: it is %s. macOS ignores case in paths, so a "
                     "mistyped spelling names the same folder: nothing separate was created, and there "
                     "is nothing to clean up. A file written through that spelling is already in the "
                     "right place. Remove only the exact file or subfolder you made."
                     % (shlex.quote(hit[0]), hit[1]), cmd)

        args = git_args(argv)
        if args is None:
            continue

        # -- git add -A / git add . (AST-054) --------------------------------------------
        # A sweeping add once committed ~1000 unrelated files, permanently. Name the
        # alternative rather than only refusing.
        if args[:1] == ["add"] and is_sweeping_add(args[1:]):
            deny("git add -A / git add . is refused here (AST-054: a sweeping add once "
                 "committed ~1000 unrelated files permanently). Stage the paths this change "
                 "actually touches, by name." + changed_paths(), cmd)

        # -- git worktree add (AST-028, AST-096) -----------------------------------------
        if args[:2] == ["worktree", "add"]:
            path = first_operand(args, "add")
            if path is not None:
                abs_ok = absoluteness(path)
                if abs_ok is False:
                    deny("git worktree add needs an ABSOLUTE path; got '%s' (AST-028: a "
                         "relative path once resolved through a stale shell cwd and the "
                         "worktree was born somewhere nobody looked). Use "
                         "<repo-root>/.claude/worktrees/<branch-slug>." % path, cmd)
                if abs_ok is None:
                    log("allow-unresolved-path", cmd)
                # A stale registration makes this add refuse. Say so now, with the fix —
                # rather than pruning here, which would mutate the repo while permission for
                # this very command is still being decided.
                if abs_ok:
                    target = os.path.expanduser(path)
                    rc, out = run(["git", "worktree", "list", "--porcelain"])
                    if rc == 0 and out:
                        registered = [l.split(" ", 1)[1] for l in out.splitlines()
                                      if l.startswith("worktree ")]
                        if target in registered and not os.path.isdir(target):
                            deny("'%s' is still registered in .git/worktrees but the "
                                 "directory is gone, so this add will refuse (AST-096). Run "
                                 "`git worktree prune` first, and do not redirect its output."
                                 % target, cmd)
            continue

        # -- git worktree remove (AST-092, AST-097, AST-100, AST-101, AST-115) -----------
        if args[:2] == ["worktree", "remove"]:
            path = first_operand(args, "remove")
            if not path:
                continue
            wt = os.path.expanduser(path)
            if not os.path.isdir(wt):
                continue
            forced = "--force" in args or "-f" in args

            # Uncommitted work dies with the worktree. --force means that was already decided.
            if not forced:
                rc, out = run(["git", "-C", wt, "status", "--short"])
                if rc == 0 and out:
                    deny("worktree '%s' has uncommitted changes and removing it destroys "
                         "them (AST-092):\n%s\nCommit, stash, or re-run with --force once you "
                         "have decided." % (wt, "\n".join(out.splitlines()[:5])), cmd)

            # After the data-loss check on purpose: a human who has not committed should hear
            # that first (measured downstream on the 2.7.15 upgrade). Were the resources released? `scripts/release-worktree-resources.sh`
            # stamps the resolved path after a clean run; no stamp means the reap and the
            # project's plug never ran for it. Until 2.7.15 the only call site for that release
            # was prose at the end of CLEANUP.md — and prose at the end of a ticket is what gets
            # skipped (AST-057). This turns it into a refusal. `--force` does not bypass it:
            # force is about uncommitted files, not about a database left running.
            key = hashlib.sha256(os.path.realpath(wt).encode()).hexdigest()[:16]
            if not os.path.exists(os.path.join(STAMP_ROOT, "harness-released", key)):
                deny("nothing has released this worktree's resources. Run "
                     "`scripts/release-worktree-resources.sh %s` first — it reaps processes "
                     "rooted there, runs the project's plug (.astraler/project/"
                     "cleanup-worktree.sh) and stamps the path so this guard admits the "
                     "removal (AST-100, AST-101)." % wt, cmd)

            # Residency by REAL cwd (lsof), never argv — see the helpers above. Fails CLOSED
            # when lsof cannot enumerate: an unanswered question is not an all-clear.
            wt_r = resolve_path(wt)
            cwd_table = lsof_cwd_table()
            if cwd_table is None:
                deny("cannot verify no process is still rooted inside '%s': `lsof -a -d cwd` "
                     "produced no usable process listing (missing binary, broken PATH, no "
                     "permission, or garbled output). This guard fails closed rather than fall "
                     "back to argv matching — that substitution missed a live broker for three "
                     "hours. Fix lsof, or verify by hand with `lsof -a -d cwd` and re-run." % wt, cmd)
            self_pid = str(os.getpid())
            resident = [(pid, cwd) for pid, cwd in cwd_table.items()
                        if pid != self_pid and cwd_matches(cwd, wt_r)]

            # Broker first: it is a subset of `resident`, so the generic check would shadow
            # the specific guidance (AST-100).
            broker_pid = find_broker_pid(resident)
            if broker_pid:
                deny("a broker is still bound to '%s' (pid %s), by its REAL cwd (lsof), not by "
                     "argv. Once the directory is gone it cannot be found at all (AST-100). Run "
                     "`scripts/release-worktree-resources.sh <worktree>` — resources first, "
                     "then the worktree — then remove." % (wt, broker_pid), cmd)

            # A live process in the tree means a turn ended, not that work finished (AST-097).
            if resident:
                pids = " ".join(pid for pid, _ in resident[:3])
                deny("processes are still running inside '%s' (pids: %s), by REAL cwd (lsof), "
                     "not by argv. A finished turn is not finished work (AST-097). Stop them, "
                     "then remove." % (wt, pids), cmd)
            continue

        # -- git push of the BASE branch (2.8): a merge is not done until the ticket is -----
        # A live project measured the split exactly: every ticket merged-and-pushed in one
        # turn was written back to the tracker; every ticket merged-and-held for a gate was
        # not, and nothing reported the omission (AST-057). The push of the base branch is the
        # one git command every local merge passes through (measured: 12 of 12 recent merges,
        # `git merge --no-ff` then `git push origin main`), so it is where the obligation can
        # REFUSE instead of being remembered. `scripts/ticket-done.sh <id>` verifies the git
        # half, asks the project's plug for the tracker half, runs the project's after-close
        # step and stamps /tmp/harness-ticket-done/<id>; this block asks for the stamp.
        # Squash merges carry no merge commit and are not seen here — stated, not hidden.
        if args[:1] == ["push"]:
            ops = [a for a in args[1:] if not a.startswith("-")]
            remote = ops[0] if ops else "origin"
            spec = ops[1] if len(ops) > 1 else None
            rc, cur = run(["git", "rev-parse", "--abbrev-ref", "HEAD"])
            if spec:
                src, dst = (spec.split(":", 1) + [None])[:2] if ":" in spec else (spec, spec)
            else:
                src, dst = (cur, cur) if rc == 0 else (None, None)
            rc, head = run(["git", "symbolic-ref", "--quiet", "--short",
                            "refs/remotes/%s/HEAD" % remote])
            if rc == 0 and "/" in head:
                base = head.split("/", 1)[1]
            else:
                # No remote HEAD (a clone that never ran `git remote set-head`): "main" is a
                # GUESS, and a project on master/develop would have the wrong branch guarded
                # with no message. Say so — a guess that is silent reads as a fact.
                base = "main"
                log("base-guessed(main: no refs/remotes/%s/HEAD; run `git remote set-head %s -a`)"
                    % (remote, remote), cmd)
            if dst and dst.replace("refs/heads/", "") == base and src:
                rc, up = run(["git", "rev-parse", "--verify", "--quiet",
                              "refs/remotes/%s/%s" % (remote, base)])
                if rc == 0 and up:
                    # FIRST-PARENT ONLY (4.0.3). A Builder's sync merge of the base INTO its ticket branch is a
                    # merge in this range too, and it owes nothing: no ticket closed, nothing learned. Measured
                    # downstream: two pushes refused for a `Ledger:` line on such merges, ten minutes of
                    # history rewriting each. What Thomas merges onto the base is the first-parent line.
                    rc, out = run(["git", "log", "--merges", "--first-parent", "--format=%H%x1f%B%x1e", "%s..%s" % (up, src)])
                    # A SHAPER'S MERGE CLOSES NO TICKET (5.0.4). A Shaper lands its spec, QA plan and
                    # records on the base under `shaper/<epic-id>`, and the epic stays open by design;
                    # ticket-done.sh refuses an open ticket, so this rule asked for a stamp nobody could
                    # make (nizzy, 2026-10-29: the push was reworded to hide the id, which teaches the
                    # shape this rule exists to catch). The mod's own merge check already skips a record
                    # whose role is not builder; this rule now reads the same record, and also accepts
                    # the role word right before the id (`shaper/<id>`, `shaper <id>`, `qa/<id>`) and an explicit `Ticket-done: n/a — <why>`
                    # trailer for a merge that lands no ticket's work.
                    roles = {}
                    rc_t, top = run(["git", "rev-parse", "--show-toplevel"])
                    if rc_t == 0 and top.strip():
                        try:
                            with open(os.path.join(top.strip(), ".astraler", "state", "dispatch-record.json"), encoding="utf-8") as fh:
                                rec = json.load(fh)
                            roles = {k: str((v or {}).get("role") or "") for k, v in rec.items() if isinstance(v, dict)}
                        except (OSError, ValueError):
                            roles = {}
                    missing = []
                    for chunk in (out.split("\x1e") if rc == 0 else []):
                        if "\x1f" not in chunk:
                            continue
                        body = chunk.split("\x1f", 1)[1]
                        subj = body.strip().splitlines()[0] if body.strip() else ""
                        if re.search(r"(?mi)^Ticket-done:\s*n/a\b", body):
                            continue
                        # The FIRST ticket-shaped id in a merge subject is the ticket; later
                        # ones are citations (`… (AST-069)`). Both real merge shapes measured
                        # downstream lead with it: `Merge ABC-490: …` and git's default
                        # `Merge remote-tracking branch 'origin/builder/ABC-467'`.
                        m = re.search(r"\b([A-Z][A-Z0-9]*-[0-9]+)\b", subj)
                        # THE ROLE WORD STANDS RIGHT BEFORE THE ID (6.1.8): `shaper ABC-12`,
                        # `shaper/ABC-12`. Until then `shaper` or `qa` anywhere in the subject
                        # exempted it, so a Builder's `Merge ABC-1: fix the QA - walk` owed no
                        # stamp (planted, 2 of 2 passed). Replayed over 192 first-parent base
                        # merges on two projects since 2026-10-30: 4 exempt before and after,
                        # all four a Shaper's. A subject with no upper-case id is still not
                        # judged: 8 of those 192, none a Builder's (harness upgrades, PR merges,
                        # one spec merge), and a lower-case id matches 2 of the 8.
                        if m and re.search(r"(?:^|[^A-Za-z0-9])(?:shaper|qa)[ /:-]+$", subj[:m.start()], re.I):
                            continue
                        if m and roles.get(m.group(1), "builder") not in ("", "builder"):
                            continue
                        if m and not os.path.exists(os.path.join(STAMP_ROOT, "harness-ticket-done", m.group(1))):
                            if m.group(1) not in missing:
                                missing.append(m.group(1))
                    if missing:
                        deny("this push lands merge(s) for %s on '%s' with no ticket-done "
                             "evidence. For each: `scripts/ticket-done.sh <id> --moved "
                             "\"<ids the write-back promoted, or none>\"` — it verifies the "
                             "work is on the base, asks the project's tracker plug that the "
                             "ticket is closed and released, runs the project's after-close "
                             "step, and stamps the id. Merge-and-hold is where the write-back "
                             "was skipped every time it was measured (AST-057); this is the "
                             "refusal that replaces remembering it." % (", ".join(missing), base), cmd)

                    # THE LEDGER LINE, WHICH WAS A RULE NOTHING COULD REFUSE (AST-138 / 2.9.0).
                    # Thomas's contract has said since 2.0 that a merge carries a `Ledger:`
                    # line and that `Ledger: none` is a valid answer while its absence is not.
                    # Measured in this package on 2026-09-14: 1 of the last 60 commits carried
                    # it. The rule was reachable, documented, advertised on the project's own
                    # site, and enforced by nothing — which is the difference between a rule
                    # the honest follow and a rule that holds (AST-119's closing line).
                    #
                    # A TRAILER, NOT A MENTION. A commit whose prose says "wrote the ledger"
                    # does not satisfy this; the line must start a line. That distinction is
                    # the whole check: prose is what a careful author produces when they mean
                    # to comply, and it is not machine-readable, so a checker that accepted it
                    # would pass on exactly the commits that skipped the step.
                    rc, out = run(["git", "log", "--merges", "--first-parent", "--format=%H%x1f%B%x1e",
                                   "%s..%s" % (up, src)])
                    bare = []
                    for rec in (out.split("\x1e") if rc == 0 else []):
                        rec = rec.strip("\n")
                        if not rec or "\x1f" not in rec:
                            continue
                        sha, body = rec.split("\x1f", 1)
                        if not re.search(r"(?m)^Ledger:[ \t]*\S", body):
                            bare.append(sha[:8])
                    if bare:
                        deny("this push lands merge(s) with no `Ledger:` line: %s. Every merge "
                             "declares what went into the ledger, and `Ledger: none` is a "
                             "valid declaration — its ABSENCE is not, because \"this one "
                             "taught us nothing\" is a conclusion while no line at all is a "
                             "step that was skipped, and from outside those look identical. "
                             "Amend each with a trailer line (`git commit --amend`), not a "
                             "sentence mentioning the ledger: a mention is not machine-"
                             "readable and would pass on exactly the merges that skipped it. "
                             "On the first push after upgrading, merges already on your local "
                             "base will be refused until they carry it — that is the check "
                             "working on the backlog it was built for." % ", ".join(bare), cmd)
            continue

    log("allow", cmd)
    sys.exit(0)


if __name__ == "__main__":
    # A CRASH IS RECORDED (6.1.8). Claude Code reads exit 1 as a non-blocking hook error, so an
    # unexpected exception already failed open; it also left no trace. Still no decision, now
    # with one log line naming the exception. A deny leaves through SystemExit, not caught here.
    try:
        main()
    except Exception as exc:
        log("CRASH(%s)" % type(exc).__name__, exc)
        sys.exit(0)
