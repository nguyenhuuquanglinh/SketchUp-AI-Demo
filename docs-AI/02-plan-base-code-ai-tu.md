# Plan và base code: AI tạo nội thất (tủ, giường, kệ…) trong SketchUp

> **Đã được thay thế** bởi [03 – thiết kế Docker + cầu nối](03-thiet-ke-docker-bridge.md) và [04 – plan triển khai](04-plan-implement-docker-bridge.md). UI không còn nhúng vào HtmlDialog bằng file://, cũng không còn gọi Ruby qua `window.sketchup`. Giờ UI chạy trên trình duyệt và gọi backend; backend chuyển lệnh sang SketchUp qua cầu nối TCP. Tài liệu này chỉ giữ lại để tham khảo phần lõi (generator, spec).

- Ngày: 2026-12-08
- Trạng thái: **Base code đã dựng** (bước 1–8 bên dưới), chưa chạy thử trong SketchUp thật
- Liên quan: [01-phan-tich-kha-thi-ai-sketchup.md](01-phan-tich-kha-thi-ai-sketchup.md)

## Các quyết định đã chốt

| Câu hỏi | Chốt |
|---|---|
| Backend | **Sinatra** (Ruby ≥ 3.2) |
| UI | **React + Vite + TypeScript** |
| Phạm vi nội thất | **Nhiều loại**: tủ quần áo, tủ bếp dưới, tủ bếp trên, kệ sách, giường. Kiến trúc mở để thêm loại mới. |
| SketchUp | Chưa cài. Phần lõi test được không cần SketchUp. |

---

## 1. Phân tích yêu cầu

Người dùng mô tả món nội thất bằng lời. AI hiểu yêu cầu, và SketchUp dựng mô hình 3D hoàn chỉnh.

### 1.1. Nội thất = tập hợp tấm ván

| Loại | Chi tiết sinh ra |
|---|---|
| Tủ (áo, bếp dưới, bếp trên, kệ sách) | Hông trái/phải, nóc, đáy, hậu, len chân, vách chia khoang, đợt, đợt cố định, cánh, mặt hộc kéo, mặt bàn (tủ bếp dưới) |
| Giường | Đầu giường, cuối giường, 2 thành, 2 thanh đỡ, nan phản, đà giữa + chân giữa (giường ≥ 1m4), khối nệm (tùy chọn) |

### 1.2. AI không vẽ, AI chỉ điền thông số

```
"tủ áo 3 cánh 1m5, khoang giữa 2 hộc kéo"
        │  Claude (structured outputs, JSON schema)
        ▼
FurnitureSpec (JSON)                 ← AI chỉ làm bước này
        │  Ruby core: Defaults → SpecValidator → Generator (tất định, có unit test)
        ▼
[Panel{name, role, x,y,z, size_x,size_y,size_z, material}]
        │  Ruby + SketchUp API
        ▼
1 Group, mỗi tấm là 1 Component, 1 bước Undo
```

Spec sai ràng buộc (ví dụ quá rộng, hộc kéo vượt lòng tủ) sẽ được server gửi danh sách lỗi lại cho Claude để sửa 1 lần.

### 1.3. FurnitureSpec

Schema: [`shared/schema/furniture_spec.schema.json`](../shared/schema/furniture_spec.schema.json), đơn vị mm.

```json
{
  "type": "wardrobe",
  "name": "Tủ áo 3 cánh",
  "material": { "name": "Gỗ sồi", "color": "#C8A165", "thickness": 18, "back_thickness": 6, "door_thickness": 18 },
  "cabinet": {
    "width": 1500, "height": 2200, "depth": 600, "plinth_height": 80, "countertop": false,
    "sections": [
      { "width_ratio": 1, "shelves": 4, "doors": 1, "drawers": 0, "drawer_height": 180 },
      { "width_ratio": 2, "shelves": 1, "doors": 2, "drawers": 2, "drawer_height": 180 }
    ]
  },
  "bed": null
}
```

