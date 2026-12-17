# US-4 Thư viện mẫu – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Lưu thiết kế thành mẫu (bản sao, thuộc xưởng), xem thư viện mẫu tách khỏi thiết kế thường, lọc theo loại và tên, đổi tên, xoá, dùng mẫu hoặc chat trên mẫu để tạo thiết kế mới mà mẫu gốc không đổi.

**Architecture:** Mẫu vẫn là một dòng `designs` có `is_template = true` (đã có cột). Server thêm lọc `type` và `q`, hai route `POST /designs/:id/template` và `POST /designs/:id/use`, và chặn mọi đường sửa nội dung mẫu (PATCH spec, AI chat). UI tách `TemplateLibrary` khỏi `SavedDesigns`.

**Tech Stack:** Sinatra + Sequel + PostgreSQL (Ruby 3.2), React + TypeScript; Playwright để kiểm giao diện.

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` (US-4, AS-4.1..AS-4.5, FR-18, FR-19); `docs-AI/specs/giai-doan-2/plan.md` (bảng API dòng 242–249); `docs-AI/specs/giai-doan-2/tasks.md` (T401–T404).

## Global Constraints

- Mẫu thuộc xưởng: tạo mẫu từ thiết kế thì mẫu cùng `workshop_id` với thiết kế gốc. Thư viện mặc định chỉ hiện mẫu của xưởng đang dùng (AS-4.2).
- Mẫu tách khỏi danh sách thiết kế thường: "Thiết kế đã lưu" chỉ liệt kê `is_template = false` (AS-4.1).
- Dùng mẫu → thiết kế mới (`is_template = false`), độc lập; mẫu gốc không đổi (FR-19, AS-4.3, AS-4.5).
- Sửa nội dung mẫu: ngoài phạm vi (FR-18). Đổi tên và xoá mẫu dùng `PATCH` / `DELETE /api/v1/designs/:id` sẵn có.
- Thiết kế tạo từ mẫu giữ vật liệu và thông số sản xuất đã khoá trong mẫu (`WorkshopProfile.keep_snapshot`), và thuộc xưởng của mẫu.
- Chữ trên giao diện và thông báo lỗi bằng tiếng Việt.
- Commit chỉ một tác giả `nguyenhuuquanglinh`, không co-author; đánh `[x]` việc trong `tasks.md` cùng commit.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Kỹ thuật | Mẫu bị sửa ngầm qua đường cũ: nút "Lưu" (PATCH spec), chat AI với `design_id` của mẫu, "Khôi phục" bản cũ. Vi phạm "mẫu gốc không đổi". | Chặn ở server: PATCH có `spec` lên mẫu → 409; `POST /design` với mẫu → tạo thiết kế mới, không cập nhật mẫu. Làm ở Task 2 và 4, có test. |
| R2 | Phạm vi | Nút "Đánh dấu là mẫu" hiện có biến chính thiết kế thành mẫu (không phải bản sao), trái AS-4.1. | Thay bằng "Lưu thành mẫu" (tạo bản sao). Mẫu cũ tạo bằng nút cũ vẫn hiện trong thư viện. |
| R3 | Phụ thuộc | Dùng mẫu của xưởng khác với xưởng đang dùng: vật liệu nào? | Quyết định 2: theo mẫu (khoá), thiết kế mới thuộc xưởng của mẫu. |

## Review Focus

1. Mẫu đang mở, người dùng bấm "Lưu" hoặc "Khôi phục": mẫu không đổi, có thông báo rõ (409), không mất dữ liệu.
2. Tên tìm có ký tự `%` hoặc `_`: tìm theo đúng ký tự đó, không thành ký tự đại diện.
3. Xoá mẫu: thiết kế đã tạo từ mẫu vẫn còn nguyên spec và lịch sử.
4. `spec_overrides` sai kiểu (không phải object) hoặc làm spec không hợp lệ (rộng 50): 400 / 422 rõ ràng, không tạo thiết kế.
5. Mẫu của xưởng khác (lọc `workshop_id` khác): dùng mẫu tạo thiết kế ở xưởng của mẫu, vật liệu của mẫu.

## Quyết định

1. **"Lưu thành mẫu" là bản sao.** `POST /designs/:id/template {name}` tạo dòng mới `is_template = true`, cùng spec và xưởng, lịch sử một revision `source: 'manual'`. Thiết kế gốc giữ nguyên. Bản nháp chưa lưu: UI gọi `POST /designs` với `is_template: true` (API sẵn có). Thiết kế đã lưu nhưng có thay đổi chưa lưu: nút tắt, gợi ý "Lưu thay đổi trước".
2. **Dùng mẫu:** `POST /designs/:id/use {spec_overrides?, name?}` → deep merge `spec_overrides` vào spec mẫu, `keep_snapshot` theo spec mẫu, kiểm tra, tạo thiết kế mới `is_template = false` ở xưởng của mẫu, tên mặc định = tên mẫu. Chỉ nhận id là mẫu (không phải mẫu → 409). Đổi chiều rộng giữ tỉ lệ khoang vì khoang dùng `width_ratio`.
3. **Mẫu không sửa nội dung được:** `PATCH /designs/:id` có `spec` lên mẫu → 409 "Mẫu không sửa nội dung được. Dùng mẫu này để tạo thiết kế mới." Đổi tên vẫn được. PATCH `is_template` giữ như cũ (API cũ), UI không dùng nữa.
4. **Chat trên mẫu (AS-4.4):** `POST /api/v1/design` với `design_id` là mẫu → AI nhận xưởng khoá của mẫu, kết quả tạo **thiết kế mới** (xưởng của mẫu, `is_template = false`); mẫu không có revision mới. UI mở thiết kế mới đó. Đúng với tasks.md T404 (chat trên spec mẫu, lưu thành thiết kế mới) và chặn được R1 ở server.
5. **Lọc:** `GET /designs?template=true&workshop_id=&type=&q=`. `template=true` mà không có `workshop_id` → xưởng đang dùng. `q` so khớp tên không phân biệt hoa thường (ILIKE, escape `%` `_` `\`). `type` không có trong danh mục → danh sách rỗng.
6. **UI:** "Thiết kế đã lưu" chỉ hiện thiết kế thường (bỏ tab "Mẫu"). Thêm card "Thư viện mẫu": chọn xưởng (mặc định xưởng đang dùng), lọc loại, ô tìm tên, mỗi mẫu có "Dùng mẫu này", "Đổi tên" (sửa tại chỗ), "Xoá" (xác nhận). Mở mẫu (bấm tên) để xem và chat; khi mẫu đang mở, nút "Lưu" bị thay bằng dòng "Đang xem mẫu – dùng mẫu để tạo thiết kế mới".

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T401 lọc mẫu (repository + route) | S (~1h) |
| 2 | T402 lưu thành mẫu, dùng mẫu, chặn sửa mẫu (rủi ro R1) | M (~2h) |
| 3 | T403 UI `TemplateLibrary`, tách `SavedDesigns`, "Lưu thành mẫu" | M (~3h) |
| 4 | T404 chat trên mẫu → thiết kế mới (server + UI) | M (~1.5h) |

Tổng ~7.5h, 4 việc → không tách. Thứ tự: API lọc → API mẫu (lát cắt server đầy đủ) → UI → chat. Sau Task 2 toàn bộ AS-4.1/4.3/4.5 đã kiểm được bằng API.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-4.1 | `test_save_as_template_copies_into_same_workshop`; `test_saved_list_excludes_templates`; Playwright: "Lưu thành mẫu" → mẫu hiện trong thư viện, không hiện trong "Thiết kế đã lưu". Ảnh. |
| AS-4.2 | `test_list_templates_defaults_to_active_workshop`, `test_filter_by_type_and_name`; Playwright: 2 xưởng, lọc loại và gõ tên. Ảnh. |
| AS-4.3 | `test_use_template_creates_new_design_and_keeps_template`, `test_use_template_width_override_keeps_section_ratios`; Playwright: "Dùng mẫu này", đổi rộng, lưu; mở lại mẫu thấy rộng cũ. |
| AS-4.4 | `test_ai_on_template_creates_new_design` (client AI giả); Playwright với `/design` chặn trả spec 4 cánh: thiết kế mới mở ra, mẫu không đổi. Chưa kiểm với Claude thật (chưa có key). |
| AS-4.5 | `test_rename_template`, `test_delete_template_keeps_designs_made_from_it`; Playwright đổi tên, xoá. |

---

### Task 1: Lọc mẫu (T401)

**Files:**
- Modify: `server/lib/ai_furniture/repositories/design_repository.rb` (`list`)
- Modify: `server/lib/ai_furniture/routes/designs.rb` (`GET /api/v1/designs`)
- Test: `server/test/design_repository_test.rb`, `server/test/routes/designs_routes_test.rb`

**Interfaces:**
- Produces: `DesignRepository#list(template: nil, workshop_id: nil, type: nil, q: nil) → Array<Hash>`; `GET /api/v1/designs?template=true&workshop_id=&type=&q=`.

