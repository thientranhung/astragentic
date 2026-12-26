# 9.1.15: when a review stops

Owner, 2026-12-26: reviews always find something, and one project's backlog grew to about 200 bugs; asked how to
use a reviewer that does not stop by itself, and approved the three rules below for Astragentic.

Source for nizzy: 400 newest pull requests (330 with a verdict comment, 2026-11-27 to 12-25) and issues created since
2026-12-01, both through `gh`; line origin by `git blame` at the reviewed head against the base the PR merged into.
Severity and origin are read by keyword; findings were not verified one by one.

| # | finding | số đo | change |
|---|---|---|---|
| 1 | Reviews file most new tickets | 429 issues created in two weeks (ISO W51, W52): 310 name a review as the source (integration review 169, run on Claude Opus by the issue texts; PR Reviewer 141), QA 53, the owner 2. Open on 12-26: 135, 94 of them from those two reviews. At least 102 issues with a source line say 0 or none in production | A finding on code already on the base is a ticket only when `high` or it has happened; the rest are lines in one `Findings waitlist` issue |
| 2 | Any verified defect refused the PR, whatever its severity | 191 of 330 PRs refused in round 1; in 87 of them no refusal named a high. Verdict probe, Opus, 6 cases × 2 runs: old text refused a cosmetic duplicate helper 2 of 2 and a self-correcting UI medium 2 of 2; new text matched the wanted verdict 12 of 12 | `changes` needs a `high`, an unmet criterion, a broken Must not change, or a `medium` on money, permissions, tenant isolation or stored data |
| 3 | Late rounds fix the last fix | 109 of 330 PRs took 3 or more rounds. Of 120 later refusals with a traceable line, 97 cite a line the previous fix wrote, 8 only older lines. 30 of 78 refusals from round 3 on name a high, so a hard cap would have dropped them | A third `changes` stops the patching: root cause and another approach first, then one round |

Not measured: false-finding share of these reviews; Codex against Claude as PR Reviewer; the effect of the rules. Close
on a field count two weeks after a project upgrades: new issues per week by source, refusals per PR, PRs with 3 or more
rounds, and defects found in production that a non-blocking finding had named.
