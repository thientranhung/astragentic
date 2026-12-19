#!/usr/bin/env python3
"""Run isolated Rex workers or interactive Orca OMP Builders. A turn is not a gate receipt."""
import argparse
from contextlib import ExitStack
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import runpy
import shlex
import signal
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import time
import uuid

SCRIPT = Path(__file__).resolve()
PREFIX = {'builder': 'ticket', 'shaper': 'spec', 'pr-reviewer': 'review', 'qa': 'qa',
          'dev': 'dev', 'quick-builder': 'quick-builder'}
ACTIVE = {'starting', 'running', 'asking'}


def git(path, *args):
    return subprocess.check_output(['git', '-C', path, *args], text=True).strip()


def checkout(base, ws):
    for path in (base, ws):
        if Path(git(path, 'rev-parse', '--show-toplevel')).resolve() != path:
            raise ValueError('expected checkout root: ' + str(path))
    common = git(base, 'rev-parse', '--path-format=absolute', '--git-common-dir')
    if ws == base or git(ws, 'rev-parse', '--path-format=absolute', '--git-common-dir') != common:
        raise ValueError('worker needs its own linked worktree of this repository')
    if Path(common).parent.resolve() != base:
        raise ValueError('dispatch from the main checkout only')
    return git(ws, 'branch', '--show-current')


def validate(base, brief, role):
    body = re.sub(r'```.*?```', '', brief, flags=re.S)
    if role == 'shaper':
        ux = re.search(r'^[ \t]*UX[ \t]*:[ \t]*(.+)$', body, re.M | re.I)
        if not ux or not ux[1].strip():
            raise ValueError('Shaper brief needs UX: <prd.md> — UJ-n or UX: n/a — why')
        if re.match(r'n/a\b', ux[1], re.I):
            return
        path = ux[1].split()[0].strip("'`\"")
        ids = re.findall(r'\bUJ-\d+\b', ux[1])
        if not ids or not path.lower().endswith('.md') or Path(path).is_absolute():
            raise ValueError('expected repo-relative PRD and journey IDs')
        prd = git(base, 'show', 'HEAD:' + path)
        for journey in ids:
            if not re.search(r'^[ \t]*#{2,4}[ \t]+' + journey + r'\b', prd, re.M):
                raise ValueError('missing PRD heading ' + journey)
        return
    if role != 'builder':
        return
    qa = re.search(r'^[ \t]*QA[ \t]*:[ \t]*(walk|probe|verify|none)\b', body, re.M | re.I)
    if not qa:
        raise ValueError('Builder brief needs QA: walk|probe|verify|none')
    plan = re.search(r'^[ \t]*QA plan[ \t]*:[ \t]*(\S+)', body, re.M | re.I)
    if plan and qa[1].lower() != 'none' and not (base / plan[1].strip("'`\"")).is_file():
        raise ValueError('missing QA plan')
    flow = '\n'.join(re.findall(r'^[ \t]*FLOW[ \t]*:[^\n]*(?:\n[ \t]+[^\n]*)*', body, re.M | re.I))
    if not re.search(r'\bastra-ui\b', flow):
        return qa[1].lower()
    if re.search(r'^[ \t]*UX[ \t]*:[ \t]*n/a\b', body, re.M | re.I):
        raise ValueError('astra-ui conflicts with UX: n/a')
    for heading in ('Glance', 'States', 'Criteria'):
        if not re.search(r'^[ \t]*## ' + heading + r'\b', body, re.M):
            raise ValueError('missing ## ' + heading)

    def plug(name):
        lines = (base / '.astraler/project' / name).read_text().splitlines()
        return [s.strip() for s in lines if s.strip() and not s.lstrip().startswith('#')]

    spine = plug('design-spine')
    if not spine:
        raise ValueError('empty design-spine')
    for path in spine:
        git(base, 'cat-file', '-e', 'HEAD:' + path)
    roots = [base / '.agents', base / '.claude', Path.home() / '.claude']
    if not any(name in flow.split('astra-ui')[0] and (root / 'skills' / name / 'SKILL.md').is_file()
               for name in plug('anti-slop-skills') for root in roots):
        raise ValueError('FLOW needs an installed anti-slop skill before astra-ui')
    return qa[1].lower()


def owned_rows(lanes, host, dispatcher):
    if lanes.resolve() != lanes:
        raise ValueError('unsafe lane directory')
    if not lanes.exists():
        return
    for folder in lanes.iterdir():
        path = folder / 'record.json'
        if (not re.fullmatch('[0-9a-f]{32}', folder.name) or folder.is_symlink()
                or path.is_symlink() or not path.is_file()):
            continue
        try:
            row = load(folder)
        except (OSError, ValueError, KeyError, TypeError, RecursionError):
            continue  # Unprovable identity: never attribute the record to this pane.
        if row.get('host') == host and row.get('dispatcher') == dispatcher:
            yield row


def questions(lanes, host, dispatcher, *, include_completions=False):
    pending = []
    now = time.time() if include_completions else None
    for row in owned_rows(lanes, host, dispatcher):
        state = row.get('state')
        if row.get('open') and state in ('asking', 'blocked'):
            item = {k: row.get(k) for k in ('id', 'key', 'turn', 'count', 'epoch')}
            if state == 'blocked':
                item.update(blocked=True, count=1, epoch=row['turn'])
            pending.append(item)
        elif now is not None and state in ('answered', 'failed'):
            # A terminal can exit before the next 30 s poll. Retain ten polls of
            # completions on republish, not the dispatcher's entire lane history.
            stamp = row.get('handed_back_at' if state == 'answered' else 'failed_at')
            # A cut turn in a worker that is still open stays pending, like an Ask: the
            # dispatcher is reminded when no new turn follows (field: open and idle 18 min).
            waiting = state == 'failed' and row.get('open') is True
            if row.get('collected') == row.get('turn') and not waiting:
                # The dispatcher closed this worker at this turn: it has the result, so a
                # bell would cost it a turn to say so (field: 10 of 12 bells after the close).
                continue
            if (type(stamp) in (int, float) and (now - 300 <= stamp or waiting) and stamp <= now
                    and ticket_key(row.get('key'))[0] == 'ticket' and type(row.get('turn')) is int):
                item = dict(id=row['id'], key=row['key'], turn=row['turn'], state=state, at=int(stamp * 1000))
                if state == 'failed' and row.get('open') is True:
                    # A cut turn in a live worker: OMP can retry by itself (field: turn 1
                    # failed, turn 2 answered 7 min later). The bell must not read as dead.
                    item['open'] = True
                pending.append(item)
    return pending


PRIORITY = ('asking', 'blocked', 'failed', 'unknown', 'running', 'starting', 'answered')
STAGES = {'ticket': 'builder', 'review': 'pr-reviewer', 'qa': 'qa'}


def observed_state(lanes, row):
    # Never call current(): reading the board must not create a lease or retire a lane.
    state = row.get('state')
    if (state not in PRIORITY or type(row.get('turn')) is not int or row['turn'] < 0
            or type(row.get('open', False)) is not bool):
        return 'unknown'
    if not row.get('open'):
        return state
    lease = lanes / row['id'] / 'terminal.lock'
    if lease.is_symlink() or not lease.is_file():
        return 'unknown'
    try:
        with lease.open('rb') as stream:
            fcntl.flock(stream, fcntl.LOCK_SH | fcntl.LOCK_NB)
    except BlockingIOError:
        return state
    except OSError:
        pass
    return 'unknown'


