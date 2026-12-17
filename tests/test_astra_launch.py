import hashlib
import json
import os
from pathlib import Path
import runpy
import shlex
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'harness' / 'scripts' / 'astra-launch.py'
SCAFFOLD_ORCH = ROOT / 'harness' / '.agents' / 'orchestrator.md'

MIXED_ORCHESTRATOR = """# Orchestrator

## Workspace identity

| Field | Value |
|---|---|
| workspace-label | `demo-proj` |
| builder-target | `4` |

## Active assignments

| Role | Runtime | Model | Effort | Advisor |
|---|---|---|---|---|
| thomas | claude | claude-opus-5 | medium | fable |
| ba | agy | gemini-3.1-pro | medium | |
| shaper | claude | claude-opus-5 | high | fable |
| builder | codex | gpt-5.4 | high | opus |
| builder-quick | agy | gemini-3.1-flash | low | opus |
| qa | agy | gemini-3.1-pro | low | |
| pr-reviewer | codex | gpt-5.4 | medium | |
| dev | claude | claude-sonnet-5 | medium | |

## Junior

| Role | Runtime | Model | Effort |
|---|---|---|---|
| builder | none | | |
| dev | grok | grok-4.7 | high |

## Cross-vendor arm

| Scope | Codex | Claude lens |
|---|---|---|
| ticket | no | yes |
"""


