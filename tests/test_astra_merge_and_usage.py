from __future__ import annotations

import importlib.util
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import textwrap
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
MERGE_SCRIPT = ROOT / "harness" / "scripts" / "astra-merge.sh"
USAGE_SCRIPT = ROOT / "harness" / "scripts" / "usage-report.py"


def _load_usage_module():
    spec = importlib.util.spec_from_file_location("usage_report_mod", str(USAGE_SCRIPT))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _make_executable(path: Path, content: str) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    return path


def _git(cwd: Path, *args: str) -> subprocess.CompletedProcess:
    proc = subprocess.run(
        ["git", *args],
        cwd=str(cwd),
        text=True,
        capture_output=True,
    )
    if proc.returncode != 0:
        raise AssertionError(
            f"git {' '.join(args)} failed (rc={proc.returncode}):\nstdout={proc.stdout}\nstderr={proc.stderr}"
        )
    return proc


class _MergeFixture:
    """Isolated temp git repo + bare origin + linked worktree + stubbed CLIs."""

    def __init__(self, tmpdir: str) -> None:
        self.root_dir = Path(tmpdir)
        self.origin = self.root_dir / "origin.git"
        self.repo = self.root_dir / "repo"
        self.worktree = self.root_dir / "builder-TRA-42"
        self.bin_dir = self.root_dir / "bin"
        self.log_file = self.root_dir / "calls.log"
        self.pr_json_file = self.root_dir / "pr.json"

        self.bin_dir.mkdir(parents=True, exist_ok=True)
        self.log_file.write_text("", encoding="utf-8")

        # Create bare origin + local main checkout
        _git(self.root_dir, "init", "--bare", "-b", "main", str(self.origin))
        _git(self.root_dir, "init", "-b", "main", str(self.repo))
        _git(self.repo, "config", "user.email", "test@example.com")
        _git(self.repo, "config", "user.name", "Test User")
        _git(self.repo, "remote", "add", "origin", str(self.origin))

        (self.repo / "README.md").write_text("initial\n", encoding="utf-8")
        _git(self.repo, "add", "README.md")
        _git(self.repo, "commit", "-m", "initial")
        _git(self.repo, "push", "-u", "origin", "main")

        # Create a linked feature worktree with a commit
        _git(self.repo, "worktree", "add", "-b", "feat/tra-42", str(self.worktree), "main")
        (self.worktree / "feature.txt").write_text("implemented TRA-42\n", encoding="utf-8")
        _git(self.worktree, "add", "feature.txt")
        _git(self.worktree, "commit", "-m", "feat(TRA-42): add feature")
        self.head_sha = _git(self.worktree, "rev-parse", "HEAD").stdout.strip()
        _git(self.worktree, "push", "-u", "origin", "feat/tra-42")

        # Copy astra-merge.sh into repo/scripts so scripts/astra-merge.sh matches production layout
        self.merge_script = self.repo / "scripts" / "astra-merge.sh"
        _make_executable(self.merge_script, MERGE_SCRIPT.read_text(encoding="utf-8"))

        # Stub scripts/ticket-done.sh & scripts/release-worktree-resources.sh
        _make_executable(
            self.repo / "scripts" / "ticket-done.sh",
            textwrap.dedent(
                f"""\
                #!/usr/bin/env bash
                printf 'ticket-done %s\\n' "$*" >> {str(self.log_file)!r}
                """
            ),
        )
        _make_executable(
            self.repo / "scripts" / "release-worktree-resources.sh",
            textwrap.dedent(
                f"""\
                #!/usr/bin/env bash
                printf 'release-worktree-resources %s\\n' "$*" >> {str(self.log_file)!r}
                """
            ),
        )

        # Stub gh: `gh pr view` returns self.pr_json_file; `gh pr merge` logs call and
        # fast-forwards bare origin's main to feat/tra-42 to simulate GitHub merge.
        _make_executable(
            self.bin_dir / "gh",
            textwrap.dedent(
                f"""\
                #!/usr/bin/env bash
                set -euo pipefail
                printf 'gh %s\\n' "$*" >> {str(self.log_file)!r}
                if [ "${{1:-}}" = "pr" ] && [ "${{2:-}}" = "view" ]; then
                  cat {str(self.pr_json_file)!r}
                  exit 0
                fi
                if [ "${{1:-}}" = "pr" ] && [ "${{2:-}}" = "merge" ]; then
                  git --git-dir={str(self.origin)!r} update-ref refs/heads/main {self.head_sha}
                  exit 0
                fi
                echo "unexpected gh invocation: $*" >&2
                exit 1
                """
            ),
        )

        # Stub orca & herdr
        _make_executable(
            self.bin_dir / "orca",
            textwrap.dedent(
                f"""\
                #!/usr/bin/env bash
                printf 'orca %s\\n' "$*" >> {str(self.log_file)!r}
                printf '{{"ok": true}}\\n'
                """
            ),
        )
        _make_executable(
            self.bin_dir / "herdr",
            textwrap.dedent(
                f"""\
                #!/usr/bin/env bash
                printf 'herdr %s\\n' "$*" >> {str(self.log_file)!r}
                """
            ),
        )

        self.set_pr_payload(
            reviews=[
                {
                    "body": f"Looks great.\n\nVerdict: approve\nReviewed: {self.head_sha}\nRound: 1\n",
                    "submittedAt": "2026-12-06T12:00:00Z",
                }
            ]
        )

    def set_pr_payload(
        self,
        *,
        state: str = "OPEN",
        head_oid: str | None = None,
        head_ref: str = "feat/tra-42",
        base_ref: str = "main",
        reviews: list | None = None,
        comments: list | None = None,
    ) -> None:
        payload = {
            "state": state,
            "headRefName": head_ref,
            "headRefOid": head_oid or self.head_sha,
            "baseRefName": base_ref,
            "reviews": reviews if reviews is not None else [],
        }
        if comments is not None:
            payload["comments"] = comments
        self.pr_json_file.write_text(json.dumps(payload), encoding="utf-8")

    def run_merge(self, *args: str, extra_env: dict | None = None) -> subprocess.CompletedProcess:
        env = os.environ.copy()
        env["PATH"] = f"{self.bin_dir}:{env.get('PATH', '')}"
        env.pop("ORCA_TERMINAL_HANDLE", None)
        env.pop("HERDR_TAB_ID", None)
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            [str(self.merge_script), *args],
            cwd=str(self.repo),
            text=True,
            capture_output=True,
            env=env,
        )

    def logged_calls(self) -> list:
        text = self.log_file.read_text(encoding="utf-8").strip()
        return text.splitlines() if text else []


class HybridMergeTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        fx = self.fx = _MergeFixture(tmp.name)
        launcher = MERGE_SCRIPT.with_name("astra-launch.py")
        _make_executable(fx.merge_script.with_name(launcher.name), launcher.read_text())
        self.policy = fx.repo / ".agents/orchestrator.md"
        self.policy.parent.mkdir()
        self.policy.write_text("## Active assignments\n| builder-quick | omp | model | high |\n"
                               "| qa | codex | gpt-5 | high |\n")
        fx.set_pr_payload(reviews=[dict(body=f"Verdict: approve\nReviewed: {fx.head_sha}",
                                        submittedAt="2020-01-01T00:00:00Z")])
        self.lanes = fx.repo / ".astraler/state/lanes"
        self.builder = self.lanes / "rex/builder/record.json"
        self.builder.parent.mkdir(parents=True)
        self.record = dict(key="ticket:TRA-42", role="builder", kind="quick", host="orca", runtime="omp",
                           state="answered", head=fx.head_sha, branch="feat/tra-42", qa_required="walk",
                           dispatched_at=1_570_000_000, answer="Verdict: PASS")
        self.builder.write_text(json.dumps(self.record))
        self.report = self.lanes / "qa-TRA-42.md"
        self.text = f"Mode: walk\nReviewed: {fx.head_sha}\nVerdict: PASS\n"
        self.report.write_text(self.text)

    def check_gate(self, *flags):
        return self.fx.run_merge("TRA-42", "--pr", "17", "--dry-run", *flags)

    def test_orca_omp_builder_with_codex_qa_uses_published_lane(self):
        for verdict in ("PASS", "CONCERNS"):
            with self.subTest(verdict=verdict):
                self.report.write_text(self.text.replace("PASS", verdict))
                result = self.check_gate()
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn(f"sha={self.fx.head_sha}", result.stdout)
        self.assertIn("submitted review", self.check_gate("--skip-review-check").stderr)
        self.fx.set_pr_payload(reviews=[])
        self.assertIn("no submitted review", self.check_gate().stderr)

    def test_only_orca_omp_builder_with_explicit_codex_qa_can_use_report_alone(self):
        for change in (dict(host="rex"), dict(runtime="claude"), dict(role="dev"), dict(state="running"),
                       dict(branch="other"), dict(head="a" * 40)):
            with self.subTest(change=change):
                self.builder.write_text(json.dumps(dict(self.record, **change)))
                self.assertEqual(self.check_gate().returncode, 1)
        self.builder.write_text(json.dumps(self.record))
        for active in ("", "| qa | omp | model | high |", "| qa | codex | x | high |\n| qa | codex | y | low |"):
            with self.subTest(active=active):
                self.policy.write_text(f"## Active assignments\n| builder | omp | model | high |\n{active}\n"
                                       "## Junior\n| qa | codex | gpt-5 | high |\n")
                self.assertEqual(self.check_gate().returncode, 1)

    def test_report_cannot_override_newer_failed_qa(self):
        for when, state in ((1_580_000_000, "answered"), (1_590_000_000, "failed")):
            path = self.lanes / "rex" / state / "record.json"
            path.parent.mkdir()
            path.write_text(json.dumps(dict(key="qa:TRA-42", state=state, head=self.fx.head_sha,
                                            dispatched_at=when)))
        self.assertIn("independent QA", self.check_gate().stderr)

    def test_qa_must_be_published_after_both_approval_and_dispatch(self):
        for dispatch, published in ((1_570_000_000, 1_577_836_800),  # exactly at approval
                                    (1_600_000_000, 1_600_000_000),  # exactly at later dispatch
                                    (1_570_000_000, 4_000_000_000)):  # future report
            with self.subTest(dispatch=dispatch, published=published):
                self.builder.write_text(json.dumps(dict(self.record, dispatched_at=dispatch)))
                os.utime(self.report, (published, published))
                self.assertEqual(self.check_gate().returncode, 1)
        self.report.unlink()
        self.assertEqual(self.check_gate().returncode, 1)
        outside = self.fx.root_dir / "report.md"
        outside.write_text(self.text)
        self.report.symlink_to(outside)
        self.assertEqual(self.check_gate().returncode, 1)

    def test_qa_rejects_malformed_duplicate_or_mismatched_fields(self):
        sha = self.fx.head_sha
        for text in (self.text.replace("PASS", "FAIL"), self.text.replace("walk", "verify"),
                     self.text.replace(sha, sha[:9]), self.text.replace(sha, "0" * 40),
                     self.text.replace(sha, sha + "-bad"), self.text.replace("PASS", "PASS / FAIL"),
                     self.text.replace("walk", "walk|probe"), self.text.replace("PASS", "***PASS"),
                     self.text + "Mode: walk", self.text + "Reviewed: bogus", self.text + "Verdict: UNKNOWN",
                     self.text + "- **Verdict:** FAIL", self.text + "mode : bad"):
            with self.subTest(text=text):
                self.report.write_text(text)
                self.assertEqual(self.check_gate().returncode, 1)

    def test_ticket_separators_cannot_bypass_ledger_lookup(self):
        for ticket in ("./TRA-42", r"folder\TRA-42"):
            self.assertEqual(self.fx.run_merge(ticket, "--pr", "17", "--dry-run").returncode, 2)
        self.assertEqual(self.fx.logged_calls(), [])


