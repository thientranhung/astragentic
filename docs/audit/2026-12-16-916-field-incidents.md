# 9.1.6 field incidents

Pending-upgrade probe for #1: isolated 9.1.3 fixture with approved orchestrator blob `68e08f573`, tracked report and adapter. Applied tag 9.1.5 without committing, verified both pointers dirty and index clean, then applied an unpublished 9.1.6 fixture (installer nested selftest suppressed). Only 3 payload files updated on the second apply. Fresh installed OMP Thomas committed all 30 cumulative paths in `36364c3e84`: 27 release-matching files, 2 pointers and updated PENDING report. Parent stayed the original fixture baseline, policy blob unchanged, index and checkout clean. No project apply, dispatch or push.

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Inception: upgradeCommit rejected the tracked Thomas adapter | 27 UPDATED + 2 pointers; v9.1.5 denied the complete 29-path cell. Candidate accepted it; live OMP committed 29/29, clean status | Disposable v9.1.3 → v9.1.5 tag archives, OMP installer with nested selftest suppressed, Node tool_call and candidate launcher with synthetic Thomas assignment, fixture commit `78564942a6` compared with pre-commit path list. Inception adapter blob `eda35c0cd6` matches v9.1.3. | OMP upgrade guard | Closed on Inception v9.1.6 cumulative commit `00be73c671` (30/30). |

Field verification: Inception HEAD and Bitbucket `git ls-remote origin refs/heads/master` matched `00be73c6711684797fcaa179990bf630542bef18`. Diff from parent `d9300d61f3`: 27 payload files including the tracked Thomas adapter matched the staged 9.1.6 release byte for byte, both pointers read 9.1.6, and the report was included. Policy blob `68e08f573` unchanged; porcelain status empty. Thomas reported 3 updates, 0 conflicts, post-commit `--adapted` exit 0 and 8/8 native-only dry runs. No live ticket claim, review, QA or documentation gate certification.

9.1.5 #1 policy-only field confirmation: Inception reported 4/4 todo steps and normal push. Read-only `git ls-remote origin refs/heads/master` matched local HEAD `d9300d61f3`, parent `a9ccb00a43`, sole changed path `.agents/orchestrator.md`, blob `68e08f573`, clean status. Installed harness remained 9.1.3. Policy success is not upgrade evidence.
