# 9.1.16 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | nizzy TRA-2445: a Builder wrote a file through `2.PRIVATe`, then ran `rm -rf` on that spelling to undo it. macOS ignores case: it was the folder holding every private project. Claude Code's own prompt held it; the guard passed it | 1 occurrence, 0 files lost. Replay of 760 recursive-rm / find-delete calls since 2026-12-01 on 3 projects: 1 refused (this one), 471 rm calls pass, 284 lines not readable by the guard. 9 planted refusals: 0 of 9 on 9.1.15, 9 of 9 now; 6 of 6 legitimate forms pass on both | session transcript 2026-12-29T14:48:35Z; `~/.claude/projects`; selftest | upstream | `hook-git-guard.py`: recursive rm refused, by inode, on a checkout, its git dir, $HOME and every folder above them. Released in 9.1.16; field recount owed |
| 2 | The same pane stood on the permission prompt and rang no bell; the dispatcher's own loop saw it quiet | 1 rejected call in all Builder panes of 3 projects since 2026-12-01; prompts answered yes or timed out leave no such line: chưa đo | reporter; transcripts | upstream or runtime, undecided | open, not built |
| 3 | nizzy: finished `review:<ticket>` panes stayed open; the owner saw them first. The contract line "close its tab after each verdict" had no caller | 13 panes on 5 tickets at 2026-12-30 05:35 (TRA-2449 ×4, 2443 ×3, 2451 ×3, 2445 ×2, 2448 ×1; 7 idle OMP, 6 stopped). 8 of 13 were an earlier round's pane; 6 of 13 belonged to a ticket already through `ticket-done.sh`; 11 of 13 are one or the other. 0 of 13 had a dispatch-record entry (OMP, started by the project's own script) | nizzy BA + Thomas transcripts 22:35:12Z, 22:35:59Z; hook log | upstream | the mod refuses a second `review:`/`qa:` pane of a ticket on Orca; `ticket-done.sh` closes the ticket's quiet ones. Released in 9.1.16; field recount owed |
| 4 | nizzy: builder-target counted TRA-2449, approved, waiting on another ticket's gate, its pane closed at 22:27:20Z | 2 briefs refused (22:27:20Z, 22:28:17Z); an unmerged ticket's worktree removed to get past, which drops its record entry, so the mod's merge gate has nothing to judge for it. Whether `tab_closed_at` was on the entry: chưa đo (dump cut off); a live probe reads `connected: false` at once after a piped close | nizzy Thomas transcript; live Orca probe 2026-12-30 | upstream | a closed pane is not counted (record or Orca); one that died mid-turn still is; a relaunch clears `tab_closed_at`, which nothing cleared before. Released in 9.1.16; field recount owed |

Not covered by #3 and #4: Herdr for the pane checks (0 reports), the pane of the last round while its ticket is still
open, a dispatcher that is not Claude (no mod; `ticket-done.sh` still covers it). `astra-merge.sh` was not used: 0 runs on nizzy since 2026-12-20.

Checks for #3 and #4: planted cases fail on 9.1.15 (2 review/qa pane opens admitted, 2 closed lanes counted, 0 panes
closed at ticket-done) and pass now. `ticket-done.sh`'s pane step ran once on a live Orca pane: named at 4 s, closed after
62 s quiet. The mod's two changes in a live session: chưa đo.

Not covered by #1: a line the guard cannot read (heredoc, substitution, assignment prefix, wrapper), a target in a
variable other than $HOME, `find -delete` and `mv` (0 incidents; `find . -name … -delete` from the root is ordinary
work), and the Codex payload, which does not run this guard. Live session: chưa đo.
