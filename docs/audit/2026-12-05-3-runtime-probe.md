# 3-Runtime (Claude, Agy, Codex) × 2-Host (Orca, Herdr) Probe — 2026-12-05

Mục tiêu: đo trực tiếp trên CLI đang cài trước khi triển khai kiến trúc 3 runtime × 2 host cho bộ cài đặt `astragentic` (`CLAUDE.md`: không có số thì không có mục).

Môi trường đo: `claude 2.1.336`, `agy 1.5.24`, `codex 0.174.0`, `orca 1.4.290`, `herdr 0.9.5` (và `hc 0.1.21`). Phiên đo chạy trong Orca (`ORCA_PANE_KEY` set, `HERDR_ENV` unset), nên các phép đo Herdr live được ghi `chưa đo` để giữ đúng luật 1 host / phiên.

## 1. Bảng số đo thực tế

| Hạng mục | Số đo | Nguồn |
|---|---|---|
| **Agy `--agent <role>` discovery** | Nhận cả `.agents/agents/<role>/agent.md` và `.agents/agents/<role>.md`; **không** nhận `.gemini/agents/*`. `agy --agent nonexistent-xyz` in `available: probe-builder, probe-flat, untracked-agent` | Live run `agy 1.5.24` trong `/tmp/astragentic-3rt-probe-*` |
| **Agy `agent.md` tool gating (phát hiện quan trọng)** | Không có `tools:` trong frontmatter (kể cả đặt `enable_write_tools: true`) → **chỉ có read-only tools** (`read_file, manage_task, send_message, schedule, search_web, generate_image, call_mcp_tool, list_resources, read_resource`), **không có `run_command`/`write_file`/`edit_file`**. Khi khai báo `tools: [read_file, write_file, edit_file, run_command]` → nhận đủ `read_file, write_file, edit_file, run_command, call_mcp_tool, list_resources, read_resource, manage_task` | Live run `agy --agent probe-builder / probe-write1 / probe-write2` |
| **Agy `-p` print mode vs lỗi treo MCP 2026-11-21** | **Không treo**: 4/4 lần chạy hoàn tất trong 11–22s, exit 0 (so với 3/3 treo trên `agy 1.5.13` ngày 2026-11-21) | Live runs `agy 1.5.24 -p` |
| **Agy project `.agents/hooks.json`** | Tự kích hoạt **không cần sửa config cá nhân**. Đã bắt đủ 4 event: `SessionStart`, `PreToolUse`, `PostToolUse`, `Stop`. Hook chạy với `cwd = <repo>/.agents` | Live capture `agy-hooks-tools.jsonl` |
| **Agy `PreToolUse` / `PostToolUse` payload (lệch so với docs!)** | `PreToolUse`: `toolCall.name == "run_command"`, `toolCall.args.CommandLine` (camelCase); output `{"decision": "allow"|"deny"|"ask"|"force_ask", "reason": "..."}`. **`PostToolUse` khi lệnh `false` (exit 1)**: `"error"` là `""` (rỗng!), mã lỗi nằm trong `"result": "Command exited with code 1.\n\nNo output from the command."` (khác với `hooks.md` ghi `"error": "exit status 1"`) | Live capture `agy-hooks-tools.jsonl` (`echo PASS_OK` & `false`) |
| **Agy `Stop` payload** | Chứa `fullyIdle: true`, `continuationActive: false`, `terminationReason`, `rootConversationId`, `cwd` — đủ tín hiệu để làm `TURN-END` hook | Live capture `agy-hooks-captured.jsonl` |
| **Codex 0.174 skill discovery** | Đọc **cả** `.codex/skills/` và `.agents/skills/` (`Both probe-codex-skill and probe-agents-skill are listed`) | Live run `codex exec -s read-only` |
| **Codex 0.174 project `.codex/hooks.json` & trust** | Project chưa trust bỏ qua `.codex/hooks.json` (`Untrusted project-local configuration is disabled`). Ngay cả trong `CODEX_HOME` tách riêng có `[features] hooks = true`, `hooks.json` cần trust/state (`[hooks.state."..."] trusted_hash` hoặc `/hooks` trong TUI). Schema `PreToolUse` giống Claude (`tool_input.command`, output `hookSpecificOutput.permissionDecision: "deny"`) | Live run `codex 0.174.0`, `~/.codex/config.toml`, `runtimes/codex/host-guard.py` |
| **Orca 1.4.290 launch + `tui-idle` + close (Agy & Codex)** | `orca terminal create --worktree "path:<base>" --command "cd <wt> && ..."` trả `ok: true, surface: "visible", orphaned: false` (2/2). Thư mục chưa trust: `orca terminal wait --for tui-idle` trả ngay `satisfied: false, blockedReason: "agent-trust-workspace"` (2/2, không treo). Thư mục đã trust: `tui-idle` trả `satisfied: true` (2/2: Agy & Codex). `orca terminal close --tab` đóng sạch (4/4) | Live runs `orca 1.4.290` |
| **Herdr 0.9.5 CLI flags** | `herdr agent start --help` liệt kê native `--kind`: có đủ `claude`, `codex`, `agy` | `herdr agent start --help` |

## 2. Các điểm `chưa đo` (cần đo ở bước kế tiếp)

- **Herdr live launch + wait cho Agy & Codex**: `herdr agent start --kind agy|codex` + `herdr agent wait` (phiên này chạy trong Orca nên không chạy lệnh tạo pane Herdr).
- **Worktree trust inheritance trên Agy & Codex**: worktree tạo bởi `git worktree add` dưới `.claude/worktrees/<slug>` của 1 repo đã trust có bị `blockedReason: "agent-trust-workspace"` hay tự kế thừa trust của repo gốc.
- **Codex `PostToolUse` payload cho `hook-test-run.py`**: cần capture 1 lần trong một project đã trust `/hooks` để xác nhận key exit code khi lệnh fail (`false`).

## 3. Tác động trực tiếp lên thiết kế triển khai

1. **Agy `.agents/agents/<role>/agent.md` bắt buộc có `tools:` rõ ràng**:
   - Write roles (`thomas`, `shaper`, `builder`, `quick-builder`, `qa`, `dev`): khai báo tường minh `tools: [read_file, write_file, edit_file, run_command, ...]`.
   - Read-only roles (`ba`, `pr-reviewer`): **không** khai báo `write_file`/`edit_file` → khóa read-only thật ở tầng tool declaration của Agy.
2. **`scripts/lib/hook_normalize.py` cho Agy `PostToolUse`**:
   - Phải parse regex `Command exited with code (\d+)\.` từ `payload["result"]` (không chỉ dựa vào `payload["error"]`, vì Agy 1.5.24 trả `"error": ""` kể cả khi lệnh exit 1).
3. **Orca readiness check**:
   - Khi `orca terminal wait --for tui-idle` trả `blockedReason: "agent-trust-workspace"`, dispatcher phải dừng và báo rõ (hoặc xử lý trust worktree) thay vì mù quáng gửi brief.
4. **Hợp nhất skill `.agents/skills/`**:
   - Vì Codex 0.174 đọc `.agents/skills/` native (đã đo 1/1), việc bỏ bộ `codex-*` trùng lặp và dùng 1 bộ `astra-*` chung giữa Claude (`.claude/skills/`), Agy & Codex (`.agents/skills/`) hoàn toàn khả thi mà giữ nguyên equality contract trong `install.sh`.