def ticket_key(key):
    if isinstance(key, str):
        match = re.fullmatch(r'(ticket|review|qa):([A-Za-z0-9][A-Za-z0-9_.-]*)', key)
        if match:
            return match.groups()
    return None, None


def index_stage(groups, row, state):
    stage, ticket = ticket_key(row.get('key'))
    if not ticket:
        return
    stages = groups.setdefault(ticket, {})
    stamp = row.get('dispatched_at')
    if type(stamp) not in (float, int) or not 0 < stamp < math.inf:
        # An unordered record could supersede any other round.
        stamp, state = math.inf, 'unknown'
    if stage in stages:
        previous = stages[stage]['dispatched_at']
        if previous > stamp:
            return
        if previous == stamp:
            state = 'unknown'
    if row.get('role') != STAGES[stage]:
        state = 'unknown'
    completed = row.get('handed_back_at', stamp)
    if type(completed) not in (float, int) or not stamp <= completed < math.inf:
        completed, state = math.inf, 'unknown'
    # Leave the live reservation intact even when proof is unusable.
    stages[stage] = dict(state=state, dispatched_at=stamp, completed=completed, head=row.get('head'),
                         base_head=row.get('base_head'), qa_required=row.get('qa_required'),
                         answer=row.get('answer') if stage != 'ticket' else None)


def gate_label(row, sha, after, review):
    if not row:
        return 'missing'
    if row['state'] == 'unknown':
        return 'unknown'
    if row['dispatched_at'] <= after or row.get('base_head') != sha:
        return 'stale'
    if row['state'] != 'answered':
        return row['state']
    if row.get('head') != sha:
        return 'stale'
    answer = row.get('answer')
    if not isinstance(answer, str) or re.search(r'^[ \t]*(?:```|~~~|BLOCKED\b|[>*]+[ \t*]*(?:Verdict|Reviewed):)', answer, re.M | re.I):
        return 'unknown'
    verdicts = re.findall(r'^[ \t]*Verdict:[ \t]*(.*)$', answer, re.M | re.I)
    reviewed = re.findall(r'^[ \t]*Reviewed:[ \t]*(.*)$', answer, re.M | re.I)
    if reviewed and reviewed != [sha]:
        return 'stale'
    if review and not reviewed:
        return 'unknown'
    allowed = ('approve', 'changes') if review else ('PASS', 'CONCERNS', 'FAIL')
    return verdicts[0] if len(verdicts) == 1 and verdicts[0] in allowed else 'unknown'


def pr_required(base):
    if not (base / '.astraler/project/review-gate').exists():
        return False
    return runpy.run_path(str(SCRIPT.with_name('hook-role-overlay.py')))['review_gate_on'](base)


def workflow(stages, require_review):
    # Handbacks guide the next check. They are not GitHub reviews or QA receipts.
    result = dict(build='missing', review='missing', qa='missing', next='inspect')
    builder = stages.get('ticket')
    if not builder:
        return result
    result['build'] = builder['state']
    if builder['state'] != 'answered':
        return result
    sha = builder.get('head')
    mode = builder.get('qa_required')
    if not isinstance(sha, str) or not re.fullmatch('[0-9a-f]{40}', sha) or mode not in ('none', 'walk', 'probe', 'verify'):
        result['build'] = 'unknown'
        return result
    review = stages.get('review') if require_review else None
    result['review'] = gate_label(review, sha, builder['completed'], True) if require_review else 'off'
    result['qa'] = 'none' if mode == 'none' else gate_label(
        stages.get('qa'), sha, max(builder['completed'], (review or builder)['completed']), False)
    if result['review'] in ('missing', 'stale'):
        result['next'] = 'review'
    elif result['review'] == 'changes':
        result['next'] = 'builder'
    elif result['review'] in ('approve', 'off'):
        if result['qa'] in ('missing', 'stale'):
            result['next'] = 'qa'
        elif result['qa'] in ('none', 'PASS'):
            result['next'] = 'verify'
        elif result['qa'] == 'FAIL':
            result['next'] = 'builder'
    return result


def snapshot(lanes, host, dispatcher, inspect=None):
    rows, groups = [], {}
    exact = inspect and re.fullmatch('[0-9a-f]{32}', inspect)
    if inspect is not None and not re.fullmatch(r'(?:[a-z-]+:)?[A-Za-z0-9][A-Za-z0-9_.-]*', inspect):
        raise ValueError('invalid inspection key')
    scope = (ticket_key(inspect)[1] or inspect) if inspect else None
    for row in owned_rows(lanes, host, dispatcher):
        key = row.get('key')
        ticket = ticket_key(key)[1]
        if inspect and not exact and key != inspect and ticket != scope:
            continue
        state = observed_state(lanes, row)
        index_stage(groups, row, state)
        if (exact and row['id'] != inspect) or (inspect and inspect.startswith(('qa:', 'review:')) and key != inspect):
            continue
        item = dict(state=state, open=row.get('open') is True)
        for field in ('id', 'key', 'role', 'kind', 'host', 'runtime', 'model', 'effort', 'head'):
            value = row.get(field)
            item[field] = value if isinstance(value, str) and re.fullmatch(r'[\w.:/@+-]{1,128}', value) else None
        for field in ('turn', 'epoch'):
            value = row.get(field)
            item[field] = value if type(value) is int and value >= 0 else None
        rows.append(item)
    rows.sort(key=lambda r: (not r['open'], PRIORITY.index(r['state']), r['id']))
    visible = rows[:64]
    required = pr_required(lanes.parents[3]) if groups else False
    for item in visible:
        item['workflow'] = workflow(groups.get(ticket_key(item['key'])[1], {}), required)
    return dict(observedAt=time.time(), rows=visible, truncated=len(rows) > 64)


