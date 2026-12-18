# Tasks: AI Furniture – giai đoạn 2 (từ mô hình đến sản xuất)
> AI生成要確認 — bản nháp, chủ dự án duyệt trước khi giao. Nguồn: spec.md v0.6 + plan.md · tdx-pm:pm-tasks · 2026-12-09

## Cách đọc

- **Định dạng:** `- [ ] T### [P?] [US-x] việc — file (FR/AS)`.
  - `[P]` = làm song song được với việc liền trước (khác file, không phụ thuộc).
  - Mọi việc đều gắn nhãn story, kể cả phần nền, để `/lam-chuc-nang <US-x>` đọc được.
- **Phần nền gộp vào US-1.** Phần nền chung (khối `production`, `Panel.edges` / `cut`) được gắn `[US-1]`, vì US-1 là story đầu tiên cần nó.
  - Pipeline chuẩn có phase "Foundational" riêng, nhưng skill làm theo từng story nên mình gộp vào US-1.
  - Vì vậy US-2, US-3, US-6 phụ thuộc US-1.
- **TDD:** mỗi việc viết test trước rồi mới code; file test ghi cạnh file code. `/lam-chuc-nang` đánh `[x]` cùng commit của việc.
- **Đánh số:** mỗi story ≤ 8 việc (ngưỡng tách story của skill). ID của mỗi story bắt đầu từ T`<story>`01 để dễ chèn thêm.

---

## US-0 (P0, tiên quyết) – Kiểm chứng lệnh gửi SketchUp
**Mục tiêu:** chứng minh lệnh dựng khớp đầu vào khi chưa có SketchUp Pro.
**Kiểm độc lập:** `make test` có test đối chiếu cho 5 loại hiện có. `make bridge-fake` rồi dựng từ web thì ra file nhật ký; `make verify-log FILE=…` báo đạt.

- [x] T001 [US-0] `CallLog` trong SketchUp giả lập: ghi theo thứ tự `start/commit/abort_operation`, `add_group`, `definitions.add`, `add_face`, `pushpull`, `add_instance` (kèm translation), `material=`, `name=`, `set_attribute`, `transform!`; số đo đổi sang mm; `Model#call_log` — `extension/test/support/fake_sketchup.rb`, test `extension/test/call_log_test.rb` (FR-01, AS-0.2)
- [x] T002 [US-0] `BuildVerifier.verify(log, spec)`: ghép tấm trong log với `FurnitureFactory` theo tên, so vị trí, kích thước, vật liệu (≤ 0,5 mm); báo thiếu, thừa, lệch; đếm đúng 1 cặp start/commit — `extension/test/support/build_verifier.rb`, test các ca lệch làm tay `extension/test/build_verifier_test.rb` (FR-02, AS-0.3, AS-0.4)
- [x] T003 [US-0] Test đối chiếu cho mọi `Catalog.types`: spec mặc định + ≥ 1 spec biên; ca lỗi giữa chừng (stub `pushpull` ném lỗi) → có `abort`, không `commit`; assert tên tấm không trùng trong một món — `extension/test/build_verification_test.rb` (FR-02, AS-0.4, AS-0.5)
- [x] T004 [US-0] Cầu nối giả lập ghi nhật ký mỗi lần `build_furniture`: `tmp/bridge-logs/<thời-gian>-<tên>.json` (lệnh + params + call log) và `.txt` (bảng dễ đọc), in đường dẫn ra console; thêm `tmp/` vào `.gitignore` — `bin/fake_bridge.rb`, `extension/test/support/build_log_writer.rb`, test `extension/test/build_log_writer_test.rb` (FR-01, AS-0.1, AS-0.2)
- [x] T005 [US-0] Lệnh đối chiếu một file nhật ký: `bin/verify_build_log.rb` + target `make verify-log FILE=…` (lấy spec từ params trong log, in đạt/không đạt từng tấm) — `bin/verify_build_log.rb`, `Makefile` (AS-0.1, AS-0.3)
- [x] T006 [P] [US-0] Thông báo lỗi tiếng Việt cho 3 ca (cầu nối tắt, sai token, không có model) ở server; UI hiện lỗi và không treo nút dựng; test route: spec gửi cho `SketchupClient` khi dựng = spec `/preview` trả về cho cùng đầu vào — `server/lib/ai_furniture/services/sketchup_client.rb`, `server/lib/ai_furniture/routes/sketchup.rb`, `ui/src/components/BuiltFurniture.tsx`, test `server/test/sketchup_client_test.rb`, `server/test/routes/sketchup_routes_test.rb` (FR-03, AS-0.1, AS-0.6)
- [x] T007 [P] [US-0] Tài liệu giới hạn của giả lập + danh sách kiểm tra tay khi có SketchUp Pro; README thêm mục "Kiểm chứng lệnh dựng" — `docs-AI/kiem-tra-tay-sketchup-pro.md`, `README.md` (FR-04)
- [x] T008 [P] [US-0] Chặn cú pháp Ruby mới trong lõi: target `make check-core-syntax` chạy `/usr/bin/ruby -c` (Ruby hệ thống) trên `extension/ai_cabinet/core/**/*.rb` và `bin/*.rb`; không có `/usr/bin/ruby` thì in cảnh báo và bỏ qua — `Makefile` (rủi ro R5)

