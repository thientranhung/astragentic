# 9.0.11 field incidents

| # | incident | số đo | nguồn | layer | status |
|---|---|---|---|---|---|
| 1 | Codex 0.175.0 deprecated `-c`/`--config` and rejects keys off a fixed legacy list; the harness passes effort, `notify` and the Herdr permission profile that way | 0 launches broken on codex-cli 0.177.1: effort, notify and the full `--herdr` set exit 0, an unknown key exits 1. No dedicated effort or notify flag in `codex --help`; `--profile` reads only `$CODEX_HOME/<name>.config.toml`, the owner's personal directory, which the launcher does not write | nizzy report 2026-12-12; openai/codex#65357; local probes | runtime (Codex) | stay on `-c`; `tests/codex/test_launcher.py` runs the installed Codex on the launcher's keys (planted unknown key fails). Move when Codex ships a flag or drops a key |
| 2 | Codex 0.176.0 sends approval requests to the user again | 0.175.0 had defaulted eligible OpenAI sessions to automatic review (#65236); #66480 reverted it. Panes without `--yolo` stop on an approval; stalls in the field: chưa đo | openai/codex#66480; nizzy report | runtime (Codex) | no harness change: `--yolo` is the owner's selection and is never inferred |
