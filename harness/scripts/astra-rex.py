#!/usr/bin/env python3
"""Run one isolated print worker per Rex block. An answer is never a gate receipt."""
import argparse
from contextlib import ExitStack
import fcntl
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
from tempfile import TemporaryDirectory
import time
import uuid

SCRIPT = Path(__file__).resolve()
PREFIX = {'builder': 'ticket', 'shaper': 'spec', 'pr-reviewer': 'review', 'qa': 'qa',
          'dev': 'dev', 'quick-builder': 'quick-builder', 'ba': 'ba', 'thomas': 'thomas'}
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


def launch(base, ws, row):
    build = runpy.run_path(str(SCRIPT.with_name('astra-launch.py')))['build_launch_plan']
    plan = build(row['role'], base, workspace=ws, kind=row['kind'], dispatch=row['key'])
    if plan['runtime'] not in ('omp', 'claude'):
        raise ValueError('Rex requires an explicit omp or claude assignment')
    return plan


def dispatch(base, lanes, args):
    parent = os.environ.get('REX_BLOCK')
    if not parent or os.environ.get('ASTRA_REX_WORKER'):
        raise ValueError('dispatch from a resident Rex block')
    if not re.fullmatch(PREFIX[args.role] + r':[A-Za-z0-9][A-Za-z0-9_.-]*', args.key):
        raise ValueError('expected ' + PREFIX[args.role] + ':<id>')
    ws = args.workspace.resolve(strict=True)
    branch = checkout(base, ws)
    if args.role in ('qa', 'pr-reviewer') and branch:
        raise ValueError('review and QA require a detached reviewed SHA')
    if args.role in ('builder', 'quick-builder') and not branch:
        raise ValueError('Builder requires a branch')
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
    tracker = base / 'scripts/tracker.sh'
    if args.role == 'builder' and tracker.is_file():
        probe = subprocess.run(['bash', tracker, 'state', args.key.split(':', 1)[1]],
                               cwd=base, text=True, stdout=subprocess.PIPE, timeout=30)
        if probe.returncode != 3:
            state = probe.stdout.lower().split()
            if probe.returncode or len(state) < 2 or state[0] in ('closed', 'done', 'unclaimed', 'unreachable') or state[1] == '-':
                raise ValueError('tracker cannot confirm an open claimed ticket')
    row = dict(id=uuid.uuid4().hex, role=args.role, key=args.key, kind=args.kind,
               workspace=str(ws), branch=branch, base_head=git(ws, 'rev-parse', 'HEAD'),
               dispatcher=parent, state='starting', qa_required=qa_required, dispatched_at=time.time())
    plan = launch(base, ws, row)
    row.update(runtime=plan['runtime'], model=plan['model'], effort=plan['effort'])
    # Rex starts a separate process. Bind opt-in to this dispatch, not a host,
    # project setting, previous record or the worker's inherited environment.
    if (plan['runtime'] == 'omp' and
            os.getenv('ASTRA_OMP_YOLO_SCOPE') == json.dumps([parent, str(base)])):
        row['omp_yolo'] = True
    lanes.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (lanes / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        live = [r for p in lanes.glob('*/record.json') if (r := load(p.parent))['state'] in ACTIVE]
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
            raw = subprocess.check_output(['rex', 'run', '-s', parent, '--label', args.key,
                '--focus=false', '--json', '-c', ws, '--', sys.executable, SCRIPT,
                '_worker', row['id'], str(base)], text=True)
            block = json.loads(raw)['block_ids'][0]
            if not block or block == parent:
                raise ValueError('invalid worker block')
            save(folder, row, block=block)
        except (OSError, ValueError, KeyError, IndexError, subprocess.CalledProcessError) as exc:
            save(folder, row, state='failed', error=str(exc))
            raise ValueError(f"Rex launch failed: {row['id']}: {exc}") from exc
    return row


def worker(base, folder, resources):
    # Wait for the launcher to bind the new block before executing any brief.
    with (folder.parent / '.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        row = load(folder)
        if row['state'] != 'starting' or not row.get('block') or row['block'] != os.getenv('REX_BLOCK'):
            raise ValueError('foreign or already claimed Rex block')
        save(folder, row, state='running')
    try:
        ws = Path.cwd().resolve()
        if (str(ws) != row['workspace'] or checkout(base, ws) != row['branch']
                or git(ws, 'rev-parse', 'HEAD') != row['base_head']):
            raise ValueError('worker checkout changed')
        plan = launch(base, ws, row)
        if any(plan[k] != row[k] for k in ('runtime', 'model', 'effort')):
            raise ValueError('assignment changed during launch')
        argv = plan['argv'] + ['--print']
        if row['runtime'] == 'omp':
            if row.get('omp_yolo') is True:
                argv += ['--approval-mode', 'yolo']
            # OMP 19.6.1 needs a persisted session to attribute selective commits.
            # A fresh UUID per dispatch prevents accidental auto-resume across lanes.
            if row['role'] == 'builder':
                journal = resources.enter_context(TemporaryDirectory(prefix='astra-omp-'))
                argv += ['--session-id', str(uuid.UUID(row['id'])), '--session-dir', journal]
            else:
                argv.append('--no-session')
            argv += ['--wait-async', '@' + str(folder / 'brief.md')]
        else:
            argv += ['--output-format', 'json', (folder / 'brief.md').read_text()]
        env = dict(os.environ, ASTRA_REX_WORKER=row['id'], ASTRA_DISPATCH=row['key'])
        env.pop('ASTRA_OMP_YOLO_SCOPE', None)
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
        if not answer or checkout(base, ws) != row['branch'] or (not row['branch'] and head != row['base_head']):
            raise ValueError('empty answer or changed checkout')
        save(folder, row, state='answered', answer=answer, head=head, exit_code=0)
        print(answer)
        return 0
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        save(folder, row, state='failed', error=str(exc))
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    start = commands.add_parser('dispatch')
    start.add_argument('role', choices=PREFIX)
    start.add_argument('key')
    start.add_argument('--workspace', type=Path, required=True)
    start.add_argument('--brief', type=Path, required=True)
    start.add_argument('--kind', choices=('quick', 'full'))
    result = commands.add_parser('result')
    result.add_argument('--wait', type=int, default=0, metavar='SECONDS')
    internal = commands.add_parser('_worker')
    internal.add_argument('id')
    internal.add_argument('base', type=Path)
    result.add_argument('id')
    args = parser.parse_args()
    base = getattr(args, 'base', Path.cwd()).resolve()
    lanes = base / '.astraler/state/lanes/rex'
    if args.command == 'dispatch':
        row = dispatch(base, lanes, args)
    else:
        if not re.fullmatch('[0-9a-f]{32}', args.id):
            raise ValueError('invalid dispatch id')
        folder = lanes / args.id
        if args.command == '_worker':
            with ExitStack() as resources:
                return worker(base, folder, resources)
        row = load(folder)
        if row['dispatcher'] != os.getenv('REX_BLOCK'):
            raise ValueError('not this dispatcher')
        if args.wait > 0 and row['state'] in ACTIVE:
            subprocess.run(['rex', 'wait', '-s', row['dispatcher'], row['block'], '--for', f'{args.wait}s', '--json'],
                           stdout=subprocess.DEVNULL)
            row = load(folder)
    print(json.dumps(row, ensure_ascii=False))
    return row.get('exit_code', 1) if row['state'] == 'failed' else 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        sys.exit(f'astra-rex: {error}')