**Checkpoint:** đối chiếu xanh cho 5 loại cũ; từ đây mọi thay đổi generator đều được bộ đối chiếu canh.

## US-1 (P0) – Bảng cắt ván và bảng kê vật tư (gồm phần nền chung)
**Mục tiêu:** từ thông số ra được bảng cắt dùng được tại xưởng và xuất được CSV / Excel.
**Kiểm độc lập:** xem trước một tủ áo → tab "Bảng cắt" có dòng gộp, tổng m², mét chỉ, cảnh báo vượt khổ; tải CSV và .xlsx mở được bằng Excel.

- [x] T101 [US-1] **Nền:** `ProductionDefaults` (vật liệu MDF thường 17 và MDF lõi xanh 17, khổ 2440 × 1220, hậu 6, `door_gap` 3, `drawer_slide_gap` 13, `drawer_slide_length` 350, `edge_banding` "exposed"); `Defaults` thêm khối `production`, `material.sheet_length/sheet_width`, `notes` — `extension/ai_cabinet/core/production_defaults.rb`, `core/defaults.rb`, test `extension/test/defaults_test.rb` (FR-12, FR-15b)
- [x] T102 [US-1] **Nền:** `SpecValidator` kiểm các trường mới (`production.*`, khổ ván); schema JSON + kiểu TS — `core/spec_validator.rb`, `shared/schema/furniture_spec.schema.json`, `ui/src/types/furniture-spec.ts`, test `extension/test/spec_validator_test.rb` (FR-12, FR-15)
- [x] T103 [US-1] **Nền:** `CabinetGenerator` lấy khe hở cánh từ `spec['production']` thay cho hằng `DOOR_GAP`; test hồi quy: một spec cũ (không có `production`) cho ra đúng danh sách tấm như trước giai đoạn 2 — `core/generators/cabinet_generator.rb`, test `extension/test/furniture_factory_test.rb` (FR-14, FR-15b, R1)
- [x] T104 [US-1] **Nền:** `Panel` thêm `edges` (`:front`/`:all`/không) và `cut` (mặc định true, tương thích `Panel.new` 9 tham số); generator gán `edges` theo vai trò; nệm `cut: false`; `to_h` xuất thêm 2 trường — `core/panel.rb`, `core/generators/cabinet_generator.rb`, `core/generators/bed_generator.rb`, test `extension/test/panel_test.rb` (FR-06, FR-10)
- [x] T105 [US-1] `CutList.call(spec, panels)`: lọc (nệm, `countertop`, `solid_wood` → mục riêng "Gỗ thanh"), kích thước cắt dài ≥ rộng, map vật liệu thực, dán cạnh, gộp theo khoá, tên "Hông × 2", cảnh báo vượt khổ, tổng m² theo vật liệu + dày, tổng mét chỉ. Test bất biến + **test theo công thức tay** cho tủ áo 3 cánh 2 hộc kéo (số tính tay ghi thẳng trong test) — `extension/ai_cabinet/core/cut_list.rb`, test `extension/test/cut_list_test.rb` (FR-05..08, FR-10, AS-1.1, AS-1.2, AS-1.6, AS-1.7, AS-1.8)
- [x] T106 [US-1] `/api/v1/preview` trả thêm `cut_list`; spec sai thì vẫn trả lỗi như cũ — `server/lib/ai_furniture/routes/core.rb`, test `server/test/routes/core_routes_test.rb` (FR-05, AS-1.4)
- [x] T107 [US-1] Xuất file: thêm gem `caxlsx`; `CutListExport.to_csv` (UTF-8 có BOM) / `to_xlsx` (sheet "Bảng cắt", "Tổng hợp", "Gỗ thanh"); route `POST /api/v1/cut-list/export?format=` và `GET /api/v1/designs/:id/cut-list?format=` — `server/Gemfile`, `server/lib/ai_furniture/services/cut_list_export.rb`, `server/lib/ai_furniture/routes/cut_list.rb`, `server/app.rb`, test `server/test/cut_list_export_test.rb`, `server/test/routes/cut_list_routes_test.rb` (FR-09, AS-1.3, AS-1.5)
- [x] T108 [US-1] UI tab "Bảng cắt": bảng gộp, tổng hợp, dòng vượt khổ tô màu, mục "Mặt bàn" và "Gỗ thanh", nút CSV / Excel; cập nhật khi đổi thông số; mở được từ thiết kế đã lưu; README mục "Bảng cắt ván" (quy ước dài/rộng, dán cạnh, cách xuất) — `ui/src/components/CutListPanel.tsx`, `ui/src/components/PreviewPanel.tsx`, `ui/src/api/client.ts`, `ui/src/types/index.ts`, `ui/src/styles.css`, `README.md` (AS-1.1..1.5)

