#!/usr/bin/env python3
"""Run isolated Rex workers or interactive Orca OMP Builders. A turn is not a gate receipt."""
import argparse
from contextlib import ExitStack
import fcntl
import json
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
ACTIVE = {'starting', 'running'}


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


def save(folder, record, **changes):
    record.update(changes)
    tmp = folder / 'record.tmp'
    tmp.write_text(json.dumps(record, ensure_ascii=False) + '\n')
    tmp.replace(folder / 'record.json')


def load(folder):
    row = json.loads((folder / 'record.json').read_text())
    if row['id'] != folder.name:
        raise ValueError('dispatch identity mismatch')
    return row


def current(folder):
    row = load(folder)
    if not row.get('open'):
        return row
    with (folder / 'terminal.lock').open('a') as lease:
        try:
            fcntl.flock(lease, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return row
        row = load(folder)
        if row.get('open'):
            row['open'] = False
            if row['state'] in ACTIVE:
                row.update(state='failed', error='worker supervisor lost')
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
    probe = subprocess.run(['bash', tracker, 'state', ticket], cwd=base, text=True,
                           stdout=subprocess.PIPE, timeout=30, env=dict(os.environ, ASTRA_CLAIM_PROBE='1'))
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
        live = []
        for path in lanes.glob('*/record.json'):
            previous = current(path.parent)
            if 'manual_claim' in row and previous.get('manual_claim', {}).get('readbackId') == row['manual_claim']['readbackId']:
                raise ValueError('Jira readback already used; read the claim again')
            if previous['state'] in ACTIVE or previous.get('open'):
                live.append(previous)
        for r in live:
            if r['key'] == args.key or r['workspace'] == str(ws):
                raise ValueError('active dispatch: ' + r['id'])
        if args.role == 'builder':
            config = (base / '.agents/orchestrator.md').read_text()
            limit = re.search(r'\|\s*builder-target\s*\|\s*`?(\d+)', config)
            if sum(r['role'] == 'builder' for r in live) >= (int(limit[1]) if limit else 4):
                raise ValueError('builder-target reached')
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


def host_identity(row):
    if row.get('host') == 'orca':
        return os.getenv('ORCA_PANE_KEY')
    return os.getenv('REX_BLOCK')


def turn_event(base, folder, event):
    with (folder.parent / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        row = load(folder)
        if (not row.get('open') or row['block'] != host_identity(row)
                or row['id'] != os.environ.get('ASTRA_REX_WORKER') or str(Path.cwd()) != row['workspace']):
            raise ValueError('foreign or retired worker')
        if event == 'start':
            for key in ('answer', 'head', 'error', 'exit_code'):
                row.pop(key, None)
            save(folder, row, state='running', turn=row['turn'] + 1)
            print(row['turn'])
            return 0
        if not row['turn'] or row['state'] != 'running':
            raise ValueError('no active turn')
        data = json.load(sys.stdin)
        text = data.get('answer', '').strip()
        if data.get('stop') != 'stop' or not text:
            save(folder, row, state='failed', error=data.get('stop') or 'no final answer')
            return 0
        ws = Path(row['workspace'])
        head = git(ws, 'rev-parse', 'HEAD')
        if not valid_handback(base, ws, row, head):
            save(folder, row, state='failed', error='worker checkout changed')
            return 0
        save(folder, row, state='answered', answer=text, head=head)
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
            if row['state'] in ACTIVE:
                row.update(state='failed', error='terminal exited before handback')
            save(folder, row, open=False, exit_code=code if code is not None else 1)
    return code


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
            # OMP 19.6.1 needs a persisted session to attribute selective commits.
            # A fresh UUID per dispatch prevents accidental auto-resume across lanes.
            if row.get('interactive') or row['role'] in ('builder', 'shaper', 'dev', 'quick-builder'):
                journal = resources.enter_context(TemporaryDirectory(prefix='astra-omp-'))
                argv += ['--session-id', str(uuid.UUID(row['id'])), '--session-dir', journal]
            else:
                argv.append('--no-session')
            if not row.get('interactive'):
                argv.append('--wait-async')
            argv.append('@' + str(folder / 'brief.md'))
        else:
            argv += ['--output-format', 'json', (folder / 'brief.md').read_text()]
        env = dict(os.environ, ASTRA_REX_WORKER=row['id'], ASTRA_DISPATCH=row['key'],
                   ASTRA_REX_BRANCH=row['branch'], ASTRA_REX_BASE=git(base, 'branch', '--show-current'))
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
        save(folder, row, state='answered', answer=answer, head=head, exit_code=0)
        print(answer)
        return 0
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        save(folder, load(folder), open=False, state='failed', error=str(exc))
        raise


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
    event.add_argument('event', choices=('start', 'end'))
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
        row = load(folder)
        if row['dispatcher'] != host_identity(row):
            raise ValueError('not this dispatcher')
        if args.command == 'close':
            with (lanes / '.lock').open('a') as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                row = current(folder)
                if (not row.get('interactive') or not row.get('open') or row['state'] in ACTIVE
                        or args.turn != row['turn'] or row['block'] == row['dispatcher']):
                    raise ValueError('expected an open idle worker at the collected turn')
                control = row['control']
            # Never type into an owner's editor or close an entire Rex window.
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
                client.settimeout(5)
                client.connect(control)
                client.sendall(f'{args.id}:{args.turn}'.encode())
                client.shutdown(socket.SHUT_WR)
                if client.recv(16) != b'ok':
                    raise ValueError('worker busy, pending input or changed turn; leave tab open')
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
            row = current(folder)
        elif row.get('interactive'):
            row = current(folder)
            deadline = time.monotonic() + args.wait
            while row['state'] in ACTIVE or (row.get('open') and row['turn'] <= args.after):
                left = deadline - time.monotonic()
                if left <= 0:
                    break
                time.sleep(min(0.25, left))
                row = current(folder)
            if args.after and row['turn'] <= args.after and row['state'] == 'answered':
                row.pop('answer', None)
                row['state'] = 'waiting' if row.get('open') else 'closed'
        elif args.wait > 0 and row['state'] in ACTIVE:
            subprocess.run(['rex', 'wait', '-s', row['dispatcher'], row['block'], '--for', f'{args.wait}s', '--json'],
                           stdout=subprocess.DEVNULL)
            row = load(folder)
    print(json.dumps(row, ensure_ascii=False))
    return (row.get('exit_code') or 1) if row['state'] == 'failed' else 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        sys.exit(f'astra-rex: {error}')
