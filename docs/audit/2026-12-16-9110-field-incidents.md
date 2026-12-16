# 9.1.10 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Nizzy and Inception: rechecking upstream regressions on every stage | Nizzy apply 8m13s elapsed, nested selftest 8m00s still running; 343 cases per staging run in 9.1.9 | Dec 16 process tree 64190 → 66953 → 66954; v9.1.9 install.sh:410–416 and staging output | shared installer | Verify normalized distribution, keep local checks. End-to-end project time not measured. |

Publish only after full clean-clone suites pass. On that commit stage into an empty Git target, then run `python3 verify-release.py --digest TARGET/.astraler/releases/VERSION`. Push lightweight `checked-VERSION-DIGEST` and `vVERSION` atomically at the same commit. Only the second names a release. Trust is the existing official Git remote, not a new signing key. No matching proof means full checks; inconsistent proof stops. Never attest fixture or failed runs.
