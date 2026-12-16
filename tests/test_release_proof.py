"""The same local Git transport exercises both bootstrap and installed-release checks."""
import os
from pathlib import Path
import runpy
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
proof = runpy.run_path(str(ROOT / 'verify-release.py'))


class ReleaseProofTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.tree = self.base / 'stage with spaces'
        self.tree.mkdir()
        self.file = self.tree / 'nested.sh'
        self.file.write_text('original')
        self.env = dict(os.environ, GIT_CONFIG_COUNT='1', GIT_CONFIG_VALUE_0=proof['UPSTREAM'],
                        GIT_CONFIG_KEY_0=f'url.{self.base}.insteadOf', ASTRAGENTIC_CACHE=str(self.base / 'cache'))
        self.env.pop('ASTRAGENTIC_REPO', None)
        self.git('init', '-q')
        (self.base / 'VERSION').write_text('1.2.3\n')
        (self.base / 'install.sh').write_text('echo installed\n')
        self.git('add', 'VERSION', 'install.sh')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=t@example.com', 'commit', '-qm', 'source')
        self.git('tag', 'v1.2.3')
        self.tag = 'checked-1.2.3-' + proof['fingerprint'](self.tree)

    def git(self, *args):
        subprocess.run(['git', *args], cwd=self.base, check=True)

    def check(self, code):
        result = subprocess.run(['python3', ROOT / 'verify-release.py', self.tree, '1.2.3'],
                                env=self.env, cwd=self.base, text=True, capture_output=True)
        self.assertEqual(result.returncode, code, result.stderr)

    def test_only_exact_published_tree(self):
        self.check(3)
        self.git('tag', self.tag)
        self.check(0)
        self.file.chmod(0o755)
        self.check(1)
        self.file.chmod(0o644)
        self.file.write_text('modified')
        self.check(1)
        self.file.unlink()
        self.check(1)
        self.file.symlink_to(self.base / 'VERSION')
        self.check(1)

    def test_different_commits_and_ambiguous_proof(self):
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=t@example.com', 'commit', '--allow-empty', '-qm', 'other')
        self.git('tag', self.tag)
        self.check(1)
        self.git('tag', 'checked-1.2.3-' + 'a' * 64)
        self.check(1)

    def test_cache_refused_before_execution(self):
        def bootstrap():
            return subprocess.run(['bash', ROOT / 'get.sh', 'latest'], cwd=self.base, env=self.env,
                                  text=True, capture_output=True)
        first = bootstrap()
        self.assertEqual(first.returncode, 0, first.stderr)
        (self.base / 'cache/1.2.3/install.sh').write_text('touch unexpected\n')
        second = bootstrap()
        self.assertNotEqual(second.returncode, 0)
        self.assertIn('unverified cache', second.stderr)
        self.assertFalse((self.base / 'unexpected').exists())
