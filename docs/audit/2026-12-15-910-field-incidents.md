# 9.1.0 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | OMP `install.sh --plan` denies removal in the nonresident case | 2 failed plans, 336 passed / 1 failed; upstream reproduced the same broker PID 90380 in both denials. A separate shell trace gave `$!` 1073742325 while `lsof` still listed child 95708 after kill/wait. | Inception `report2`, upstream scratch guard output and `lsof -a -d cwd -F pcn` | upstream fixture relies on shell job identity | scratch retest passed upstream and Inception (9.0.6 baseline, exit 0); production guard unchanged |
| 2 | Watchdog survives a selftest run under OMP | Inception reports 1 leftover per plan, 2 runs; independent pre-fix count chưa đo | Inception session report, 2026-12-15; `selftest.sh` watchdog edge fixture used the same `$!` pattern | upstream fixture | 0 new scratch matches on both retests; 2 legacy processes untouched |
| 3 | Gitless source snapshot ships ignored bytecode | 4 `.cpython-314.pyc` paths before; 0 cache matches after, 7 source cache files before and after (4 original + 3 probes) | Inception 9.0.6 scratch clone, Gitless 9.1.0 snapshot `--runtime omp --plan` retest, 2026-12-15 | installer | scratch PASS, exit 0; new 21 → 17, updated 46, unchanged 71, owner-kept 2, conflicts 0; both owner files identical by `cmp`, 0 new leftover processes. No apply. |