**Checkpoint (MVP 1):** mô tả → xem trước → bảng cắt → file Excel. Demo được cho xưởng.

## US-2 (P0) – Thông số riêng của từng xưởng
**Mục tiêu:** nhiều xưởng; thiết kế, bảng cắt và AI theo xưởng đang dùng; thiết kế cũ không đổi.
**Kiểm độc lập:** tạo "Xưởng A" khe cánh 4 mm, chọn làm xưởng đang dùng → tủ mới có cánh hẹp hơn 1 mm/khe so với xưởng mặc định; mở lại thiết kế cũ vẫn như trước.

- [x] T201 [US-2] Migration 002: bảng `workshops` (unique `name`, partial unique index `is_active`), seed "Xưởng mặc định" từ `ProductionDefaults`, `designs.workshop_id` (backfill → NOT NULL, FK RESTRICT), chép `production` của xưởng mặc định vào spec thiết kế cũ còn thiếu — `server/db/migrations/002_create_workshops.rb`, test `server/test/migration_002_test.rb` (FR-11, FR-14, FR-15b)
- [x] T202 [US-2] `WorkshopValidator` (dày > 0 và ≤ 50, khổ > 0, khe ≥ 0, ray là bội 50 trong 250–650, đúng 1 vật liệu mặc định, tên vật liệu và tên xưởng không trùng; lỗi theo từng trường) + `WorkshopRepository` (CRUD, `active`, `activate`, `delete(id, move_to:)` trong transaction) — `server/lib/ai_furniture/validators/workshop_validator.rb`, `server/lib/ai_furniture/repositories/workshop_repository.rb`, test `server/test/workshop_validator_test.rb`, `server/test/workshop_repository_test.rb` (FR-11, FR-15, AS-2.8, AS-2.9)
- [x] T203 [US-2] Routes xưởng: `GET/POST /workshops`, `GET /workshops/active`, `PATCH/DELETE /workshops/:id` (409 khi còn thiết kế mà không có `move_to`, hoặc là xưởng cuối), `POST /workshops/:id/activate` — `server/lib/ai_furniture/routes/workshops.rb`, `server/app.rb`, test `server/test/routes/workshops_routes_test.rb` (FR-11, AS-2.1, AS-2.2, AS-2.8, AS-2.9)
- [x] T204 [US-2] `WorkshopProfile.apply(spec, workshop)`: ghi đè `production` + chọn vật liệu theo xưởng; vật liệu lạ → vật liệu mặc định + `notes`. Áp cho mọi request **không có `design_id`** ở `/preview`, `/design`, `/cut-list/export`, `/sketchup/build`; có `design_id` thì dùng spec đã lưu. Test: spec mặc định từ `/catalog` + Xưởng A khe 4 mm → cánh theo 4 mm — `server/lib/ai_furniture/services/workshop_profile.rb`, `server/lib/ai_furniture/routes/core.rb`, `server/lib/ai_furniture/routes/design.rb`, `server/lib/ai_furniture/routes/cut_list.rb`, `server/lib/ai_furniture/routes/sketchup.rb`, test `server/test/workshop_profile_test.rb`, `server/test/routes/core_routes_test.rb` (FR-13, AS-2.3, AS-2.4, AS-2.6)
- [x] T205 [US-2] AI theo xưởng: system prompt bỏ vật liệu cố định, thêm quy tắc "chọn trong danh sách xưởng; bếp / nơi ẩm → vật liệu ghi chú chống ẩm"; danh sách vật liệu và thông số xưởng đưa vào **user message** — `server/lib/ai_furniture/services/prompt.rb`, `server/lib/ai_furniture/services/design_service.rb`, test `server/test/design_service_test.rb` (client giả) (FR-13, AS-2.5, AS-2.6)
- [x] T206 [US-2] Thiết kế gắn xưởng: `POST /designs` lưu `workshop_id` của xưởng đang dùng; danh sách thiết kế lọc theo xưởng; sửa xưởng không đổi spec đã lưu; UI gửi `design_id` khi xem trước / xuất / dựng một thiết kế đã lưu (`ui/src/App.tsx`, `ui/src/api/client.ts`) — `server/lib/ai_furniture/repositories/design_repository.rb`, `server/lib/ai_furniture/routes/designs.rb`, test `server/test/design_repository_test.rb`, `server/test/routes/designs_routes_test.rb` (FR-14, AS-2.7)
- [x] T207 [US-2] Test tổng hợp AS-2.4 / AS-2.7: cùng một spec ở hai xưởng khe 3 và 4 mm → kích thước cánh khác nhau trong bảng cắt **và** trong params lệnh dựng; sửa xưởng sau khi lưu → thiết kế giữ nguyên — `server/test/workshop_flow_test.rb` (AS-2.4, AS-2.7)
- [x] T208 [US-2] UI xưởng: tên xưởng đang dùng luôn hiện trên thanh trên cùng, chọn xưởng; trang quản lý (danh sách, form tạo/sửa với bảng vật liệu, xoá kèm chọn chuyển thiết kế, hiện lỗi theo trường); README mục "Thông số xưởng" — `ui/src/components/WorkshopSwitcher.tsx`, `ui/src/components/WorkshopManager.tsx`, `ui/src/App.tsx`, `ui/src/api/client.ts`, `ui/src/types/index.ts`, `README.md` (AS-2.1..2.3, AS-2.8, AS-2.9)

