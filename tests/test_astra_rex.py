"""Real linked worktrees; substitute only the host and model CLIs."""
import json
import os
import pty
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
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
        for var in ('ASTRA_REX_WORKER', 'GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE'):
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

    def test_interactive_turns_are_delivered_before_exit(self):
        job = self.cli('dispatch', 'qa', 'qa:A-1', '--workspace', self.ws, '--brief', self.brief)
        exe = self.base.parent / 'omp'
        exe.write_text('''#!/usr/bin/env python3
import json, os, subprocess, sys
assert os.isatty(0) and os.isatty(1) and '--print' not in sys.argv
cmd = json.loads(os.environ['ASTRA_REX_EVENTS'])
for i in [1, 2]:
    subprocess.run([*cmd, 'start'], check=True)
    assert subprocess.run([*cmd, 'end'], input='{}', text=True, stderr=subprocess.DEVNULL,
                          env=dict(os.environ, REX_BLOCK='foreign')).returncode != 0
    subprocess.run([*cmd, 'end'], input=json.dumps({'stop':'stop', 'answer':str(i)}), text=True, check=True)
    assert os.read(0, 1) == b'x'
''')
        cmd = (self.base.parent / 'argv').read_text().splitlines()
        master, slave = pty.openpty()
        import tty
        tty.setraw(slave)
        self.addCleanup(os.close, master)
        self.addCleanup(os.close, slave)
        proc = subprocess.Popen(cmd, cwd=self.ws, env={**self.env, 'REX_BLOCK': 'child'}, stdin=slave, stdout=slave)
        try:
            for n in [1, 2]:
                row = self.cli('result', job['id'], '--wait', '5', '--after', str(n-1))
                self.assertEqual(row['state'], 'answered', row)
                self.assertTrue(row['open'])
                self.assertEqual((row['answer'], row['turn']), (str(n), n))
                self.assertIn('active dispatch', self.dispatch(code=1))
                self.assertNotIn('answer', self.cli('result', job['id'], '--after', str(n)))
                self.assertIn('collected turn', self.cli('close', job['id'], '--turn', str(n-1), code=1))
                os.write(master, b'x')
            self.assertEqual(proc.wait(timeout=5), 0)
            self.assertFalse(self.cli('result', job['id'])['open'])
        finally:
            if proc.poll() is None:
                proc.terminate()
                proc.wait(timeout=5)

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

    def test_role_guard(self):
        for role, command in [('ba', 'rex run -- omp'), ('pr-reviewer', 'rex window new Worker'),
                              ('quick-builder', 'python3 scripts/astra-rex.py dispatch qa qa:A'),
                              ('dev', 'rex send -b other text'), ('thomas', 'rex block close parent')]:
            payload = {'tool_name': 'Bash', 'agent_type': role, 'tool_input': {'command': command}}
            raw = subprocess.check_output([sys.executable, PAYLOAD / 'scripts/hook-git-guard.py'],
                                          cwd=self.base, env=self.env, input=json.dumps(payload), text=True)
            self.assertEqual(json.loads(raw)['hookSpecificOutput']['permissionDecision'], 'deny', command)
