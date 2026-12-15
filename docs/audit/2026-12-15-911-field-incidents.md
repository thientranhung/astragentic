# 9.1.1 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Nizzy TRA-1988, double review (follow-up to 6.1.30 #35) | 7 submitted verdicts, approve at HEAD `5eebff5234b9e5fc6836cb1dd9f393057745194c` 09:38:51Z; 2 refusals for missing astra-review at 09:56:59Z and 09:58:33Z despite Codex review. Extra spend attributable to duplicate review: chưa đo. | 2026-12-15 `gh pr view 2122 --json reviews,headRefOid`, harness-hook-events.log, `dispatch-record.json` (`review_gate=null`, `review_na` recorded, both skills eventually recorded), `lanes/review-TRA-1988.md` (codex/orca), applied 9.0.13 | project plug absent + upstream Claude merge routing | Require actual approval and subsequent QA on detected PR lanes; waive both Builder checks on dispatcher exemption. Warn Thomas at startup and reviewer launch. Await downstream measurement. |