class AstraLaunchTests(unittest.TestCase):
    def run_cli(self, *args, env=None):
        return subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            text=True,
            capture_output=True,
            env=env,
        )

    def write_orchestrator(self, tmpdir: str, content: str) -> Path:
        orch = Path(tmpdir) / '.agents' / 'orchestrator.md'
        orch.parent.mkdir(parents=True, exist_ok=True)
        orch.write_text(content, encoding='utf-8')
        return orch

    def test_script_is_executable(self):
        self.assertTrue(SCRIPT.is_file())
        self.assertTrue(os.access(SCRIPT, os.X_OK))

    def test_scaffold_orchestrator_has_advisor_header_and_all_roles(self):
        text = SCAFFOLD_ORCH.read_text(encoding='utf-8')
        self.assertIn('| Role | Runtime | Model | Effort | Advisor |', text)
        for role in (
            'thomas',
            'ba',
            'shaper',
            'builder',
            'builder-quick',
            'quick-builder',
            'pr-reviewer',
            'qa',
            'dev',
        ):
            with self.subTest(role=role):
                res = self.run_cli(
                    role,
                    '--project',
                    str(ROOT / 'harness'),
                    '--dry-run',
                )
                self.assertEqual(res.returncode, 0, res.stderr)
                data = json.loads(res.stdout)
                self.assertEqual(data['role'], role)
                self.assertEqual(data['runtime'], 'claude')
                self.assertEqual(data['argv'][0], 'claude')

    def test_parses_only_active_assignments_and_ignores_junior_builder_collision(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)
            res = self.run_cli('builder', '--project', tmp, '--dry-run')
            self.assertEqual(res.returncode, 0, res.stderr)
            data = json.loads(res.stdout)
            self.assertEqual(data['runtime'], 'codex')
            self.assertEqual(data['model'], 'gpt-5.4')
            self.assertEqual(data['effort'], 'high')
            # dev row in ## Junior (grok) must also be ignored
            dev_res = self.run_cli('dev', '--project', tmp, '--dry-run')
            self.assertEqual(dev_res.returncode, 0, dev_res.stderr)
            dev_data = json.loads(dev_res.stdout)
            self.assertEqual(dev_data['runtime'], 'claude')
            self.assertEqual(dev_data['model'], 'claude-sonnet-5')

    def test_claude_argv_with_advisor_effort_and_optional_yolo(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)
            res = self.run_cli('thomas', '--project', tmp, '--dry-run')
            self.assertEqual(res.returncode, 0, res.stderr)
            data = json.loads(res.stdout)
            self.assertEqual(
                data['argv'],
                [
                    'claude',
                    '--agent',
                    'thomas',
                    '--model',
                    'claude-opus-5',
                    '--effort',
                    'medium',
                    '--advisor',
                    'fable',
                ],
            )
            self.assertFalse(data['readonly'])
            self.assertNotIn('--dangerously-skip-permissions', data['argv'])

            # Explicit --yolo adds --dangerously-skip-permissions + --allowedTools Grep,Glob
            yolo_res = self.run_cli('thomas', '--project', tmp, '--yolo', '--dry-run')
            self.assertEqual(yolo_res.returncode, 0, yolo_res.stderr)
            yolo_data = json.loads(yolo_res.stdout)
            self.assertEqual(
                yolo_data['argv'][-3:],
                ['--dangerously-skip-permissions', '--allowedTools', 'Grep,Glob'],
            )

            # Claude pr-reviewer gets --disallowedTools Edit,Write,NotebookEdit; ba does not
            rev_res = self.run_cli(
                'pr-reviewer',
                '--project',
                str(ROOT / 'harness'),
                '--dry-run',
            )
            self.assertEqual(rev_res.returncode, 0, rev_res.stderr)
            rev_data = json.loads(rev_res.stdout)
            self.assertIn('--disallowedTools', rev_data['argv'])
            idx = rev_data['argv'].index('--disallowedTools')
            self.assertEqual(rev_data['argv'][idx + 1], 'Edit,Write,NotebookEdit')

            ba_res = self.run_cli('ba', '--project', str(ROOT / 'harness'), '--dry-run')
            self.assertEqual(ba_res.returncode, 0, ba_res.stderr)
            ba_data = json.loads(ba_res.stdout)
            self.assertNotIn('--disallowedTools', ba_data['argv'])

            # Blank advisor omits --advisor
            dev_res = self.run_cli('dev', '--project', tmp, '--dry-run')
            dev_data = json.loads(dev_res.stdout)
            self.assertNotIn('--advisor', dev_data['argv'])

    def test_agy_worktree_of_trusted_repo_gets_session_trust(self):
        # Agy asks trust per exact path; a worktree of a trusted main checkout gets it for the
        # session via --settings (never saved). An untrusted repo's worktree gets nothing (9.0.9)
        table = ('## Active assignments\n\n| Role | Runtime | Model | Effort | Advisor |\n|---|---|---|---|---|\n'
                 '| builder | agy | gemini-4-neon-high | medium | |\n')
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, table)
            subprocess.run(['git', 'init', '-q', tmp], check=True)
            subprocess.run(['git', '-C', tmp, '-c', 'user.name=t', '-c', 'user.email=t@t', 'commit', '-q', '--allow-empty', '-m', 'i'], check=True)
            wt = os.path.join(tmp, 'wt')
            subprocess.run(['git', '-C', tmp, 'worktree', 'add', '-q', '--detach', wt], check=True)
            settings = os.path.join(tmp, 'agy-settings.json')
            env = dict(os.environ, ASTRA_AGY_SETTINGS=settings)
            def argv(trusted):
                with open(settings, 'w') as fh:
                    json.dump({'trustedWorkspaces': trusted}, fh)
                r = subprocess.run([sys.executable, str(SCRIPT), 'builder', '--project', tmp, '--workspace', wt, '--dry-run'],
                                   capture_output=True, text=True, env=env)
                self.assertEqual(r.returncode, 0, r.stderr)
                return json.loads(r.stdout)['argv']
            got = argv([os.path.realpath(tmp)])
            self.assertEqual(got[-2], '--settings')
            with open(got[-1]) as fh:
                self.assertEqual(json.load(fh), {'trustedWorkspaces': [os.path.realpath(wt)]})
            self.assertNotIn('--settings', argv(['/somewhere/else']))
            st = subprocess.run(['git', '-C', tmp, 'status', '--porcelain', '--untracked-files=all'], capture_output=True, text=True).stdout
            self.assertNotIn('trust', st)

    def test_agy_model_that_fixes_effort_gets_no_effort_flag(self):
        # Agy 1.5.28 refuses --effort beside an orchestrator id or an effort-suffixed id, and a pane
        # starts another model instead (nizzy 2026-12-10)
        table = (
            '## Active assignments\n\n| Role | Runtime | Model | Effort | Advisor |\n|---|---|---|---|---|\n'
            '| thomas | agy | gemini-pro-orchestrator | medium | |\n'
            '| builder | agy | gemini-4-neon-high | medium | |\n'
            '| qa | agy | gemini-3.1-pro | low | |\n'
        )
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, table)
            argv = {r: json.loads(self.run_cli(r, '--project', tmp, '--dry-run').stdout)['argv'] for r in ('thomas', 'builder', 'qa')}
            self.assertEqual(argv['thomas'], ['agy', '--agent', 'thomas', '--model', 'gemini-pro-orchestrator'])
            self.assertEqual(argv['builder'], ['agy', '--agent', 'builder', '--model', 'gemini-4-neon-high'])
            self.assertEqual(argv['qa'], ['agy', '--agent', 'qa', '--model', 'gemini-3.1-pro', '--effort', 'low'])

    def test_agy_argv_write_readonly_yolo_and_ignores_advisor(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)

            # Write role without yolo
            qa_res = self.run_cli('qa', '--project', tmp, '--dry-run')
            self.assertEqual(qa_res.returncode, 0, qa_res.stderr)
            qa_data = json.loads(qa_res.stdout)
            self.assertEqual(
                qa_data['argv'],
                ['agy', '--agent', 'qa', '--model', 'gemini-3.1-pro', '--effort', 'low'],
            )
            self.assertFalse(qa_data['readonly'])

            # Write role with --yolo
            qa_yolo = json.loads(
                self.run_cli('qa', '--project', tmp, '--yolo', '--dry-run').stdout
            )
            self.assertEqual(
                qa_yolo['argv'],
                [
                    'agy',
                    '--agent',
                    'qa',
                    '--model',
                    'gemini-3.1-pro',
                    '--effort',
                    'low',
                    '--dangerously-skip-permissions',
                ],
            )

            # Readonly role (ba) gets --mode plan --sandbox without --yolo; with it, the bypass (9.0.7:
            # a read-only Codex PR Reviewer sat on a git fetch prompt for the owner, nizzy 2026-12-10)
            ba_yolo = json.loads(self.run_cli('ba', '--project', tmp, '--yolo', '--dry-run').stdout)
            self.assertEqual(ba_yolo['argv'][-1], '--dangerously-skip-permissions')
            self.assertNotIn('plan', ba_yolo['argv'])
            ba_res = self.run_cli('ba', '--project', tmp, '--dry-run')
            self.assertEqual(ba_res.returncode, 0, ba_res.stderr)
            ba_data = json.loads(ba_res.stdout)
            self.assertTrue(ba_data['readonly'])
            self.assertEqual(
                ba_data['argv'],
                [
                    'agy',
                    '--agent',
                    'ba',
                    '--model',
                    'gemini-3.1-pro',
                    '--effort',
                    'medium',
                    '--mode',
                    'plan',
                    '--sandbox',
                ],
            )
            self.assertNotIn('--dangerously-skip-permissions', ba_data['argv'])  # without --yolo

            # Advisor on non-Claude agy row (builder-quick has `opus`) is ignored
            bq_data = json.loads(
                self.run_cli('builder-quick', '--project', tmp, '--dry-run').stdout
            )
            self.assertNotIn('--advisor', bq_data['argv'])
            self.assertIsNone(bq_data['advisor'])

    def test_codex_argv_builder_readonly_yolo_and_bootstrap(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)

            # Builder on codex without --yolo
            res = self.run_cli('builder', '--project', tmp, '--dry-run')
            self.assertEqual(res.returncode, 0, res.stderr)
            data = json.loads(res.stdout)
            argv = data['argv']
            self.assertEqual(
                argv[:-1],
                ['codex', '-m', 'gpt-5.4', '-c', 'model_reasoning_effort=high'],
            )
            self.assertIn('.agents/roles/builder.md', argv[-1])
            self.assertIn('.agents/roles/builder-codex.md', argv[-1])
            self.assertNotIn('builder-claude', argv[-1])
            self.assertNotIn('--advisor', argv)
            self.assertNotIn('--dangerously-bypass-approvals-and-sandbox', argv)

            # Builder on codex with explicit --yolo
            yolo_data = json.loads(
                self.run_cli('builder', '--project', tmp, '--yolo', '--dry-run').stdout
            )
            self.assertEqual(
                yolo_data['argv'][:-1],
                [
                    'codex',
                    '-m',
                    'gpt-5.4',
                    '-c',
                    'model_reasoning_effort=high',
                    '--dangerously-bypass-approvals-and-sandbox',
                ],
            )

            # Readonly pr-reviewer on codex: -s read-only without --yolo, the bypass with it (9.0.7)
            pr_yolo = json.loads(self.run_cli('pr-reviewer', '--project', tmp, '--yolo', '--dry-run').stdout)
            self.assertIn('--dangerously-bypass-approvals-and-sandbox', pr_yolo['argv'])
            self.assertNotIn('read-only', pr_yolo['argv'])
            pr_res = self.run_cli('pr-reviewer', '--project', tmp, '--dry-run')
            self.assertEqual(pr_res.returncode, 0, pr_res.stderr)
            pr_data = json.loads(pr_res.stdout)
            self.assertTrue(pr_data['readonly'])
            self.assertEqual(
                pr_data['argv'][:-1],
                ['codex', '-m', 'gpt-5.4', '-c', 'model_reasoning_effort=medium', '-s', 'read-only'],
            )
            self.assertIn('.agents/roles/pr-reviewer.md', pr_data['argv'][-1])
            self.assertNotIn('builder-codex.md', pr_data['argv'][-1])
            self.assertNotIn('--dangerously-bypass-approvals-and-sandbox', pr_data['argv'])

    def test_omp_roles_use_base_contract_and_separate_quick_tickets(self):
        launch = runpy.run_path(str(SCRIPT))['build_launch_plan']
        roles = ('thomas', 'ba', 'shaper', 'builder', 'builder-quick', 'qa', 'pr-reviewer', 'dev')
        with tempfile.TemporaryDirectory(prefix="owner's base ") as tmp:
            base = Path(tmp).resolve()
            worker = base / 'worker'
            worker.mkdir()
            self.write_orchestrator(tmp, '## Active assignments\n' + ''.join(
                f'| {role} | omp | vendor/{role} | high | opus |\n' for role in roles
            ) + '\n## Cross-vendor arm\n| ticket | no | no |\n')
            contracts = base / '.agents/roles'
            contracts.symlink_to(SCAFFOLD_ORCH.parent / 'roles', target_is_directory=True)
            overlays = base / '.astraler/project/overlays'
            overlays.mkdir(parents=True)
            (overlays / 'builder.md').write_text('Only run the ticket’s tests.')
            (overlays.parent / 'review-gate').write_text('pr\n')
            for role in (*roles, 'quick-builder'):
                with self.subTest(role=role):
                    plan = launch(role, project=base, workspace=worker,
                                  dispatch='ticket:ABC-1' if role.startswith('builder') else None)
                    argv = plan['argv']
                    agent = 'builder' if role == 'builder-quick' else role
                    row = 'builder-quick' if role == 'quick-builder' else role
                    self.assertEqual(argv[0], 'omp')
                    self.assertEqual(argv[argv.index('--agent-name') + 1], agent)
                    self.assertEqual(argv[argv.index('--model') + 1], f'vendor/{row}')
                    self.assertEqual(argv[argv.index('--thinking') + 1], 'high')
                    self.assertTrue({'--advisor', '--auto-approve', '--yolo', '--approval-mode'}.isdisjoint(argv))
                    self.assertEqual(shlex.split(plan['host_args']['command']), argv)
                    prompt = argv[argv.index('--append-system-prompt') + 1]
                    self.assertIn((contracts / f'{agent}.md').read_text().strip(), prompt)
                    self.assertEqual(shlex.quote(str(base / 'scripts/astra-rex.py')) in prompt, agent == 'thomas')
                    self.assertEqual('Only run the ticket’s tests.' in prompt, agent == 'builder')
                    if agent == 'builder':
                        self.assertIn('REVIEW: pr —', prompt)
                        self.assertIn('ARM: off —', prompt)
                        self.assertEqual('KIND: quick —' in prompt, role == 'builder-quick')
                    if role == 'quick-builder':
                        self.assertNotIn('builder-omp.md', prompt)
                    if agent == 'shaper':
                        self.assertIn((contracts / 'shaper-omp.md').read_text().strip(), prompt)
            quick = launch('builder', project=base, kind='quick')
            self.assertIn('KIND: quick —', quick['argv'][quick['argv'].index('--append-system-prompt') + 1])

    def test_omp_yolo_preserves_role_guard_and_does_not_change_default(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, '## Active assignments\n| thomas | omp | vendor/model | high | |\n')
            shutil.copytree(ROOT / 'harness/.agents/roles', Path(tmp) / '.agents/roles')
            def argv(*flags):
                result = self.run_cli('thomas', '--project', tmp, '--dry-run', *flags)
                self.assertEqual(result.returncode, 0, result.stderr)
                return json.loads(result.stdout)['argv']
            opted = argv('--yolo')
            i = opted.index('--approval-mode')
            self.assertEqual(opted[i:i+2], ['--approval-mode', 'yolo'])
            self.assertIn('--trusted-extension', opted)
            self.assertEqual(opted[:i] + opted[i+2:], argv())

    def test_omp_refuses_invalid_thinking_and_missing_role(self):
        with tempfile.TemporaryDirectory() as tmp:
            for model, effort, args, error in [
                ('--auto-approve', 'high', [], 'Invalid or unset model'),
                ('vendor/model', 'ultra', [], 'Invalid effort'),
                ('vendor/model', 'off', [], 'qa.md'),
            ]:
                with self.subTest(error=error):
                    self.write_orchestrator(tmp, f'## Active assignments\n| qa | omp | {model} | {effort} | |\n')
                    result = self.run_cli('qa', '--project', tmp, '--argv-only', *args)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(error, result.stderr)
                    self.assertEqual(result.stdout, '')

    @unittest.skipUnless(shutil.which('node'), 'Node required to exercise OMP extension callbacks')
    def test_omp_tool_call_enforces_launch_role_in_subagents_and_guard_failures_block(self):
        # Feed the native tool_call boundary; the extension delegates to the real Python guard.
        events = '''
            import assert from 'node:assert/strict';
            import {EventEmitter} from 'node:events';
            import {pathToFileURL} from 'node:url';
            const ext = await import(pathToFileURL(process.argv[process.argv.indexOf('--trusted-extension') + 1]));
            const pi = new EventEmitter();
            ext.default(pi);
            const [check] = pi.listeners('tool_call');
            const ctx = {cwd: process.cwd(), agent: {kind: 'sub', name: 'explore'}};
            const results = [];
            for (const [toolName, input] of JSON.parse(process.env.CALLS)) {
                results.push(await check({toolName, input}, ctx));
            }
            await assert.rejects(check({toolName: 'bash', input: {command: 'git status'}},
                                       {cwd: process.cwd() + '/missing-worktree'}));
            console.log(JSON.stringify(results));
        '''
        with tempfile.TemporaryDirectory() as tmp:
            orch = self.write_orchestrator(tmp, '## Active assignments\n| pr-reviewer | omp | vendor/model | | |\n')
            result = self.run_cli('pr-reviewer', '--project', str(ROOT / 'harness'),
                                  '--orchestrator', str(orch), '--dry-run')
            self.assertEqual(result.returncode, 0, result.stderr)
            argv = json.loads(result.stdout)['argv']
            calls = [('bash', {'command': cmd}) for cmd in ('git status', 'git add -A', 'git commit -m bad')]
            calls.extend([('write', {'path': 'source.ts'}), ('edit', {}), ('eval', {'code': 'sh("git add -A")'})])
            env = dict(os.environ, CALLS=json.dumps(calls), HARNESS_HOOK_LOG=str(Path(tmp) / 'guard.log'))
            proc = subprocess.run(['node', '--input-type=module', '-e', events, '--', *argv, '--no-session',
                                   '--print', '@brief.md'], cwd=tmp, text=True, capture_output=True, env=env)
            self.assertEqual(proc.returncode, 0, proc.stderr)
            decisions = json.loads(proc.stdout)
            self.assertIsNone(decisions[0])
            for refusal in decisions[1:]:
                self.assertTrue(refusal['block'])
            self.assertIn('git add', decisions[1]['reason'])
            self.assertIn('pr-reviewer', decisions[2]['reason'])

    def run_omp_board(self, scenario):
        callbacks = r'''
            import assert from 'node:assert/strict';
            import {EventEmitter} from 'node:events';
            import {existsSync, readFileSync, writeFileSync} from 'node:fs';
            import {pathToFileURL} from 'node:url';
            const {default: install} = await import(pathToFileURL(process.argv[1]));
            const calls = () => existsSync('calls') ? readFileSync('calls', 'utf8').trim().split('\n') : [];
            function session(role = 'thomas', overrides = {}) {
                process.argv[process.argv.indexOf('--agent-name') + 1] = role;
                const pi = new EventEmitter(), commands = new Map(), notices = [];
                const inbox = [];
                pi.sendMessage = (msg, opts) => inbox.push({msg,opts});
                pi.registerCommand = (name, spec) => commands.set(name, spec);
                let widget = '', status = '', wake;
                const ctx = {
                    cwd: process.cwd(), hasUI: true, mode: 'tui', agent: {kind:'main', name:role},
                    isIdle: () => true, hasPendingMessages: () => false,
                    sessionManager: {getSessionId: () => 'session-1'},
                    ui: {
                        setWidget(_, lines) { widget = (lines ?? []).join('\n'); wake?.(); },
                        setStatus(_, text) { status = text ?? ''; },
                        notify(text) { notices.push(text); },
                        getEditorText: () => '',
                    }, ...overrides,
                };
                install(pi);
                const emit = async (name, event = {}) => {
                    for (const fn of pi.listeners(name)) await fn({type:name, ...event}, ctx);
                };
                const run = (args = '', context = ctx) => commands.get('astra').handler(args, context);
                async function render(args, expected) {
                    const updated = new Promise(resolve => {
                        wake = () => { if (expected.test(widget)) resolve(); };
                    });
                    const timer = setTimeout(() => assert.fail(`Expected ${expected}; saw ${widget}`), 4000);
                    await run(args);
                    await updated;
                    clearTimeout(timer);
                    wake = undefined;
                }
                return {commands, notices, inbox, ctx, emit, run, render, guard: pi.listeners('tool_call')[0],
                        widget: () => widget, status: () => status};
            }
            const row = {id:'ab1234567890', key:'DEMO-17', role:'builder', kind:'full', host:'rex',
                         runtime:'omp', model:'vendor/model', effort:'high', turn:1, state:'answered',
                         open:true, head:null, epoch:1, answer:'PRIVATE-ANSWER'};
            function snapshot(...rows) {
                writeFileSync('data', JSON.stringify({observedAt:Date.now()/1000, rows, truncated:false}));
            }
        '''
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            scripts = root / 'trusted scripts'
            scripts.mkdir()
            extension = shutil.copy(SCRIPT.with_name('hook-omp.mjs'), scripts)
            (scripts / 'astra-rex.py').write_text('''
from pathlib import Path
import sys
with Path('calls').open('a') as log:
    print(' '.join(sys.argv[1:]), file=log)
assert sys.flags.isolated and Path(sys.argv[0]).is_absolute() and sys.argv[1:] == ['snapshot']
print(Path('data').read_text())
''')
            proc = subprocess.run(['node', '--input-type=module', '-e', callbacks + scenario, '--',
                                   extension, '--agent-name', 'thomas'], cwd=root, capture_output=True,
                                  text=True, timeout=20, env=dict(PATH=os.environ['PATH'], HOME=tmp, REX_BLOCK='parent'))
            self.assertEqual(proc.returncode, 0, proc.stderr)

    @unittest.skipUnless(shutil.which('node'), 'Node required to exercise OMP extension callbacks')
    def test_omp_board_restricted_sessions_cannot_read_dispatcher_snapshot(self):
        self.run_omp_board(r'''
            snapshot(row);
            for (const [role, context, env] of [
                ['thomas', {}, {ASTRA_FULL_OMP_POLICY:'pinned'}],
                ['builder', {}, {ASTRA_REX_WORKER:'child', ASTRA_DISPATCH:'ticket'}],
                ['thomas', {}, {ASTRA_REX_WORKER:'child'}],
                ['thomas', {}, {ASTRA_DISPATCH:'ticket'}],
                ['thomas', {}, {ORCA_PANE_KEY:'ambiguous'}],
                ['thomas', {}, {REX_BLOCK:''}],
                ['thomas', {agent:{kind:'sub', name:'thomas'}}, {}],
                ['thomas', {hasUI:false, mode:'print', ui:undefined}, {}],
            ]) {
                Object.assign(process.env, env);
                const s = session(role, context);
                await s.emit('session_start');
                assert.equal(s.commands.has('astra'), false, JSON.stringify([role, context, env]));
                if (env.ASTRA_FULL_OMP_POLICY) {
                    const result = await s.guard({toolName:'bash', input:{command:'python3 astra-rex.py snapshot'}}, s.ctx);
                    assert.equal(result.block, true);
                }
                await s.emit('session_shutdown');
                for (const key of Object.keys(env)) delete process.env[key];
                process.env.REX_BLOCK = 'parent';
            }
            assert.deepEqual(calls(), []);
        ''')

    @unittest.skipUnless(shutil.which('node'), 'Node required to exercise OMP extension callbacks')
    def test_omp_board_silent_baseline_reply_identity_stale_and_hide(self):
        self.run_omp_board(r'''
            const s = session();
            await s.emit('session_start');
            snapshot(row);
            await s.render('', /DEMO-17/);
            assert.deepEqual(s.notices, []);
            assert.doesNotMatch(s.widget(), /PRIVATE-ANSWER/);
            snapshot({...row, state:'asking', turn:2});
            await s.render('refresh', /asking/i);
            const next = {...row, turn:2};
            snapshot(next);
            await s.render('refresh', /reply|answered/i);
            assert.equal(s.notices.length, 2);
            assert.match(s.notices[0], /asking/);
            assert.match(s.notices[1], /Reply received/);
            snapshot(next, {...row, id:'cd1234567890', key:'DEMO-28', state:'running'});
            await s.render('refresh', /DEMO-28/);
            assert.equal(s.notices.length, 2);
            writeFileSync('data', 'PRIVATE-ERROR');
            await s.render('refresh', /stale/i);
            assert.doesNotMatch(s.widget() + s.status() + s.notices.join(''), /PRIVATE-/);
            assert.equal(s.notices.length, 2);
            await s.run();
            assert.equal(s.widget(), '');
            snapshot({...row, turn:3});
            await s.emit('session_shutdown');
            assert.equal(s.widget(), '');
            assert.equal(s.status(), '');
            assert.deepEqual(calls(), Array(5).fill('snapshot'));
            assert.equal(s.notices.length, 2);
        ''')

    @unittest.skipUnless(shutil.which('node'), 'Node required to exercise OMP extension callbacks')
    def test_omp_inbox_recovery_focus_filter_and_idle_wake(self):
        self.run_omp_board(r'''
            const s = session();
            const other = {...row, id:'bb1234', key:'qa:DEMO-18', state:'running'};
            const builder = {...row, workflow:{build:'answered', review:'missing',qa:'pending',next:'dispatch review'}};
            snapshot(builder, other);
            await s.emit('session_start');
            await s.render('inspect DEMO-17', /dispatch review/);
            assert.doesNotMatch(s.widget(), /DEMO-18/);
            assert.equal(s.inbox.length, 0);
            snapshot(builder, {...other, state:'blocked'});
            await s.render('refresh', /dispatch review/);
            assert.equal(s.inbox.length, 1);
            assert.equal(s.inbox[0].opts.triggerTurn, false);
            assert.equal(s.inbox[0].msg.attribution, 'agent');
            assert.match(s.inbox[0].msg.content, /DEMO-18/);
            assert.doesNotMatch(s.inbox[0].msg.content, /PRIVATE/);
            await s.render('attention', /blocked/);
            await s.run('wake on');
            await s.render('refresh', /wake on/);
            snapshot({...other,state:'asking',turn:2,epoch:1});
            await s.render('refresh', /asking/);
            assert.equal(s.inbox.length, 1);
            s.ctx.ui.getEditorText = () => 'owner draft';
            snapshot({...other,state:'answered',turn:2});
            await s.render('refresh', /answered/);
            assert.equal(s.inbox.length, 1);
            s.ctx.ui.getEditorText = () => '';
            s.ctx.isIdle = () => false;
            await s.render('refresh', /answered/);
            assert.equal(s.inbox.length, 1);
            s.ctx.isIdle = () => true;
            await s.render('refresh', /answered/);
            assert.equal(s.inbox.length, 2);
            assert.equal(s.inbox[1].opts.triggerTurn, true);
            await s.emit('session_switch');
            await s.render('', /wake off/);
            assert.equal(s.inbox.length, 2);
            await s.emit('session_shutdown');
        ''')

    @unittest.skipUnless(shutil.which('node'), 'Node required to exercise OMP extension callbacks')
    def test_omp_board_rechecks_dispatcher_and_focus_on_refresh(self):
        self.run_omp_board(r'''
            snapshot(row);
            for (const change of [
                s => { process.env.REX_BLOCK = 'foreign'; },
                s => { process.env.ASTRA_FULL_OMP_POLICY = 'pinned'; },
                s => { s.ctx.sessionManager.getSessionId = () => 'replacement'; },
                s => s.emit('agent_view_changed', {agentId:'child'}),
            ]) {
                const s = session();
                await s.emit('session_start');
                await s.render('', /DEMO-17/);
                const before = calls();
                await change(s);
                await s.run('refresh');
                assert.equal(s.widget(), '');
                await s.emit('session_shutdown');
                assert.deepEqual(calls(), before);
                process.env.REX_BLOCK = 'parent';
                delete process.env.ASTRA_FULL_OMP_POLICY;
            }
        ''')

    @unittest.skipUnless(shutil.which('node'), 'Node required to exercise OMP extension callbacks')
    def test_omp_selective_commit_only_accepts_literal_arguments_for_builder(self):
        script = '''
            import {pathToFileURL} from 'node:url';
            const ext = await import(pathToFileURL(process.argv[1]));
            let hook;
            ext.default({on: (name, fn) => { if (name === 'tool_call') hook = fn; }});
            const results = [];
            for (const [kind, language, code] of JSON.parse(process.env.CELLS)) {
                const result = await hook({toolName:'eval', input:{language,code}}, {cwd:process.cwd(),agent:{kind}});
                results.push(Boolean(result?.block));
            }
            console.log(JSON.stringify(results));
        '''
        valid = 'await (await commit.draft()).commit("fix","Pass: ok")'
        preview = 'await (await commit.draft()).diff()'
        cells = [('main', 'js', valid), ('main', 'js', preview), ('sub', 'js', preview),
                 ('main', 'py', preview), ('main', 'js', preview + ';await sh("id")'),
                 ('sub', 'js', valid), ('main', 'py', valid)]
        cells += [('main', 'js', code) for code in (
            valid + ';await sh("git add -A")', valid.replace('"fix"', '`x${sh("id")}`'),
            valid.replace('"fix"', 'await sh("id")'), valid.replace('draft()', 'draft({repo:".."})'),
            valid.replace('"Pass: ok"', '{no_verify:true}'), valid[:-1] + ',true)',
        )]
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(['git', 'init', '-q', '-b', 'main'], cwd=tmp, check=True)
            subprocess.run(['git', '-c', 'user.name=test', '-c', 'user.email=t@example.invalid',
                            '-c', 'commit.gpgsign=false', 'commit', '--allow-empty', '-qm', 'base'], cwd=tmp, check=True)
            worker = Path(tmp) / 'worker'
            subprocess.run(['git', 'worktree', 'add', '-q', '-b', 'builder/A', worker], cwd=tmp, check=True)
            for role in ('builder', 'qa', 'pr-reviewer', 'ba', 'thomas'):
                out = subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                    SCRIPT.with_name('hook-omp.mjs'), '--agent-name', role], cwd=worker, text=True,
                    env=dict(os.environ, CELLS=json.dumps(cells), HARNESS_HOOK_LOG=str(Path(tmp)/'log')))
                self.assertEqual(json.loads(out), [role != 'builder'] * 2 + [True] * (len(cells)-2))

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_shaper_adoption_requires_exact_linked_drafts(self):
        script = '''
            import {pathToFileURL} from 'node:url';
            const ext = await import(pathToFileURL(process.argv[1]));
            let hook;
            ext.default({on(name, fn) { if (name === 'tool_call') hook = fn; }});
            const input = {language:process.env.LANGUAGE, code:process.env.CELL};
            const result = await hook({toolName:'eval',input},
                {cwd:process.cwd(),agent:{kind:process.env.KIND}});
            console.log(Boolean(result?.block));
        '''
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            worker = root / 'spec'
            env = {k:v for k,v in os.environ.items() if not k.startswith(('ASTRA_', 'GIT_'))}
            env.update(ASTRA_REX_WORKER='worker', ASTRA_DISPATCH='spec:A', ASTRA_REX_BRANCH='spec/A',
                       ASTRA_REX_BASE='main', HARNESS_HOOK_LOG=os.devnull, LANGUAGE='js', KIND='main')
            def git(*args, cwd=root):
                return subprocess.check_output(['git', *args], cwd=cwd, env=env, text=True).strip()
            git('init', '-q', '-b', 'main')
            paths = ['docs/prd.md', 'docs/services/design.md']
            (root / 'docs').mkdir()
            (root / paths[0]).write_text('base\n')
            git('add', 'docs')
            git('-c', 'user.name=test', '-c', 'user.email=t@example.invalid',
                '-c', 'commit.gpgsign=false', 'commit', '-qm', 'base')
            git('worktree', 'add', '-q', '-b', 'spec/A', worker)
            head = git('rev-parse', 'HEAD')
            first, second = [worker / p for p in paths]
            first.write_text('edited\n')
            second.parent.mkdir()
            second.write_text('new\n')
            def cell(names=paths):
                pins = [[p, hashlib.sha256((worker / p).read_bytes()).hexdigest()] for p in names]
                return '''{
const d = await commit.draft();
const head = "HEAD";
const drafts = PINS;
await d.only(...drafts.map(([path]) => path));
for (const [path] of drafts) await d.take(path,{grep:"^"});
await d.commit("docs: adopt reviewed Shaper drafts");
}'''.replace('HEAD', head).replace('PINS', json.dumps(pins, separators=(',', ':')))
            approved = cell()
            def blocked(code=approved, role='shaper', cwd=worker, **extra):
                result = subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                    SCRIPT.with_name('hook-omp.mjs'), '--agent-name', role], cwd=cwd,
                    env=dict(env, CELL=code, **extra), text=True)
                return result.strip() == 'true'
            self.assertFalse(blocked())
            for change in (dict(role='builder'), dict(role='thomas'), dict(KIND='sub'), dict(LANGUAGE='py'),
                           dict(ASTRA_REX_BRANCH='spec/B'), dict(ASTRA_DISPATCH='ticket:A'), dict(ASTRA_REX_WORKER=''),
                           dict(GIT_INDEX_FILE=str(root / 'index')), dict(cwd=root)):
                with self.subTest(change=change):
                    self.assertTrue(blocked(**change))
            for code in (approved.replace(head, '0'*40), cell(paths[::-1]), cell(paths[:1]),
                         approved + ';await sh("id")', approved.replace('draft()', 'draft({repo:".."})'),
                         approved.replace('drafts");', 'drafts",{noVerify:true});')):
                self.assertTrue(blocked(code))
            second.write_text('drift\n')
            self.assertTrue(blocked())
            second.write_text('new\n')
            attrs = root / '.git/info/attributes'
            attrs.write_text('docs/** filter=draft\n')
            self.assertTrue(blocked())
            attrs.unlink()
            second.chmod(0o755)
            self.assertTrue(blocked())
            second.chmod(0o644)
            extra = worker / 'docs/third.md'
            extra.write_text('extra\n')
            self.assertTrue(blocked())
            extra.unlink()
            second.unlink()
            second.symlink_to(first)
            self.assertTrue(blocked(cell()))
            second.unlink()
            second.write_text('new\n')
            git('add', paths[0], cwd=worker)
            self.assertTrue(blocked())

    @unittest.skipUnless(shutil.which('node'), 'requires Node')
    def test_thomas_commit_is_bound_to_applied_upgrade(self):
        script = """
            import {pathToFileURL} from 'node:url';
            const ext = await import(pathToFileURL(process.argv[1]));
            let hook;
            ext.default({on: (name, fn) => { if (name === 'tool_call') hook = fn; }});
            const input = {language:'js',code:process.env.CELL};
            const result = await hook({toolName:'eval',input},
                {cwd:process.cwd(),agent:{kind:process.env.KIND}});
            console.log(Boolean(result?.block));
        """
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            def put(path, text):
                file = root / path
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_text(text + '\n')
            def git(*args):
                subprocess.run(['git', *args], cwd=root, check=True)
            git('init', '-q', '-b', 'master')
            applied = '.astraler/state/applied-version'
            candidate = '.astraler/CANDIDATE'
            orch = '.agents/orchestrator.md'
            report = '.astraler/state/ADAPTATION-REPORT.md'
            payload = 'scripts/demo.py'
            adapter = '.agents/agents/thomas/agent.md'
            release = '.astraler/releases/9.1.6/'
            put('.gitignore', '.astraler/releases/')
            put(applied, '9.1.3')
            put(candidate, '9.1.3')
            put(orch, 'old\n| thomas | omp |')
            put(report, 'old')
            put(payload, 'old')
            put(adapter, 'old description')
            git('add', '.')
            git('-c', 'user.name=test', '-c', 'user.email=t@example.invalid',
                '-c', 'commit.gpgsign=false', 'commit', '-qm', 'before')
            for path in (candidate, applied, release + 'VERSION'):
                put(path, '9.1.6')
            put(release + 'harness/' + payload, 'new')
            put(payload, 'new')
            put(report, 'applied')
            put(orch, 'new\n| thomas | omp |')
            paths = sorted([applied, candidate, orch, report, payload])
            cell = '''{
const d = await commit.draft();
const paths = PATHS;
await d.only(...paths);
for (const path of paths) await d.take(path);
await d.commit("chore(harness): upgrade astragentic to 9.1.6");
}'''.replace('PATHS', json.dumps(paths, separators=(',', ':')))
            def blocked(code=cell, role='thomas', kind='main', **extra):
                env = dict(os.environ, CELL=code, KIND=kind, HARNESS_HOOK_LOG=os.devnull)
                for key in ('ASTRA_DISPATCH', 'ASTRA_REX_WORKER'):
                    env.pop(key, None)
                env.update(extra)
                return subprocess.check_output(['node', '--input-type=module', '-e', script, '--',
                    SCRIPT.with_name('hook-omp.mjs'), '--agent-name', role], cwd=root,
                    env=env, text=True).strip() == 'true'
            self.assertFalse(blocked())
            self.assertTrue(blocked(kind='sub'))
            self.assertTrue(blocked(role='qa'))
            self.assertTrue(blocked(ASTRA_REX_WORKER='worker'))
            self.assertTrue(blocked(cell + ';await sh("true")'))
            self.assertTrue(blocked(cell.replace(payload, '**')))
            self.assertTrue(blocked(cell.replace('9.1.6', '9.1.3')))
            for path, text in [(candidate, '9.1.3'), (payload, 'local'), (orch, '| thomas | claude |'),
                               ('app.py', 'user work'), ('.astraler/state/apply-incomplete', 'conflict')]:
                with self.subTest(path=path):
                    file = root / path
                    previous = file.read_bytes() if file.exists() else None
                    put(path, text)
                    self.assertTrue(blocked())
                    if previous is None:
                        file.unlink()
                    else:
                        file.write_bytes(previous)
            def with_path(extra):
                return cell.replace(json.dumps(paths, separators=(',', ':')),
                                    json.dumps(sorted([*paths, extra]), separators=(',', ':')))
            for unexpected in ('.agents/agents/thomas/hooks.json', '.agents/agents/new/agent.md'):
                put(unexpected, 'new')
                put(release + 'harness/' + unexpected, 'new')
                self.assertTrue(blocked(with_path(unexpected)))
                (root / unexpected).unlink()
            # Pending 9.1.5: no intermediate commit. The adapter stays dirty even
            # though the next installer only updates the hook and pointers.
            prior = '.astraler/releases/9.1.5/'
            for path in (candidate, applied, prior + 'VERSION'):
                put(path, '9.1.5')
            put(orch, 'old\n| thomas | omp |')
            put(report, 'pending 9.1.5')
            for path, text in [(adapter, 'new description'), (payload, 'previous hook')]:
                put(path, text)
                put(prior + 'harness/' + path, text)
            paths.remove(orch)
            cell = cell.replace('"' + orch + '",', '')
            complete = with_path(adapter)
            stale = complete.replace('9.1.6', '9.1.5')
            self.assertFalse(blocked(stale))
            for path in (candidate, applied):
                put(path, '9.1.6')
            put(report, 'updated 9.1.6')
            put(payload, 'new')
            self.assertTrue(blocked(complete))  # missing from release
            put(release + 'harness/' + adapter, 'new description')
            self.assertFalse(blocked(complete))
            self.assertTrue(blocked(stale))
            self.assertTrue(blocked(complete.replace('"' + report + '",', '')))
            self.assertTrue(blocked(cell))  # omitted tracked adapter
            put(adapter, 'local edit')
            self.assertTrue(blocked(complete))
            put(adapter, 'new description')
            git('add', adapter)
            self.assertTrue(blocked(complete))
            git('restore', '--staged', '--worktree', '--', adapter)
            git('add', payload)
            self.assertTrue(blocked())

    def test_distinguishes_builder_quick_config_from_quick_builder_role(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)

            # builder --kind full uses `builder` row and `builder` agent
            b_full = json.loads(
                self.run_cli('builder', '--kind', 'full', '--project', tmp, '--dry-run').stdout
            )
            self.assertEqual(b_full['config_row'], 'builder')
            self.assertEqual(b_full['agent'], 'builder')
            self.assertEqual(b_full['runtime'], 'codex')

            # builder --kind quick uses `builder-quick` row and `builder` agent
            b_quick = json.loads(
                self.run_cli('builder', '--kind', 'quick', '--project', tmp, '--dry-run').stdout
            )
            self.assertEqual(b_quick['config_row'], 'builder-quick')
            self.assertEqual(b_quick['agent'], 'builder')
            self.assertEqual(b_quick['runtime'], 'agy')
            self.assertEqual(b_quick['argv'][0:3], ['agy', '--agent', 'builder'])

            # builder-quick directly also uses `builder-quick` row and `builder` agent
            bq_direct = json.loads(
                self.run_cli('builder-quick', '--project', tmp, '--dry-run').stdout
            )
            self.assertEqual(bq_direct['config_row'], 'builder-quick')
            self.assertEqual(bq_direct['agent'], 'builder')
            self.assertEqual(bq_direct['argv'][0:3], ['agy', '--agent', 'builder'])

            # quick-builder with no own row falls back to `builder-quick` config,
            # but keeps `--agent quick-builder`!
            qb = json.loads(
                self.run_cli('quick-builder', '--project', tmp, '--dry-run').stdout
            )
            self.assertEqual(qb['config_row'], 'builder-quick')
            self.assertEqual(qb['agent'], 'quick-builder')
            self.assertEqual(qb['runtime'], 'agy')
            self.assertEqual(qb['argv'][0:3], ['agy', '--agent', 'quick-builder'])

            # When quick-builder has its own row, it uses its own row
            custom = MIXED_ORCHESTRATOR.replace(
                '| builder-quick | agy | gemini-3.1-flash | low | opus |',
                '| builder-quick | agy | gemini-3.1-flash | low | opus |\n'
                '| quick-builder | codex | gpt-5.4-mini | low | |',
            )
            self.write_orchestrator(tmp, custom)
            qb_own = json.loads(
                self.run_cli('quick-builder', '--project', tmp, '--dry-run').stdout
            )
            self.assertEqual(qb_own['config_row'], 'quick-builder')
            self.assertEqual(qb_own['agent'], 'quick-builder')
            self.assertEqual(qb_own['runtime'], 'codex')
            self.assertIn('.agents/roles/quick-builder.md', qb_own['argv'][-1])
            self.assertNotIn('builder-codex.md', qb_own['argv'][-1])

    def test_argv_only_and_dry_run_host_args_never_wrap_orca_or_herdr(self):
        with tempfile.TemporaryDirectory() as tmp:
            orch = self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)
            env = {
                **os.environ,
                'ORCA_PANE_KEY': 'tab:leaf',
                'HERDR_ENV': '1',
                'YOLO': '1',
                'ASTRA_YOLO': '1',
            }
            dry = self.run_cli('builder', '--orchestrator', str(orch), '--dry-run', env=env)
            self.assertEqual(dry.returncode, 0, dry.stderr)
            data = json.loads(dry.stdout)

            # Required JSON fields
            for key in ('role', 'runtime', 'model', 'effort', 'readonly', 'argv', 'host_args'):
                self.assertIn(key, data)
            self.assertEqual(data['host_args']['herdr_kind'], 'codex')
            self.assertEqual(data['host_args']['runtime_args'], data['argv'][1:])
            self.assertEqual(shlex.split(data['host_args']['command']), data['argv'])

            # Never wraps orca or herdr commands, never infers yolo from env
            self.assertNotIn('orca', data['argv'])
            self.assertNotIn('herdr', data['argv'])
            self.assertFalse(data['yolo'])
            self.assertNotIn('--dangerously-bypass-approvals-and-sandbox', data['argv'])

            # --dry-run --json is also accepted cleanly (used by dispatch-ticket-{agy,codex})
            dry_json = self.run_cli('builder', '--orchestrator', str(orch), '--dry-run', '--json', env=env)
            self.assertEqual(dry_json.returncode, 0, dry_json.stderr)
            self.assertEqual(json.loads(dry_json.stdout), data)

            # --argv-only round-trips cleanly through shlex.split
            argv_only = self.run_cli('builder', '--orchestrator', str(orch), '--argv-only', env=env)
            self.assertEqual(argv_only.returncode, 0, argv_only.stderr)
            self.assertEqual(shlex.split(argv_only.stdout.strip()), data['argv'])

    def test_error_conditions(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)

            # --kind on non-builder role
            res = self.run_cli('thomas', '--kind', 'quick', '--project', tmp, '--dry-run')
            self.assertNotEqual(res.returncode, 0)
            self.assertIn('--kind', res.stderr)

            # Unsupported runtime in Active assignments
            bad_rt = MIXED_ORCHESTRATOR.replace(
                '| qa | agy | gemini-3.1-pro | low | |',
                '| qa | grok | grok-4.7 | low | |',
            )
            self.write_orchestrator(tmp, bad_rt)
            res = self.run_cli('qa', '--project', tmp, '--dry-run')
            self.assertNotEqual(res.returncode, 0)
            self.assertIn('Unsupported runtime', res.stderr)

            # Placeholder model
            bad_model = MIXED_ORCHESTRATOR.replace(
                '| qa | agy | gemini-3.1-pro | low | |',
                '| qa | agy | <set-me> | low | |',
            )
            self.write_orchestrator(tmp, bad_model)
            res = self.run_cli('qa', '--project', tmp, '--dry-run')
            self.assertNotEqual(res.returncode, 0)
            self.assertIn('Invalid or unset model', res.stderr)

            # Missing ## Active assignments
            self.write_orchestrator(tmp, '# Empty\n\n## Junior\n| Role | Runtime | Model | Effort |\n|---|---|---|---|\n| builder | none | | |\n')
            res = self.run_cli('builder', '--project', tmp, '--dry-run')
            self.assertNotEqual(res.returncode, 0)
            self.assertIn('Active assignments', res.stderr)

            # Duplicate role in Active assignments
            dup = MIXED_ORCHESTRATOR.replace(
                '| dev | claude | claude-sonnet-5 | medium | |',
                '| dev | claude | claude-sonnet-5 | medium | |\n| dev | agy | gemini-3.1-pro | low | |',
            )
            self.write_orchestrator(tmp, dup)
            res = self.run_cli('dev', '--project', tmp, '--dry-run')
            self.assertNotEqual(res.returncode, 0)
            self.assertIn('Duplicate role assignment', res.stderr)

            # Mutually exclusive --dry-run and --argv-only
            self.write_orchestrator(tmp, MIXED_ORCHESTRATOR)
            res = self.run_cli('thomas', '--project', tmp, '--dry-run', '--argv-only')
            self.assertNotEqual(res.returncode, 0)


if __name__ == '__main__':
    unittest.main()
