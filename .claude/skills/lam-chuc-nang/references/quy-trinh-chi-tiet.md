# Quy trình chi tiết — bối cảnh kỹ thuật của AI Furniture

Đọc khi bắt đầu B3, hoặc khi chưa chắc code nên đặt ở đâu.

## Kiến trúc cần nhớ

```
React + Vite (ui/, :5173) → Sinatra API (server/, :4567, Docker) → Claude API + Postgres 16
                                     │ TCP 127.0.0.1:9876 + token
                                     ▼
                     Extension SketchUp ai_cabinet (extension/ai_cabinet/)
```

- AI chỉ điền JSON `FurnitureSpec` (`shared/schema`). Mọi tính toán kích thước nằm trong `extension/ai_cabinet/core/`
  (Ruby thuần, không gọi SketchUp): Defaults → SpecValidator → generators → `Panel`.
- Builder dựng mỗi tấm thành một component trong một group, tất cả trong **một** `start_operation` (một lần Undo).
- Cầu nối chỉ nhận lệnh trong `Commands::ALL` (whitelist). Lệnh mới = thêm vào whitelist + router + test.
- SketchUp API chạy trên main thread, đơn vị nội bộ là inch (`.mm` / `.to_mm`). Tra trong `docs-AI/sketchup-ruby-api/`.

## Đặt code ở đâu

| Loại thay đổi | Chỗ đặt | Test |
|---|---|---|
| Tính toán (cut list, BOM, kích thước, quy tắc xưởng) | `extension/ai_cabinet/core/` | test Ruby thuần trong `extension/test/` |
| Dựng hình trong SketchUp | builder; API mới → bổ sung `extension/test/support/fake_sketchup.rb` | test builder với fake SketchUp |
| Lệnh cầu nối mới | `bridge/commands.rb` + router | `bridge_commands_test.rb`, `bin/fake_bridge.rb` |
| API / DB | `server/` (Sinatra + Sequel), migration mới | test của server/ |
| UI | `ui/` | playwright ở B4 |

README có các mục hướng dẫn "Thêm loại nội thất", "Thêm lệnh cầu nối", "Thêm bảng DB" — làm theo thay vì tự nghĩ cách mới.

## Skill gọi ở từng bước

| Bước | Skill / agent | Ghi chú |
|---|---|---|
| B1 | `superpowers:writing-plans` | Thêm mục rủi ro + ước lượng S/M/L |
| B3 | `superpowers:subagent-driven-development` (≥ 5 việc) hoặc `superpowers:executing-plans` | Mỗi việc: `superpowers:test-driven-development` |
| B3 | context7 | Tra thư viện ngoài (Sinatra, React, gem xlsx…) trước khi dùng, vì API thư viện hay đổi theo phiên bản |
| B3 kẹt | `superpowers:systematic-debugging` | Sau 3 lần thử một lỗi |
| B4 | `superpowers:verification-before-completion`; playwright cho UI | |
| B5 | `feature-dev:code-reviewer`; `tdx-techlead:techlead-deep-code-review` khi chạm bridge/token/mạng | |
| B5 | `superpowers:receiving-code-review` | Đánh giá góp ý, không làm theo máy móc |

## Kích thước commit

Một việc trong tasks.md ≈ một commit. Message dạng `feat(<phạm vi>): <việc> [US-x]`, tiếng Anh ngắn như lịch sử repo.
Commit kèm `[x]` trong tasks.md để trạng thái nằm trong git, không nằm trong trí nhớ phiên chat.
