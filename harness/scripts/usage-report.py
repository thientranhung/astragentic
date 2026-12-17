#!/usr/bin/env python3
"""Report Claude Code, OMP and Codex model calls for a project and its worktrees.

--project matches a substring of the Claude project directory or session cwd.
Run in the checkout to include its supervised OMP dispatches. Native journals
are read from ~/.omp/agent/sessions and ${CODEX_HOME:-~/.codex}/sessions.
Only Claude transcripts supply Skill, Agent and refusal counts.
"""
from __future__ import annotations

import argparse, collections, json, math, os, re, statistics, sys, time
from datetime import datetime
from pathlib import Path

RATES = {  # $/M tokens: (input, cache_read, cache_write, output)
    "sonnet": (2.0, 0.20, 2.5, 10.0),
    "opus": (4.0, 0.20, 5.0, 20.0),
    "fable": (10.0, 0.25, 12.5, 50.0),
    "haiku": (0.10, 0.01, 0.125, 0.50),
}
SOURCE_RUNTIME = {'Claude': 'claude', 'OMP dispatch': 'omp', 'OMP session': 'omp', 'Codex': 'codex'}
GATE_PREFIXES = ("astragentic-dispatch:", "hook-git-guard", "PreToolUse:Bash hook error")
_ROLE_SCAN_LINES = 60
_RE_AGENT_BA = re.compile(r"--agent(?:=|\s+)ba\b")
_RE_AGENT_QUICK_BUILDER = re.compile(r"--agent(?:=|\s+)quick-builder\b")
_RE_AGENT_DEV = re.compile(r"--agent(?:=|\s+)dev\b")
_RE_THOMAS_MD = re.compile(r"(?<![A-Za-z0-9_-])thomas\.md\b")


def family(model):
    m = str(model or "").lower()
    for k in RATES:
        if m == k or re.search(rf"\bclaude-(?:[\d.]+-)?{k}\b", m):
            return k
    return None


_KNOWN_AGENTS = {
    "thomas", "ba", "shaper", "builder", "quick-builder", "pr-reviewer", "qa", "dev",
}


def _scan_role_markers(path, max_lines=_ROLE_SCAN_LINES):
    """Scan the first ~60 lines of a root-directory transcript for role markers.

    Claude Code writes `{"type":"agent-setting","agentSetting":"<name>"}` near the top
    of each transcript; that is authoritative (otherwise SessionStart hooks that inject
    `overlays/thomas.md` into every root session would misclassify ad-hoc chats such as
    `astra-crew:architect` as Thomas).
    """
    fallback = None
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            for i, line in enumerate(fh):
                if i >= max_lines:
                    break
                if '"agent-setting"' in line:
                    try:
                        rec = json.loads(line)
                    except ValueError:
                        rec = None
                    if isinstance(rec, dict) and rec.get("type") == "agent-setting":
                        agent = str(rec.get("agentSetting") or "").strip().lower()
                        if agent in _KNOWN_AGENTS:
                            return agent
                        if agent:
                            return "other"
                if fallback is None:
                    if "roles/ba.md" in line or _RE_AGENT_BA.search(line):
                        fallback = "ba"
                    elif "roles/quick-builder.md" in line or _RE_AGENT_QUICK_BUILDER.search(line):
                        fallback = "quick-builder"
                    elif "roles/dev.md" in line or _RE_AGENT_DEV.search(line):
                        fallback = "dev"
                    elif (
                        "roles/thomas.md" in line
                        or "thomas-claude.md" in line
                        or "astragentic-dispatch" in line
                        or "dispatch-ticket" in line
                        or _RE_THOMAS_MD.search(line)
                    ):
                        fallback = "thomas"
    except OSError:
        return None
    return fallback


def _lane_role(dir_name):
    # Worktree-directory suffixes identify dispatched lanes directly.
    if "quick-" in dir_name or "builder-quick" in dir_name:
        return "quick-builder"
    if "builder-" in dir_name or "ticket-" in dir_name:
        return "builder"
    if "spec-" in dir_name or "shaper" in dir_name:
        return "shaper"
    if "qa-" in dir_name or "gate-" in dir_name:
        return "qa"
    if "review-" in dir_name:
        return "pr-reviewer"
    if "dev-" in dir_name:
        return "dev"


def role_of(path, dir_name):
    lane = _lane_role(dir_name)
    if lane:
        return lane

    # Root checkout transcripts: classify by role markers in the transcript head,
    # never blindly attributing ad-hoc owner sessions to Thomas.
    role = _scan_role_markers(path)
    if role:
        return role

    # Subagent transcript (<dir>/<session>/subagents/<file>.jsonl): inherit parent session role.
    norm = os.path.normpath(path)
    parts = norm.split(os.sep)
    if len(parts) >= 3 and parts[-2] == "subagents":
        parent_jsonl = os.path.join(
            os.path.dirname(os.path.dirname(os.path.dirname(norm))),
            parts[-3] + ".jsonl",
        )
        if os.path.isfile(parent_jsonl):
            parent_role = _scan_role_markers(parent_jsonl)
            if parent_role:
                return parent_role

    return "other"