**Checkpoint (MVP 2 = hết P0):** mọi thứ theo xưởng; bảng cắt đúng thông số xưởng.

## US-6 (P1, ngay sau US-2) – Gợi ý phương án theo kích thước phòng
**Mục tiêu:** nhập kích thước chỗ đặt → 3 phương án để chọn → chốt kích thước rồi mới dựng.
**Kiểm độc lập:** nhập "tủ áo tường 2m4, trần 2m7, sâu 60" → 3 thẻ phương án hợp lệ; chọn một → thành thiết kế đang làm; cầu nối giả lập không nhận lệnh nào cho tới khi bấm dựng.

- [x] T601 [US-6] `DesignOptionsService`: một lần gọi Claude, structured output `{options: [{title, reason, spec}]}` ≤ 3; áp xưởng + `FurnitureFactory`; loại phương án không hợp lệ hoặc vượt kích thước phòng; < 2 phương án thì gửi lỗi cho AI sửa một lần; phòng quá nhỏ → lỗi có lý do — `server/lib/ai_furniture/services/design_options_service.rb`, `server/lib/ai_furniture/services/prompt.rb`, test `server/test/design_options_service_test.rb` (client giả) (FR-22, FR-23, AS-6.1, AS-6.2, AS-6.5)
- [x] T602 [US-6] Route `POST /api/v1/design/options` `{prompt, room}` → `options[]` kèm `panels`, `bounds_mm`; không lưu DB, không gọi `SketchupClient`; validate `room` (tường bắt buộc, số dương) — `server/lib/ai_furniture/routes/design.rb`, test `server/test/routes/design_options_routes_test.rb` (FR-22, FR-24, AS-6.4)
- [x] T603 [US-6] UI `OptionsPicker`: form kích thước phòng cạnh ô chat, 3 thẻ phương án (tên, lý do, hình chiếu thu nhỏ, kích thước tổng), nút "Chọn" → spec hiện tại; báo lỗi AS-6.5 — `ui/src/components/OptionsPicker.tsx`, `ui/src/components/PreviewPanel.tsx` (tách phần vẽ hình chiếu dùng lại), `ui/src/App.tsx`, `ui/src/api/client.ts`, `ui/src/types/index.ts` (FR-24, AS-6.1, AS-6.3)
- [x] T604 [P] [US-6] README: mục "Gợi ý phương án theo kích thước phòng" — `README.md`