class AstraMergeTests(unittest.TestCase):
    def test_script_exists_and_is_executable(self):
        self.assertTrue(MERGE_SCRIPT.is_file())
        self.assertTrue(os.access(MERGE_SCRIPT, os.X_OK))

    def test_rex_answer_cannot_replace_review_or_qa(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            lanes = fx.repo / '.astraler/state/lanes'
            def record(prefix, when):
                folder = lanes / 'rex' / prefix
                folder.mkdir(parents=True, exist_ok=True)
                (folder / 'record.json').write_text(json.dumps(dict(
                    key=prefix + ':TRA-42', branch='feat/tra-42', state='answered',
                    head=fx.head_sha, dispatched_at=when, qa_required='walk', answer='PASS')))
            def merge(*flags):
                return fx.run_merge('TRA-42', '--pr', '17', '--dry-run', *flags)
            fx.set_pr_payload(reviews=[dict(body='Verdict: approve\nReviewed: ' + fx.head_sha,
                                            submittedAt='2020-01-01T00:00:00Z')])
            record('ticket', 1)
            self.assertIn('submitted review', merge('--skip-review-check').stderr)
            record('qa', 2)
            self.assertIn('after approval', merge().stderr)
            record('qa', 1600000000)
            self.assertIn('missing or stale', merge().stderr)
            report = lanes / 'qa-TRA-42.md'
            for verdict, mode, sha in [('FAIL', 'walk', fx.head_sha), ('PASS', 'probe', fx.head_sha),
                                      ('PASS', 'walk', 'bad')]:
                report.write_text(f'Mode: {mode}\nVerdict: {verdict}\nReviewed: {sha}')
                self.assertEqual(merge().returncode, 1)
            report.write_text(f'Mode: walk\nVerdict: PASS\nReviewed: {"0"*40}\nPrevious: {fx.head_sha}')
            self.assertEqual(merge().returncode, 1)
            report.write_text(f'Mode: walk\nVerdict: PASS\nReviewed: {fx.head_sha}')
            self.assertEqual(merge().returncode, 0)

    def test_self_close_refusal_orca_terminal(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            res = fx.run_merge(
                "TRA-42",
                "--pr",
                "17",
                "--terminal",
                "term-thomas-self",
                extra_env={"ORCA_TERMINAL_HANDLE": "term-thomas-self"},
            )
            self.assertEqual(res.returncode, 2, res.stderr)
            self.assertIn("ORCA_TERMINAL_HANDLE", res.stderr)
            self.assertEqual(fx.logged_calls(), [])

            # Also refuses in --dry-run
            dry = fx.run_merge(
                "TRA-42",
                "--pr",
                "17",
                "--terminal",
                "term-thomas-self",
                "--dry-run",
                extra_env={"ORCA_TERMINAL_HANDLE": "term-thomas-self"},
            )
            self.assertEqual(dry.returncode, 2, dry.stderr)
            self.assertEqual(fx.logged_calls(), [])

    def test_self_close_refusal_herdr_tab(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            res = fx.run_merge(
                "TRA-42",
                "--pr",
                "17",
                "--tab",
                "tab-thomas-self",
                extra_env={"HERDR_TAB_ID": "tab-thomas-self"},
            )
            self.assertEqual(res.returncode, 2, res.stderr)
            self.assertIn("HERDR_TAB_ID", res.stderr)
            self.assertEqual(fx.logged_calls(), [])

            # Also refuses in --dry-run
            dry = fx.run_merge(
                "TRA-42",
                "--pr",
                "17",
                "--tab",
                "tab-thomas-self",
                "--dry-run",
                extra_env={"HERDR_TAB_ID": "tab-thomas-self"},
            )
            self.assertEqual(dry.returncode, 2, dry.stderr)
            self.assertEqual(fx.logged_calls(), [])

    def test_main_checkout_worktree_refusal(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            # Exact repo root path
            res = fx.run_merge("TRA-42", "--pr", "17", "--worktree", str(fx.repo))
            self.assertEqual(res.returncode, 2, res.stderr)
            self.assertIn("main checkout", res.stderr.lower())
            self.assertEqual(fx.logged_calls(), [])

            # Symlink pointing to repo root
            link = Path(tmp) / "repo-link"
            link.symlink_to(fx.repo)
            res_link = fx.run_merge("TRA-42", "--pr", "17", "--worktree", str(link), "--dry-run")
            self.assertEqual(res_link.returncode, 2, res_link.stderr)
            self.assertEqual(fx.logged_calls(), [])

    def test_review_refusal_latest_is_changes_after_approve(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            fx.set_pr_payload(
                reviews=[
                    {
                        "body": f"Verdict: approve\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "2026-12-06T12:00:00Z",
                    },
                    {
                        "body": f"Found a bug.\nVerdict: changes\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "2026-12-06T12:05:00Z",
                    },
                ]
            )
            res = fx.run_merge("TRA-42", "--pr", "17")
            self.assertEqual(res.returncode, 1, res.stderr)
            self.assertIn("changes", res.stderr.lower())
            calls = fx.logged_calls()
            self.assertEqual(len(calls), 1)
            self.assertTrue(calls[0].startswith("gh pr view"))

    def test_review_refusal_same_timestamp_tie_breaks_to_changes(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            fx.set_pr_payload(
                reviews=[
                    {
                        "body": f"Verdict: changes\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "2026-12-06T12:00:00Z",
                    },
                    {
                        "body": f"Verdict: approve\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "2026-12-06T12:00:00Z",
                    },
                ]
            )
            res = fx.run_merge("TRA-42", "--pr", "17")
            self.assertEqual(res.returncode, 1, res.stderr)
            self.assertIn("changes", res.stderr.lower())

    def test_review_refusal_sha_mismatch(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            wrong_sha = "0" * 40
            fx.set_pr_payload(
                reviews=[
                    {
                        "body": f"Verdict: approve\nReviewed: {wrong_sha}\n",
                        "submittedAt": "2026-12-06T12:00:00Z",
                    }
                ]
            )
            res = fx.run_merge("TRA-42", "--pr", "17")
            self.assertEqual(res.returncode, 1, res.stderr)
            self.assertIn("does not resolve", res.stderr)
            self.assertFalse(any("gh pr merge" in c for c in fx.logged_calls()))

    def test_review_ignores_discussion_comments_and_unsubmitted_reviews(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            fx.set_pr_payload(
                reviews=[
                    {
                        "body": f"Verdict: approve\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "",
                    }
                ],
                comments=[
                    {
                        "body": f"Verdict: approve\nReviewed: {fx.head_sha}\n",
                        "createdAt": "2026-12-06T12:10:00Z",
                    }
                ],
            )
            res = fx.run_merge("TRA-42", "--pr", "17")
            self.assertEqual(res.returncode, 1, res.stderr)
            self.assertIn("no submitted review", res.stderr.lower())

    def test_gate_cmd_failure_aborts_before_merge(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            res = fx.run_merge("TRA-42", "--pr", "17", "--gate-cmd", "echo gate-fail >&2; exit 1")
            self.assertEqual(res.returncode, 1, res.stderr)
            self.assertIn("gate-fail", res.stderr)
            self.assertFalse(any("gh pr merge" in c for c in fx.logged_calls()))

    def test_happy_path_full_merge_sync_writeback_and_cleanup(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            # Older changes followed by newer approve with short SHA (tests git rev-parse resolution too!)
            fx.set_pr_payload(
                reviews=[
                    {
                        "body": f"Verdict: changes\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "2026-12-06T11:00:00Z",
                    },
                    {
                        "body": f"**Verdict: approve**\nReviewed: {fx.head_sha[:10]}\n",
                        "submittedAt": "2026-12-06T12:30:00.25Z",
                    },
                ]
            )
            res = fx.run_merge(
                "TRA-42",
                "--pr",
                "17",
                "--base",
                "main",
                "--worktree",
                str(fx.worktree),
                "--terminal",
                "term-builder-42",
                "--tab",
                "tab-builder-42",
                "--gate-cmd",
                "test -f README.md",
                extra_env={
                    "ORCA_TERMINAL_HANDLE": "term-thomas-root",
                    "HERDR_TAB_ID": "tab-thomas-root",
                },
            )
            self.assertEqual(res.returncode, 0, f"stdout={res.stdout}\nstderr={res.stderr}")
            self.assertIn(
                f"ASTRA_MERGE_OK ticket=TRA-42 pr=17 sha={fx.head_sha} base=main",
                res.stdout,
            )

            calls = fx.logged_calls()
            self.assertTrue(
                any(f"gh pr merge 17 --merge --match-head-commit {fx.head_sha}" == c for c in calls),
                calls,
            )
            self.assertTrue(
                any("ticket-done TRA-42 --moved PR #17 merged" == c for c in calls),
                calls,
            )
            self.assertTrue(
                any("orca terminal close --terminal term-builder-42 --tab --json" == c for c in calls),
                calls,
            )
            self.assertTrue(
                any("herdr tab close tab-builder-42" == c for c in calls),
                calls,
            )
            self.assertTrue(
                any(f"release-worktree-resources {fx.worktree}" == c for c in calls),
                calls,
            )

            # Local main was fast-forwarded to head_sha
            local_main = _git(fx.repo, "rev-parse", "main").stdout.strip()
            self.assertEqual(local_main, fx.head_sha)
            # Worker worktree was removed
            self.assertFalse(fx.worktree.exists())

    def test_squash_and_custom_moved_and_skip_review_check(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            fx.set_pr_payload(reviews=[])
            res = fx.run_merge(
                "TRA-42",
                "--pr",
                "19",
                "--squash",
                "--moved",
                "TRA-43 ready",
                "--skip-review-check",
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            calls = fx.logged_calls()
            self.assertTrue(
                any(f"gh pr merge 19 --squash --match-head-commit {fx.head_sha}" == c for c in calls),
                calls,
            )
            self.assertTrue(
                any("ticket-done TRA-42 --moved TRA-43 ready" == c for c in calls),
                calls,
            )
            self.assertIn("ASTRA_MERGE_OK ticket=TRA-42 pr=19", res.stdout)

    def test_dry_run_verifies_without_mutating(self):
        with tempfile.TemporaryDirectory() as tmp:
            fx = _MergeFixture(tmp)
            initial_main = _git(fx.repo, "rev-parse", "main").stdout.strip()
            res = fx.run_merge(
                "TRA-42",
                "--pr",
                "17",
                "--worktree",
                str(fx.worktree),
                "--terminal",
                "term-builder-42",
                "--tab",
                "tab-builder-42",
                "--dry-run",
                extra_env={
                    "ORCA_TERMINAL_HANDLE": "term-thomas-root",
                    "HERDR_TAB_ID": "tab-thomas-root",
                },
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertIn("ASTRA_MERGE_DRY_RUN", res.stdout)
            self.assertIn("--match-head-commit", res.stdout)

            # Only `gh pr view` ran; zero mutations occurred
            calls = fx.logged_calls()
            self.assertEqual(len(calls), 1)
            self.assertTrue(calls[0].startswith("gh pr view"))
            self.assertEqual(_git(fx.repo, "rev-parse", "main").stdout.strip(), initial_main)
            self.assertTrue(fx.worktree.exists())

            # Dry-run still fails closed on bad review
            fx.set_pr_payload(
                reviews=[
                    {
                        "body": f"Verdict: changes\nReviewed: {fx.head_sha}\n",
                        "submittedAt": "2026-12-06T12:00:00Z",
                    }
                ]
            )
            bad_dry = fx.run_merge("TRA-42", "--pr", "17", "--dry-run")
            self.assertEqual(bad_dry.returncode, 1, bad_dry.stderr)


class UsageReportSourceTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.repo = self.home / 'demo'
        self.repo.mkdir()
        self.lanes = self.repo / '.astraler/state/lanes/rex'
        self.sessions = self.home / '.omp/agent/sessions'
        self.rollouts = self.home / '.codex/sessions/2026/12/16'
        self.now = int(time.time()) - 60
        self.stamp = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(self.now))

    def report(self, project='demo'):
        env = dict(os.environ, HOME=str(self.home), CODEX_HOME=str(self.home / '.codex'))
        return subprocess.run([sys.executable, str(USAGE_SCRIPT), '--project', project, '--days', '2'],
                              cwd=self.repo, env=env, text=True, capture_output=True)

    def put(self, path, *rows):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(''.join(json.dumps(row) + '\n' for row in rows))

    def test_dispatch_precedes_native_copy_and_preserves_reported_cost(self):
        record = dict(runtime='omp', workspace='/work/demo', key='ticket:TRA-9', role='builder',
                      kind='quick', dispatched_at=self.now)
        self.put(self.lanes / 'first/record.json', record)
        self.put(self.lanes / 'old/record.json', record)
        call = dict(id='rid', timestamp=self.now, model='custom', input=20, cacheRead=40,
                    cacheWrite=5, output=10, cost=1.25)
        self.put(self.lanes / 'first/usage.json', dict(calls=[call, call,
                 dict(call, id='old', timestamp=self.now - 4 * 86400),
                 dict(call, id='future', timestamp=self.now + 86400)]))
        self.put(self.sessions / 'dir/duplicate.jsonl', dict(type='session', cwd='/work/demo', id='a'),
                 dict(type='message', timestamp=self.stamp, id='1', message=dict(
                     role='assistant', responseId='rid', model='custom', usage=call)))
        result = self.report()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('1 model calls', result.stdout)
        self.assertIn('| quick-builder | 1 | 65 | 20 | 40 | 5 | 10 | 1.25 | 0 |', result.stdout)
        self.assertIn('| TRA-9 | 1 | 65 |', result.stdout)
        self.assertIn('OMP dispatches without usage.json: 1', result.stdout)
        self.assertEqual(self.report('unrelated').returncode, 1)

    def test_native_omp_nested_session_and_auxiliary_usage_without_claude(self):
        usage = dict(input=20, cacheRead=40, cacheWrite=5, output=10, cost=dict(total=0))
        message = dict(role='assistant', model='custom', timestamp=self.now * 1000, usage=usage)
        event = dict(type='message', id='local', message=message)
        aux = dict(type='model_usage', id='aux', purpose='title', model='custom', timestamp=self.stamp,
                   usage=dict(usage, cost=dict(total=0.5)))
        for i, cwd in enumerate(('/work/demo-dev-TRA-4', '/work/demo-dev-TRA-4', '/work/other')):
            self.put(self.sessions / f'opaque/nested/{i}.jsonl', dict(type='title'),
                     dict(type='session', cwd=cwd, id=str(i)), event, event, aux,
                     dict(event, id='old', message=dict(message, timestamp=(self.now - 300000) * 1000)),
                     dict(event, id='bad', message=dict(message, usage=dict(usage, input=-1))))
        result = self.report()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('4 model calls', result.stdout)
        self.assertIn('| dev | 4 | 65 | 80 | 160 | 20 | 40 | 1.00 | 2 |', result.stdout)
        self.assertIn('| TRA-4 | 4 |', result.stdout)

    def test_codex_uses_individual_records_or_legacy_last_not_mirrored_totals(self):
        meta = dict(type='session_meta', payload=dict(id='abc', cwd='/demo/.claude/worktrees/review-TRA-8'))
        usage = dict(input_tokens=100, cached_input_tokens=70, cache_write_input_tokens=5,
                     output_tokens=20, reasoning_output_tokens=8, total_tokens=120)
        direct = dict(type='token_usage_record', timestamp=self.stamp,
                      payload=dict(response_id='rid', model='gpt', usage=usage))
        def count(total):
            return dict(type='event_msg', timestamp=self.stamp, payload=dict(type='token_count', info=dict(
                last_token_usage=usage, total_token_usage=dict(total_tokens=total))))
        self.put(self.rollouts / 'rollout-primary.jsonl', meta, direct, count(120), direct,
                 dict(direct, timestamp='2020-01-01T00:00:00Z', payload=dict(direct['payload'], response_id='old')))
        self.put(self.rollouts / 'rollout-copy.jsonl', meta, direct)
        self.put(self.rollouts / 'rollout-legacy.jsonl',
                 dict(meta, payload=dict(id='def', cwd='/demo/.claude/worktrees/qa-TRA-8')),
                 dict(type='turn_context', payload=dict(model='gpt')), count(120), count(120), count(240))
        self.put(self.rollouts / 'rollout-unrelated.jsonl', dict(meta, payload=dict(id='g', cwd='/elsewhere')),
                 dict(direct, payload=dict(direct['payload'], response_id='outside')))
        result = self.report()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('3 model calls', result.stdout)
        self.assertIn('| pr-reviewer | 1 | 100 | 25 | 70 | 5 | 20 | — | 1 |', result.stdout)
        self.assertIn('| qa | 2 | 100 | 50 | 140 | 10 | 40 | — | 2 |', result.stdout)
        self.assertIn('| TRA-8 | 3 | 100 |', result.stdout)

    def test_mixed_runtime_ids_unknown_prices_and_claude_tools(self):
        message = dict(id='rid', model='claude-sonnet-5', role='assistant', usage=dict(input_tokens=1000000),
                       content=[dict(type='tool_use', name='Skill', input=dict(skill='dispatch-ticket'))])
        self.put(self.home / '.claude/projects/demo-builder-TRA-3/a.jsonl',
                 dict(message=message), dict(message=message),
                 dict(message=dict(message, id='unknown', model='gpt', content=[])),
                 dict(message=dict(message, id='expired'), timestamp='2020-01-01T00:00:00Z'))
        self.put(self.sessions / 'project/omp.jsonl', dict(type='session', cwd='/demo-builder-TRA-3', id='a'),
                 dict(type='message', timestamp=self.stamp, id='1', message=dict(
                     role='assistant', model='gpt', responseId='rid', usage=dict(input=20))))
        result = self.report()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('3 model calls', result.stdout)
        self.assertIn('| builder | 3 | 1,000,000 | 2,000,020 | 0 | 0 | 0 | 2.00 | 2 |', result.stdout)
        self.assertIn('| dispatch-ticket | 1 |', result.stdout)


class UsageReportRoleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.mod = _load_usage_module()

    def _write_jsonl(self, path: Path, lines: list) -> Path:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("\n".join(json.dumps(x) for x in lines) + "\n", encoding="utf-8")
        return path

    def test_root_thomas_session_classified_as_thomas(self):
        with tempfile.TemporaryDirectory() as tmp:
            for idx, marker in enumerate(
                [
                    "Read .agents/roles/thomas.md now.",
                    "Read thomas.md before acting.",
                    "Using roles/thomas-claude.md adapter.",
                    "Loaded astragentic-dispatch plugin.",
                    "Invoke Skill(dispatch-ticket) now.",
                    "Apply overlays/thomas.md guidance.",
                ]
            ):
                p = self._write_jsonl(
                    Path(tmp) / f"sess-{idx}.jsonl",
                    [{"type": "user", "message": {"role": "user", "content": marker}}],
                )
                with self.subTest(marker=marker):
                    self.assertEqual(self.mod.role_of(str(p), "-Users-me-proj-nizzy"), "thomas")

    def test_root_adhoc_architect_session_classified_as_other_not_thomas(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = self._write_jsonl(
                Path(tmp) / "f1f46f21.jsonl",
                [
                    {
                        "type": "agent-setting",
                        "agentSetting": "astra-crew:architect",
                        "sessionId": "f1f46f21",
                    },
                    {
                        "type": "attachment",
                        "content": "SessionStart injected .astraler/project/overlays/thomas.md and astragentic-dispatch",
                    },
                    {
                        "type": "user",
                        "message": {
                            "role": "user",
                            "content": "Ask astra-crew:architect how to partition the webhook queue.",
                        },
                    },
                    {
                        "type": "assistant",
                        "message": {
                            "id": "msg_arch_1",
                            "role": "assistant",
                            "model": "claude-opus-5",
                            "content": [{"type": "text", "text": "Here is the architecture breakdown."}],
                            "usage": {
                                "input_tokens": 1000,
                                "cache_read_input_tokens": 5000,
                                "cache_creation_input_tokens": 200,
                                "output_tokens": 400,
                            },
                        },
                    },
                ],
            )
            self.assertEqual(self.mod.role_of(str(p), "-Users-me-proj-nizzy"), "other")

    def test_root_ba_quick_builder_and_dev_markers(self):
        with tempfile.TemporaryDirectory() as tmp:
            cases = [
                ("ba", "Read .agents/roles/ba.md now."),
                ("ba", "Started with claude --agent ba"),
                ("quick-builder", "Read .agents/roles/quick-builder.md now."),
                ("quick-builder", "claude --agent quick-builder"),
                ("dev", "Read .agents/roles/dev.md now."),
                ("dev", "claude --agent dev"),
            ]
            for idx, (expected, text) in enumerate(cases):
                p = self._write_jsonl(
                    Path(tmp) / f"role-{idx}.jsonl",
                    [{"type": "user", "message": {"role": "user", "content": text}}],
                )
                with self.subTest(expected=expected, text=text):
                    self.assertEqual(self.mod.role_of(str(p), "-Users-me-proj-nizzy"), expected)

    def test_thomas_session_dispatching_dev_later_stays_thomas(self):
        with tempfile.TemporaryDirectory() as tmp:
            p = self._write_jsonl(
                Path(tmp) / "thomas-dispatch.jsonl",
                [
                    {"type": "user", "message": {"role": "user", "content": "Read .agents/roles/thomas.md"}},
                    {"type": "assistant", "message": {"role": "assistant", "content": "Running claude --agent dev"}},
                ],
            )
            self.assertEqual(self.mod.role_of(str(p), "-Users-me-proj-nizzy"), "thomas")

    def test_worktree_dir_classifications_and_ticket_extraction(self):
        cases = [
            ("-Users-me-nizzy-review-TRA-1", "pr-reviewer", "TRA-1"),
            ("-Users-me-nizzy-builder-TRA-1", "builder", "TRA-1"),
            ("-Users-me-nizzy-ticket-TRA-2", "builder", "TRA-2"),
            ("-Users-me-nizzy-spec-TRA-3", "shaper", "TRA-3"),
            ("-Users-me-nizzy-shaper-TRA-4", "shaper", "TRA-4"),
            ("-Users-me-nizzy-qa-TRA-5", "qa", "TRA-5"),
            ("-Users-me-nizzy-gate-TRA-6", "qa", "TRA-6"),
            ("-Users-me-nizzy-dev-TRA-7", "dev", "TRA-7"),
            ("-Users-me-nizzy-quick-TRA-8", "quick-builder", "TRA-8"),
            ("-Users-me-nizzy-quick-builder-TRA-9", "quick-builder", "TRA-9"),
        ]
        for dir_name, expected_role, expected_ticket in cases:
            with self.subTest(dir_name=dir_name):
                self.assertEqual(self.mod.role_of("/nonexistent/s.jsonl", dir_name), expected_role)
                self.assertEqual(self.mod.ticket_of(dir_name), expected_ticket)

    def test_subagent_inherits_parent_root_role(self):
        with tempfile.TemporaryDirectory() as tmp:
            proj_dir = Path(tmp) / "-Users-me-proj-nizzy"
            self._write_jsonl(
                proj_dir / "sess-t.jsonl",
                [{"type": "user", "message": {"role": "user", "content": "Read roles/thomas.md"}}],
            )
            sub_t = self._write_jsonl(
                proj_dir / "sess-t" / "subagents" / "agent-1.jsonl",
                [{"type": "user", "message": {"role": "user", "content": "Inspect PR diff."}}],
            )
            self.assertEqual(self.mod.role_of(str(sub_t), proj_dir.name), "thomas")

            self._write_jsonl(
                proj_dir / "sess-o.jsonl",
                [{"type": "user", "message": {"role": "user", "content": "astra-crew:architect question"}}],
            )
            sub_o = self._write_jsonl(
                proj_dir / "sess-o" / "subagents" / "agent-2.jsonl",
                [{"type": "user", "message": {"role": "user", "content": "Search docs."}}],
            )
            self.assertEqual(self.mod.role_of(str(sub_o), proj_dir.name), "other")

    def test_cli_end_to_end_separates_other_from_thomas(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            projects = home / ".claude" / "projects"

            def assistant_entry(mid: str, out_tokens: int) -> dict:
                return {
                    "type": "assistant",
                    "message": {
                        "id": mid,
                        "role": "assistant",
                        "model": "claude-sonnet-5",
                        "content": [{"type": "text", "text": "ok"}],
                        "usage": {
                            "input_tokens": 100,
                            "cache_read_input_tokens": 1000,
                            "cache_creation_input_tokens": 50,
                            "output_tokens": out_tokens,
                        },
                    },
                }

            # 1) Root Thomas session (1 call)
            self._write_jsonl(
                projects / "-Users-me-demo" / "thomas-sess.jsonl",
                [
                    {"type": "user", "message": {"role": "user", "content": "Read .agents/roles/thomas.md"}},
                    assistant_entry("m_thomas_1", 100),
                ],
            )
            # 2) Root ad-hoc astra-crew:architect session (2 calls)
            self._write_jsonl(
                projects / "-Users-me-demo" / "f1f46f21.jsonl",
                [
                    {"type": "user", "message": {"role": "user", "content": "astra-crew:architect review"}},
                    assistant_entry("m_other_1", 200),
                    assistant_entry("m_other_2", 300),
                ],
            )
            # 3) Worktree pr-reviewer session (1 call)
            self._write_jsonl(
                projects / "-Users-me-demo-review-TRA-1" / "rev-sess.jsonl",
                [
                    {"type": "user", "message": {"role": "user", "content": "Review PR"}},
                    assistant_entry("m_rev_1", 150),
                ],
            )

            env = dict(os.environ, HOME=str(home), CODEX_HOME=str(home / '.codex'))
            proc = subprocess.run(
                [sys.executable, str(USAGE_SCRIPT), "--project", "demo", "--days", "7", "--by", "role"],
                cwd=home,
                text=True,
                capture_output=True,
                env=env,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertIn("| thomas | 1 |", proc.stdout)
            self.assertIn("| other | 2 |", proc.stdout)
            self.assertIn("| pr-reviewer | 1 |", proc.stdout)


if __name__ == "__main__":
    unittest.main()
