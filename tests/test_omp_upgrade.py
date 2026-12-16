"""OMP shares the installed payload, not Claude's execution or completion evidence."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
VERSION = (ROOT / 'VERSION').read_text().strip()


class OmpUpgradeTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.project = root / 'owner project'
        self.project.mkdir()
        self.cache = root / 'cache'
        self.repo = root / 'upstream'
        self.repo.mkdir()
        self.called = root / 'called-claude'
        cli = root / 'claude'
        cli.write_text('#!/bin/sh\ntouch "$CLAUDE_SENTINEL"\nexit 1\n')
        cli.chmod(0o755)
        self.env = dict(os.environ, PATH=f'{root}:{os.environ["PATH"]}',
                        ASTRAGENTIC_REPO=str(self.repo), ASTRAGENTIC_CACHE=str(self.cache),
                        CLAUDE_SENTINEL=str(self.called), ASTRALER_IN_SELFTEST='1')
        self.run_cmd('git', 'init', '-q')
        self.run_cmd('git', 'init', '-q', self.repo)
        shutil.copy2(ROOT / 'get.sh', self.repo)
        self.wrapper = self.project / '.astraler/astragentic.sh'

    def run_cmd(self, *args, expected=0):
        result = subprocess.run(args, cwd=self.project, env=self.env, capture_output=True, text=True)
        self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
        return result.stdout

    def release(self, version):
        # Cache hit with a local tag for discovery. No network, publication or commits.
        package = self.cache / version
        package.mkdir(parents=True)
        for name in ('install.sh', 'astragentic.sh', 'get.sh', 'README.md', 'check-requirements.sh', 'verify-release.py'):
            shutil.copy2(ROOT / name, package)
        for name in ('harness', 'prompts'):
            shutil.copytree(ROOT / name, package / name, ignore=shutil.ignore_patterns('__pycache__'))
        (package / 'VERSION').write_text(version + '\n')
        notes = package / 'RELEASE-NOTES.md'
        notes.write_text(f'# Astragentic {version}\n')
        oid = self.run_cmd('git', '-C', self.repo, 'hash-object', '-w', notes).strip()
        self.run_cmd('git', '-C', self.repo, 'update-ref', f'refs/tags/v{version}', oid)
        return package

    def test_omp_stage_apply_update_and_conflict(self):
        baseline = self.release('9.0.6')
        source_readme = (baseline / 'README.md').read_bytes()
        scripts = baseline / 'harness/scripts'
        types = Path('harness/.claude/skills/astragentic-dispatch/.claude-plugin/types')
        generated = baseline / types
        generated.mkdir(parents=True, exist_ok=True)
        (generated / '.gitignore').write_text('*\n')
        (generated / 'probe.d.ts').write_text('export {};\n')
        (scripts / '__pycache__').mkdir()
        bytecode = ['__pycache__/guard.cpython-314.pyc', 'legacy.pyc', 'legacy.pyo']
        for name in bytecode:
            (scripts / name).write_bytes(b'local cache')
        bootstrap = ['bash', self.repo / 'get.sh', 'latest', '--runtime', 'omp']
        plan = self.run_cmd(*bootstrap, '--plan')
        for name in bytecode:
            self.assertNotIn(name, plan)
        self.assertFalse((self.project / '.astraler').exists())
        self.assertEqual((baseline / 'README.md').read_bytes(), source_readme)
        self.assertIn('ADAPT-RUNTIME.md', self.run_cmd(*bootstrap))
        self.assertFalse((self.project / '.agents').exists())
        staged = self.project / '.astraler/releases/9.0.6'
        self.assertFalse((staged / 'harness/scripts/__pycache__').exists())
        self.assertNotIn('.claude-plugin/types/', plan)
        self.assertFalse((staged / types).exists())
        self.assertTrue((generated / 'probe.d.ts').is_file())
        self.assertTrue((staged / types.parents[1] / 'hooks/register.tsx').is_file())
        for name in bytecode:
            self.assertTrue((scripts / name).is_file())
            self.assertFalse((staged / 'harness/scripts' / name).exists())
        self.run_cmd('bash', staged / 'install.sh', '.', '--runtime', 'omp', '--apply')
        self.assertEqual(self.run_cmd(self.wrapper, 'version', '--runtime', 'omp'), '9.0.6\n')
        self.run_cmd(self.wrapper, 'doctor', '--runtime', 'omp')
        report = self.project / '.astraler/state/ADAPTATION-REPORT.md'
        self.assertFalse(report.exists())
        owned = {
            '.agents/orchestrator.md': '| builder | omp | owner-model | high | |\n## Junior\n| builder | none | | |\n',
            '.claude/settings.json': '{"permissions":{"allow":[]}}\n',
            '.astraler/project/overlays/builder.md': 'Owner overlay\n',
            '.astraler/state/ADAPTATION-REPORT.md': 'Previous adaptation\n',
            '.astraler/codex/state/adapted-version': '7.0.0\n',
        }
        for name, value in owned.items():
            path = self.project / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(value)
        update = [self.wrapper, 'update', '--runtime', 'omp']
        release = self.release(VERSION)
        role = Path('.agents/roles/builder.md')
        with (release / 'harness' / role).open('a') as f:
            f.write('\nNew release rule.\n')
        self.assertIn('--runtime omp --apply', self.run_cmd(*update))
        self.assertEqual((self.project / '.astraler/CANDIDATE').read_text(), '9.0.6\n')
        self.run_cmd(*update, '--apply')
        self.assertEqual(self.run_cmd(self.wrapper, 'version'), VERSION + '\n')
        self.assertEqual((self.project / role).read_bytes(), (release / 'harness' / role).read_bytes())
        self.assertFalse((self.project / '.astraler/state/dispatch-record.json').exists())
        self.assertFalse((self.project / '.astraler/omp').exists())
        for name, value in owned.items():
            self.assertEqual((self.project / name).read_text(), value)
        series, patch = VERSION.rsplit('.', 1)
        self.release(f'{series}.{int(patch) + 1}')
        (self.project / role).write_text('Owner rule\n')
        self.run_cmd(*update, '--apply', expected=3)
        self.assertEqual((self.project / role).read_text(), 'Owner rule\n')
        self.assertEqual(self.run_cmd(self.wrapper, 'version', '--runtime', 'omp'), VERSION + '\n')
        self.assertIn(str(role), (self.project / '.astraler/state/apply-incomplete').read_text())
        self.assertEqual(report.read_text(), 'Previous adaptation\n')
        self.assertFalse(self.called.exists())

    def test_omp_no_external_check_for_integration_and_legacy_slice(self):
        orch = self.project / '.agents/orchestrator.md'
        orch.parent.mkdir()
        for row in ('integration', 'slice', 'slice | yes | yes |\n| integration'):
            orch.write_text('## Cross-vendor arm\n| ticket | no | no |\n| spec | no | no |\n'
                            f'| {row} | no | no |\n')
            result = self.run_cmd('bash', ROOT / 'check-requirements.sh', '.', '--runtime', 'omp', '--adapted', expected=1)
            self.assertIn('codex CLI: not required', result)
            self.assertFalse(self.called.exists())

    def test_adaptation_requires_excluded_untracked_lane_state(self):
        lane = self.project / '.astraler/state/lanes/rex'
        lane.mkdir(parents=True)
        check = ['bash', ROOT / 'check-requirements.sh', '.', '--runtime', 'omp', '--adapted']
        # This empty project also lacks the required hooks; isolate the lane diagnostic.
        self.assertIn('Rex lane state not excluded', self.run_cmd(*check, expected=1))
        with (self.project / '.git/info/exclude').open('a') as rules:
            rules.write('\n/.astraler/state/lanes/rex/\n')
        for name in ('.lock', 'id/record.json', 'id/terminal.lock', 'id/brief.md'):
            path = lane / name
            path.parent.mkdir(exist_ok=True)
            path.touch()
        self.assertEqual(self.run_cmd('git', 'status', '--porcelain'), '')
        self.assertIn('Rex lane state excluded', self.run_cmd(*check, expected=1))
        self.run_cmd('git', 'add', '-f', path)
        self.assertIn('Rex lane state tracked', self.run_cmd(*check, expected=1))

    def test_omp_prerequisites_leave_shared_gates_intact(self):
        for name, body in [('rex', 'exit 0'), ('omp', 'echo omp/fixture')]:
            path = self.called.parent / name
            path.write_text('#!/bin/sh\n' + body + '\n')
            path.chmod(0o755)
        self.env['REX_BLOCK'] = 'fixture'
        check = ['bash', ROOT / 'check-requirements.sh', '--runtime', 'omp']
        self.assertIn('omp/fixture', self.run_cmd(*check))
        failed = self.run_cmd(*check, '.', '--adapted', expected=1)
        self.assertIn('pre-push-ticket-done.sh is missing', failed)
        self.assertIn('hook-git-guard.py is missing', failed)
        self.assertFalse(self.called.exists())
        self.assertIn('below', self.run_cmd('bash', ROOT / 'check-requirements.sh', expected=1))
        self.assertTrue(self.called.exists())