def ticket_of(dir_name):
    # The key after the lane prefix, not the first key-shaped token: a transcript directory
    # encodes the whole cwd, and "/2.DEV/2.PRIVATE/" read as ticket DEV-2 for every call.
    m = re.search(
        r"(?:builder|ticket|spec|shaper|qa|gate|review|dev|quick)-([A-Z][A-Z0-9]*-[0-9]+)",
        dir_name,
    )
    return m.group(1) if m else "-"


def _timestamp(value):
    if isinstance(value, (float, int)):
        return value / 1000 if value > 1e12 else value
    if isinstance(value, str):
        try:
            return datetime.fromisoformat(value.replace('Z', '+00:00')).timestamp()
        except (ValueError, OSError, OverflowError):
            pass
    return 0


def _rows(path, markers=()):
    # Skip large unrelated tool results before decoding their JSON.
    try:
        with path.open('rb') as f:
            for line in f:
                if markers and not any(tag in line for tag in markers):
                    continue
                try:
                    row = json.loads(line)
                except ValueError:  # live journals may end mid-entry
                    continue
                if isinstance(row, dict):
                    yield row
    except OSError:
        return


def _recent(paths, since):
    for path in paths:
        try:
            if path.stat().st_mtime >= since:
                yield path
        except OSError:
            continue


def _stats():
    return {'calls': 0, 'ctx': [], 'in': 0, 'cr': 0, 'cw': 0, 'out': 0, 'usd': 0.0, 'unknown': 0}


class _Report:
    def __init__(self, project, days):
        self.project = project
        self.now = time.time()
        self.since = self.now - days * 86400
        self.seen = set()
        self.sources = collections.Counter()
        self.per_role = collections.defaultdict(_stats)
        self.per_ticket = collections.defaultdict(lambda: dict(_stats(), skills=collections.Counter(), agents=0))
        self.skills = collections.Counter()
        self.gates = collections.Counter()
        self.agents = collections.Counter()
        self.missing = 0

    def recent(self, timestamp):
        return self.since <= _timestamp(timestamp) <= self.now

    def add(self, source, identity, role, ticket, tokens, cost=None, rates=None):
        # Dispatch summaries and persistent journals share the same OMP call IDs.
        key = (SOURCE_RUNTIME[source], identity)
        if key in self.seen or any(type(n) is not int or n < 0 for n in tokens) or not any(tokens):
            return False
        self.seen.add(key)
        self.sources[source] += 1
        if rates:
            cost = sum(n * price for n, price in zip(tokens, rates)) / 1e6
        elif type(cost) not in (float, int) or not math.isfinite(cost) or cost <= 0:
            cost = None
        inp, cr, cw, out = tokens
        for group in (self.per_role[role], self.per_ticket[ticket]):
            group['calls'] += 1
            group['ctx'].append(inp + cr + cw)
            group['in'] += inp
            group['cr'] += cr
            group['cw'] += cw
            group['out'] += out
            if cost is None:
                group['unknown'] += 1
            else:
                group['usd'] += cost
        return True


def _omp_call(report, source, identity, role, ticket, timestamp, usage):
    if not isinstance(identity, str) or not identity or not isinstance(usage, dict) or not report.recent(timestamp):
        return
    tokens = tuple(usage.get(k, 0) for k in ('input', 'cacheRead', 'cacheWrite', 'output'))
    cost = usage.get('cost')
    if isinstance(cost, dict):
        cost = cost.get('total')
    report.add(source, identity, role, ticket, tokens, cost)


def _dispatches(report):
    project = Path.cwd()
    lanes = project / '.astraler/state/lanes/rex'
    for path in lanes.glob('*/record.json'):
        try:
            row = json.loads(path.read_bytes())
        except (ValueError, OSError):
            continue
        if not isinstance(row, dict) or row.get('runtime') != 'omp':
            continue
        workspace = str(row.get('workspace') or '')
        if report.project not in workspace and report.project not in project.name:
            continue
        role = row.get('role')
        if role == 'builder' and row.get('kind') == 'quick':
            role = 'quick-builder'
        if not isinstance(role, str) or role not in _KNOWN_AGENTS:
            role = 'other'
        ticket = str(row.get('key')).partition(':')[2]
        if not re.fullmatch(r'[A-Z][A-Z0-9]*-\d+', ticket):
            ticket = ticket_of(workspace)
        try:
            data = json.loads(path.with_name('usage.json').read_bytes())
        except (ValueError, OSError):
            data = None
        if not isinstance(data, dict) or not isinstance(data.get('calls'), list):
            if report.recent(row.get('dispatched_at')):
                report.missing += 1
            continue
        for call in data['calls']:
            if isinstance(call, dict):
                _omp_call(report, 'OMP dispatch', call.get('id'), role, ticket, call.get('timestamp'), call)


