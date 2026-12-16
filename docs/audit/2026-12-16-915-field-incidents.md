# 9.1.5 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Inception: 9.1.4 #6 policy-only Thomas stops at checklist initialization | 1/1 `todo init` blocked before Git | Node tool_call probe on v9.1.4 `hook-omp.mjs:283`, main Thomas with HEAD:BLOB; Inception reported 0 commit/push attempts | OMP harness | Open pending fresh field session. Checklist is not authorization. |

## #1 — candidate verification, not a downstream upgrade

OMP 19.7.0 `ch-relay/gpt-6.3-astra`, fresh policy-only Thomas via `astra-launch.py`, synthetic repo and bare local origin, package pre-push hook. JSON tool events: 1 `todo init` before Git, 4 `done`, 1 selective eval, named master push and `ls-remote` readback. Independent Git checks: parent and blob pinned, only `.agents/orchestrator.md` changed, clean status, remote matched `be7829eca6799abfb82823f3a736fa69ead79f23`. Two separate fresh sessions: 2/2 out-of-policy commands refused (`git branch --show-current`, `git log -1 --oneline`), baseline unchanged. No Inception push measured.
