# US-8 Xuất file – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ba nút "Xuất .skp", "Xuất .dae", "Xuất ảnh" trong khung Xem trước; server gọi lệnh whitelist `export_model` của cầu nối, extension ghi file vào thư mục xuất cố định rồi trả nội dung base64; trình duyệt tải file về.

**Architecture:** Lệnh `ExportModel` trong `bridge/commands.rb` (kiểm định dạng + gốc tên + thư mục, gọi `save_copy` / `export` / `write_image`, đọc file, base64) → route `POST /api/v1/sketchup/export` trong Sinatra (sinh gốc tên an toàn, giải mã, trả attachment) → `ExportButtons` trong UI. Giả lập: SketchUp giả ghi file giữ chỗ.

**Tech Stack:** Ruby (extension: tương thích 2.6), Sinatra, React 19 + TS. Không dependency mới.

**Spec:** `docs-AI/specs/giai-doan-3/spec.md` mục US-8 (AS-8.1..AS-8.7, FR-34..FR-40, D7–D12); thiết kế `docs-AI/specs/giai-doan-3/plan.md` mục US-8; việc `docs-AI/specs/giai-doan-3/tasks.md` T801–T805.

## Global Constraints

- Lệnh mới chỉ qua `Commands::ALL`; không `eval`; cầu nối giữ `127.0.0.1`.
- Web không gửi đường dẫn; gốc tên do server sinh, extension kiểm lại (regex + đường dẫn cuối nằm trong thư mục xuất).
- Code cầu nối giữ cú pháp Ruby 2.6 (`make bridge-fake` dùng Ruby hệ thống); `make check-core-syntax` khi đổi `test/support` / `bin`.
- Chỉ nói "đã kiểm bằng cầu nối giả lập"; bước kiểm tay SketchUp thật ghi vào `docs-AI/kiem-tra-tay-sketchup-pro.md`.
- Commit một tác giả `nguyenhuuquanglinh`, không co-author.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Bảo mật | Lệnh ghi file theo tên đến từ mạng → path traversal, ghi đè file | T801 làm đầu tiên, test đỏ trước cho mọi dạng tên xấu; kiểm hai lớp (server sinh tên, extension regex + kiểm thư mục); không ghi đè |
| R2 | Phụ thuộc | Không có SketchUp Pro: API thật (`save_copy`, tuỳ chọn `export`, `write_image`) có thể khác giả lập | Bám tài liệu Ruby API 2024; kiểm cả giá trị trả về lẫn file trên đĩa (`export_failed`); checklist kiểm tay |
| R3 | Kỹ thuật | File lớn qua base64 trong một dòng JSON → đơ SketchUp / tốn RAM | Trần 20 MiB ở extension, 32 MiB ở client server; lỗi `too_large` báo đường dẫn bản sao |

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T801 `export_model` `.skp` + kiểm tra an toàn + giả lập | M (~2h) |
| 2 | T802 route server + trần phản hồi client | M (~1.5h) |
| 3 | T803 UI ba nút | M (~1h) |
| 4 | T804 `.dae` + PNG | S (~0.5h) |
| 5 | T805 tài liệu + checklist kiểm tay | S (~0.5h) |

Tổng ~5.5h, 5 việc → không tách. Sau T803 đã có lát cắt dọc `.skp` chạy được web → server → cầu nối giả lập; T804 chỉ thêm nhánh định dạng.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-8.1 | test `bridge_export_test` (skp, `save_copy` được gọi, file trong thư mục, base64 khớp); test route; Playwright + `make bridge-fake`: dựng → "Xuất .skp" → nhận file |
| AS-8.2 | test extension (`export` với tuỳ chọn COLLADA); Playwright "Xuất .dae" |
| AS-8.3 | test extension (`write_image` 1920 × 1080); Playwright "Xuất ảnh" |
| AS-8.4 | Playwright: cầu nối giả lập tắt → ba nút `disabled`, có gợi ý |
| AS-8.5 | test extension `empty_model`; test route 409 tiếng Việt |
| AS-8.6 | test extension tên xấu / định dạng lạ / quá lớn; test client trần phản hồi; test route 422 |
| AS-8.7 | test route `design_id` → gốc tên theo tên thiết kế đã lưu |

## Quyết định (thay câu hỏi — chủ dự án giao làm không dừng)

Xem spec mục 8.6 (D7–D12): xuất toàn bộ model; base64 trong JSON, trần 20 MiB; thư mục cố định `~/Documents/AI-Furniture/exports/`, tên do server sinh; `.skp` bằng `save_copy`; ảnh PNG 1920 × 1080 khung nhìn hiện tại; giữ bản sao, không tự xoá.