def _omp_session(report, path):
    # The title may precede the session header; nested subagents have their own header.
    rows = _rows(path, (b'"session"', b'"assistant"', b'"model_usage"'))
    header = next((r for r in rows if r.get('type') == 'session'), {})
    cwd = header.get('cwd')
    if not isinstance(cwd, str) or report.project not in cwd:
        return
    session = header.get('id') or path.stem
    role, ticket = _lane_role(cwd) or 'other', ticket_of(cwd)
    for row in rows:
        if row.get('type') == 'model_usage':  # auxiliary calls, e.g. titles and recaps
            message = row
        elif row.get('type') == 'message':
            message = row.get('message')
            if not isinstance(message, dict) or message.get('role') != 'assistant':
                continue
        else:
            continue
        identity = message.get('responseId')
        if not identity and row.get('id'):
            identity = f"{session}:{row['id']}"
        _omp_call(report, 'OMP session', identity, role, ticket,
                  row.get('timestamp') or message.get('timestamp'), message.get('usage'))


def _codex_rollout(report, path):
    rows = _rows(path, (b'"session_meta"', b'"token_usage_record"', b'"token_count"'))
    meta = next((r.get('payload') for r in rows if r.get('type') == 'session_meta'), None)
    cwd = meta.get('cwd') if isinstance(meta, dict) else None
    if not isinstance(cwd, str) or report.project not in cwd:
        return
    session = str(meta.get('id') or meta.get('session_id') or path.stem)
    role, ticket = _lane_role(cwd) or 'other', ticket_of(cwd)
    # Modern rollouts mirror direct per-response records as token_count snapshots.
    # Only use snapshots on older rollouts, once per cumulative counter value.
    legacy = {}
    for row in rows:
        payload = row.get('payload')
        if not isinstance(payload, dict):
            continue
        stamp = row.get('timestamp')
        if row.get('type') == 'token_usage_record':
            usage = payload.get('usage')
            if not isinstance(usage, dict):
                continue
            legacy = None
            identity = payload.get('response_id') or (session, str(row.get('ordinal', stamp)))
        elif (legacy is not None and row.get('type') == 'event_msg' and payload.get('type') == 'token_count'):
            info = payload.get('info')
            if not isinstance(info, dict) or not isinstance(info.get('last_token_usage'), dict):
                continue
            usage = info['last_token_usage']
            total = info.get('total_token_usage')
            counter = total.get('total_tokens') if isinstance(total, dict) else None
            identity = (session, counter if type(counter) is int else str(stamp))
            if identity in legacy:
                continue
        else:
            continue
        inp = usage.get('input_tokens', 0)
        cr = usage.get('cached_input_tokens', 0)
        cw = usage.get('cache_write_input_tokens', 0)
        if not all(type(n) is int for n in (inp, cr, cw)):
            continue
        # Cached input is part of input; reasoning output is part of output.
        tokens = (inp - cr - cw, cr, cw, usage.get('output_tokens', 0))
        if legacy is not None:
            legacy[identity] = (stamp, tokens)
        elif report.recent(stamp) and isinstance(identity, (str, tuple)):
            report.add('Codex', identity, role, ticket, tokens)
    if legacy:
        for identity, (stamp, tokens) in legacy.items():
            if report.recent(stamp):
                report.add('Codex', identity, role, ticket, tokens)


def _claude(report):
    base = Path.home() / '.claude/projects'
    for folder in base.glob('*'):
        if report.project not in folder.name:
            continue
        for pattern in ('*.jsonl', '*/subagents/*.jsonl'):
            for path in _recent(folder.glob(pattern), report.since):
                _claude_session(report, path, folder.name)