## US-3 (P1) – Cấu tạo chi tiết hơn
**Mục tiêu:** hộc kéo có hộp đầy đủ; bảng vật tư có phụ kiện.
**Kiểm độc lập:** tủ có 2 hộc + 3 cánh → mỗi hộc có mặt, 2 thành, hậu, đáy; vật tư có ray 350 × 2 cặp, bản lề theo chiều cao cánh, tay nắm 5.

- [x] T301 [US-3] Hộp hộc kéo trong `CabinetGenerator`: 2 thành, hậu, đáy (cả hộp dùng ván thân, hậu 6 mm chỉ cho hậu tủ áp tường — chủ dự án duyệt 2026-12-11); rộng = lòng khoang − 2 × khe ray; cao = cao hộc − 40; sâu = `drawer_slide_length` (lòng không đủ → bội 50 vừa nhất + `notes`); dán cạnh: không — `core/generators/cabinet_generator.rb`, test `extension/test/drawer_box_test.rb` (FR-16, AS-3.1)
- [x] T302 [US-3] `Hardware.call(spec, panels)`: bản lề theo chiều cao cánh (≤ 900: 2; ≤ 1500: 3; ≤ 2000: 4; > 2000: 5), ray 1 cặp/hộc kèm chiều dài, tay nắm 1/cánh + 1/mặt hộc — `extension/ai_cabinet/core/hardware.rb`, test `extension/test/hardware_test.rb` (FR-17, AS-3.2, AS-3.3)
- [x] T303 [US-3] `/preview` trả `hardware`; file xuất thêm sheet / mục "Phụ kiện"; phụ kiện không vào bảng cắt — `server/lib/ai_furniture/routes/core.rb`, `server/lib/ai_furniture/services/cut_list_export.rb`, test `server/test/cut_list_export_test.rb`, `server/test/routes/core_routes_test.rb` (AS-3.4)
- [x] T304 [US-3] Bộ đối chiếu US-0 có thêm ca tủ có hộc kéo (hộp hộc được dựng và khớp) — `extension/test/build_verification_test.rb` (AS-3.1, AS-0.5)
- [x] T305 [US-3] UI bảng "Phụ kiện" dưới bảng cắt — `ui/src/components/HardwareList.tsx`, `ui/src/components/CutListPanel.tsx`, `ui/src/types/index.ts` (AS-3.2, AS-3.3)

