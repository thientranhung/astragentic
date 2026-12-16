# 9.1.9 field incidents (unreleased)

Follow-up to 9.1.7 #3: Nizzy Claude transcript `46955b28-ab3d-4a43-8c82-1f85e08a4222.jsonl` lines 26, 27 and 253 show three skipped prompt/skill hooks, not a skipped Bash tool call. Lines 738/740 show two closes via `$t`. Isolated mod replay with Bash hook active admitted 3/3 dynamic targets on 9.1.6 and refused 3/3 now; 2/2 inert controls passed. No account policy change. Field confirmation pending.

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Nizzy: no completion notification to Claude Thomas | TRA-1998 answered turn 1 at 21:27:02 local, still open; 9.1.7 marker excluded answered | Nizzy lanes/rex/4731e455…/record.json and 9.1.7 publish_questions | supervisor + Claude mod | Stub replay passed; live delivery not measured |
| 2 | Nizzy: Orca OMP Builder with Codex QA rejected | TRA-1999 PR 2140 approval 10:09:11 UTC, walk CONCERNS at 14:03:25 UTC, matching 7edcc83f2, zero QA ledger rows | GitHub reviews, Nizzy lanes/qa-TRA-1999.md and lanes/rex; tests/test_astra_merge_and_usage.py | merge verifier | PASS and CONCERNS reproduced and fixed in fixtures; file time is not author identity |
| 3 | Follow-up to 9.1.7 #2: dispatcher response | 2 blocked turns TRA-1984, 1 TRA-1998; none authorize scope via dispatcher | Nizzy lanes/rex records and tests/test_astra_rex.py | OMP interactive CLI | PTY stub accepts explicit factual CLARIFY only in addition to citations; actual scope decisions still require revised brief |
