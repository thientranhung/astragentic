# 9.1.6 field incidents

Pending-upgrade probe for #1: isolated 9.1.3 fixture with approved orchestrator blob `68e08f573`, tracked report and adapter. Applied tag 9.1.5 without committing, verified both pointers dirty and index clean, then applied an unpublished 9.1.6 fixture (installer nested selftest suppressed). Only 3 payload files updated on the second apply. Fresh installed OMP Thomas committed all 30 cumulative paths in `36364c3e84`: 27 release-matching files, 2 pointers and updated PENDING report. Parent stayed the original fixture baseline, policy blob unchanged, index and checkout clean. No project apply, dispatch or push.

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Inception: upgradeCommit rejected the tracked Thomas adapter | 27 UPDATED + 2 pointers; v9.1.5 denied the complete 29-path cell. Candidate accepted it; live OMP committed 29/29, clean status | Disposable v9.1.3 → v9.1.5 tag archives, OMP installer with nested selftest suppressed, Node tool_call and candidate launcher with synthetic Thomas assignment, fixture commit `78564942a6` compared with pre-commit path list. Inception adapter blob `eda35c0cd6` matches v9.1.3. | OMP upgrade guard | Open pending tagged upgrade. No project apply. |

9.1.5 #1 policy-only field confirmation: Inception reported 4/4 todo steps and normal push. Read-only `git ls-remote origin refs/heads/master` matched local HEAD `d9300d61f3`, parent `a9ccb00a43`, sole changed path `.agents/orchestrator.md`, blob `68e08f573`, clean status. Installed harness remained 9.1.3. Policy success is not upgrade evidence.