## US-4 (P1) – Thư viện mẫu
**Mục tiêu:** lưu thiết kế thành mẫu theo xưởng, tìm và dùng lại.
**Kiểm độc lập:** lưu 2 mẫu ở 2 xưởng → thư viện chỉ hiện mẫu của xưởng đang dùng; "Dùng mẫu này" + đổi rộng → thiết kế mới, mẫu gốc không đổi.

- [x] T401 [US-4] Repository + route lọc mẫu: `GET /designs?template=true&workshop_id=&type=&q=` (mặc định xưởng đang dùng) — `server/lib/ai_furniture/repositories/design_repository.rb`, `server/lib/ai_furniture/routes/designs.rb`, test `server/test/design_repository_test.rb`, `server/test/routes/designs_routes_test.rb` (FR-18, AS-4.2)
- [x] T402 [US-4] `POST /designs/:id/template {name}` (bản sao, cùng xưởng) và `POST /designs/:id/use {spec_overrides?}` (thiết kế mới, mẫu gốc không đổi); đổi tên / xoá dùng `PATCH` / `DELETE` sẵn có — `server/lib/ai_furniture/routes/designs.rb`, test `server/test/routes/templates_routes_test.rb` (FR-18, FR-19, AS-4.1, AS-4.3, AS-4.5)
- [x] T403 [US-4] UI `TemplateLibrary`: lọc loại, tìm tên, đổi tên, xoá, "Dùng mẫu này", "Lưu thành mẫu"; tách khỏi `SavedDesigns` — `ui/src/components/TemplateLibrary.tsx`, `ui/src/components/SavedDesigns.tsx`, `ui/src/App.tsx`, `ui/src/api/client.ts` (AS-4.1..4.3, AS-4.5)
- [x] T404 [US-4] Chat dựa trên mẫu: chọn mẫu rồi chat "như mẫu này nhưng 4 cánh" → `POST /design` với `current_spec` = spec mẫu → lưu thành thiết kế mới — `ui/src/App.tsx`, `ui/src/components/ChatPanel.tsx` (AS-4.4)

## US-5 (P1) – Thêm loại nội thất
**Mục tiêu:** thêm tủ giày, bàn học, tủ đầu giường, giường có ngăn kéo.
**Kiểm độc lập:** 4 câu mô tả trong AS-5.1..5.4 → đúng loại, xem trước, bảng cắt, đối chiếu US-0 đạt cho đủ 9 loại.

