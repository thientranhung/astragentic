# Replay: the 400-word cap on astra-review's lenses

Lead: mattpocock/skills #1594 / #1605 (2026-12-14), "Under 400 words silently truncates the reviews on large diffs". The rule below was written before the runs. Replay on past tickets, not a field measurement.

## Field state before

383 intent, standards and other lens reports of 21 days (nizzy 299, inception 84): 184 over 400 words, median 398 and 387.5; the 39 reports with 0 findings also run about 355. Source: subagent transcripts of both projects.

## Method

- 8 tickets (TRA-1847, 1903, 1977, IN-653, 659, 667, 747, 748), 2 lenses, 2 arms, 2 runs: 64 runs. Picked by diff size and an exact snapshot, not by outcome.
- Arm A: the field prompt, paths rewritten. Arm B: the same prompt with only the 400-word clause removed. Field model per lens (12 pairs Sonnet 5, 4 pairs Opus 5.5).
- Snapshot at the commit the lens saw, in scratch clones holding no later commit. IN-747 and IN-748 rebuild their surviving diff files byte for byte; the other six hold every diff line the original lens read.
- 552 findings reduced to one neutral sentence each, shuffled with the arm removed, judged at the line by Opus 5.5 (one judge per ticket and lens), deduplicated by root cause.

## Decision rule and result

| condition | needed | result |
|---|---|---|
| B finds more real, change-caused high or medium root causes than A, non-tied pairs | at least 2/3 of at least 6 | 11 of 13 (3 ties) |
| mean B - A per run | above 0.45 (noise) | +0.97 (1.50 to 2.47) |
| false share of findings | B at most 10 points above A | A 16.3% (36/221), B 11.5% (38/331) |

Without the largest pair (TRA-1903 standards, +4.5): +0.73 against 0.41, 10 of 12. Without comment and doc findings: +0.69 against 0.39, 10 of 12. Found in both B runs and no A run: 6 root causes; the reverse: 0. No finding in either arm was judged high.

## Cost

Median report 369.5 to 776.5 words. Lens cost at list price $36.1 to $58.7 for 32 runs each (+63%). Low findings per run 3.75 to 5.62: more triage for the Builder.

## Limits

One judge per pair, a model. Three B-only root causes were re-read by hand on the snapshot. The built-in correctness lens was not replayed, so how many of these it would have caught is chưa đo. Diffs above 1,376 changed lines, the adversarial lens and Codex: chưa đo.
