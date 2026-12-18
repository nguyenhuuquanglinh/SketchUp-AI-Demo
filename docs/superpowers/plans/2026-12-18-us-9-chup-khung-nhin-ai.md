# US-9 Chụp khung nhìn gửi AI – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Nút "Chụp và hỏi AI": server chụp khung nhìn SketchUp (lệnh whitelist `capture_view`), gửi ảnh PNG + spec đang mở + ghi chú cho Claude, nhận `{explanation, spec}`, kiểm spec bằng lõi; UI hiện ảnh, giải thích, bảng trường thay đổi, "Áp dụng" / "Bỏ qua".

**Architecture:** `CaptureView < ExportModel` trong `bridge/commands.rb` (dùng lại kiểm tên / thư mục / symlink / base64; ảnh 1280 × 720, xoá ngay sau khi đọc) → `ViewReviewService < DesignService` (khối ảnh base64 + text, schema `{explanation, spec}`) → route `POST /api/v1/sketchup/review` (spec, ghi chú, cấu hình Claude, giới hạn 10 s, PNG, SpecValidator) → `ViewReview` + `specDiff` trong UI.

**Tech Stack:** Ruby (extension: tương thích 2.6), Sinatra + gem `anthropic`, React 19 + TS, vitest. Không dependency mới.

**Spec:** `docs-AI/specs/giai-doan-3/spec.md` mục US-9 (AS-9.1..AS-9.9, FR-41..FR-47, D13–D19); thiết kế `docs-AI/specs/giai-doan-3/plan.md` mục US-9; việc `docs-AI/specs/giai-doan-3/tasks.md` T901–T906.

## Global Constraints

- Lệnh mới chỉ qua `Commands::ALL`; không `eval`; cầu nối giữ `127.0.0.1`; tham số duy nhất `filename` do server sinh.
- Không có `ANTHROPIC_API_KEY` ở máy dev: mọi test dùng client Claude giả; không gọi Claude thật.
- Model Claude giữ cấu hình hiện có (`CLAUDE_MODEL`, mặc định `claude-opus-5-5`).
- Code cầu nối giữ cú pháp Ruby 2.6; chạy `make check-core-syntax`.
- Chỉ nói "đã kiểm bằng cầu nối giả lập"; bước kiểm tay SketchUp thật + key thật ghi vào `docs-AI/kiem-tra-tay-sketchup-pro.md`.
- Commit một tác giả `nguyenhuuquanglinh`, không co-author.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Phụ thuộc | Không có key Claude: định dạng khối ảnh + structured output với ảnh chỉ kiểm được bằng client giả | T902 sớm; test khẳng định đúng cấu trúc khối theo tài liệu Messages API (`type: image`, `source.type: base64`, `media_type: image/png`), ảnh đặt trước text; checklist kiểm tay với key thật |
| R2 | Bảo mật | Prompt injection qua chữ trong ảnh / ghi chú; ghi file theo tên từ mạng | Đầu ra ép schema, spec qua áp xưởng + SpecValidator, không tool, explanation hiện text; `capture_view` kế thừa kiểm tên / thư mục của US-8, ảnh xoá ngay; ghi chú ≤ 500 |
| R3 | Kỹ thuật | `write_image` thật chậm / khác giả lập; ảnh lớn | Trần 5 MiB extension + 8 MiB server; `read_timeout` 60 s; kiểm chữ ký PNG; giới hạn 10 s / lần |

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T901 `capture_view` (extension + test) | S (~0.75h) |
| 2 | T902 `ViewReviewService` + prompt | M (~1h) |
| 3 | T903 route + RateLimiter + max_bytes | M (~1.5h) |
| 4 | T904 `specDiff` + vitest | S (~0.5h) |
| 5 | T905 UI `ViewReview` | M (~1.5h) |
| 6 | T906 tài liệu | S (~0.5h) |

Tổng ~5.75h, 6 việc → không tách. Sau T903 đã có đường chạy cầu nối giả lập → server → Claude giả; T904–T905 nối UI.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-9.1 | test route (ảnh + spec + ghi chú gửi AI; trả explanation, spec, image_base64); vitest `specDiff`; Playwright mock → ảnh, giải thích, bảng |
| AS-9.2 | Playwright: "Áp dụng" → ô "Rộng" trong form đổi theo đề xuất, không có request `/sketchup/build` |
| AS-9.3 | Playwright: "Bỏ qua" → khối đề xuất biến mất, form giữ nguyên |
| AS-9.4 | test route 422 (không có `spec`); Playwright mock 422 |
| AS-9.5 | Playwright: status giả chưa kết nối → nút `disabled` + gợi ý |
| AS-9.6 | test extension `empty_model`; test route 409 |
| AS-9.7 | test service `configured?`; test route 503, cầu nối giả không nhận lệnh; Playwright mock 503 |
| AS-9.8 | test route: lần hai trong 10 s → 429; test `RateLimiter` với đồng hồ giả |
| AS-9.9 | test extension (tên xấu, quá lớn, thư mục chụp rỗng sau lệnh, cả khi lỗi); test route ảnh không phải PNG → 502 |

## Quyết định (thay câu hỏi — chủ dự án giao làm không dừng)

Xem spec mục 9.6 (D13–D19): lệnh riêng `capture_view` kế thừa `ExportModel`; 1280 × 720, trần 5 / 8 MiB; ảnh không giữ (xoá ngay); một lần gọi AI, spec sai → 422; Áp dụng = nạp form, không lưu / dựng; chống prompt injection bằng schema + SpecValidator; 1 lần / 10 s.