- [x] T501 [US-5] `shoe_cabinet` và `nightstand` (dùng `CabinetGenerator`): Defaults, `Catalog::LABELS`, `REGISTRY`, enum schema, mô tả loại trong prompt, kiểu TS — `core/defaults.rb`, `core/catalog.rb`, `core/furniture_factory.rb`, `shared/schema/furniture_spec.schema.json`, `server/lib/ai_furniture/services/prompt.rb`, `ui/src/types/furniture-spec.ts`, test `extension/test/catalog_test.rb`, `extension/test/furniture_factory_test.rb` (FR-20, FR-21, AS-5.1, AS-5.3)
- [x] T502 [US-5] `DeskGenerator`: mặt bàn ván (`desk_top`, vào bảng cắt), 2 hông, vách yếm, hộc kéo treo 0–2 dùng phần hộp hộc của US-3; ràng buộc trong `SpecValidator` — `core/generators/desk_generator.rb`, `core/spec_validator.rb`, test `extension/test/desk_generator_test.rb` (FR-20, AS-5.2, AS-5.5)
- [x] T503 [US-5] Đăng ký `desk` (Defaults, Catalog, REGISTRY, schema, prompt, TS) + `CutList::ROLE_LABELS` cho vai trò mới — `core/defaults.rb`, `core/catalog.rb`, `core/furniture_factory.rb`, `core/cut_list.rb`, `shared/schema/furniture_spec.schema.json`, `server/lib/ai_furniture/services/prompt.rb`, `ui/src/types/furniture-spec.ts` (FR-20, FR-21)
- [x] T504 [US-5] `bed_drawers`: `BedGenerator` với `bed.drawers` 1–4 (mặc định 2, tối đa 2 mỗi bên, xếp trái/phải xen kẽ) — hộp ngăn kéo hai bên phía chân giường, dưới thanh đỡ; `frame_height` ≥ 420; validator kiểm khe ≥ 10 mm giữa đỉnh hộc và đáy thanh đỡ — `core/generators/bed_generator.rb`, `core/spec_validator.rb`, test `extension/test/bed_drawers_test.rb` (FR-20, AS-5.4, AS-5.5)
- [x] T505 [US-5] Đăng ký `bed_drawers` (Defaults, Catalog, REGISTRY, schema, prompt, TS) — các file như T503 (FR-20, FR-21)
- [x] T506 [US-5] Bộ đối chiếu US-0 và test bảng cắt chạy đủ **9 loại** (mặc định + biên); kiểm tiêu chí thành công mục 5 — `extension/test/build_verification_test.rb`, `extension/test/cut_list_test.rb` (AS-0.5, mục 5)
- [x] T507 [P] [US-5] README: bảng loại nội thất cập nhật 9 loại — `README.md` (FR-21)

---

## Phụ thuộc

- **US-0** không phụ thuộc story nào; làm đầu tiên.
- **US-1** cần US-0 (bộ đối chiếu canh các thay đổi generator ở T103, T104).
- **US-2** cần US-1 (khối `production`, `ProductionDefaults` ở T101).
- **US-6** cần US-2 (thông số và vật liệu xưởng đưa vào AI, `WorkshopProfile`).
- **US-3** cần US-1 (khe ray, `Panel.edges`, `CutList`). Không cần US-2, nhưng nên làm sau US-2 để ray lấy theo xưởng thật.
- **US-4** cần US-2 (mẫu thuộc xưởng).
- **US-5** cần US-3 (bàn học và giường dùng hộp hộc kéo) và US-1 (bảng cắt cho loại mới).

Thứ tự đề xuất: **US-0 → US-1 → US-2 → US-6 → US-3 → US-4 → US-5.**

```
US-0 ─► US-1 ─┬─► US-2 ─┬─► US-6
              │         └─► US-4
              └─► US-3 ───► US-5
```

## Chiến lược giao hàng

1. **MVP 1** = US-0 + US-1: kiểm chứng lệnh dựng + bảng cắt ván. Dừng, xem bằng mắt bảng cắt tủ áo 3 cánh 2 hộc trên UI.
2. **MVP 2** = + US-2: hết P0. Mọi thứ theo xưởng.
3. **P1** cộng dồn theo thứ tự US-6 → US-3 → US-4 → US-5. Mỗi story một PR qua `/lam-chuc-nang`.

## Ghi chú cho pm-analyze

- Đã qua pm-analyze lượt 1 (2026-12-09): sửa 1 lỗi chặn (quy tắc áp xưởng theo `design_id`) và 4 cảnh báo.
- Spec v0.6 không còn `[NEEDS CLARIFICATION]`. Q1–Q5 của plan đã chốt ngày 2026-12-09.
- Mỗi FR-01..FR-24 (kể cả FR-15b) và mỗi AS đều có ít nhất một việc. pm-analyze kiểm lại.
- Tổng: 44 việc (US-0: 8 · US-1: 8 · US-2: 8 · US-6: 4 · US-3: 5 · US-4: 4 · US-5: 7).