- [ ] **Step 1: Failing tests**
  - Repository: `test_list_filters_by_type` (tủ áo + giường mẫu → `type: 'wardrobe'` chỉ trả tủ áo); `test_list_filters_by_name_case_insensitive` (`q: 'tủ ÁO'` khớp "Tủ áo 3 cánh"); `test_list_name_filter_treats_percent_literally` (mẫu "Giảm 50%" và "Tủ 500" → `q: '50%'` chỉ trả "Giảm 50%").
  - Route: `test_list_templates_defaults_to_active_workshop` (mẫu ở xưởng A đang dùng và xưởng B → `GET /designs?template=true` chỉ có mẫu xưởng A; thêm `workshop_id=B` thì chỉ có B); `test_saved_list_excludes_templates` (`template=false` không có mẫu); `test_filter_by_type_and_name`.
- [ ] **Step 2:** chạy `docker compose run --rm -e RACK_ENV=test api bundle exec ruby -Itest test/design_repository_test.rb` → FAIL (unknown keyword `type`).
- [ ] **Step 3:** thêm `type:` (`furniture_type =`) và `q:` (`Sequel.ilike(name, "%#{escaped}%")`, escape `\ % _`) vào `list`; route đọc `type`, `q` (strip, bỏ nếu rỗng), và đặt `workshop_id` = xưởng đang dùng khi `template == true` và không có `workshop_id`.
- [ ] **Step 4:** chạy lại hai file test → PASS; `make test` xanh.
- [ ] **Step 5: Commit** `feat(api): filter templates by workshop, type and name [US-4]` + `[x] T401`.

