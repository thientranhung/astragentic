# Field incidents — batch 9.0.3 (2026-12-08)

| # | defect | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Fresh 9.x project fails check 10 (archive ledger walk skipped) | scratch install 9.0.2: FAIL 10, exit 1; planted case fails on 9.0.2, passes 9.0.3 | scratch repo, selftest | upstream | fixed in 9.0.3; closes on a fresh install of latest |
| 2 | check-requirements reports archive-only ledger as unrecorded drift | same scratch install, `[MISS] … (absent)` | scratch repo | upstream | fixed in 9.0.3 |
| 3 | `docs/agents/domain.md` required with 0 readers | 0 payload readers; 0 Reads in 7 days (nizzy 968 transcripts, inception 71) | grep, transcripts | upstream | removed from required list in 9.0.3 |
| 4 | check-requirements counts 7 astra-* skills, doctor 8 | 7 vs 8 | check-requirements.sh:271 | upstream | fixed in 9.0.3 |
| 5 | Builder contract says read GLOSSARY.md at build start; field Builders rarely do | nizzy 2/134 Builder transcripts in 7 days; inception 0 | transcripts (Read only; Grep not counted) | upstream | chưa đo fully (Grep + Codex sessions owed); no change |
| 6 | No code-quality review beyond the diff | inception 9,173 / 7,675 / 7,084-line files; 91% of commits touching 2,000+ line files grow them | wc -l, git log | upstream + astra-crew | per-ticket module lens in 9.0.3; whole-codebase audit to astra-crew |
| 7 | Codex suite red on 9.0.2: bundled astragentic-update-install stale vs harness copy | tests/codex 74 run, 2 failed on 9.0.2; 74 OK on 9.0.3 | unittest | upstream | fixed in 9.0.3 |
