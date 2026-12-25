"""Real linked worktrees; substitute only the host and model CLIs."""
import json
import os
import pty
import select
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

PAYLOAD = Path(__file__).resolve().parents[1] / 'harness'
SCRIPT = PAYLOAD / 'scripts/astra-rex.py'


class RexTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name).resolve()
        self.base = root / 'base'
        self.ws = root / 'linked worker'
        self.base.mkdir()
        self.brief = root / 'brief.txt'
        self.brief.write_text('Record $HOME literally; do not expand it.')
        self.env = dict(os.environ, HOME=str(root), REX_BLOCK='parent',
                        PATH=str(root) + os.pathsep + os.environ['PATH'],
                        HARNESS_HOOK_LOG=str(root / 'events'))
        for var in ('ASTRA_REX_WORKER', 'GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE',
                    'ORCA_PANE_KEY', 'ORCA_CLI_COMMAND', 'HERDR_ENV'):
            self.env.pop(var, None)
        shutil.copytree(PAYLOAD / '.agents/roles', self.base / '.agents/roles')
        (self.base / 'scripts').mkdir()
        for path in (PAYLOAD / 'scripts').glob('*'):
            if path.is_file() and path.name in ('hook-omp.mjs', 'hook-git-guard.py', 'hook-role-overlay.py',
                                                'astra-launch.py', 'astra-rex.py'):
                shutil.copy(path, self.base / 'scripts')
        self.orch = self.base / '.agents/orchestrator.md'
        self.orch.write_text('## Active assignments\n| qa | omp | demo/model | high | |\n'
                             '| builder | omp | demo/model | medium | |\n')
        self.git('init', '-q')
        self.git('add', '.agents', 'scripts')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                 '-c', 'commit.gpgsign=false', 'commit', '-qm', 'fixture')
        self.git('worktree', 'add', '-q', '--detach', str(self.ws))
        for name, body in {
            'rex': '''case "$1" in
run) test "$3" = parent || exit 2;;
window) test "$2" = new && test "$4" = parent || exit 2;;
*) exit 3;;
esac
while [ "$1" != -- ]; do shift; done
shift
printf '%s\\n' "$@" > "$HOME/argv"
echo '{"block_ids":["child"]}' ''',
            'omp': '''printf '%s\\n' "$@" > "$HOME/omp-argv"
test -z "$ASTRA_OMP_YOLO_SCOPE" || exit 9
for arg do
    if [ "${last:-}" = --session-dir ]; then test -d "$arg" || exit 7; echo "$arg" > "$HOME/journal"; fi
    last=$arg
done
case "$last" in @*) cat "${last#@}";; *) exit 4;; esac
exit "${FAIL:-0}"''',
            'claude': "printf '%s\\n' \"$@\" > \"$HOME/claude-argv\"; echo '{\"subtype\":\"success\",\"result\":\"BLOCKED\"}'",
        }.items():
            exe = root / name
            exe.write_text('#!/bin/sh\n' + body + '\n')
            exe.chmod(0o755)

    def git(self, *args):
        return subprocess.check_output(['git', *args], cwd=self.base, env=self.env, text=True).strip()

    def cli(self, *args, code=0, **env):
        result = subprocess.run([sys.executable, SCRIPT, *args], cwd=self.base,
                                env={**self.env, **env}, capture_output=True, text=True)
        self.assertEqual(result.returncode, code, result.stderr + result.stdout)
        return json.loads(result.stdout) if result.stdout else result.stderr

    def dispatch(self, role='qa', key='qa:A-1', code=0):
        return self.cli('dispatch', role, key, '--workspace', self.ws, '--brief', self.brief, '--headless', code=code)

    def work(self, block='child', code=0, **env):
        cmd = (self.base.parent / 'argv').read_text().splitlines()
        done = subprocess.run(cmd, cwd=self.ws, env={**self.env, 'REX_BLOCK': block, **env},
                              capture_output=True, text=True)
        self.assertEqual(done.returncode, code, done.stderr + done.stdout)

    def qa_collection(self, mode='verify', verdict='CONCERNS'):
        self.git('branch', '-M', 'main')
        sha = self.git('rev-parse', 'HEAD')
        self.git('config', 'user.name', 'Test')
        self.git('config', 'user.email', 'fixture@example.invalid')
        self.git('config', 'commit.gpgsign', 'false')
        with (self.base / '.git/info/exclude').open('a') as stream:
            stream.write('\n/.astraler/state/lanes/rex/\n')
        job = self.cli('dispatch', 'qa', 'qa:A-1', '--workspace', self.ws, '--brief', self.brief)
        self.record = self.base / '.astraler/state/lanes/rex' / job['id'] / 'record.json'
        job.update(state='answered', head=sha, answer='Verdict: ' + verdict, turn=1, open=False)
        self.record.write_text(json.dumps(job))
        self.lane = '.astraler/state/lanes/qa-A-1.md'
        self.report = f'.scratch/qa/A-1-{mode}-{sha}.md'
        self.history = f'.astraler/state/gate-history/A-1-{mode}-{sha[:9]}.md'
        self.clean = '.astraler/state/qa-verified-clean.md'
        self.trace = f'Mode: {mode}\nReviewed: {sha}\n\nSample matrix\nVerdict: {verdict}\n'
        for rel in (self.lane, self.report, self.history, self.clean):
            path = self.base / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(self.trace if rel != self.clean else f'# {sha} — A-1\n')
        return job['id']

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_qa_report_lane_recovery_and_empty_marker(self):
        dispatch = self.qa_collection()
        def cell(**env):
            return self.cli('qa-cell', dispatch, **env) if env.get('code') else subprocess.check_output(
                [sys.executable, SCRIPT, 'qa-cell', dispatch], cwd=self.base, env=self.env, text=True).strip()
        def denied(code, role='thomas', **env):
            source = '''
import {pathToFileURL} from 'node:url';
let call;
(await import(pathToFileURL(process.argv[1]))).default({on(n,f){if(n==='tool_call')call=f}});
const result=await call({toolName:'eval',input:{language:'js',code:process.env.CELL}},
    {cwd:process.cwd(),agent:{kind:process.env.KIND}});
console.log(Boolean(result?.block));
'''
            return json.loads(subprocess.check_output(['node','--input-type=module','-e', source, '--',
                SCRIPT.with_name('hook-omp.mjs'), '--agent-name', role], text=True, cwd=self.base,
                env={**self.env, 'KIND':'main', 'CELL':code, **env}))
        first = cell()
        self.assertFalse(denied(first))
        self.assertIn(self.report, first)
        self.assertNotIn(self.lane, first)
        self.assertTrue(denied(first, role='builder'))
        self.assertTrue(denied(first, KIND='sub'))
        self.assertTrue(denied(first, REX_BLOCK='other'))
        self.assertTrue(denied(first, ASTRA_FULL_OMP_POLICY='policy'))
        (self.base / self.lane).write_text(self.trace.replace('CONCERNS', 'PASS'))
        self.assertTrue(denied(first))
        (self.base / self.lane).write_text(self.trace)
        self.git('add', self.report, self.clean, self.history)
        self.assertTrue(denied(first))
        self.git('commit', '-qm', 'fixture: report and history already recorded')
        lane = cell()
        self.assertFalse(denied(lane))
        self.assertTrue(denied(first))
        self.assertIn(self.lane, lane)
        self.assertNotIn(self.report, lane)
        self.git('add', self.lane)
        self.git('commit', '-qm', 'fixture: lane only')
        marker = cell()
        self.assertIn('qa(walk): A-1 — CONCERNS', marker)
        self.assertFalse(denied(marker))
        for bad in (marker.replace('CONCERNS', 'PASS'), marker.replace('allowEmpty:true', 'allowEmpty:true,noVerify:true'),
                    marker.replace('verify', 'walk'), marker + ';await sh("true")'):
            self.assertTrue(denied(bad))
        (self.base / 'other').touch()
        self.assertTrue(denied(marker))
        (self.base / 'other').unlink()
        self.git('commit', '--allow-empty', '-qm', 'fixture: already collected')
        self.assertTrue(denied(marker))
        self.assertIn('intervening', cell(code=1))

    def test_qa_collection_rejects_duplicate_fields_stale_or_redirected_evidence(self):
        dispatch = self.qa_collection('probe', 'FAIL')
        for text in (self.trace + 'Verdict: PASS\n', self.trace.replace('Reviewed: ', 'Reviewed: 0'),
                     self.trace.replace('FAIL', 'PASS')):
            for path in (self.lane, self.report, self.history):
                (self.base / path).write_text(text)
            self.cli('qa-cell', dispatch, code=1)
        for path in (self.lane, self.report, self.history):
            (self.base / path).write_text(self.trace)
        lane = self.base / self.lane
        os.utime(lane, (1, 1))
        self.assertIn('stale', self.cli('qa-cell', dispatch, code=1))
        lane.unlink()
        lane.symlink_to(self.base / self.report)
        self.assertIn('unsafe', self.cli('qa-cell', dispatch, code=1))
        lane.unlink()
        lane.write_text(self.trace)
        newer = self.record.parent.parent / ('b'*32)
        newer.mkdir()
        row = json.loads(self.record.read_text())
        row.update(id=newer.name, dispatched_at=row['dispatched_at']+1)
        (newer / 'record.json').write_text(json.dumps(row))
        self.assertIn('superseded', self.cli('qa-cell', dispatch, code=1))

    def test_snapshot_is_private_read_only_and_bounded(self):
        lanes = self.base / '.astraler/state/lanes/rex'
        self.assertEqual(self.cli('snapshot')['rows'], [])
        self.assertFalse(lanes.exists())
        def record(n, **changes):
            folder = lanes / f'{n:032x}'
            folder.mkdir(parents=True)
            row = dict(host='rex', dispatcher='parent', id=folder.name, state='answered', turn=1,
                       key='qa:A', answer='PRIVATE', manual_claim='PRIVATE', open=False)
            row.update(changes)
            (folder / 'record.json').write_text(json.dumps(row))
            return folder
        record(1, host='orca')
        record(2, dispatcher='foreign')
        record(3, host=None)
        stale = record(4, state='running', open=True, key='qa:A\x1bPRIVATE')
        record(5, state='bad')
        (record(6) / 'record.json').write_text('{')
        (lanes / ('f' * 32)).symlink_to(stale)
        before = (stale / 'record.json').read_bytes()
        rows = self.cli('snapshot')['rows']
        self.assertEqual([(r['id'], r['state']) for r in rows], [(f'{n:032x}', 'unknown') for n in (4, 5)])
        self.assertNotIn('PRIVATE', json.dumps(rows))
        self.assertFalse((stale / 'terminal.lock').exists())
        self.assertEqual((stale / 'record.json').read_bytes(), before)
        for extra in [dict(ORCA_PANE_KEY='p'), dict(ASTRA_DISPATCH='qa:A'), dict(ASTRA_FULL_OMP_POLICY='pin')]:
            self.assertIn('single resident', self.cli('snapshot', code=1, **extra))
        for n in range(7, 72):
            record(n)
        board = self.cli('snapshot')
        self.assertTrue(board['truncated'])
        self.assertEqual(len(board['rows']), 64)
        self.assertEqual(board['rows'][0]['id'], stale.name)
        last = record(90, key='ticket:TRA-123', role='builder', dispatched_at=1,
                      head='a' * 40, qa_required='none')
        for scope in ('TRA-123', 'ticket:TRA-123', last.name):
            detail = self.cli('snapshot', '--inspect', scope)
            self.assertEqual([r['id'] for r in detail['rows']], [last.name])
            self.assertFalse(detail['truncated'])
            self.assertEqual(detail['rows'][0]['workflow']['qa'], 'none')
        self.assertEqual(self.cli('snapshot', '--inspect', last.name, REX_BLOCK='other')['rows'], [])

    def test_resident_scope_precedes_reconciliation(self):
        job = self.dispatch()
        lane = self.base / '.astraler/state/lanes/rex' / job['id']
        record = lane / 'record.json'
        job.update(interactive=True, open=True, state='running')
        for host in (None, 'orca'):
            record.write_text(json.dumps(dict(job, host=host)))
            self.assertIn('not this dispatcher', self.cli('result', job['id'], code=1))
        record.write_text(json.dumps(job))
        self.assertIn('not this dispatcher', self.cli('result', job['id'], REX_BLOCK='other', code=1))
        record.rename(self.base / 'outside')
        record.symlink_to(self.base / 'outside')
        for cmd in [('result',), ('close', '--turn', '0'), ('reply', '--turn', '0', '--ref', 'docs/a.md:1')]:
            self.assertIn('unsafe lane', self.cli(cmd[0], job['id'], *cmd[1:], code=1))
        self.assertFalse((lane / 'terminal.lock').exists())
        self.assertEqual(json.loads(record.read_text()), job)

    def test_ticket_projection_and_gate_dispatch_share_latest_owned_proof(self):
        sha = self.git('rev-parse', 'HEAD')
        lanes = self.base / '.astraler/state/lanes/rex'
        with self.orch.open('a') as out:
            out.write('| pr-reviewer | omp | demo/model | high | |\n')

        def record(n, **changes):
            folder = lanes / f'{n:032x}'
            folder.mkdir(parents=True, exist_ok=True)
            row = dict(host='rex', dispatcher='parent', id=folder.name, state='answered', turn=1,
                       key='ticket:A-1', role='builder', head=sha, qa_required='verify',
                       dispatched_at=n, open=False, answer='PRIVATE')
            row.update(changes)
            (folder / 'record.json').write_text(json.dumps(row))
            return folder.name

        def project(scope='A-1'):
            board = self.cli('snapshot', '--inspect', scope)
            self.assertNotIn('PRIVATE', json.dumps(board))
            return board['rows'][0]['workflow']

        record(9, dispatcher='other', state='blocked')
        record(8, host='orca', state='blocked')
        record(1, state='blocked')
        self.assertIn('Builder', self.dispatch('pr-reviewer', 'review:A-1', code=1))
        record(1, head='b' * 40)
        self.assertIn('Builder', self.dispatch(code=1))
        builder = record(1)
        self.assertEqual(project(), dict(build='answered', review='off', qa='missing', next='qa'))
        self.assertEqual(self.dispatch()['key'], 'qa:A-1')
        self.work()
        gate = self.base / '.astraler/project/review-gate'
        gate.parent.mkdir(parents=True, exist_ok=True)
        gate.write_text('pr\n')
        record(1, dispatched_at=time.time())
        self.assertEqual(project(), dict(build='answered', review='missing', qa='stale', next='review'))
        self.assertIn('approval', self.dispatch(code=1))
        proof = f'Verdict: approve\nReviewed: {sha}'
        self.brief.write_text(proof)
        self.dispatch('pr-reviewer', 'review:A-1')
        self.work()
        self.assertEqual(project(builder)['qa'], 'stale')
        self.assertEqual(project(builder)['next'], 'qa')
        self.brief.write_text('Verdict: PASS')
        self.dispatch()
        self.work()
        self.assertEqual(project(), dict(build='answered', review='approve', qa='PASS', next='verify'))
        for answer, label in [('looks approved', 'unknown'), ('Verdict: approve', 'unknown'),
                              (proof + '\nVerdict: changes', 'unknown'),
                              (proof.replace(sha, 'b' * 40), 'stale'), (proof.replace('approve', 'changes'), 'changes')]:
            record(2, role='pr-reviewer', key='review:A-1', base_head=sha,
                   dispatched_at=time.time() + 1, answer=answer)
            self.assertEqual(project()['review'], label)
            self.assertIn('approval', self.dispatch(code=1))
        # A later handback on the same lane invalidates the earlier review, even at the same SHA.
        record(1, handed_back_at=time.time() + 2, turn=2)
        self.assertEqual(project()['review'], 'stale')
        self.assertIn('approval', self.dispatch(code=1))
        record(3, dispatched_at=time.time() + 2)
        self.assertEqual(project()['review'], 'stale')
        record(4, dispatched_at=[], head={}, state=['answered'])
        self.assertEqual(project()['build'], 'unknown')
        self.assertIn('damaged lane record', self.dispatch(code=1))

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_reply_is_one_pinned_reference_only_for_idle_requesting_builder(self):
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A-1')
        doc = self.ws / 'docs/spec.md'
        doc.parent.mkdir()
        doc.write_text('Original rule.\n')
        doc.with_name('link.md').symlink_to(doc)
        self.git('-C', str(self.ws), 'add', 'docs')
        self.git('-C', str(self.ws), '-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                 'commit', '-qm', 'fixture rule')
        self.brief.write_text('QA: verify — CLI')
        job = self.cli('dispatch', 'builder', 'ticket:A-1', '--workspace', self.ws, '--brief', self.brief)
        exe = self.base.parent / 'omp'
        exe.write_text('''#!/usr/bin/env node
const handlers = {}, ctx = {agent:{kind:'main'},hasUI:true,cwd:process.cwd(),isIdle:()=>true,
    hasPendingMessages:()=>false,ui:{getEditorText:()=>require('fs').existsSync('draft')?'draft':''}};
const respond = text => handlers.agent_end({messages:[{role:'assistant',stopReason:'stop',content:[{type:'text',text}]}]},ctx);
(async()=>{
 const ext = await import(process.argv[process.argv.indexOf('--trusted-extension')+1]);
 ext.default({on(n,fn){handlers[n]=fn},sendMessage(m,opts){
   console.log(JSON.stringify([m,opts]));
   handlers.agent_start({},ctx); respond(m.customType === 'astra-reference' ? 'BLOCKED: CLARIFY\\nWhich color?' : 'received');
 }});
 handlers.session_start({},ctx); handlers.agent_start({},ctx);
 respond('BLOCKED: REFERENCE\\nWhich rule?');
 process.stdin.resume();
})()
''')
        master, slave = pty.openpty()
        os.set_blocking(master, True)
        proc = subprocess.Popen((self.base.parent / 'argv').read_text().splitlines(), cwd=self.ws,
            env={**self.env, 'REX_BLOCK':'child'}, stdin=slave, stdout=slave, stderr=slave)
        os.close(slave)
        try:
            row = self.cli('result', job['id'], '--wait', '6')
            self.assertEqual(row['state'], 'blocked', row)
            self.assertTrue(self.cli('questions')[0]['blocked'])
            self.assertEqual(self.cli('snapshot')['rows'][0]['state'], 'blocked')
            def reply(ref='docs/spec.md:1', turn='1', **env):
                return self.cli('reply', job['id'], '--turn', turn, '--ref', ref, **env)
            for ref in ('docs/spec.md:2', 'docs/../spec.md:1', 'docs/link.md:1', 'owner says yes'):
                reply(ref, code=1)
            reply(turn='0', code=1)
            reply(REX_BLOCK='other', code=1)
            (self.ws / 'draft').touch()
            self.assertIn('busy', reply(code=1))
            (self.ws / 'draft').unlink()
            doc.write_text('PRIVATE\n')
            receipt = reply()
            self.assertEqual(receipt['submitted'], job['base_head'] + ':docs/spec.md:1')
            self.assertTrue(select.select([master], [], [], 5)[0])
            message, options = json.loads(os.read(master, 4096))
            self.assertEqual(message['attribution'], 'agent')
            self.assertIn(receipt['submitted'], message['content'])
            self.assertNotIn('PRIVATE', str(message))
            self.assertTrue(options['triggerTurn'])
            answer = self.cli('result', job['id'], '--after', '1', '--wait', '5')
            self.assertEqual((answer['turn'], answer['state']), (2, 'blocked'))
            reply(code=1)
            reply(turn='2', code=1)
            def clarify(text, **kwargs):
                return self.cli('reply', job['id'], '--turn', '2', '--clarify', text, **kwargs)
            for text in (' ', 'a\nb', 'đ' * 121, '\x1b[31m'):
                clarify(text, code=1)
            clarify('blue', REX_BLOCK='other', code=1)
            self.assertEqual(clarify('Xanh biển')['submitted'], 'clarification')
            self.assertTrue(select.select([master], [], [], 5)[0])
            msg, _ = json.loads(os.read(master, 4096))
            self.assertEqual(msg['attribution'], 'agent')
            self.assertIn('Xanh biển', msg['content'])
            self.assertIn('Not owner authorization', msg['content'])
            self.assertEqual(self.cli('result', job['id'], '--after', '2', '--wait', '5')['turn'], 3)
            self.assertEqual(self.cli('questions'), [])
            clarify('blue', code=1)
        finally:
            proc.terminate()
            proc.wait(timeout=6)
            os.close(master)

    def test_interactive_turns_are_delivered_before_exit(self):
        job = self.cli('dispatch', 'qa', 'qa:A-1', '--workspace', self.ws, '--brief', self.brief)
        self.check_turns(job, 'REX_BLOCK')

    def test_orca_bell_rebuild_excludes_old_and_foreign_results(self):
        del self.env['REX_BLOCK']
        self.env['ORCA_PANE_KEY'] = 'parent'
        lanes = self.base / '.astraler/state/lanes/rex'
        now = time.time()

        def lane(n, **changes):
            folder = lanes / f'{n:032x}'
            folder.mkdir(parents=True)
            row = dict(id=folder.name, host='orca', dispatcher='parent', key=f'ticket:A-{n}',
                       state='answered', turn=1, open=False, interactive=True,
                       handed_back_at=now, answer='PRIVATE')
            row.update(changes)
            (folder / 'record.json').write_text(json.dumps(row))
            return folder.name

        recent = lane(1)
        lane(2, host='rex')
        lane(3, dispatcher='other')
        lane(4, handed_back_at=now - 3600)
        lane(5, state='failed', failed_at=now - 3600)
        # The dispatcher discovers a lost supervisor before the first OMP turn.
        lost = lane(6, state='running', turn=0, open=True)
        # A turn the live worker reported as cut: its process can still retry.
        cut = lane(7, state='failed', failed_at=now, open=True, error='error')
        idle = lane(8, state='failed', failed_at=now - 3600, open=True, error='error')  # never retried
        lane(9, collected=1)  # closed by the dispatcher at this turn: no bell
        lane(10, state='failed', failed_at=now, error='error', collected=1)
        stuck = lane(11, state='failed', failed_at=now, open=True, error='error', collected=1)  # close did not land
        self.assertEqual(self.cli('result', lost, code=1)['state'], 'failed')
        bells = json.loads((lanes / '.questions-parent').read_text())
        self.assertCountEqual([(b['id'], b['state'], b['turn'], b.get('open')) for b in bells],
                              [(recent, 'answered', 1, None), (lost, 'failed', 0, None), (cut, 'failed', 1, True),
                               (idle, 'failed', 1, True), (stuck, 'failed', 1, True)])
        self.assertNotIn('PRIVATE', json.dumps(bells))
        self.assertEqual(self.cli('questions'), [])

    def test_orca_close_after_exit_checks_identity_and_readback(self):
        del self.env['REX_BLOCK']
        self.env.update(ORCA_PANE_KEY='parent:one', ORCA_TERMINAL_HANDLE='term_self')
        folder = self.base / '.astraler/state/lanes/rex' / ('a' * 32)
        folder.mkdir(parents=True)
        row = dict(id=folder.name, host='orca', dispatcher='parent:one', block='tab:leaf',
                   terminal='term_old', role='builder', runtime='omp', open=False, interactive=True,
                   state='answered', turn=2)
        (folder / 'record.json').write_text(json.dumps(row))
        host = self.base.parent / 'orca'
        host.write_text('''#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
mode = os.getenv('CASE')
log = Path('closed')
p = dict(tabId='tab', leafId='leaf', handle='term_new', worktreePath=os.getcwd(), connected=False, verdict='exited')
if sys.argv[2] == 'list':
    if mode == 'foreign': p['worktreePath'] = '/elsewhere'
    items = [p,p] if mode == 'split' else [] if log.exists() and mode != 'stuck' else [p]
    result = dict(terminals=items, totalCount=len(items), truncated=mode=='partial')
elif sys.argv[2] == 'show':
    result = dict(terminal=dict(p, handle='term_old', connected=mode=='live', leafId='wrong' if mode=='moved' else 'leaf'))
else:
    assert sys.argv[2:] == ['close','--terminal','term_old','--tab','--json']
    with log.open('a') as f: f.write('closed')
    result = dict(close=dict(tabId='tab', closeMode='tab'))
print(json.dumps(dict(ok=True,result=result)))
''')
        host.chmod(0o755)
        args = ('close', folder.name, '--turn', '2')
        log = self.base / 'closed'
        for case in ('split', 'foreign', 'partial', 'live', 'moved'):
            self.cli(*args, CASE=case, code=1)
        self.cli(*args, ORCA_TAB_ID='tab', code=1)
        self.cli(*args, ORCA_TERMINAL_HANDLE='term_old', code=1)
        self.cli(*args[:-1], '1', code=1)
        self.assertFalse(log.exists())
        self.assertIn('not confirmed', self.cli(*args, CASE='stuck', code=1))
        self.assertTrue(self.cli(*args)['tab_closed'])
        self.assertEqual(log.read_text(), 'closed')
        log.unlink()
        self.assertTrue(self.cli(*args)['tab_closed'])
        self.assertEqual(log.read_text(), 'closed')
        # Closing a worker whose last turn failed is a successful close: exit 0, and no bell
        # for the turn the dispatcher has just collected (field: close exited 1 with tab_closed).
        log.unlink()
        row.update(state='failed', error='error', failed_at=time.time(), key='ticket:A-9', exit_code=0)
        (folder / 'record.json').write_text(json.dumps(row))
        done = self.cli(*args)
        self.assertEqual((done['state'], done['open'], done['tab_closed'], done['collected']), ('failed', False, True, 2))
        self.assertFalse((folder.parent / '.questions-parent:one').exists())
        self.assertEqual(json.loads((folder / 'record.json').read_text())['collected'], 2)

    def test_formatter_recovery_requires_exact_block_and_current_head(self):
        import hashlib
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A-1')
        self.brief.write_text('QA: verify — CLI')
        args = ('dispatch', 'builder', 'ticket:A-1', '--kind', 'full', '--workspace', self.ws, '--brief', self.brief)
        old = self.cli(*args)
        record = self.base / '.astraler/state/lanes/rex' / old['id'] / 'record.json'
        # Under a dotted directory: a project playbook is a draft like any other file.
        name = '.agents/skills/demo/SKILL.md'
        path = self.ws / name
        path.parent.mkdir(parents=True)
        path.write_text('package demo\n')
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        head = old['base_head']
        self.brief.write_text(f'''Adopt-Builder: {old['id']} {head} [["{name}","{digest}"]]
QA: verify — CLI''')
        marker = 'BLOCKED: INCOMPLETE DRAFT\ngofmt'
        for answer, sha in [('BLOCKED: CLARIFY\nquestion', head), (marker, '0'*40), (marker, head)]:
            old.update(open=False, state='blocked', turn=1, head=sha, answer=answer)
            record.write_text(json.dumps(old))
            if answer == marker and sha == head:
                self.assertEqual(self.cli(*args)['adoption']['drafts'], [[name, digest]])
            else:
                self.assertIn('incomplete-draft', self.cli(*args, code=1))

    def test_reviewed_builder_recovery(self):
        import hashlib
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A-1')
        self.brief.write_text('QA: verify — CLI')
        args = ('dispatch', 'builder', 'ticket:A-1', '--kind', 'full', '--workspace', self.ws, '--brief', self.brief)
        old = self.cli(*args)
        record = self.base / '.astraler/state/lanes/rex' / old['id'] / 'record.json'
        old.update(open=False, state='failed', turn=1, error='error')
        record.write_text(json.dumps(old))
        path = self.ws / 'test.go'
        path.write_text('package example\n')
        pins = json.dumps([[path.name, hashlib.sha256(path.read_bytes()).hexdigest()]], separators=(',', ':'))
        head = old['base_head']
        line = f"Adopt-Builder: {old['id']} {head} {pins}\nQA: verify — CLI"
        for bad in (line.replace(head, '0'*40), line.replace(old['id'], '0'*32), line.replace('test.go', '../test.go'),
                    line.replace('test.go', './test.go'), line.replace('test.go', '.git/config'),
                    line.replace('test.go', 'a/../test.go'), line.replace('test.go', '-x/test.go')):
            self.brief.write_text(bad)
            self.assertIn('Builder', self.cli(*args, code=1))
        self.brief.write_text(line)
        self.assertIn('Builder', self.cli(*args, REX_BLOCK='other', code=1))
        extra = self.ws / 'unrelated'
        extra.write_text('owner\n')
        self.assertIn('unstaged', self.cli(*args, code=1))
        extra.unlink()
        job = self.cli(*args)
        cell = '''{
const d = await commit.draft();
const head = "HEAD";
const drafts = PINS;
await d.only(...drafts.map(([path]) => path));
for (const [path] of drafts) await d.take(path,{grep:"^"});
await d.commit("A-1: adopt reviewed Builder changes");
}'''.replace('HEAD', head).replace('PINS', pins)
        script = '''
            const ext = await import(process.argv[1]);
            let hook;
            ext.default({on(name, fn) { if (name === 'tool_call') hook = fn; }});
            const input = {language:'js', code:process.env.CELL};
            const result = await hook({toolName:'eval',input}, {cwd:process.cwd(),agent:{kind:'main'}});
            console.log(Boolean(result?.block));
        '''
        def blocked(**overrides):
            env = dict(self.env, ASTRA_REX_WORKER=job['id'], ASTRA_REX_BRANCH=job['branch'],
                       ASTRA_DISPATCH=job['key'], ASTRA_BUILDER_ADOPTION=json.dumps(job['adoption']), CELL=cell)
            env.update(overrides)
            return subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                SCRIPT.with_name('hook-omp.mjs'), '--agent-name', 'builder'], cwd=self.ws,
                env=env, text=True).strip() == 'true'
        self.assertFalse(blocked())
        for change in (dict(ASTRA_REX_WORKER='other'), dict(ASTRA_BUILDER_ADOPTION=''),
                       dict(ASTRA_DISPATCH='ticket:B'), dict(CELL=cell + ';await sh("id")')):
            self.assertTrue(blocked(**change))
        path.write_text('drift\n')
        self.assertTrue(blocked())
        path.write_text('package example\n')
        self.git('-C', str(self.ws), 'add', path.name)
        self.assertTrue(blocked())

    def test_orca_ticket_builder(self):
        del self.env['REX_BLOCK']
        self.env.update(ORCA_PANE_KEY='parent', CLAUDE_CONFIG_DIR='foreign-profile')
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A-1')
        self.brief.write_text('QA: verify — CLI')
        args = ('dispatch', 'builder', 'ticket:A-1', '--orca', '--workspace', self.ws, '--brief', self.brief)
        self.assertIn('interactive ticket', self.cli(*args, '--headless', code=1))
        self.assertIn('requires --kind', self.cli(*args, code=1))
        self.assertIn('single resident', self.cli(*args, '--kind', 'full', ORCA_PANE_KEY='', HERDR_ENV='1', code=1))
        self.assertIn('interactive ticket', self.cli('dispatch', 'quick-builder', 'quick-builder:A-1',
                      '--orca', '--workspace', self.ws, '--brief', self.brief, code=1))
        self.assertIn('single resident', self.cli(*args, REX_BLOCK='other', code=1))
        self.orch.write_text(self.orch.read_text() + '| builder-quick | claude | sonnet | low | |\n')
        self.assertIn('no runtime fallback', self.cli(*args, '--kind', 'quick', code=1))
        self.orch.write_text(self.orch.read_text().replace('claude | sonnet', 'omp | demo/quick'))
        host = self.base.parent / 'orca'
        host.write_text('''#!/bin/sh
set -e
test "$1 $2" = 'terminal create'
while [ "$1" != --command ]; do shift; done
printf '%s\\n' /bin/sh -c "$2" > "$HOME/argv"
echo '{"result":{"terminal":{"paneKey":"child","handle":"term_1","surface":"visible"}}}'
''')
        host.chmod(0o755)
        for kind, model in [('full', 'demo/model'), ('quick', 'demo/quick')]:
            job = self.cli(*args, '--kind', kind, HERDR_ENV='1' if kind == 'full' else '')
            self.assertEqual((job['model'], job['terminal']), (model, 'term_1'))
            self.assertIn('not this dispatcher', self.cli('result', job['id'], ORCA_PANE_KEY='other', code=1))
            self.check_turns(job, 'ORCA_PANE_KEY', exit_mid_turn=kind == 'quick')

    def check_turns(self, job, identity, exit_mid_turn=False):
        exe = self.base.parent / 'omp'
        exe.write_text('''#!/usr/bin/env python3
import json, os, subprocess, sys
assert os.isatty(0) and os.isatty(1) and '--print' not in sys.argv
identity = 'ORCA_PANE_KEY' if 'ORCA_PANE_KEY' in os.environ else 'REX_BLOCK'
if identity == 'ORCA_PANE_KEY': assert 'CLAUDE_CONFIG_DIR' not in os.environ
cmd = json.loads(os.environ['ASTRA_REX_EVENTS'])
for i in [1, 2]:
    assert subprocess.check_output([*cmd, 'start'], text=True).strip() == str(i)
    def questions(turn, count, host='child'):
        return subprocess.run([*cmd, 'questions'], text=True, stderr=subprocess.DEVNULL,
                              env={**os.environ, identity:host},
                              input=json.dumps(dict(turn=turn, count=count, html='PRIVATE'))).returncode
    assert questions(i, 1, 'foreign') != 0 and questions(i-1, 1) != 0
    assert questions(i, 1) == 0
    assert os.read(0, 1) == b'q'
    assert questions(i, 0) == 0
    os.write(1, b'!')
    assert subprocess.run([*cmd, 'end'], input='{}', text=True, stderr=subprocess.DEVNULL,
                          env={**os.environ, identity:'foreign'}).returncode != 0
    subprocess.run([*cmd, 'end'], input=json.dumps({'stop':'stop', 'answer':str(i)}), text=True, check=True)
    assert os.read(0, 1) == b'x'
if os.environ['EXIT_MID_TURN']:
    assert subprocess.check_output([*cmd, 'start'], text=True).strip() == '3'
''')
        cmd = (self.base.parent / 'argv').read_text().splitlines()
        master, slave = pty.openpty()
        import tty
        tty.setraw(slave)
        self.addCleanup(os.close, master)
        self.addCleanup(os.close, slave)
        proc = subprocess.Popen(cmd, cwd=self.base if identity == 'ORCA_PANE_KEY' else self.ws,
                                 env={**self.env, identity: 'child', 'EXIT_MID_TURN': '1' if exit_mid_turn else ''},
                                 stdin=slave, stdout=slave)
        try:
            marker = self.base / '.astraler/state/lanes/rex/.questions-parent'

            def notices():
                return [item for item in json.loads(marker.read_text()) if item['id'] == job['id']]

            def completion(state, turn):
                [notice] = notices()
                at = notice.pop('at')
                self.assertIs(type(at), int)
                self.assertGreaterEqual(at, int(job['dispatched_at'] * 1000))
                self.assertEqual(notice, dict(id=job['id'], key=job['key'], turn=turn, state=state))

            for n in [1, 2]:
                row = self.cli('result', job['id'], '--wait', '5', '--after', str(n-1))
                self.assertEqual((row['state'], row['turn']), ('asking', n))
                self.assertNotIn('answer', row)
                self.assertNotIn('PRIVATE', json.dumps(row))
                pending = [dict(id=job['id'], key=job['key'], turn=n, count=1, epoch=n)]
                self.assertEqual(self.cli('questions'), pending)
                self.assertEqual(self.cli('snapshot')['rows'][0]['state'], 'asking')
                self.assertIn('open idle worker', self.cli('reply', job['id'], '--turn', str(n),
                              '--ref', 'docs/spec.md:1', code=1))
                self.assertEqual(self.cli('questions', **{identity: 'foreign'}), [])
                self.assertIn('single resident', self.cli('questions', ASTRA_REX_WORKER='child', code=1))
                if identity == 'ORCA_PANE_KEY':
                    self.assertEqual(notices(), pending)
                else:
                    self.assertFalse(marker.exists())
                self.assertIn('open idle worker', self.cli('close', job['id'], '--turn', str(n), code=1))
                os.write(master, b'q')
                self.assertTrue(select.select([master], [], [], 5)[0])
                self.assertEqual(os.read(master, 1), b'!')
                row = self.cli('result', job['id'], '--wait', '5', '--after', str(n-1))
                self.assertEqual(self.cli('questions'), [])
                if identity == 'ORCA_PANE_KEY':
                    completion('answered', n)
                else:
                    self.assertFalse(marker.exists())
                self.assertEqual(row['state'], 'answered', row)
                self.assertTrue(row['open'])
                self.assertEqual((row['answer'], row['turn']), (str(n), n))
                if identity == 'REX_BLOCK':
                    self.assertIn('active dispatch', self.dispatch(code=1))
                self.assertNotIn('answer', self.cli('result', job['id'], '--after', str(n)))
                self.assertIn('collected turn', self.cli('close', job['id'], '--turn', str(n-1), code=1))
                os.write(master, b'x')
            self.assertEqual(proc.wait(timeout=5), 0)
            if exit_mid_turn:
                # No end event or result read: the supervisor closes this turn as failed.
                completion('failed', 3)
                self.assertEqual(self.cli('questions'), [])
            self.assertFalse(self.cli('result', job['id'], code=int(exit_mid_turn))['open'])
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=5)

    def test_cut_turn_that_never_retries_rings_again_at_exit(self):
        import runpy
        lanes = self.base / '.astraler/state/lanes/rex'
        folder = lanes / ('7' * 32)
        folder.mkdir(parents=True)
        old = time.time() - 3600
        (folder / 'record.json').write_text(json.dumps(dict(
            id=folder.name, host='orca', dispatcher='parent', key='ticket:A-7', state='failed', turn=1,
            open=True, interactive=True, error='error', failed_at=old, control='/nonexistent')))
        worker = runpy.run_path(str(SCRIPT))['interactive_worker']
        with self.assertRaises(ValueError):  # no terminal here: only the exit path runs
            worker(self.base, folder, ['true'], {})
        row = json.loads((folder / 'record.json').read_text())
        self.assertEqual((row['state'], row['open'], row['error']), ('failed', False, 'error'))
        self.assertGreater(row['failed_at'], old + 3000)
        bells = json.loads((lanes / '.questions-parent').read_text())
        self.assertEqual([(b['id'], b['state'], b.get('open')) for b in bells], [(folder.name, 'failed', None)])
        # Closed by the dispatcher at that turn: the exit neither restamps nor rings.
        closed = lanes / ('8' * 32)
        closed.mkdir()
        (closed / 'record.json').write_text(json.dumps(dict(
            id=closed.name, host='orca', dispatcher='parent', key='ticket:A-8', state='failed', turn=1,
            open=True, interactive=True, error='error', failed_at=old, control='/nonexistent', collected=1)))
        with self.assertRaises(ValueError):
            worker(self.base, closed, ['true'], {})
        row = json.loads((closed / 'record.json').read_text())
        self.assertEqual((row['open'], row['failed_at']), (False, old))
        bells = json.loads((lanes / '.questions-parent').read_text())
        self.assertEqual([b['id'] for b in bells], [folder.name])

    def test_tracker_timeout_says_nothing_was_dispatched(self):
        import runpy
        g = runpy.run_path(str(SCRIPT))
        (self.base / 'scripts/tracker.sh').write_text('exit 0\n')

        class Hung:
            PIPE, TimeoutExpired = subprocess.PIPE, subprocess.TimeoutExpired

            @staticmethod
            def run(cmd, **kw):
                raise subprocess.TimeoutExpired(cmd, kw['timeout'])
        g['builder_claim'].__globals__['subprocess'] = Hung
        with self.assertRaisesRegex(ValueError, 'tracker unreachable.*Nothing was dispatched'):
            g['builder_claim'](self.base, dict(key='ticket:A-1'), None)
        self.assertFalse((self.base / '.astraler/state/lanes').exists())

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_ask_bridge_overlapping_calls_and_cancel(self):
        job = self.cli('dispatch', 'qa', 'qa:A-1', '--workspace', self.ws, '--brief', self.brief)
        folder = self.base / '.astraler/state/lanes/rex' / job['id']
        record = folder / 'record.json'
        row = json.loads(record.read_text())
        row.update(open=True, state='running', turn=1)
        record.write_text(json.dumps(row))
        script = '''
import {readFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
const handlers = {};
(await import(pathToFileURL(process.argv[1]))).default({on(n,fn){handlers[n]=fn}});
const ctx = {agent:{kind:'main'}, hasUI:true, cwd:process.cwd()};
const trace = [];
for (const [name,id] of [['agent_start'],['tool_execution_start','a'],['tool_execution_start','a'],
        ['tool_execution_start','b'],['tool_execution_end','a'],['tool_execution_end','b'],
        ['tool_execution_start','c'],['agent_end'],['agent_start']]) {
    await handlers[name]({toolName:'ask',toolCallId:id,args:{html:'PRIVATE'},messages:[]},ctx);
    const row = JSON.parse(readFileSync(process.env.RECORD));
    trace.push([row.state,row.count,row.epoch]);
}
console.log(JSON.stringify(trace));
'''
        env = dict(self.env, ASTRA_REX_WORKER=job['id'], REX_BLOCK='child', RECORD=str(record),
                   ASTRA_REX_EVENTS=json.dumps([sys.executable, str(SCRIPT), '_event', job['id'], str(self.base)]))
        trace = subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                                         SCRIPT.with_name('hook-omp.mjs'), '--agent-name', 'qa'],
                                        env=env, cwd=self.ws, text=True)
        self.assertEqual(json.loads(trace), [['running', None, None], ['asking', 1, 1], ['asking', 1, 1],
                         ['asking', 2, 2], ['asking', 1, 2], ['running', None, 2], ['asking', 1, 3],
                         ['failed', None, 3], ['running', None, 3]])  # a cut turn can restart itself
        self.assertEqual(self.cli('questions'), [])
        self.assertNotIn('PRIVATE', record.read_text())

    def test_later_turn_keeps_earlier_answers(self):
        job = self.cli('dispatch', 'qa', 'qa:A-1', '--workspace', self.ws, '--brief', self.brief)
        record = self.base / '.astraler/state/lanes/rex' / job['id'] / 'record.json'
        row = json.loads(record.read_text())
        row.update(open=True, state='running', turn=1)
        record.write_text(json.dumps(row))
        env = dict(self.env, ASTRA_REX_WORKER=job['id'], REX_BLOCK='child')

        def event(name, **data):
            subprocess.run([sys.executable, str(SCRIPT), '_event', job['id'], str(self.base), name],
                           input=json.dumps(data), env=env, cwd=self.ws, text=True, check=True, stdout=subprocess.PIPE)

        event('end', stop='stop', answer='HANDBACK')
        event('start')  # a background job ended: the worker takes a short cleanup turn
        event('end', stop='stop', answer='cleanup')
        row = json.loads(record.read_text())
        head = self.git('rev-parse', 'HEAD')
        self.assertEqual((row['turn'], row['answer']), (2, 'cleanup'))
        self.assertEqual(row['earlier'], [dict(turn=1, state='answered', answer='HANDBACK', head=head)])
        for n in range(9):
            event('start')
            event('end', stop='stop', answer=f'more {n}')
        self.assertEqual(len(json.loads(record.read_text())['earlier']), 8)
        event('start')
        event('end', stop='error', answer='', detail='x' * 500)  # the provider's words, bounded
        row = json.loads(record.read_text())
        self.assertEqual((row['state'], row['error'], row['error_detail']), ('failed', 'error', 'x' * 240))
        event('start')
        self.assertNotIn('error_detail', json.loads(record.read_text()))
        # OMP continues a cut turn by itself and sends no start: its end is the next turn's.
        event('end', stop='error', answer='', detail='502 upstream')
        cut = json.loads(record.read_text())
        event('end', stop='stop', answer='CONTINUED')
        row = json.loads(record.read_text())
        self.assertEqual((row['state'], row['turn'], row['answer']), ('answered', cut['turn'] + 1, 'CONTINUED'))
        self.assertFalse({'error', 'error_detail', 'failed_at'} & set(row))
        event('start')
        event('end', stop='error', answer='')
        event('end', stop='error', answer='', detail='again')   # cut twice in a row: the later one stands
        row = json.loads(record.read_text())
        self.assertEqual((row['state'], row['turn'], row['error_detail']), ('failed', cut['turn'] + 3, 'again'))

    def test_handback_requires_identity_and_single_delivery(self):
        job = self.dispatch()
        self.assertIn('active dispatch', self.dispatch(code=1))
        self.work('foreign', code=1)
        self.assertEqual(self.cli('result', job['id'])['state'], 'starting')
        self.assertIn('not this dispatcher', self.cli('result', job['id'], REX_BLOCK='other', code=1))
        self.work()
        self.work(code=1)
        answer = self.cli('result', job['id'])
        self.assertEqual(answer['state'], 'answered')
        self.assertEqual(answer['head'], self.git('rev-parse', 'HEAD'))
        self.assertEqual(answer['answer'], self.brief.read_text())
        self.assertFalse((self.base / '.astraler/state/dispatch-record.json').exists())

    def test_manual_jira_claim_is_explicit_fresh_and_bound(self):
        plug = self.base / '.astraler/project/tracker-state.sh'
        plug.parent.mkdir(parents=True)
        plug.write_text('''#!/bin/sh
if [ "$ASTRA_CLAIM_PROBE" = 1 ]; then
  echo "${STATE:-display-only -}"
  exit "${RC:-0}"
fi
echo 'unreachable -'
''')
        plug.chmod(0o755)
        shutil.copy(SCRIPT.with_name('tracker.sh'), self.base / 'scripts')
        self.git('add', '.astraler/project', 'scripts/tracker.sh')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                 '-c', 'commit.gpgsign=false', 'commit', '-qm', 'manual verification policy')
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/IN-693', self.git('rev-parse', 'HEAD'))
        self.brief.write_text('QA: verify — CLI')
        self.orch.write_text(self.orch.read_text() + '| builder-quick | omp | demo/quick | low | |\n')
        path = self.base.parent / 'claim.json'
        data = dict(source='jira-mcp', ticket='IN-693', dispatcher='parent', branch='builder/IN-693',
                    head=self.git('rev-parse', 'HEAD'), statusCategory='indeterminate', resolution=None,
                    assignee='account:1', expectedAssignee='account:1', checkedAt=int(time.time()),
                    claimId='write-1', readbackId='read-1')
        args = ('dispatch', 'builder', 'ticket:IN-693', '--workspace', self.ws, '--brief', self.brief, '--headless')
        self.assertIn('--claim-readback', self.cli(*args, code=1))
        manual = (*args, '--claim-readback', path)
        path.write_text(json.dumps(data))
        for state in ('unreachable -', 'closed alice', 'done alice', 'completed alice', 'unclaimed alice', 'open -', 'open null', 'open alice extra'):
            for cmd in (args, manual):
                self.assertIn('cannot confirm', self.cli(*cmd, code=1, STATE=state))
        for rc in ('1', '3'):
            self.assertIn('cannot confirm', self.cli(*args, code=1, RC=rc))
        for change in (dict(ticket='IN-694'), dict(branch='other'), dict(head='bad'), dict(dispatcher='other'),
                       dict(statusCategory='done'), dict(statusCategory='new'), dict(resolution='Fixed'),
                       dict(assignee='-'), dict(assignee='different'), dict(readbackId='write-1'),
                       dict(checkedAt=data['checkedAt']-301), dict(checkedAt=data['checkedAt']+600)):
            path.write_text(json.dumps({**data, **change}))
            self.cli(*manual, code=1)
        self.assertFalse((self.base.parent / 'argv').exists())
        for kind in ('full', 'quick'):
            path.write_text(json.dumps(dict(data, readbackId='read-' + kind)))
            job = self.cli(*manual, '--kind', kind)
            self.assertEqual(job['manual_claim']['assignee'], 'account:1')
            self.work()
            self.assertIn('already used', self.cli(*manual, '--kind', kind, code=1))
        self.assertNotIn('manual_claim', self.cli(*args, STATE='open alice'))

    def test_builder_journal_is_ephemeral_even_on_failure(self):
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A-1')
        self.brief.write_text('QA: verify — CLI')
        for code in (0, 17):
            job = self.dispatch('builder', 'ticket:A-1')
            self.work(code=code, FAIL=str(code))
            path = self.base.parent / 'journal'
            journal = Path(path.read_text().strip())
            self.assertFalse(journal.is_relative_to(self.base))
            self.assertFalse(journal.exists())
            path.unlink()
            self.assertEqual(self.cli('result', job['id'], code=code)['exit_code'], code)

    def test_exit_not_a_receipt(self):
        job = self.dispatch()
        self.work(code=17, FAIL='17')
        failure = self.cli('result', job['id'], code=17)
        self.assertEqual(failure['state'], 'failed')
        self.assertNotIn('answer', failure)

    def test_claude_does_not_promote_verdict(self):
        self.env['ASTRA_OMP_YOLO_SCOPE'] = json.dumps(['parent', str(self.base)])
        self.orch.write_text('## Active assignments\n| qa | claude | sonnet | medium | |\n')
        job = self.dispatch()
        self.work()
        self.assertEqual(self.cli('result', job['id'])['answer'], 'BLOCKED')
        args = (self.base.parent / 'claude-argv').read_text()
        self.assertNotIn('--approval-mode', args)
        self.assertNotIn('--dangerously-skip-permissions', args)

    def test_native_review_policy_across_gate_switch_and_relaunch(self):
        roles = ('thomas', 'shaper', 'builder', 'pr-reviewer', 'qa')
        assignments = '## Active assignments\n' + ''.join(f'| {r} | omp | demo/model | high | |\n' for r in roles)
        policy = '## Cross-vendor arm\n| ticket | no | no |\n| spec | no | no |\n| integration | no | no |\n'
        self.orch.write_text(assignments + policy)
        gate = self.base / '.astraler/project/review-gate'
        gate.parent.mkdir(parents=True)
        def prompt(role, key):
            if role == 'thomas':
                subprocess.run([sys.executable, self.base / 'scripts/astra-launch.py', role],
                               cwd=self.base, env=self.env, check=True)
            else:
                self.dispatch(role, key)
                self.work()
            return (self.base.parent / 'omp-argv').read_text()
        exe = self.base.parent / 'omp'
        exe.write_text(exe.read_text().replace('case "$last"', 'if [ "$2" = thomas ]; then exit 0; fi\ncase "$last"'))
        self.assertIn('PR gate off', prompt('thomas', None))
        gate.write_text('pr\n')
        self.assertIn('REVIEW GATE: pr', prompt('thomas', None))
        self.brief.write_text('UX: n/a — CLI')
        for role, key, scope in [('shaper', 'spec:A', 'spec'), ('pr-reviewer', 'review:A', 'ticket'), ('qa', 'qa:A', None)]:
            text = prompt(role, key)
            self.assertIn('OMP native only', text)
            if scope:
                self.assertIn('CLAUDE LENS: off at ' + scope, text)
                self.assertIn('ARM: off', text)
            else:
                self.assertIn('$TMPDIR/astraler-gates', text)
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A')
        self.brief.write_text('QA: verify — CLI')
        self.assertIn('CLAUDE LENS: off at ticket', prompt('builder', 'ticket:A'))
        self.orch.write_text(assignments + policy.replace('ticket | no | no', 'ticket | yes | yes'))
        changed = prompt('builder', 'ticket:A')
        self.assertNotIn('OMP native only', changed)
        self.assertNotIn('CLAUDE LENS: off at ticket', changed)
        self.assertFalse((self.base.parent / 'claude-argv').exists())

    def test_full_omp_rejects_direct_external_review_commands(self):
        self.orch.write_text(self.orch.read_text() + '## Cross-vendor arm\n| ticket | no | no |\n'
                             '| spec | no | no |\n| integration | no | no |\n')
        guard = self.base / 'scripts/hook-git-guard.py'
        for command in ('claude --model opus', '/bin/codex review', 'git diff', 'echo claude'):
            payload = dict(tool_name='Bash', runtime='omp', agent_type='shaper', cwd=str(self.ws),
                           tool_input=dict(command=command))
            result = subprocess.check_output([sys.executable, '-I', '-c',
                "import runpy,sys; runpy.run_path(sys.argv[1])['main']()", guard], input=json.dumps(payload),
                cwd=self.ws, env=self.env, text=True)
            if command.startswith(('claude', '/bin/codex')):
                self.assertEqual(json.loads(result)['hookSpecificOutput']['permissionDecision'], 'deny')
            else:
                self.assertEqual(result, '')

    def test_omp_builder_may_abort_its_base_sync(self):
        guard = self.base / 'scripts/hook-git-guard.py'
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A-1')
        def denied(command):
            payload = dict(tool_name='Bash', runtime='omp', agent_type='builder', cwd=str(self.ws),
                           tool_input=dict(command=command))
            result = subprocess.check_output([sys.executable, '-I', '-c',
                "import runpy,sys; runpy.run_path(sys.argv[1])['main']()", guard], input=json.dumps(payload),
                cwd=self.ws, env=self.env, text=True)
            return result and json.loads(result)['hookSpecificOutput']['permissionDecisionReason']
        self.assertFalse(denied('git merge --abort'))
        self.assertIn('only sync', denied('git merge --abort other'))
        self.assertIn('only sync', denied('git merge feature/x'))

    def test_omp_read_only_shell_write_rule_reads_syntax_not_quoted_data(self):
        guard = self.base / 'scripts/hook-git-guard.py'
        def denied(command, role='qa'):
            payload = dict(tool_name='Bash', runtime='omp', agent_type=role, cwd=str(self.ws),
                           tool_input=dict(command=command))
            result = subprocess.check_output([sys.executable, '-I', '-c',
                "import runpy,sys; runpy.run_path(sys.argv[1])['main']()", guard], input=json.dumps(payload),
                cwd=self.ws, env=self.env, text=True)
            return bool(result) and json.loads(result)['hookSpecificOutput']['permissionDecision'] == 'deny'
        # Quoted data seen refused in the field: arrow functions, a named capture, a
        # selector, an alternation in a search pattern and an SQL comparison.
        for command in ('''ab eval "fetch('/v1/me').then(r=>r.text()).then(t=>t.includes('a@local.test'))"''',
                        '''port=$(start --headless | jq -er '.cdp.port // (.http_url | capture(":(?<port>[0-9]+)").port)'); echo "$port"''',
                        '''ab upload 'main input[type=file]:not([multiple]) >> nth=0' "$ta/00.png"''',
                        '''rg -n 'report|\\.tmp|mv ' docs/notes.md''',
                        '''psql -c "select 1 from t where created_at >= '2026-12-17'"''',
                        'cat docs/a.md >/dev/stdout; echo done >/dev/stderr',
                        'curl -s http://127.0.0.1:1/x 2>/dev/null'):
            self.assertFalse(denied(command), command)
            self.assertFalse(denied(command, 'shaper'), command)
        # Refused on 9.1.13 in the field: an arrow or a comparison in quoted data on a line that
        # also holds a substitution in double quotes, or a helper named like an inner shell.
        for command in ('''n="$(date +%s)"; ab eval 'document.body.innerText.split("\\n").filter(x=>/cancel/.test(x))' ''',
                        '''psql -c 'select 1 from c where ordinal_position>40'; echo "$(date)"''',
                        '''ls | xargs -n1 echo; ab eval "(()=>{let b=[...document.querySelectorAll('a')];return b.length})()"'''):
            self.assertFalse(denied(command), command)
            self.assertFalse(denied(command, 'shaper'), command)
        # The QA role file sends an upload as a copy in $TMPDIR; that copy is the one write let through.
        for command in ('''which magick; cp -R "$art/SET-A" "${TMPDIR}run-art"''', 'cp a.png "$TMPDIR/qa/a.png"',
                        'cp -R fixtures/art $TMPDIR/art && ls $TMPDIR/art'):
            self.assertFalse(denied(command), command)
            self.assertTrue(denied(command, 'shaper'), command)
            self.assertTrue(denied(command, 'pr-reviewer'), command)
        for command in ('cp "$TMPDIR/a.go" src/a.go', 'cp a "$TMPDIR/../x"', 'cp a "${TMPDIR}x"; cp b src/b',
                        'cp a "$TMPDIR/x" > src/log', 'cp a "$TMPDIRX/a"', 'export TMPDIR=$PWD; cp a "$TMPDIR/src/a.go"',
'cp -t src a "$TMPDIR/x"', 'cp --target-directory=src a "$TMPDIR/x"'):
            self.assertTrue(denied(command), command)
        # Real writes, and code a quote hides from this scan, stay refused.
        for command in ('echo x > "src/a.go" && ls', "echo x >'src/a.go' & wait", 'echo x > "src/a.go" 2>&1', 'echo deny > mode', 'echo deny >> "$TMPDIR/mode"', 'true; cp -R a b', 'cat a | tee b',
                        'rm -f src/a.go', '''sh -c 'echo x > src/a.go' ''', '''bash -lc "echo x > a"''',
                        '''echo "$(echo x > src/a.go)"''', 'echo "`echo x > a`"', '''eval 'echo x > a' ''',
                        'echo "$(date)" > out', '''echo "$(echo "a" > f)"''', '''echo 'a' > "$(pwd)/x"''',
                        '''js 'a=>a'; echo "$(date)" > out'''):
            self.assertTrue(denied(command), command)
            self.assertTrue(denied(command, 'shaper'), command)

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_policy_bootstrap_pins_one_postimage_and_one_base_push(self):
        self.git('branch', '-M', 'master')
        old = ('## Active assignments\n| thomas | omp | demo/model | high | |\n\n## Cross-vendor arm\n\n'
               '| ticket | no | yes |\n| spec | no | yes |\n| integration | no | yes |\n\n'
               '**Codex all `no`: prior decision.**\nClaude enabled.\n\n## Other\nKeep.\n')
        new = old.replace('no | yes', 'no | no').replace('**Codex all `no`: prior decision.**\nClaude enabled.',
                                                       '**Full OMP — owner decision.**\nKeep QA.')
        self.orch.write_text(old)
        path = '.agents/orchestrator.md'
        def fixture_commit(subject):
            self.git('add', path)
            self.git('-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                     '-c', 'commit.gpgsign=false', 'commit', '-qm', subject)
        fixture_commit('policy baseline')
        head = self.git('rev-parse', 'HEAD')
        self.git('update-ref', 'refs/remotes/origin/master', head)
        self.orch.write_text(new)
        def pin():
            return head + ':' + self.git('hash-object', '--no-filters', path)
        approved = pin()
        skill = PAYLOAD / '.agents/skills/astragentic-update-install/SKILL.md'
        cell = skill.read_text().split('## OMP Thomas: Full OMP policy', 1)[1].split('```js\n', 1)[1].split('```', 1)[0]
        script = '''
import {pathToFileURL} from 'node:url';
const ext = await import(pathToFileURL(process.argv[1]));
let call;
ext.default({on(name, fn) { if (name === 'tool_call') call = fn; }});
const ctx = {cwd:process.cwd(),agent:{kind:process.env.KIND}};
const results = [];
for (const event of JSON.parse(process.env.EVENTS)) results.push(Boolean((await call(event,ctx))?.block));
console.log(JSON.stringify(results));
'''
        def blocked(*commands, token=approved, kind='main', role='thomas', **extra):
            events = []
            for cmd in commands:
                if isinstance(cmd, dict):
                    events.append(cmd)
                elif cmd.startswith('{'):
                    events.append(dict(toolName='eval', input=dict(language='js', code=cmd)))
                else:
                    events.append(dict(toolName='bash', input=dict(command=cmd)))
            env = dict(self.env, ASTRA_FULL_OMP_POLICY=token, KIND=kind, EVENTS=json.dumps(events), **extra)
            env.pop('ASTRA_DISPATCH', None)
            return json.loads(subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                SCRIPT.with_name('hook-omp.mjs'), '--agent-name', role], env=env, cwd=self.base, text=True))
        push = 'git push origin master'
        checklist = dict(toolName='todo', input=dict(op='init', items=['Verify policy']))
        done = dict(toolName='todo', input=dict(op='done', task='Verify policy'))
        self.assertEqual(blocked(checklist, cell, done, dict(toolName='task', input={}),
                                 dict(toolName='write', input=dict(path=path, content=new))),
                         [False, False, False, True, True])
        self.assertEqual(blocked(checklist, kind='sub'), [True])
        self.assertEqual(blocked(checklist, role='builder'), [True])
        self.assertEqual(blocked(cell, 'git diff HEAD -- ' + path, 'git add ' + path, push,
                                 cell + ';await sh("true")'), [False, False, True, True, True])
        for opts in [dict(kind='sub'), dict(role='builder'), dict(token=''), dict(ASTRA_REX_WORKER='worker')]:
            self.assertEqual(blocked(cell, **opts), [True])
        self.orch.write_text(new.replace('Keep QA.', 'Drift.'))
        self.assertEqual(blocked(checklist, cell), [False, True])
        for changed in (new.replace('demo/model', 'other'), new.replace('omp |', 'claude |'),
                        new.replace('spec | no | no', 'spec | yes | no'), new.replace('Keep.', 'Change.'),
                        new.replace('Keep QA.', '| extra | no | no |')):
            self.orch.write_text(changed)
            self.assertEqual(blocked(cell, token=pin()), [True])
        self.orch.write_text(new)
        extra = self.base / 'other'
        extra.touch()
        self.assertEqual(blocked(cell), [True])
        extra.unlink()
        self.git('add', path)
        self.assertEqual(blocked(cell), [True])
        fixture_commit('chore(policy): use native OMP reviews')
        self.assertEqual(blocked(cell, push, push + ' --force', 'git push origin main'), [True, False, True, True])
        self.git('update-ref', 'refs/remotes/origin/master', 'HEAD')
        self.assertEqual(blocked(push), [True])

    def test_thomas_exec_scopes_omp_to_one_dispatcher_and_checkout(self):
        self.orch.write_text(self.orch.read_text() + '| thomas | omp | demo/model | low | |\n')
        exe = self.base.parent / 'omp'
        original = exe.read_text()
        exe.write_text('#!/bin/sh\nprintf %s "$ASTRA_OMP_YOLO_SCOPE"\n')
        def scope(*flags):
            return subprocess.check_output([sys.executable, SCRIPT.with_name('astra-launch.py'), 'thomas', *flags],
                                           cwd=self.base, env=self.env, text=True)
        marker = scope('--yolo')
        self.assertTrue(marker)
        self.env['ASTRA_OMP_YOLO_SCOPE'] = marker
        self.assertEqual(scope(), '')
        exe.write_text(original)
        for token, expected in [(marker, True), ('', False), (json.dumps(['other', str(self.base)]), False),
                                (json.dumps(['parent', str(self.ws)]), False)]:
            self.env['ASTRA_OMP_YOLO_SCOPE'] = token
            job = self.dispatch()
            self.work(ASTRA_OMP_YOLO_SCOPE=marker if not expected else '')
            argv = (self.base.parent / 'omp-argv').read_text().splitlines()
            self.assertIn('--trusted-extension', argv)
            self.assertEqual('--approval-mode' in argv, expected)
            if expected:
                self.assertEqual(argv[argv.index('--approval-mode')+1], 'yolo')
            self.assertEqual(self.cli('result', job['id'])['state'], 'answered')

    def test_isolation_and_final_brief(self):
        self.assertIn('expected qa:', self.dispatch(key='ticket:A-1', code=1))
        self.assertIn('linked worktree', self.cli('dispatch', 'qa', 'qa:A-1', '--workspace', self.base,
                                                  '--brief', self.brief, code=1))
        self.assertIn('UX:', self.dispatch('shaper', 'spec:A-1', code=1))
        self.git('-C', str(self.ws), 'switch', '-qc', 'worker')
        self.assertIn('detached', self.dispatch(code=1))
        self.assertIn('QA:', self.dispatch('builder', 'ticket:A-1', code=1))
        self.brief.write_text('QA: walk\nFLOW: astra-ui')
        overlay = self.base / '.astraler/project/overlays/dispatch-brief.md'
        overlay.parent.mkdir(parents=True)
        overlay.write_text('UX: n/a')
        self.assertIn('conflicts', self.dispatch('builder', 'ticket:A-1', code=1))

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_role_boundaries_in_linked_checkout(self):
        script = """
            import {pathToFileURL} from 'node:url';
            const ext = await import(pathToFileURL(process.argv[1]));
            let hook;
            ext.default({on: (name, fn) => { if (name === 'tool_call') hook = fn; }});
            const results = [];
            for (const [toolName,input] of JSON.parse(process.env.EVENTS)) {
                const result = await hook({toolName,input},{cwd:process.cwd(),agent:{kind:'main'}});
                results.push(result?.block ? result.reason : null);
            }
            console.log(JSON.stringify(results));
        """
        def check(role, allowed, denied, cwd=None, **env):
            events = [('bash', {'command': c}) if isinstance(c, str) else c for c in allowed + denied]
            out = subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                self.base / 'scripts/hook-omp.mjs', '--agent-name', role], cwd=cwd or self.ws, text=True,
                env=dict(self.env, EVENTS=json.dumps(events), TMPDIR=str(self.base.parent), **env))
            for event, reason, expect in zip(events, json.loads(out), [False]*len(allowed)+[True]*len(denied), strict=True):
                self.assertEqual(bool(reason), expect, (role, event, reason))
        commit = ('eval', {'language':'js', 'code':'await (await commit.draft()).commit("work")'})
        source = ('write', {'path':'src/a.ts'})
        doc = ('edit', {'input':'@@:open docs/spec.md\n@@:find\na\n@@:rep\nb'})
        report = ('write', {'path':str(self.base.parent / 'astraler-gates/result.md')})
        dispatch = 'python3 scripts/astra-rex.py dispatch qa qa:A'
        forbidden = [dispatch, 'git push origin main', 'git merge topic', 'git commit -m raw']
        check('qa', ['git status', report, 'git status >/dev/null'],
              forbidden + [source, doc, commit, 'git add x', 'git restore .', 'echo bad > src/a.ts'])
        check('pr-reviewer', ['gh pr review 1 --comment'], forbidden + [source, report, commit])
        check('ba', [('write', {'path':'~/.astraler/handoff/a.md'})], forbidden + [source, report, commit])
        check('shaper', [doc, commit], forbidden + [source, ('write', {'path':'docs/../a.ts'})])
        (self.ws / 'other.py').write_text('x')
        check('shaper', [], [commit])
        (self.ws / 'other.py').unlink()
        check('dev', [source], forbidden + [commit])
        self.git('-C', str(self.ws), 'switch', '-qc', 'dev/demo')
        check('dev', [commit], forbidden)
        check('shaper', [], [commit, doc])
        self.git('-C', str(self.ws), 'switch', '-qc', 'ops/demo')
        check('quick-builder', [commit, 'git push origin ops/demo'], forbidden + ['git push origin ops/demo:main'])
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A')
        check('builder', [source, commit, 'git push origin builder/A', 'git merge origin/main'],
              forbidden + ['git push origin HEAD:main', 'git push --force origin builder/A', 'gh pr merge 1'],
              ASTRA_REX_BRANCH='builder/A', ASTRA_REX_BASE='main')
        check('builder', [], [commit, 'git push origin builder/A'], ASTRA_REX_BRANCH='builder/B')
        check('quick-builder', [], [commit])
        check('thomas', [dispatch], [source, commit, 'git commit -m raw', 'gh pr merge 1',
              'git merge topic', 'git push --force origin main'], cwd=self.base)
        self.git('branch', '-M', 'main')
        check('quick-builder', [], ['git push origin main'], cwd=self.base, ASTRA_REX_BRANCH='ops/not-landed')
        check('quick-builder', ['git push origin main'], [], cwd=self.base, ASTRA_REX_BRANCH='ops/demo')
        evidence = self.base / '.scratch/qa/check.md'
        evidence.parent.mkdir(parents=True)
        evidence.write_text('evidence')
        check('thomas', [commit, 'git merge --ff-only origin/main'], [], cwd=self.base)

    def test_draft_and_spec_handbacks_preserve_review_identity(self):
        import runpy
        valid = runpy.run_path(str(SCRIPT))['valid_handback']
        old = self.git('rev-parse', 'HEAD')
        def row(role):
            return dict(role=role, branch='', base_head=old)
        self.git('-C', str(self.ws), '-c', 'user.name=t', '-c', 'user.email=t@t',
                 '-c', 'commit.gpgsign=false', 'commit', '--allow-empty', '-qm', 'spec')
        new = self.git('-C', str(self.ws), 'rev-parse', 'HEAD')
        self.assertTrue(valid(self.base, self.ws, row('shaper'), new))
        for role in ('qa', 'pr-reviewer', 'dev'):
            self.assertFalse(valid(self.base, self.ws, row(role), new))
        self.git('-C', str(self.ws), 'switch', '-qc', 'dev/demo')
        draft = row('dev')
        self.assertTrue(valid(self.base, self.ws, draft, new))
        self.git('-C', str(self.ws), 'switch', '-qc', 'dev/other')
        self.assertFalse(valid(self.base, self.ws, draft, new))

    def test_rex_rejects_resident_roles_and_wrong_lanes(self):
        for role in ('ba', 'thomas'):
            self.assertIn('invalid choice', self.dispatch(role, role + ':A', code=2))
        self.git('-C', str(self.ws), 'switch', '-qc', 'builder/A')
        self.assertIn('ops/', self.dispatch('quick-builder', 'quick-builder:A', code=1))
        self.assertIn('dev/', self.dispatch('dev', 'dev:A', code=1))

    def test_role_guard(self):
        for role, command in [('ba', 'rex run -- omp'), ('pr-reviewer', 'rex window new Worker'),
                              ('quick-builder', 'python3 scripts/astra-rex.py dispatch qa qa:A'),
                              ('dev', 'rex send -b other text'), ('thomas', 'rex block close parent')]:
            payload = {'tool_name': 'Bash', 'agent_type': role, 'tool_input': {'command': command}}
            raw = subprocess.check_output([sys.executable, PAYLOAD / 'scripts/hook-git-guard.py'],
                                          cwd=self.base, env=self.env, input=json.dumps(payload), text=True)
            self.assertEqual(json.loads(raw)['hookSpecificOutput']['permissionDecision'], 'deny', command)