Giường dùng `"cabinet": null` và điền `"bed": {mattress_width, mattress_length, frame_height, headboard_height, footboard_height, slat_count, show_mattress}`.

---

## 2. Ràng buộc về "framework Ruby"

- **Bên trong SketchUp không chạy được Rails hay Sinatra.** Extension chạy trên bản Ruby nhúng sẵn, chỉ ở luồng chính, không dùng gem ngoài.
- **Sinatra chạy ở backend**: giữ thông tin đăng nhập Claude, nhận mô tả từ UI và trả về spec.
- **Không gọi HTTP từ Ruby trong SketchUp** (sẽ treo giao diện). UI (JS) gọi backend bằng `fetch`.
- Phần lõi (`extension/ai_cabinet/core/`) là Ruby thuần, **dùng chung cho cả extension và server**. Server kiểm tra spec bằng đúng code mà extension dùng để dựng.

---

## 3. Kiến trúc

```
┌───────────────────────── SketchUp (desktop) ─────────────────────────┐
│  UI::HtmlDialog                                                      │
│  ┌───────────────────────────┐  sketchup.preview / build(json) ┌──────────────────────┐
│  │ React + Vite + TS          │ ──────────────────────────────▶ │ Ruby extension        │
│  │ • Chat mô tả               │ ◀────────────────────────────── │ • Core: Defaults,     │
│  │ • Form thông số            │   AICabinetBridge.receive(...)  │   Validator, Generator│
│  │ • Hình chiếu + bảng chi tiết│                                 │ • FurnitureBuilder    │
│  └─────────────┬─────────────┘                                  └──────────────────────┘
└────────────────┼──────────────────────────────────────────────────────┘
                 │ fetch
        ┌────────▼─────────┐  structured outputs    ┌──────────────┐
        │ Sinatra :4567     │ ─────────────────────▶ │ Claude API    │
        │ /api/design       │ ◀───────────────────── │ claude-opus-5-5│
        │ /api/validate     │      FurnitureSpec     └──────────────┘
        │ /api/defaults     │
        └──────────────────┘
```

---

## 4. Cấu trúc thư mục (đã tạo)

```
AI-Thietke/
├── docs-AI/                          # Tài liệu phân tích, plan
├── shared/schema/furniture_spec.schema.json   # Nguồn duy nhất của schema
├── extension/                        # SketchUp extension (Ruby)
│   ├── ai_cabinet.rb                 # Loader: đăng ký SketchupExtension
│   ├── ai_cabinet/
│   │   ├── main.rb                   # Menu Extensions → AI Furniture, toolbar, AICabinet.reload
│   │   ├── version.rb
│   │   ├── core/                     # Ruby thuần, KHÔNG gọi SketchUp API
│   │   │   ├── panel.rb
│   │   │   ├── defaults.rb           # Mặc định theo loại + deep merge
│   │   │   ├── spec_validator.rb     # Ràng buộc kích thước, số đợt/cánh/hộc
│   │   │   ├── furniture_factory.rb  # REGISTRY loại → generator
│   │   │   └── generators/
│   │   │       ├── cabinet_generator.rb   # wardrobe, kitchen_base, kitchen_wall, bookshelf
│   │   │       └── bed_generator.rb
│   │   ├── sketchup/
│   │   │   ├── furniture_builder.rb  # Panel → Component; start/commit/abort_operation
│   │   │   └── materials.rb
│   │   ├── ui/dialog.rb              # HtmlDialog + callback JS↔Ruby
│   │   └── html/index.html           # (build) UI React gộp 1 file
│   ├── test/                         # Minitest: core + builder với SketchUp giả lập
│   └── Rakefile                      # test, link, dev_on/dev_off, ui, package
├── ui/                               # React + Vite + TS
│   └── src/{App.tsx, bridge/, api/, components/, types/}
└── server/                           # Sinatra
    ├── app.rb, config.ru, Gemfile, .env.example
    ├── lib/{design_service.rb, prompt.rb}
    └── test/design_service_test.rb   # Claude giả lập
```