def _claude_session(report, path, dir_name):
    role, ticket = role_of(path, dir_name), ticket_of(dir_name)
    markers = (b'"usage"', b'"tool_use"', b'"tool_result"')
    for index, row in enumerate(_rows(path, markers)):
        m = row.get('message')
        if not isinstance(m, dict) or ('timestamp' in row and not report.recent(row['timestamp'])):
            continue
        usage = m.get('usage')
        if m.get('role') == 'assistant' and isinstance(usage, dict) and usage:
            mid = m.get('id')
            if not isinstance(mid, str) or not mid:
                mid = (path, index)
            tokens = tuple(usage.get(k, 0) for k in ('input_tokens', 'cache_read_input_tokens',
                                                     'cache_creation_input_tokens', 'output_tokens'))
            if not report.add('Claude', mid, role, ticket, tokens, rates=RATES.get(family(m.get('model')))):
                continue
        content = m.get('content')
        if not isinstance(content, list):
            continue
        for block in content:
            if not isinstance(block, dict):
                continue
            if block.get('type') == 'tool_use':
                name = block.get('name')
                args = block.get('input') or {}
                if not isinstance(args, dict):
                    continue
                if name == 'Skill':
                    skill = str(args.get('skill', '?'))
                    report.skills[skill] += 1
                    report.per_ticket[ticket]['skills'][skill] += 1
                elif name in ('Agent', 'Task'):
                    report.agents[str(args.get('subagent_type', '?'))] += 1
                    report.per_ticket[ticket]['agents'] += 1
            elif block.get('type') == 'tool_result':
                text = block.get('content')
                if isinstance(text, list):
                    text = ' '.join(str(x.get('text', '')) for x in text if isinstance(x, dict))
                if not isinstance(text, str):
                    continue
                # A quoted hook log mid-text is not a refusal the model received.
                first = text.lstrip().split('\n', 1)[0].removeprefix('<tool_use_error>')
                if first.startswith(GATE_PREFIXES):
                    report.gates[first[:70]] += 1


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--project', default=Path.cwd().name)
    ap.add_argument('--days', type=int, default=7)
    ap.add_argument('--by', default='all', choices=('role', 'ticket', 'skill', 'gate', 'subagent', 'all'))
    a = ap.parse_args()
    report = _Report(a.project, a.days)
    _dispatches(report)
    for path in _recent((Path.home() / '.omp/agent/sessions').rglob('*.jsonl'), report.since):
        _omp_session(report, path)
    codex = Path(os.getenv('CODEX_HOME') or Path.home() / '.codex')
    for path in _recent((codex / 'sessions').rglob('rollout-*.jsonl'), report.since):
        _codex_rollout(report, path)
    _claude(report)
    skills, gates, agents = report.skills, report.gates, report.agents
    if report.missing:
        print(f'OMP dispatches without usage.json: {report.missing} (not included in calls)')
    if not (report.sources or skills or gates or agents):
        print(f"no transcripts with usage for project '{a.project}' in the last {a.days} days")
        return 1

    def med(xs):
        return int(statistics.median(xs)) if xs else 0

    def price(v):
        if v['calls'] == v['unknown']:
            return '—'
        return '<0.01' if v['usd'] < 0.01 else f"{v['usd']:,.2f}"

    print(f"usage-report · project '{a.project}' · last {a.days} days · {len(report.seen)} model calls")
    print('Calls: ' + ' · '.join(f'{s}: {report.sources[s]:,}' for s in SOURCE_RUNTIME))
    if a.by in ('role', 'all'):
        print('\n## by role\n| role | calls | median context | input | cache read | cache write | output | known $ | unpriced calls |\n|---|---|---|---|---|---|---|---|---|')
        for role, v in sorted(report.per_role.items(), key=lambda kv: -kv[1]['usd']):
            print(f"| {role} | {v['calls']:,} | {med(v['ctx']):,} | {v['in']:,} | {v['cr']:,} | {v['cw']:,} | {v['out']:,} | {price(v)} | {v['unknown']:,} |")
    if a.by in ('ticket', 'all'):
        print('\n## by ticket (top 15 by known $)\n| ticket | calls | median context | subagents | skills | known $ | unpriced calls |\n|---|---|---|---|---|---|---|')
        for tk, v in sorted(report.per_ticket.items(), key=lambda kv: -kv[1]['usd'])[:15]:
            sk = ', '.join(f"{k}×{n}" if n > 1 else k for k, n in v['skills'].most_common(6))
            print(f"| {tk} | {v['calls']:,} | {med(v['ctx']):,} | {v['agents']} | {sk} | {price(v)} | {v['unknown']:,} |")
    if a.by in ("skill", "all"):
        print("\n## skills (Skill tool calls)\n| skill | calls |\n|---|---|")
        for k, n in skills.most_common(): print(f"| {k} | {n} |")
    if a.by in ("subagent", "all"):
        print("\n## subagents (Agent tool spawns)\n| type | spawns |\n|---|---|")
        for k, n in agents.most_common(): print(f"| {k} | {n} |")
    if a.by in ("gate", "all"):
        print("\n## refusals seen by the model (first line of the tool result)\n| refusal | count |\n|---|---|")
        for k, n in gates.most_common(25): print(f"| {k} | {n} |")
    print('\nKnown $ includes Claude list-price estimates and positive OMP-reported costs only. '
          'Unpriced calls are excluded from dollar amounts. Skills, subagents and refusals are Claude-only. '
          'Not visible here: hook passes, UI chips/toasts, advisor calls, RECEIVED acks.')
    return 0


if __name__ == "__main__":
    sys.exit(main())
