# 9.0.6 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Builder parked after its code-review fork finished; bell delivered, dispatcher repeated the pane's "waiting" | TRA-1938: 7 h 08 min (20:08:53Z → 03:16:53Z); bell at 20:08:53Z carried "0 running, 3 idle"; prior TRA-1321 374 min | nizzy builder transcript a13ba686, Thomas transcript e74b12b2 | upstream (mod) | fixed in 9.0.6; closes on a field park steered after upgrade |
| 2 | `review:<ticket>` rows left on the board after tab close + worktree removal | 8 rows, 3–23 h; 31 half-quoted removals in the hook log | hook log, nizzy report 2026-12-10 | upstream (mod parse) | fixed in 9.0.6; closes on 0 stale rows after upgrade |

Lead corrected: the report said no TURN-END reached the dispatcher in the 7 h. Thomas's transcript
shows it at 20:08:53Z.