def publish_questions(lanes, dispatcher):
    # Derived bell input only. Never copy answers, errors or form data.
    if not re.fullmatch(r'[A-Za-z0-9:_-]{1,128}', dispatcher):
        return
    target = lanes / ('.questions-' + dispatcher)
    with (lanes / '.questions.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        pending = questions(lanes, 'orca', dispatcher, include_completions=True)
        if pending:
            tmp = lanes / ('.questions.' + uuid.uuid4().hex)
            with tmp.open('x') as stream:
                json.dump(pending, stream)
            tmp.replace(target)
        else:
            target.unlink(missing_ok=True)


def save(folder, record, **changes):
    notify_states = ('asking', 'blocked', 'answered', 'failed')
    was_pending = record.get('state') in notify_states
    record.update(changes)
    if changes.get('state') in ('answered', 'blocked'):
        record['handed_back_at'] = time.time()
    elif changes.get('state') == 'failed' and record.get('host') == 'orca':
        record['failed_at'] = time.time()
    elif changes.get('state') == 'running':
        record.pop('handed_back_at', None)
        record.pop('failed_at', None)
    asking = record.get('state') == 'asking'
    if not asking:
        record.pop('count', None)
    tmp = folder / 'record.tmp'
    tmp.write_text(json.dumps(record, ensure_ascii=False) + '\n')
    tmp.replace(folder / 'record.json')
    if (was_pending or record.get('state') in notify_states) and record.get('host') == 'orca':
        publish_questions(folder.parent, record['dispatcher'])


def load(folder):
    row = json.loads((folder / 'record.json').read_text())
    if not isinstance(row, dict) or row.get('id') != folder.name:
        raise ValueError('dispatch identity mismatch')
    return row


def resident_record(folder):
    if (folder.resolve() != folder or (folder / 'record.json').is_symlink()
            or not (folder / 'record.json').is_file() or (folder.parent / '.lock').is_symlink()
            or (folder / 'terminal.lock').is_symlink() or (folder / 'record.tmp').is_symlink()):
        raise ValueError('unsafe lane record')
    row = load(folder)
    host = 'orca' if os.getenv('ORCA_PANE_KEY') else 'rex'
    if row.get('host') != host or row.get('dispatcher') != host_identity(row):
        raise ValueError('not this dispatcher')
    return row


def current(folder, reader=load):
    row = reader(folder)
    if not row.get('open'):
        return row
    with (folder / 'terminal.lock').open('a') as lease:
        try:
            fcntl.flock(lease, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return row
        row = reader(folder)
        if row.get('open'):
            row['open'] = False
            if row['state'] in ACTIVE:
                save(folder, row, state='failed', error='worker supervisor lost')
            else:
                save(folder, row)
    return row


def launch(base, ws, row):
    build = runpy.run_path(str(SCRIPT.with_name('astra-launch.py')))['build_launch_plan']
    plan = build(row['role'], base, workspace=ws, kind=row['kind'], dispatch=row['key'])
    if row.get('host') == 'orca' and plan['runtime'] != 'omp':
        raise ValueError('Orca Builder requires an explicit omp assignment; no runtime fallback')
    if plan['runtime'] not in ('omp', 'claude'):
        raise ValueError('Rex requires an explicit omp or claude assignment')
    return plan


def builder_claim(base, row, evidence):
    tracker = base / 'scripts/tracker.sh'
    plug = base / '.astraler/project/tracker-state.sh'
    configured = plug.exists() or plug.with_name('tracker').exists()
    if not tracker.is_file():
        if configured or evidence:
            raise ValueError('missing tracker reader')
        return
    ticket = row['key'].split(':', 1)[1]
    try:
        probe = subprocess.run(['bash', tracker, 'state', ticket], cwd=base, text=True,
                               stdout=subprocess.PIPE, timeout=30, env=dict(os.environ, ASTRA_CLAIM_PROBE='1'))
    except subprocess.TimeoutExpired:
        # Raised before the lane folder, the record or the worker exist (field: a tracker outage).
        raise ValueError('tracker unreachable: no answer in 30 s. Nothing was dispatched; '
                         'retry the same dispatch when the tracker answers') from None
    if probe.returncode == 3 and not configured and not evidence:
        return
    state = probe.stdout.strip().split()
    if probe.returncode or len(state) != 2 or len(probe.stdout.strip().splitlines()) != 1:
        raise ValueError('tracker cannot confirm an open claimed ticket')
    status, who = state
    if state != ['display-only', '-']:
        if (evidence or status.lower() in ('closed', 'done', 'completed', 'unclaimed', 'unreachable', 'display-only')
                or who.lower() in ('-', 'null', 'none', 'unassigned')):
            raise ValueError('tracker cannot confirm an open claimed ticket')
        return
    # Only an explicit project response can request manual verification. A network
    # failure, a missing plug or an uncommitted local edit must never select it.
    if (not os.access(plug, os.X_OK) or plug.is_symlink() or
            subprocess.check_output(['git', 'show', 'HEAD:' + str(plug.relative_to(base))], cwd=base) != plug.read_bytes()):
        raise ValueError('display-only requires a committed tracker-state.sh')
    if not evidence:
        raise ValueError('display-only requires fresh Jira MCP readback via --claim-readback')
    data = json.loads(evidence.read_text())
    expected = dict(source='jira-mcp', ticket=ticket, branch=row['branch'], head=row['base_head'],
                    dispatcher=row['dispatcher'], statusCategory='indeterminate', resolution=None)
    if not isinstance(data, dict) or any(k not in data or data[k] != v for k, v in expected.items()):
        raise ValueError('readback must match this in-progress ticket, branch, HEAD and dispatcher')
    for key in ('assignee', 'expectedAssignee', 'claimId', 'readbackId'):
        value = data.get(key)
        if not isinstance(value, str) or not re.fullmatch(r'[\w:][\w.:@-]{0,199}', value) or value.lower() in ('null', 'none', 'unassigned'):
            raise ValueError('missing Jira claim identity or readback ID')
    if data['claimId'] == data['readbackId']:
        raise ValueError('separate claim write and readback required')
    if data['assignee'] != data['expectedAssignee']:
        raise ValueError('Jira assignee differs from the claimed account')
    checked = data.get('checkedAt')
    if type(checked) is not int or not 0 <= time.time() - checked <= 300:
        raise ValueError('need a fresh Jira MCP readback (last 300 seconds)')
    row['manual_claim'] = dict(expected, checkedAt=checked, assignee=data['assignee'],
                               claimId=data['claimId'], readbackId=data['readbackId'])


def builder_adoption(line, previous, row, ws):
    """Bind a resident's explicit reviewed file set to the next worker, not a ticket title."""
    match = re.fullmatch(r'Adopt-Builder: ([0-9a-f]{32}) ([0-9a-f]{40}) (.+)', line)
    if (not match or not previous or previous['id'] != match[1] or previous.get('open') is not False
            or not previous.get('interactive')
            or not (previous.get('state') == 'failed' or
                    (previous.get('state') == 'blocked' and previous.get('head') == row['base_head']
                     and str(previous.get('answer', '')).startswith('BLOCKED: INCOMPLETE DRAFT\n')))
            or row['role'] != 'builder' or row['runtime'] != 'omp' or not row['interactive']
            or any(previous.get(k) != row[k] for k in ('key', 'role', 'kind', 'host', 'runtime', 'dispatcher', 'workspace', 'branch'))
            or row['base_head'] != match[2] or not re.fullmatch('[0-9a-f]{40}', previous['base_head'])
            or subprocess.run(['git', '-C', ws, 'merge-base', '--is-ancestor', previous['base_head'], match[2]]).returncode):
        raise ValueError('expected latest closed failed or incomplete-draft OMP Builder on this assignment and reviewed HEAD')
    pins = json.loads(match[3])
    if not isinstance(pins, list) or not pins or len(match[3]) > 32768:
        raise ValueError('expected reviewed Builder files')
    paths = []
    for pin in pins:
        if (not isinstance(pin, list) or len(pin) != 2 or not all(isinstance(x, str) for x in pin)
                or not re.fullmatch(r'(?:(?!\.{1,2}(?:/|$)|\.git(?:/|$))[A-Za-z0-9_.][A-Za-z0-9_.-]*/)*'
                                    r'(?!\.{1,2}$|\.git$)[A-Za-z0-9_.][A-Za-z0-9_.-]*', pin[0])
                or not re.fullmatch('[0-9a-f]{64}', pin[1])):
            raise ValueError('expected literal Builder path and sha256 digest')
        path = ws / pin[0]
        if (path.resolve() != path or not path.is_file() or path.stat().st_mode & 0o111
                or hashlib.sha256(path.read_bytes()).hexdigest() != pin[1]):
            raise ValueError('reviewed Builder file changed')
        paths.append(pin[0])
    status = subprocess.check_output(['git', '-C', ws, 'status', '--porcelain=v1', '-z', '--no-renames',
                                      '-uall', '--ignore-submodules=none']).decode().split('\0')[:-1]
    if (paths != sorted(set(paths)) or any(item[:3] not in (' M ', '?? ') for item in status)
            or sorted(item[3:] for item in status) != paths):
        raise ValueError('reviewed Builder paths must exactly match unstaged changes')
    return dict(worker=row['id'], key=row['key'], branch=row['branch'], workspace=str(ws), head=match[2], drafts=pins)


def dispatch(base, lanes, args):
    parent = os.getenv('ORCA_PANE_KEY' if args.orca else 'REX_BLOCK')
    if (not parent or os.getenv('ASTRA_REX_WORKER') or (not args.orca and os.getenv('HERDR_ENV') == '1')
            or (os.getenv('REX_BLOCK') and os.getenv('ORCA_PANE_KEY'))):
        raise ValueError('dispatch from a single resident host: Rex block or Orca pane with --orca')
    if args.orca and (args.role != 'builder' or args.headless):
        raise ValueError('--orca supports interactive ticket Builders only')
    if args.orca and not args.kind:
        raise ValueError('--orca requires --kind full or --kind quick from the tracker')
    if not re.fullmatch(PREFIX[args.role] + r':[A-Za-z0-9][A-Za-z0-9_.-]*', args.key):
        raise ValueError('expected ' + PREFIX[args.role] + ':<id>')
    ws = args.workspace.resolve(strict=True)
    branch = checkout(base, ws)
    if args.role in ('qa', 'pr-reviewer') and branch:
        raise ValueError('review and QA require a detached reviewed SHA')
    if args.role in ('builder', 'quick-builder') and not branch:
        raise ValueError('Builder requires a branch')
    if args.role in ('builder', 'shaper') and (branch.startswith(('ops/', 'dev/')) or
                                               (args.role == 'shaper' and branch.startswith('builder/'))):
        raise ValueError('branch belongs to another worker role')
    if args.role == 'quick-builder' and not re.fullmatch(r'ops/[\w.-]+', branch):
        raise ValueError('Quick Builder requires ops/<slug>')
    if args.role == 'dev' and branch and not branch.startswith('dev/'):
        raise ValueError('Dev requires detached HEAD or dev/<slug>')
    if args.role in ('builder', 'shaper') and branch and branch in ('main', 'master', git(base, 'branch', '--show-current')):
        raise ValueError('worker cannot use the base branch')
    if args.brief.resolve().is_relative_to(ws):
        raise ValueError('keep the brief outside the worker checkout')
    role_file = '.agents/roles/' + args.role + '.md'
    git(ws, 'cat-file', '-e', 'HEAD:' + role_file)
    if not (ws / role_file).is_file():
        raise ValueError('missing worker role contract')
    brief = args.brief.read_text().strip()
    if not brief:
        raise ValueError('empty brief')
    adoption = brief.splitlines()[0] if brief.startswith('Adopt-Builder:') else None
    overlay = base / '.astraler/project/overlays/dispatch-brief.md'
    if overlay.exists():
        brief += '\n\n' + overlay.read_text()
    qa_required = validate(base, brief, args.role)
    if args.claim_readback and args.role != 'builder':
        raise ValueError('--claim-readback is for ticket Builders only')
    row = dict(id=uuid.uuid4().hex, role=args.role, key=args.key, kind=args.kind,
               host='orca' if args.orca else 'rex',
               workspace=str(ws), branch=branch, base_head=git(ws, 'rev-parse', 'HEAD'),
               dispatcher=parent, state='starting', qa_required=qa_required, dispatched_at=time.time())
    if args.role == 'builder':
        builder_claim(base, row, args.claim_readback)
    plan = launch(base, ws, row)
    interactive = plan['runtime'] == 'omp' and not args.headless
    row.update(runtime=plan['runtime'], model=plan['model'], effort=plan['effort'],
               interactive=interactive, turn=0)
    # Rex starts a separate process. Bind opt-in to this dispatch, not a host,
    # project setting, previous record or the worker's inherited environment.
    if (not args.orca and plan['runtime'] == 'omp' and
            os.getenv('ASTRA_OMP_YOLO_SCOPE') == json.dumps([parent, str(base)])):
        row['omp_yolo'] = True
    lanes.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (lanes / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        live, groups = [], {}
        predecessor = None
        gate = args.role in ('pr-reviewer', 'qa')
        ticket = args.key.partition(':')[2]
        for path in lanes.glob('*/record.json'):
            if path.is_symlink() or path.parent.is_symlink() or not path.is_file():
                raise ValueError('unsafe lane record')
            previous = load(path.parent)
            if not isinstance(previous.get('state'), str) or not isinstance(previous.get('key'), str):
                raise ValueError('damaged lane record')
            if (gate and previous.get('host') == row['host'] and previous.get('dispatcher') == parent
                    and ticket_key(previous['key'])[1] == ticket):
                index_stage(groups, previous, observed_state(lanes, previous))
            elif previous.get('open'):
                previous = current(path.parent)
            if adoption and (previous['key'] == row['key'] or previous.get('workspace') == str(ws)):
                if not predecessor or previous['dispatched_at'] > predecessor['dispatched_at']:
                    predecessor = previous
            if 'manual_claim' in row and previous.get('manual_claim', {}).get('readbackId') == row['manual_claim']['readbackId']:
                raise ValueError('Jira readback already used; read the claim again')
            if previous['state'] in ACTIVE or previous.get('open'):
                live.append(previous)
        stages = groups.get(ticket, {})
        if 'ticket' in stages:
            projection = workflow(stages, pr_required(base))
            if projection['build'] != 'answered' or stages['ticket'].get('head') != row['base_head']:
                raise ValueError('blocked, incomplete or stale Builder handback')
            if args.role == 'qa' and projection['review'] not in ('approve', 'off'):
                raise ValueError('QA requires current review approval on the Builder SHA')
        for r in live:
            if r['key'] == args.key or r['workspace'] == str(ws):
                raise ValueError('active dispatch: ' + r['id'])
        if args.role == 'builder':
            config = (base / '.agents/orchestrator.md').read_text()
            limit = re.search(r'\|\s*builder-target\s*\|\s*`?(\d+)', config)
            if sum(r['role'] == 'builder' for r in live) >= (int(limit[1]) if limit else 4):
                raise ValueError('builder-target reached')
        if adoption:
            row['adoption'] = builder_adoption(adoption, predecessor, row, ws)
        folder = lanes / row['id']
        folder.mkdir(mode=0o700)
        (folder / 'brief.md').write_text(brief)
        save(folder, row)
        try:
            worker_cmd = [sys.executable, str(SCRIPT), '_worker', row['id'], str(base)]
            if args.orca:
                command = 'cd ' + shlex.quote(str(ws)) + ' && exec ' + shlex.join(worker_cmd)
                raw = subprocess.check_output([os.getenv('ORCA_CLI_COMMAND') or 'orca', 'terminal', 'create',
                    '--worktree', 'path:' + str(base), '--title', args.key, '--json', '--command', command], text=True)
                terminal = json.loads(raw)['result']['terminal']
                block = terminal['paneKey']
                row['terminal'] = terminal['handle']
                if terminal.get('surface') != 'visible' or not row['terminal'] or row['terminal'] == os.getenv('ORCA_TERMINAL_HANDLE'):
                    raise ValueError('expected a new visible Orca terminal')
            else:
                command = ['window', 'new', '-s', parent] if interactive else ['run', '-s', parent, '--label']
                raw = subprocess.check_output(['rex', *command, args.key,
                    '--focus=false', '--json', '-c', ws, '--', *worker_cmd], text=True)
                block = json.loads(raw)['block_ids'][0]
            if not block or block == parent:
                raise ValueError('invalid worker block')
            save(folder, row, block=block)
        except (OSError, ValueError, KeyError, IndexError, subprocess.CalledProcessError) as exc:
            save(folder, row, state='failed', error=str(exc))
            raise ValueError(f"{row['host']} launch failed: {row['id']}: {exc}") from exc
    return row


def valid_handback(base, ws, row, head):
    branch = checkout(base, ws)
    if row['role'] == 'dev' and not row['branch'] and branch.startswith('dev/'):
        row['branch'] = branch
    if branch != row['branch']:
        return False
    if row['role'] in ('dev', 'shaper') and head != row['base_head']:
        return (bool(branch) or row['role'] == 'shaper') and subprocess.run(
            ['git', '-C', ws, 'merge-base', '--is-ancestor', row['base_head'], head]).returncode == 0
    return bool(branch) or head == row['base_head']


def close_orca_tab(base, row):
    """A released PTY lease does not retire an Orca tab. Never close a split or live tab."""
    tab, _, leaf = row['block'].partition(':')
    handle = row.get('terminal')
    if (row.get('open') is not False or row.get('role') != 'builder' or row.get('runtime') != 'omp'
            or not tab or not leaf or not isinstance(handle, str) or not re.fullmatch(r'term_[\w-]+', handle)
            or handle == os.getenv('ORCA_TERMINAL_HANDLE') or tab == row['dispatcher'].split(':')[0]
            or tab == os.getenv('ORCA_TAB_ID')):
        raise ValueError('unsafe Orca tab identity; leave tab open')

    def terminal(*args):
        raw = subprocess.check_output([os.getenv('ORCA_CLI_COMMAND') or 'orca', 'terminal', *args, '--json'],
                                      text=True, timeout=5)
        reply = json.loads(raw)
        if reply.get('ok') is not True:
            raise ValueError('Orca tab operation not confirmed')
        return reply['result']

    def panes():
        result = terminal('list', '--limit', '1000')
        items = result['terminals']
        if result.get('truncated') is not False or len(items) != result['totalCount']:
            raise ValueError('incomplete Orca terminal inventory')
        return [item for item in items if item['tabId'] == tab]

    def matches(item):
        return (item.get('tabId') == tab and item.get('leafId') == leaf
                and item.get('worktreePath') == str(base) and item.get('handle') != os.getenv('ORCA_TERMINAL_HANDLE'))

    # The renderer can replace the handle as the PTY exits. Verify both views by tab + leaf.
    deadline = time.monotonic() + 3
    while True:
        items = panes()
        if not items:
            return
        if len(items) != 1 or not matches(items[0]):
            raise ValueError('Orca tab split or changed; leave tab open')
        if items[0].get('connected') is False and items[0].get('verdict') == 'exited':
            break
        if time.monotonic() >= deadline:
            raise ValueError('Orca tab not confirmed exited; leave tab open')
        time.sleep(0.15)
    original = terminal('show', '--terminal', handle)['terminal']
    if not matches(original) or original['handle'] != handle or original.get('connected') is not False:
        raise ValueError('Orca handle changed or still connected')
    receipt = terminal('close', '--terminal', handle, '--tab')['close']
    if receipt.get('tabId') != tab or receipt.get('closeMode') != 'tab' or panes():
        raise ValueError('Orca tab removal not confirmed; inspect before retrying')


def host_identity(row):
    if row.get('host') == 'orca':
        return os.getenv('ORCA_PANE_KEY')
    return os.getenv('REX_BLOCK')


def reference(base, row, turn, ref):
    clarification = isinstance(ref, str) and ref.startswith('clarify:')
    expected = 'CLARIFY' if clarification else 'REFERENCE'
    if (row.get('role') != 'builder' or row.get('runtime') != 'omp' or not row.get('interactive')
            or not row.get('open') or row.get('state') != 'blocked' or row['turn'] != turn
            or not row['answer'].startswith(f'BLOCKED: {expected}\n')):
        raise ValueError(f'expected a matching open BLOCKED: {expected} turn')
    ws = Path(row['workspace'])
    if git(ws, 'rev-parse', 'HEAD') != row['head'] or not valid_handback(base, ws, row, row['head']):
        raise ValueError('worker checkout changed')
    if clarification:
        text = ref[len('clarify:'):]
        if not text.strip() or not text.isprintable() or len(text.encode()) > 240:
            raise ValueError('expected one printable clarification of at most 240 bytes')
        return ref
    if not isinstance(ref, str):
        raise ValueError('expected a document citation')
    match = re.fullmatch(r'(docs/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-][A-Za-z0-9_.-]*\.md):([1-9][0-9]{0,5})', ref)
    if not match or len(ref) > 240:
        raise ValueError('expected docs/path.md:LINE')
    path, line = match.groups()
    sha = row['base_head']
    if not re.fullmatch('[0-9a-f]{40}', sha) or not git(ws, 'ls-tree', sha, '--', path).startswith('100644 blob '):
        raise ValueError('not a regular document at the dispatch SHA')
    if int(line) > len(git(ws, 'show', f'{sha}:{path}').splitlines()):
        raise ValueError('line outside document')
    return f'{sha}:{ref}'


def turn_event(base, folder, event):
    with (folder.parent / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        row = load(folder)
        if (not row.get('open') or row['block'] != host_identity(row)
                or row['id'] != os.environ.get('ASTRA_REX_WORKER') or str(Path.cwd()) != row['workspace']):
            raise ValueError('foreign or retired worker')
        if event == 'reference':
            data = json.load(sys.stdin)
            print(reference(base, row, data['turn'], data['ref']))
            return 0
        if event == 'start':
            if row.get('state') in ('answered', 'blocked') and row.get('answer'):
                # A later turn (a cleanup after a background job, a follow-up) must not erase
                # a handback nobody collected. Bounded: the last eight superseded answers.
                row['earlier'] = (row.get('earlier') or [])[-7:] + [dict(
                    turn=row['turn'], state=row['state'], answer=row['answer'], head=row.get('head'))]
            for key in ('answer', 'head', 'error', 'error_detail', 'exit_code'):
                row.pop(key, None)
            save(folder, row, state='running', turn=row['turn'] + 1)
            print(row['turn'])
            return 0
        if event == 'end' and row['turn'] and row['state'] == 'failed':
            # OMP continues a cut turn by itself and fires no agent_start (field, 2026-12-18:
            # a 502, `agent.continue` 0.5 s later, an answer 45 min on that this line refused
            # as "no active turn"). The end of that continuation is the next turn's end.
            for key in ('error', 'error_detail', 'exit_code', 'failed_at'):
                row.pop(key, None)
            row.update(state='running', turn=row['turn'] + 1)
        if not row['turn'] or row['state'] not in ('running', 'asking'):
            raise ValueError('no active turn')
        data = json.load(sys.stdin)
        if event == 'questions':
            count = data.get('count')
            if data.get('turn') != row['turn'] or type(count) is not int or count < 0:
                raise ValueError('invalid question update or stale turn')
            epoch = row.get('epoch', 0) + int(count > row.get('count', 0))
            save(folder, row, state='asking' if count else 'running', count=count, epoch=epoch)
            return 0
        text = data.get('answer', '').strip()
        if data.get('stop') != 'stop' or not text:
            detail = data.get('detail')
            extra = dict(error_detail=detail.strip()[:240]) if isinstance(detail, str) and detail.strip() else {}
            save(folder, row, state='failed', error=data.get('stop') or 'no final answer', **extra)
            return 0
        ws = Path(row['workspace'])
        head = git(ws, 'rev-parse', 'HEAD')
        if not valid_handback(base, ws, row, head):
            save(folder, row, state='failed', error='worker checkout changed')
            return 0
        blocked = row['role'] == 'builder' and re.match(r'^BLOCKED\b', text)
        save(folder, row, state='blocked' if blocked else 'answered', answer=text, head=head)
    return 0


def interactive_worker(base, folder, argv, env):
    env['ASTRA_REX_EVENTS'] = json.dumps([sys.executable, str(SCRIPT), '_event', folder.name, str(base)])
    env['ASTRA_REX_CONTROL'] = load(folder)['control']
    code = None
    try:
        if not sys.stdin.isatty() or not sys.stdout.isatty():
            raise ValueError('interactive OMP requires a terminal')
        # Keep the PTY connected. OMP remains available after the first answer.
        # A closed terminal sends HUP to its foreground process group. Keep the
        # supervisor alive to reap OMP and remove its temporary journal.
        with subprocess.Popen(argv, env=env) as child:
            signal.signal(signal.SIGINT, signal.SIG_IGN)  # Ctrl-C belongs to the TUI
            signal.signal(signal.SIGHUP, lambda *_: child.terminate())
            signal.signal(signal.SIGTERM, lambda *_: child.terminate())
            code = child.wait()
    finally:
        with (folder.parent / '.lock').open('a') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            row = load(folder)
            failure = dict(state='failed', error='terminal exited before handback') if row['state'] in ACTIVE else {}
            if row['state'] == 'failed' and row.get('open') and row.get('collected') != row['turn']:
                # A cut turn that never retried: restamp so the exit rings as a closed failure.
                # Not when the dispatcher itself closed it at this turn.
                failure = dict(state='failed')
            save(folder, row, open=False, exit_code=code if code is not None else 1, **failure)
    return code


def _omp_calls(stream, session):
    from datetime import datetime

    for line in stream:
        if b'"usage"' not in line and b'"session"' not in line:
            continue
        try:
            entry = json.loads(line)
        except (ValueError, RecursionError):
            continue  # A terminated worker can leave a partial last entry.
        if not isinstance(entry, dict):
            continue
        if entry.get('type') == 'session' and isinstance(entry.get('id'), str):
            session = entry['id']
            continue
        if entry.get('type') == 'model_usage':
            message = entry  # Auxiliary OMP requests (e.g. titles) are not assistant turns.
        elif entry.get('type') == 'message':
            message = entry.get('message')
            if not isinstance(message, dict) or message.get('role') != 'assistant':
                continue
        else:
            continue
        usage, model = message.get('usage'), message.get('model')
        if not isinstance(usage, dict) or not isinstance(model, str) or not model:
            continue
        call_id = message.get('responseId') if message is not entry else None
        if not call_id and isinstance(entry.get('id'), str) and entry['id']:
            call_id = f"{session}:{entry['id']}"
        if not isinstance(call_id, str) or not call_id:
            continue
        # OMP input already excludes cache hits and writes. Zeroed errors are not usage.
        tokens = {key: usage.get(key, 0) for key in ('input', 'cacheRead', 'cacheWrite', 'output')}
        if any(type(n) is not int or n < 0 for n in tokens.values()) or not any(tokens.values()):
            continue
        stamp = message.get('timestamp', entry.get('timestamp'))
        try:
            if isinstance(stamp, str):
                stamp = datetime.fromisoformat(stamp.replace('Z', '+00:00')).timestamp()
            elif type(stamp) in (int, float):
                stamp /= 1000  # OMP message timestamps are milliseconds.
            else:
                continue
        except (ValueError, OverflowError, OSError):
            continue
        if not math.isfinite(stamp) or stamp <= 0:
            continue
        call = dict(id=call_id, model=model, timestamp=stamp, **tokens)
        cost = usage.get('cost')
        total = cost.get('total') if isinstance(cost, dict) else None
        if type(total) in (int, float) and 0 < total < math.inf:
            call['cost'] = total
        yield call


def _save_omp_usage(folder, journal):
    """ExitStack calls this after OMP exits and before deleting the private journal."""
    calls = {}
    session = str(uuid.UUID(folder.name))
    try:
        for path in journal.rglob('*.jsonl'):
            if path.is_symlink() or not path.is_file():
                continue
            try:
                with path.open('rb') as stream:
                    for call in _omp_calls(stream, session):
                        calls[call['id']] = call
            except OSError:
                continue
        tmp = folder / 'usage.tmp'
        with tmp.open('x') as stream:
            try:
                json.dump({'calls': list(calls.values())}, stream)
                stream.flush()
                tmp.replace(folder / 'usage.json')
            except OSError:
                tmp.unlink(missing_ok=True)
    except OSError:
        return  # Accounting must never replace the worker's outcome.


def worker(base, folder, resources):
    # Wait for the launcher to bind the new block before executing any brief.
    with (folder.parent / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        row = load(folder)
        if row['state'] != 'starting' or not row.get('block') or row['block'] != host_identity(row):
            raise ValueError('foreign or already claimed worker pane')
        if row.get('interactive'):
            lease = resources.enter_context((folder / 'terminal.lock').open('a'))
            fcntl.flock(lease, fcntl.LOCK_EX | fcntl.LOCK_NB)
            signal.signal(signal.SIGHUP, signal.SIG_IGN)
            control = resources.enter_context(TemporaryDirectory(prefix='astra-', dir='/tmp'))
            row['control'] = str(Path(control) / 'exit.sock')
        save(folder, row, state='running', open=bool(row.get('interactive')))
    try:
        ws = Path.cwd().resolve()
        if (str(ws) != row['workspace'] or checkout(base, ws) != row['branch']
                or git(ws, 'rev-parse', 'HEAD') != row['base_head']):
            raise ValueError('worker checkout changed')
        plan = launch(base, ws, row)
        if any(plan[k] != row[k] for k in ('runtime', 'model', 'effort')):
            raise ValueError('assignment changed during launch')
        argv = plan['argv']
        if not row.get('interactive'):
            argv.append('--print')
        if row['runtime'] == 'omp':
            if row.get('omp_yolo') is True:
                argv += ['--approval-mode', 'yolo']
            # All roles need a private journal for usage; writers also need it for selective commits.
            journal = resources.enter_context(TemporaryDirectory(prefix='astra-omp-'))
            resources.callback(_save_omp_usage, folder, Path(journal))
            argv += ['--session-id', str(uuid.UUID(row['id'])), '--session-dir', journal]
            if not row.get('interactive'):
                argv.append('--wait-async')
            argv.append('@' + str(folder / 'brief.md'))
        else:
            argv += ['--output-format', 'json', (folder / 'brief.md').read_text()]
        env = dict(os.environ, ASTRA_REX_WORKER=row['id'], ASTRA_DISPATCH=row['key'],
                   ASTRA_REX_KIND=row.get('kind') or '', ASTRA_REX_BRANCH=row['branch'],
                   ASTRA_REX_BASE=git(base, 'branch', '--show-current'))
        env.pop('ASTRA_BUILDER_ADOPTION', None)
        if 'adoption' in row:
            env['ASTRA_BUILDER_ADOPTION'] = json.dumps(row['adoption'], separators=(',', ':'))
        env.pop('ASTRA_OMP_YOLO_SCOPE', None)
        env.pop('ASTRA_REX_EVENTS', None)
        if row.get('host') == 'orca':
            # Orca injects a per-pane Claude profile; OMP otherwise prompts to migrate it.
            env.pop('CLAUDE_CONFIG_DIR', None)
        if row.get('interactive'):
            return interactive_worker(base, folder, argv, env)
        result = subprocess.run(argv, env=env, text=True, stdout=subprocess.PIPE, stdin=subprocess.DEVNULL)
        if result.returncode:
            save(folder, row, state='failed', exit_code=result.returncode)
            return result.returncode
        answer = result.stdout.strip()
        if row['runtime'] == 'claude':
            response = json.loads(answer)
            if response.get('is_error') or response.get('subtype') != 'success':
                raise ValueError('Claude returned an error')
            answer = response['result'].strip()
        head = git(ws, 'rev-parse', 'HEAD')
        if not answer or not valid_handback(base, ws, row, head):
            raise ValueError('empty answer or changed checkout')
        blocked = row['role'] == 'builder' and re.match(r'^BLOCKED\b', answer)
        save(folder, row, state='blocked' if blocked else 'answered', answer=answer, head=head, exit_code=0)
        print(answer)
        return 0
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        save(folder, load(folder), open=False, state='failed', error=str(exc))
        raise


def qa_cell(base, lanes, dispatch_id):
    """Render, never execute, the next selective evidence commit for a Rex QA result."""
    dispatcher = os.getenv('REX_BLOCK')
    if (not dispatcher or os.getenv('ORCA_PANE_KEY') or os.getenv('ASTRA_REX_WORKER')
            or os.getenv('ASTRA_DISPATCH') or os.getenv('ASTRA_FULL_OMP_POLICY')
            or any(os.getenv(k) for k in ('GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE'))
            or not re.fullmatch('[0-9a-f]{32}', dispatch_id)
            or git(base, 'rev-parse', '--absolute-git-dir') != str(base / '.git')
            or git(base, 'branch', '--show-current') not in ('main', 'master')
            or (base / '.astraler/state/apply-incomplete').exists()):
        raise ValueError('QA collection requires resident Rex Thomas on the primary base')
    folder = lanes / dispatch_id
    if folder.resolve() != folder or (folder / 'record.json').is_symlink() or not (folder / 'record.json').is_file():
        raise ValueError('unsafe QA dispatch')
    row = load(folder)
    key = row['key'].removeprefix('qa:')
    sha = row.get('head', '')
    if (row.get('host') != 'rex' or row.get('dispatcher') != dispatcher or row.get('role') != 'qa'
            or row.get('runtime') != 'omp' or row.get('state') != 'answered' or row.get('branch')
            or row['key'] != 'qa:' + key or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_.-]*', key)
            or not re.fullmatch('[0-9a-f]{40}', sha) or sha != row.get('base_head')):
        raise ValueError('expected independent answered QA on its dispatched SHA')
    if (git(base, 'rev-parse', '--verify', sha + '^{commit}') != sha or
            any((base / '.git' / name).exists() for name in ('MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD',
                                                            'rebase-apply', 'rebase-merge', 'sequencer'))):
        raise ValueError('missing reviewed commit or unfinished Git operation')
    builder = None
    for other in lanes.glob('*/record.json'):
        if other.parent == folder:
            continue
        if other.is_symlink() or other.parent.is_symlink():
            raise ValueError('unsafe lane record')
        later = load(other.parent)
        if later['key'] in (row['key'], 'ticket:' + key) and later['dispatched_at'] >= row['dispatched_at']:
            raise ValueError('superseded QA evidence')
        if later['key'] == 'ticket:' + key and (not builder or later['dispatched_at'] > builder['dispatched_at']):
            builder = later

    def read(path):
        file = base / path
        if file.resolve() != file or not file.is_file():
            raise ValueError(f'missing or unsafe evidence: {path}')
        return file.read_bytes()

    def field(text, name):
        values = re.findall(rf'^[ \t>*]*{name}:[ \t*]*([^\n]*)$', text, re.M | re.I)
        if len(values) != 1:
            raise ValueError(f'expected one {name} field')
        return values[0].strip()

    lane = f'.astraler/state/lanes/qa-{key}.md'
    raw = read(lane)
    text = raw.decode()
    mode, verdict = field(text, 'Mode'), field(text, 'Verdict')
    if (mode not in ('walk', 'probe', 'verify') or verdict not in ('PASS', 'CONCERNS', 'FAIL')
            or field(text, 'Reviewed') != sha or field(row['answer'], 'Verdict') != verdict):
        raise ValueError('QA mode, SHA or verdict mismatch')
    if builder and (builder.get('state') != 'answered' or builder.get('head') != sha
                    or builder.get('qa_required') not in (mode, 'none')):
        raise ValueError('QA does not match latest Builder handback')
    if (base / lane).stat().st_mtime < row['dispatched_at']:
        raise ValueError('stale QA lane')
    report = f'.scratch/qa/{key}-{mode}-{sha}.md'
    history = f'.astraler/state/gate-history/{key}-{mode}-{sha[:9]}.md'
    clean = '.astraler/state/qa-verified-clean.md'
    clean_bytes = read(clean)
    if read(report) != raw or read(history) != raw or sha not in clean_bytes.partition(b'\n')[0].decode():
        raise ValueError('QA report, lane, history or clean-list SHA mismatch')
    allowed = {lane, history, clean, report}
    status = subprocess.check_output(['git', 'status', '--porcelain=v1', '-zuall', '--ignore-submodules=none'], cwd=base)
    changed = {}
    for item in status.decode().split('\0'):
        if not item:
            continue
        if item[:3] not in (' M ', '?? ') or item[3:] not in allowed:
            raise ValueError('staged or unrelated change during QA collection')
        path = item[3:]
        if (base / path).stat().st_mode & 0o111 or git(base, 'hash-object', path) != git(base, 'hash-object', '--no-filters', path):
            raise ValueError('unexpected executable or Git filter on evidence')
        changed[path] = item[:2]
    if git(base, 'diff', '--summary', 'HEAD'):
        raise ValueError('QA mode change')
    head = git(base, 'rev-parse', 'HEAD')
    def delta(rev):
        if len(git(base, 'rev-list', '--parents', '-1', rev).split()) != 2:
            raise ValueError('expected a single-parent evidence commit')
        return set(git(base, 'diff', '--name-only', rev + '^', rev).splitlines())

    if report in changed:
        if changed[report] != '??':
            raise ValueError('do not replace an existing QA report')
        selected = [report]
    else:
        paths = delta(head)
        if not changed and paths and paths <= allowed - {report}:
            paths = delta(head + '^')
        if report not in paths or not paths <= allowed:
            raise ValueError('expected the report commit, not a marker or intervening work')
        selected = sorted(changed)
    for path in allowed - changed.keys():
        if not git(base, 'ls-tree', head, '--', path).startswith('100644 blob ') or subprocess.check_output(
                ['git', 'show', f'{head}:{path}'], cwd=base) != read(path):
            raise ValueError(f'not committed as reviewed: {path}')
    header = f'// astra-qa {dispatch_id} {head} {hashlib.sha256(raw).hexdigest()} {hashlib.sha256(clean_bytes).hexdigest()}'
    if selected:
        paths = json.dumps(selected, separators=(',', ':'))
        return (header + '\n{\nconst d = await commit.draft();\n' + f'const paths = {paths};\n'
                'await d.only(...paths);\nfor (const path of paths) await d.take(path, {grep:"^"});\n'
                f'await d.commit("qa: collect {key} {mode} evidence");\n' + '}')
    subject = f'qa(walk): {key} — {verdict}'
    body = f'Mode: {mode}\nScope: {key} at {sha}\nVerdict: {verdict}\nReport: {report}'
    return (header + '\nawait (await commit.draft()).commit(' + json.dumps(subject, ensure_ascii=False)
            + ',{body:' + json.dumps(body) + ',allowEmpty:true})')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    start = commands.add_parser('dispatch')
    start.add_argument('role', choices=PREFIX)
    start.add_argument('key')
    start.add_argument('--workspace', type=Path, required=True)
    start.add_argument('--brief', type=Path, required=True)
    start.add_argument('--claim-readback', type=Path, help='Private manual Jira MCP readback JSON for a display-only plug')
    start.add_argument('--kind', choices=('quick', 'full'))
    start.add_argument('--orca', action='store_true', help='Open an interactive OMP ticket Builder in Orca')
    start.add_argument('--headless', action='store_true', help='Run OMP in one-shot print mode')
    event = commands.add_parser('_event')
    event.add_argument('id')
    event.add_argument('base', type=Path)
    event.add_argument('event', choices=('start', 'questions', 'reference', 'end'))
    reply = commands.add_parser('reply', help='Supply a requested citation or factual clarification to an idle Builder')
    reply.add_argument('id')
    reply.add_argument('--turn', type=int, required=True)
    response = reply.add_mutually_exclusive_group(required=True)
    response.add_argument('--ref', metavar='docs/path.md:LINE')
    response.add_argument('--clarify', metavar='TEXT', help='Technical context only, never a grant of authority')
    commands.add_parser('questions', help='List pending Ask and BLOCKED items without form data')
    board = commands.add_parser('snapshot', help='Read this dispatcher’s worker states without changing them')
    board.add_argument('--inspect', metavar='KEY_OR_ID')
    qa = commands.add_parser('qa-cell', help='Print the next verified Rex QA evidence or marker JS cell')
    qa.add_argument('id')
    close = commands.add_parser('close', help='Retire an idle worker after collecting its last turn')
    close.add_argument('id')
    close.add_argument('--turn', type=int, required=True)
    result = commands.add_parser('result')
    result.add_argument('--wait', type=int, default=0, metavar='SECONDS')
    internal = commands.add_parser('_worker')
    internal.add_argument('id')
    internal.add_argument('base', type=Path)
    result.add_argument('id')
    result.add_argument('--after', type=int, default=0, help='Wait for an interactive turn newer than N')
    args = parser.parse_args()
    base = getattr(args, 'base', Path.cwd()).resolve()
    lanes = base / '.astraler/state/lanes/rex'
    if args.command == 'qa-cell':
        print(qa_cell(base, lanes, args.id))
        return 0
    if args.command in ('questions', 'snapshot', 'reply', 'result', 'close'):
        orca, rex = os.getenv('ORCA_PANE_KEY'), os.getenv('REX_BLOCK')
        if (bool(orca) == bool(rex) or os.getenv('ASTRA_REX_WORKER') or os.getenv('ASTRA_FULL_OMP_POLICY')
                or os.getenv('ASTRA_DISPATCH') or git(base, 'rev-parse', '--absolute-git-dir') != str(base / '.git')):
            raise ValueError(f'{args.command} requires a single resident dispatcher at the base')
        if args.command in ('questions', 'snapshot'):
            identity = (lanes, 'orca' if orca else 'rex', orca or rex)
            data = questions(*identity) if args.command == 'questions' else snapshot(*identity, args.inspect)
            print(json.dumps(data))
            return 0
    if args.command == 'dispatch':
        row = dispatch(base, lanes, args)
    else:
        if not re.fullmatch('[0-9a-f]{32}', args.id):
            raise ValueError('invalid dispatch id')
        folder = lanes / args.id
        if args.command == '_event':
            return turn_event(base, folder, args.event)
        if args.command == '_worker':
            with ExitStack() as resources:
                return worker(base, folder, resources)
        row = resident_record(folder)
        if args.command in ('close', 'reply'):
            with (lanes / '.lock').open('a') as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                row = current(folder, resident_record)
                # Retry only the host cleanup after a manual exit or an interrupted close.
                if (orca and args.command == 'close' and row.get('interactive') and row.get('open') is False
                        and row['state'] in ('answered', 'blocked', 'failed') and row['turn'] == args.turn):
                    with (folder / 'terminal.lock').open('a') as lease:
                        fcntl.flock(lease, fcntl.LOCK_EX | fcntl.LOCK_NB)
                        close_orca_tab(base, row)
                    save(folder, row, collected=args.turn)
                    print(json.dumps(dict(row, tab_closed=True)))
                    return 0  # the close succeeded; the turn's failure is in the record
                if (not row.get('interactive') or not row.get('open') or row['state'] in ACTIVE
                        or args.turn != row['turn'] or row['block'] == row['dispatcher']):
                    raise ValueError('expected an open idle worker at the collected turn')
                request = f'{args.id}:{args.turn}'
                if args.command == 'reply':
                    if args.ref is not None and not args.ref.startswith('docs/'):
                        raise ValueError('expected docs/path.md:LINE')
                    payload = args.ref if args.ref is not None else 'clarify:' + args.clarify
                    citation = reference(base, row, args.turn, payload)
                    request += ':' + payload
                else:
                    # Before the worker exits: its exit must not ring a turn the dispatcher collected.
                    save(folder, row, collected=args.turn)
                control = row['control']
            # Never type into an owner's editor or close an entire Rex window.
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
                client.settimeout(5)
                client.connect(control)
                client.sendall(request.encode())
                client.shutdown(socket.SHUT_WR)
                if client.recv(16) != b'ok':
                    raise ValueError('worker busy, pending input or changed turn; leave tab open')
            if args.command == 'reply':
                print(json.dumps(dict(id=args.id, turn=args.turn, submitted=citation if args.ref else 'clarification')))
                return 0
            with (folder / 'terminal.lock').open('a') as lease:
                deadline = time.monotonic() + 8
                while True:
                    try:
                        fcntl.flock(lease, fcntl.LOCK_EX | fcntl.LOCK_NB)
                        break
                    except BlockingIOError:
                        if time.monotonic() >= deadline:
                            raise ValueError('terminal has not exited; keep the checkout')
                        time.sleep(0.1)
            row = current(folder, resident_record)
            if orca:
                close_orca_tab(base, row)
                row['tab_closed'] = True
        elif row.get('interactive'):
            row = current(folder, resident_record)
            deadline = time.monotonic() + args.wait
            while row['state'] != 'asking' and (row['state'] in ACTIVE or (row.get('open') and row['turn'] <= args.after)):
                left = deadline - time.monotonic()
                if left <= 0:
                    break
                time.sleep(min(0.25, left))
                row = current(folder, resident_record)
            if args.after:
                row['earlier'] = [e for e in row.get('earlier') or [] if e.get('turn', 0) > args.after]
            if not row.get('earlier'):
                row.pop('earlier', None)
            if args.after and row['turn'] <= args.after and row['state'] in ('answered', 'blocked'):
                row.pop('answer', None)
                row['state'] = 'waiting' if row.get('open') else 'closed'
        elif args.wait > 0 and row['state'] in ACTIVE:
            subprocess.run(['rex', 'wait', '-s', row['dispatcher'], row['block'], '--for', f'{args.wait}s', '--json'],
                           stdout=subprocess.DEVNULL)
            row = resident_record(folder)
    print(json.dumps(row, ensure_ascii=False))
    if args.command == 'close':
        return 0  # a confirmed close is a success even when the closed turn had failed
    return (row.get('exit_code') or 1) if row['state'] == 'failed' else 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        sys.exit(f'astra-rex: {error}')