### Task 2: Lưu thành mẫu, dùng mẫu, chặn sửa mẫu (T402)

**Files:**
- Modify: `server/lib/ai_furniture/routes/designs.rb`
- Modify: `server/lib/ai_furniture/repositories/design_repository.rb` (nếu cần hàm sao chép)
- Test: `server/test/routes/templates_routes_test.rb` (mới)

**Interfaces:**
- Consumes: `spec_for_request!`, `Services::WorkshopProfile.keep_snapshot(spec, saved_spec)`, `AICabinet::Core::Defaults.deep_merge` (nếu là hàm module dùng được; không thì một hàm deep merge nhỏ trong route helper).
- Produces: `POST /api/v1/designs/:id/template {name}` → 201 `{ok, design}`; `POST /api/v1/designs/:id/use {spec_overrides?, name?}` → 201 `{ok, design}`; PATCH spec lên mẫu → 409.

- [ ] **Step 1: Failing tests** (`templates_routes_test.rb`):
  - `test_save_as_template_copies_into_same_workshop`: thiết kế ở xưởng A → `POST /designs/:id/template {"name":"Tủ áo chuẩn"}` → 201, `is_template` true, `workshop_id` A, spec bằng spec gốc; thiết kế gốc vẫn `is_template` false.
  - `test_save_as_template_requires_name`: name rỗng → 400.
  - `test_use_template_creates_new_design_and_keeps_template`: → 201, `is_template` false, id khác, `workshop_id` = xưởng của mẫu; GET mẫu: spec và `updated_at` không đổi.
  - `test_use_template_width_override_keeps_section_ratios`: mẫu tủ áo 1800 với 3 khoang `width_ratio` 1/2/1 → `spec_overrides: {"cabinet":{"width":2400}}` → spec mới rộng 2400, `width_ratio` vẫn [1,2,1]; tính tay từ panels: khoang giữa rộng gấp đôi khoang bên (sai lệch ≤ 0,5 mm).
  - `test_use_template_keeps_template_material_from_other_workshop`: mẫu xưởng B (vật liệu khác), xưởng A đang dùng → thiết kế mới `workshop_id` B, `material.name` của mẫu.
  - `test_use_requires_template`: id thiết kế thường → 409.
  - `test_use_rejects_bad_overrides`: `spec_overrides: "x"` → 400; `{"cabinet":{"width":50}}` → 422, số thiết kế không đổi.
  - `test_patch_spec_on_template_is_rejected`: → 409, thông báo "Mẫu không sửa nội dung được. Dùng mẫu này để tạo thiết kế mới."; `PATCH {name}` trên mẫu → 200 (`test_rename_template`).
  - `test_delete_template_keeps_designs_made_from_it`: dùng mẫu → xoá mẫu → thiết kế mới vẫn GET được, spec y nguyên.
