# US-10 MCP server riêng – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** MCP server stdio `mcp/` cho Claude Desktop / Claude Code với 10 tool có kiểu (xem loại, xem trước, thiết kế đã lưu, trạng thái, dựng / liệt kê / xoá / xuất / chụp trong SketchUp), mọi tool gọi API sẵn có trên `127.0.0.1:4567`.

**Architecture:** `config.ts` (URL API khoá loopback) → `http.ts` (`ApiClient` bằng `node:http`: timeout, trần byte, lỗi tiếng Việt) → `tools.ts` (mỗi tool = schema zod chặt + annotations + handler gọi `ApiClient`) → `server.ts` (`McpServer.registerTool`) → `index.ts` (`StdioServerTransport`). Server Sinatra thêm route `POST /api/v1/sketchup/capture` dùng lệnh `capture_view` có sẵn.

**Tech Stack:** Node ≥ 22.18 (chạy `.ts` trực tiếp), `@modelcontextprotocol/sdk` 1.32.3, `zod` 4 (ghim), vitest, TypeScript (typecheck). Sinatra cho route mới.

**Spec:** `docs-AI/specs/giai-doan-3/spec.md` mục US-10 (AS-10.1..AS-10.10, FR-48..FR-55, D20–D25); thiết kế `docs-AI/specs/giai-doan-3/plan.md` mục US-10; việc `docs-AI/specs/giai-doan-3/tasks.md` T1001–T1007.

## Global Constraints

- MCP không gọi cầu nối trực tiếp, không đọc token cầu nối; chỉ HTTP tới API loopback.
- Không `eval`, không `child_process` trong `mcp/src`, không tham số đường dẫn file; MCP server không ghi file.
- `make test` chạy test `mcp/` trong Docker (service `mcp`, profile `tools`, không chạy khi `make up`).
- Chỉ nói "đã kiểm bằng cầu nối giả lập"; Claude Desktop thật + SketchUp thật ghi vào `docs-AI/kiem-tra-tay-sketchup-pro.md`.
- Không sửa cấu hình Claude Desktop thật của người dùng.
- Commit một tác giả `nguyenhuuquanglinh`, không co-author.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Phụ thuộc / môi trường | Claude Desktop chạy với PATH tối giản, không thấy `node` (nvm); Node cũ không chạy `.ts` | T1001 sớm: `engines.node >=22.18`; `make mcp-config` in JSON với đường dẫn tuyệt đối `command -v node` và kiểm phiên bản; checklist kiểm tay |
| R2 | Kỹ thuật | API SDK 1.32 (registerTool / annotations / nội dung image) khác tài liệu; Rack::Protection chặn request Node | T1003 lát cắt dọc có test tích hợp stdio thật; `node:http` không gửi `Origin`; chạy với `make up` thật |
| R3 | Bảo mật | Prompt injection khiến Claude gọi tool phá huỷ / trỏ ra ngoài | Schema chặt, id nguyên dương, một món mỗi lần, `destructiveHint`; URL khoá loopback; spec qua SpecValidator của API |

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T1001 khung `mcp/` + config + Docker/Makefile | M (~1h) |
| 2 | T1002 `ApiClient` | S (~0.75h) |
| 3 | T1003 server stdio + 3 tool SketchUp + tích hợp | M (~1.5h) |
| 4 | T1004 5 tool đọc | S (~0.75h) |
| 5 | T1005 route `/sketchup/capture` | S (~0.5h) |
| 6 | T1006 `export_model`, `capture_view` | S (~0.75h) |
| 7 | T1007 tài liệu + make mcp-install / mcp-config | S (~0.75h) |

Tổng ~6h, 7 việc → không tách. Sau T1003 đã có đường chạy Claude → MCP → API → cầu nối giả lập.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-10.1 | test tích hợp stdio (`initialize`, `tools/list` = 10, annotations); checklist Claude Desktop thật |
| AS-10.2 | vitest: `GET /api/v1/catalog`, kết quả text JSON |
| AS-10.3 | vitest: `POST /api/v1/preview`, bỏ `panels`, có `panel_count`; 422 → `isError` + lỗi |
| AS-10.4 | vitest: query `template/type/q`, `type` sai regex bị chặn; 404 → `isError` |
| AS-10.5 | vitest + chạy thật (`make up` + `bin/fake_bridge.rb`) |
| AS-10.6 | vitest: `persistent_id` 0 / -1 / 1.5 / thiếu → chặn, không gọi HTTP; tích hợp: `destructiveHint: true` |
| AS-10.7 | vitest: tên file từ `Content-Disposition`; tên xấu → lỗi |
| AS-10.8 | test route server + vitest / tích hợp: nội dung `image`, `mimeType: image/png` |
| AS-10.9 | vitest `http`: ECONNREFUSED, timeout, quá trần → lỗi tiếng Việt; tool → `isError` |
| AS-10.10 | vitest `config`: `https`, IP LAN, tên miền → lỗi; khoá lạ trong input → lỗi |

## Quyết định (thay câu hỏi — chủ dự án giao làm không dừng)

Xem spec mục 10.6 (D20–D25): qua API thay vì cầu nối; TypeScript + SDK chính thức ghim 1.32.3 (Ruby máy 2.6 < 2.7 của gem `mcp`); 10 tool, không ghi DB / không gọi AI server; route `/sketchup/capture` mới cho ảnh tạm; xoá một món mỗi lần có `destructiveHint`; URL khoá loopback.