---

## 5. Công nghệ

| Phần | Chọn | Ghi chú |
|---|---|---|
| Extension | Ruby nhúng trong SketchUp, không gem | `UI::HtmlDialog`, `Sketchup::Entities#add_face` + `Face#pushpull`, `add_instance`, `start_operation` |
| UI | React 19 + Vite + TypeScript | `vite-plugin-singlefile` gộp JS/CSS vào 1 file vì HtmlDialog nạp bằng `file://` |
| Kiểu TS | `json-schema-to-typescript` sinh từ schema chung | `npm run gen:types` |
| Backend | Sinatra 4 + Puma, Ruby ≥ 3.2 | Gem `anthropic` cần Ruby ≥ 3.2 |
| AI | Claude `claude-opus-5-5`, structured outputs (`output_config.format` = JSON schema), effort `medium`, server-side fallback khi bị từ chối, cache system prompt | Model và effort đổi được qua `.env` |
| Test | Minitest | Lõi: 16 test. Builder với SketchUp giả lập: 6 test. Server: 3 test với Claude giả lập |

---

## 6. Các bước

| # | Việc | Trạng thái |
|---|---|---|
| 1 | Monorepo, `.gitignore`, schema chung | ✅ |
| 2 | Core Ruby: defaults, validator, generator tủ và giường | ✅ `rake test` xanh |
| 3 | Builder SketchUp: component, group, 1 bước Undo, vật liệu | ✅ test giả lập. ⏳ chưa chạy trong SketchUp thật |
| 4 | Loader, menu, toolbar, `rake link` | ✅ ⏳ chưa chạy trong SketchUp thật |
| 5 | UI React: form, xem trước (hình chiếu + bảng chi tiết), cầu nối | ✅ build OK |
| 6 | Backend Sinatra `/api/design` + Claude | ✅ code xong. ⏳ cần Ruby ≥ 3.2 để chạy |
| 7 | Chat trong UI: mô tả → spec → xem trước → dựng; tin nhắn sau sửa spec hiện tại | ✅ |
| 8 | `rake package` → `.rbz` | ✅ |

### Giai đoạn 2 (chưa làm)
- Hộp ngăn kéo đầy đủ (thành, đáy, hậu), tay nắm, bản lề dạng component.
- Thêm loại: tủ giày, bàn học, tủ đầu giường, giường có ngăn kéo.
- Xem trước 3D (react-three-fiber).
- Chụp ảnh view gửi lại cho AI để tự sửa.
- MCP server để điều khiển từ Claude Desktop / Claude Code.
- Xuất bản vẽ 2D bằng LayOut, xuất cut list.

---

## 7. Open source tham khảo

| Dự án | Đã áp dụng gì |
|---|---|
| [tbleicher/sketchup-react-demo](https://tbleicher.github.io/sketchup-react-demo) | Cách nhúng React vào HtmlDialog và cầu nối Ruby↔JS. Chuyển từ Create React App sang Vite + single file |
| [SketchUp/htmldialog-examples](https://github.com/SketchUp/htmldialog-examples) | Mẫu `add_action_callback` / `execute_script` |
| [zinin/sketchup-mcp2](https://github.com/zinin/sketchup-mcp2), [mhyrr/sketchup-mcp](https://pypi.org/project/sketchup-mcp/) | Hướng MCP cho giai đoạn 2. **Không** copy công cụ `eval_ruby` (chạy code tùy ý, không xác thực) |
| [darwin/supex](https://github.com/darwin/supex) | Ý tưởng nạp lại code khi dev → `AICabinet.reload` |
| [OpenCutList](https://opencollective.com/lairdubois-opencutlist-sketchup-extension) | Mỗi tấm ván là 1 component có tên và vật liệu, để cut list đọc được |