- [ ] **Step 2:** chạy `docker compose run --rm -e RACK_ENV=test api bundle exec ruby -Itest test/routes/templates_routes_test.rb` → FAIL 404.
- [ ] **Step 3:** cài hai route và chặn PATCH; deep merge chỉ cho Hash, mảng thay nguyên.
- [ ] **Step 4:** chạy lại → PASS; `make test` xanh.
- [ ] **Step 5: Commit** `feat(api): save as template and use template [US-4]` + `[x] T402`.

### Task 3: UI thư viện mẫu (T403)

**Files:**
- Create: `ui/src/components/TemplateLibrary.tsx`
- Modify: `ui/src/components/SavedDesigns.tsx` (chỉ thiết kế thường, bỏ tab "Mẫu"), `ui/src/App.tsx`, `ui/src/api/client.ts`, `ui/src/types/index.ts`, `ui/src/styles.css`

**Interfaces:**
- Consumes: API của Task 1–2.
- Produces: `api.listTemplates({workshopId, type?, q?})`, `api.saveAsTemplate(id, name)`, `api.useTemplate(id, overrides?)`; component `TemplateLibrary` props `{catalog, workshops, activeWorkshopId, reloadKey, onOpen(id), onUsed(design), onChanged()}`.

- [ ] **Step 1:** `SavedDesigns` gọi `listDesigns(false, workshopId)`; bỏ tab.
- [ ] **Step 2:** `TemplateLibrary` theo Quyết định 6; "Xoá" dùng xác nhận tại chỗ như `WorkshopManager` (không `window.confirm`).
- [ ] **Step 3:** `App`: thay "Đánh dấu là mẫu" bằng "Lưu thành mẫu" (ô tên tại chỗ, mặc định `spec.name`) theo Quyết định 1; mẫu đang mở thì ẩn "Lưu", hiện dòng ghi chú; "Dùng mẫu này" mở thiết kế mới và thông báo "Đã tạo thiết kế mới từ mẫu "<tên>"".
- [ ] **Step 4:** `make test` (typecheck) xanh. Playwright (script ngoài repo, API thật): AS-4.1, 4.2, 4.3, 4.5; ảnh vào `tmp/us4-kiem-chung/`.
- [ ] **Step 5: Commit** `feat(ui): template library [US-4]` + `[x] T403`.

### Task 4: Chat trên mẫu (T404)

**Files:**
- Modify: `server/lib/ai_furniture/routes/design.rb`, `ui/src/App.tsx`
- Test: `server/test/routes/designs_routes_test.rb`

- [ ] **Step 1: Failing test** `test_ai_on_template_creates_new_design` (dùng `FakeDesignService` trả spec 4 cánh): `POST /design {prompt, design_id: <mẫu>}` → 200, `design.id` khác mẫu, `is_template` false, `workshop_id` = xưởng của mẫu, spec 4 cánh; mẫu không có revision mới. `test_ai_on_template_sees_template_locked_workshop`: `calls.last[:workshop][:locked]` true, vật liệu = vật liệu mẫu.
- [ ] **Step 2:** chạy → FAIL (mẫu bị cập nhật).
- [ ] **Step 3:** route: `existing[:is_template]` → `keep_snapshot` theo mẫu, `designs.create(... workshop_id: existing[:workshop_id])`. UI: sau khi AI trả về khi mẫu đang mở, mở thiết kế mới, tin nhắn "Đã tạo thiết kế mới từ mẫu "<tên>"".
- [ ] **Step 4:** test PASS; `make test` xanh; Playwright chặn `/design` (trả spec 4 cánh): thiết kế mới mở ra, mẫu trong thư viện giữ nguyên. Ảnh.
- [ ] **Step 5: Commit** `feat: chat on a template creates a new design [US-4]` + `[x] T404`.
