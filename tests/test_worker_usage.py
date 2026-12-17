"""Usage must outlive the supervised OMP journal, never the transcript."""
import json
import os
from pathlib import Path
import pty
import subprocess
import unittest
import uuid

if __package__:
    from . import test_astra_rex as rex
else:
    import test_astra_rex as rex


class WorkerUsageTests(unittest.TestCase):
    def setUp(self):
        self.fixture = fixture = rex.RexTests()
        self.addCleanup(fixture.doCleanups)
        fixture.setUp()
        (fixture.base.parent / 'omp').write_text('''#!/usr/bin/env python3
import os, sys
from pathlib import Path
if '--session-dir' in sys.argv:
    folder = Path(sys.argv[sys.argv.index('--session-dir') + 1])
    (Path.home() / 'journal').write_text(str(folder))
    (folder / 'session.jsonl').write_text(os.environ['JOURNAL'])
print('done')
sys.exit(int(os.environ['FAIL']))
''')

    def run_worker(self, job, entries, code):
        journal = '\n'.join(json.dumps(row) for row in entries) + '\n{"partial":'
        if job.get('interactive'):
            fixture = self.fixture
            master, slave = pty.openpty()
            try:
                result = subprocess.run((fixture.base.parent / 'argv').read_text().splitlines(),
                    cwd=fixture.ws, stdin=slave, stdout=slave, stderr=subprocess.PIPE, timeout=6,
                    env=dict(fixture.env, REX_BLOCK='child', FAIL=str(code), JOURNAL=journal))
                self.assertEqual(result.returncode, code, result.stderr)
            finally:
                os.close(slave)
                os.close(master)
        else:
            self.fixture.work(code=code, FAIL=str(code), JOURNAL=journal)
        lane = self.fixture.base / '.astraler/state/lanes/rex' / job['id']
        record = json.loads((lane / 'record.json').read_text())
        self.assertEqual((record['state'], record['exit_code']), ('failed' if code else 'answered', code))
        self.assertTrue((lane / 'usage.json').is_file())
        self.assertFalse(Path((self.fixture.base.parent / 'journal').read_text()).exists())
        return json.loads((lane / 'usage.json').read_text())

    def test_headless_qa_retains_only_measured_call_metadata(self):
        job = self.fixture.dispatch()
        usage = dict(input=70, cacheRead=30, cacheWrite=0, output=5, totalTokens=105,
                     cost={'total': 0.000092})
        message = dict(role='assistant', model='probe-test', responseId='reply1', usage=usage,
                       timestamp=1797458645513, content=[{'text': 'PRIVATE'}])
        entry = dict(type='message', id='08be1868', message=message)
        result = self.run_worker(job, [
            dict(type='title', title='PRIVATE'), dict(type='session', id=str(uuid.UUID(job['id']))),
            dict(entry, message=dict(message, role='user', responseId='user')),
            entry, entry,
            dict(type='model_usage', id='ac013f5b', model='aux', timestamp='2026-12-16T22:04:05.000Z',
                 usage=dict(input=12, cacheRead=0, cacheWrite=7, output=3, cost={'total': 0})),
        ], 0)
        self.assertEqual(result, {'calls': [
            dict(id='reply1', model='probe-test', input=70, cacheRead=30, cacheWrite=0,
                 output=5, cost=0.000092, timestamp=1797458645.513),
            dict(id=f"{uuid.UUID(job['id'])}:ac013f5b", model='aux', input=12, cacheRead=0,
                 cacheWrite=7, output=3, timestamp=1797458645),
        ]})

    def test_provider_failure_does_not_erase_previous_usage_or_invent_a_charge(self):
        fixture = self.fixture
        fixture.git('-C', str(fixture.ws), 'switch', '-qc', 'builder/A-1')
        fixture.brief.write_text('QA: verify — CLI')
        job = fixture.cli('dispatch', 'builder', 'ticket:A-1', '--workspace', fixture.ws, '--brief', fixture.brief)
        message = dict(role='assistant', model='demo', timestamp=1797458645513, content='PRIVATE')
        result = self.run_worker(job, [
            dict(type='session', id=str(uuid.UUID(job['id']))),
            dict(type='message', id='a7ee302a', message=dict(message, usage={'input': 8, 'output': 2})),
            dict(type='message', id='eb0c887d', message=dict(message, stopReason='error',
                 errorMessage='PRIVATE', usage=dict(input=0, cacheRead=0, cacheWrite=0, output=0))),
        ], 17)
        self.assertEqual(result, {'calls': [dict(id=f"{uuid.UUID(job['id'])}:a7ee302a", model='demo',
                         timestamp=1797458645.513, input=8, output=2, cacheRead=0, cacheWrite=0)]})

    def test_usage_publication_failure_preserves_answer_and_removes_journal(self):
        fixture = self.fixture
        job = fixture.dispatch()
        lane = fixture.base / '.astraler/state/lanes/rex' / job['id']
        (lane / 'usage.json').mkdir()
        fixture.work(FAIL='0', JOURNAL='')
        self.assertEqual(fixture.cli('result', job['id'])['answer'], 'done')
        self.assertFalse(Path((fixture.base.parent / 'journal').read_text()).exists())
        self.assertFalse((lane / 'usage.tmp').exists())
