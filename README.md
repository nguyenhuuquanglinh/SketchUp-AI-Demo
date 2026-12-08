# SketchUp-AI-Demo — AI Furniture

Mô tả nội thất bằng lời ("tủ áo 3 cánh 1m5, khoang giữa 2 hộc kéo") → Claude điền thông số → SketchUp dựng mô hình 3D, mỗi tấm ván là một component.

Hỗ trợ: tủ quần áo, tủ bếp dưới, tủ bếp trên, kệ sách, giường.

Tài liệu: [docs-AI/01 – phân tích khả thi](docs-AI/01-phan-tich-kha-thi-ai-sketchup.md) · [docs-AI/02 – plan và kiến trúc](docs-AI/02-plan-base-code-ai-tu.md)

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| `extension/` | SketchUp extension (Ruby). `core/` là Ruby thuần, dùng chung với server |
| `ui/` | Giao diện React + Vite + TypeScript, chạy trong `UI::HtmlDialog` |
| `server/` | Backend Sinatra gọi Claude API |
| `shared/schema/` | JSON schema `FurnitureSpec` dùng chung cho cả 3 phía |

## Yêu cầu

- SketchUp **Pro** desktop 2024 trở lên (bản Free / Go không chạy được extension)
- Node.js 20+ (build UI)
- Ruby 3.2+ cho server (`brew install ruby` trên macOS; Ruby hệ thống 2.6 chỉ đủ chạy test của extension)

## Chạy

```bash
# 1. Test phần lõi (không cần SketchUp)
cd extension && rake test

# 2. Build UI vào extension/ai_cabinet/html
cd ui && npm install && npm run build

# 3. Backend
cd server && bundle install
ant auth login            # hoặc: cp .env.example .env rồi điền ANTHROPIC_API_KEY
bundle exec ruby app.rb   # http://localhost:4567

# 4. Cài vào SketchUp (sau khi đã mở SketchUp ít nhất 1 lần)
cd extension && rake "link[2026]"   # đổi 2026 theo bản SketchUp
# Mở SketchUp → Extensions → AI Furniture → Mở trình tạo nội thất…
```

### Dev

- UI có hot reload trong SketchUp: `cd ui && npm run dev`, rồi `cd extension && rake dev_on` và mở lại dialog. Tắt bằng `rake dev_off`.
- UI trên trình duyệt (không cần SketchUp): `npm run dev` rồi mở http://localhost:5173. Xem trước chạy qua backend, nút "Dựng" chỉ ghi log.
- Nạp lại code Ruby không cần khởi động lại SketchUp: gõ `AICabinet.reload` trong Ruby Console.
- Đóng gói: `cd extension && rake package` → `dist/ai_cabinet-<version>.rbz`.
- Test server: `cd server && bundle exec ruby -Itest test/design_service_test.rb`.

### Thêm loại nội thất mới

1. Thêm giá trị vào `type.enum` trong `shared/schema/furniture_spec.schema.json` (và object tham số nếu cần), rồi chạy `npm run gen:types` trong `ui/`.
2. Thêm mặc định vào `Core::Defaults::BY_TYPE` và ràng buộc vào `Core::SpecValidator`.
3. Viết generator có `.call(spec) → [Panel]`, đăng ký vào `Core::FurnitureFactory::REGISTRY`, kèm test.
4. Bổ sung quy ước kích thước cho AI trong `server/lib/prompt.rb`.
