# US-6 Gợi ý phương án theo kích thước phòng – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Người thiết kế nhập kích thước chỗ đặt và mô tả, nhận 2–3 phương án hợp lệ từ AI (theo xưởng đang dùng, nằm gọn trong phòng), chọn một phương án làm thiết kế đang làm. Không lưu, không dựng cho tới khi người dùng tự lưu / dựng.

**Architecture:** `DesignOptionsService` gọi Claude **một lần** với structured output `{options: [{title, reason, spec}], note}`. Server áp xưởng (`WorkshopProfile.apply`), dựng (`FurnitureFactory.build`) và lọc theo kích thước phòng bằng `bounds` của các tấm. Còn < 2 phương án thì gửi lý do cho AI sửa một lần. Route `POST /api/v1/design/options` không lưu DB, không gọi cầu nối. UI `OptionsPicker` vẽ thẻ phương án bằng `ElevationView` tách từ `PreviewPanel`.

**Tech Stack:** Ruby 3.2 + Sinatra + `anthropic` gem (server), React + TypeScript (UI), Minitest + Rack::Test, client Claude giả.

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` mục US-6 (AS-6.1..AS-6.5, FR-22..FR-24); thiết kế kỹ thuật `docs-AI/specs/giai-doan-2/plan.md` mục "Gợi ý phương án theo kích thước phòng (US-6)".

## Global Constraints

- System prompt là hằng số, không chèn dữ liệu theo request (prompt caching). Mô tả, kích thước phòng, thông số xưởng nằm trong user message.
- Mọi kích thước tính bằng mm. Kích thước tổng của phương án lấy từ `bounds`: rộng = trục X, sâu = trục Y, cao = trục Z.
- Lọc phương án: rộng > `wall_length`, cao > `ceiling_height − 50`, sâu > `max_depth` thì loại (chỉ xét các trường có nhập).
- Tối đa 3 phương án trả về; AI sửa **một lần** nếu còn < 2.
- Route options không lưu DB, không gọi `SketchupClient` (AS-6.4).
- Lỗi theo trường dạng 422 `errors: {"room.wall_length": "..."}` (giống workshops). Chữ hiển thị tiếng Việt; không `window.confirm`/`alert`.
- Commit một tác giả `nguyenhuuquanglinh`, không co-author.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Kỹ thuật | Schema options lồng cả FurnitureSpec có thể bị API structured output từ chối (giới hạn từ khoá như `maxItems`) và chưa có API key để thử thật | Không dùng `maxItems`/`minItems` > 1; cắt còn 3 phía server. Test kiểm schema gửi đi không chứa từ khoá bị cấm. PR ghi cách tự kiểm với key thật. Làm Task 1 trước. |
| R2 | Kỹ thuật | AI trả phương án vượt phòng hoặc sai ràng buộc → còn 0–1 phương án | Lọc + gửi lý do cụ thể ("rộng 2500 > tường 2400") cho AI sửa một lần; vẫn không đủ thì trả những gì có kèm `note`; 0 thì 422 có lý do (AS-6.5). |
| R3 | Phạm vi | Dễ phình sang lưu phương án, so sánh, sửa từng phương án | Chọn = đặt spec hiện tại thành thiết kế mới chưa lưu. Các việc khác ghi "việc sau". |

## Review Focus

1. Tường quá ngắn (vd 100 mm, nhỏ hơn rộng tối thiểu 150 của ràng buộc): báo lỗi ngay, không gọi AI.
2. AI trả 4–5 phương án: chỉ giữ 3 phương án hợp lệ đầu tiên.
3. Không nhập trần / sâu tối đa: không lọc theo trục đó (không lỗi `nil`).
4. Giường (bounds theo mặt bằng): rộng giường so với tường, dài giường so với sâu tối đa.
5. Chọn phương án khi đang mở một thiết kế đã lưu: phương án thành thiết kế **mới** chưa lưu, thiết kế cũ không bị ghi đè.

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T601 `DesignOptionsService` + prompt (rủi ro nhất, làm trước) | L (~3h) |
| 2 | T602 route `/design/options` | M (~1.5h) |
| 3 | T603 UI `OptionsPicker` + tách `ElevationView` | L (~3h) |
| 4 | T604 README | S (~0.5h) |

Tổng ~8h (≈ 1 ngày công), 4 việc → không tách story. Thứ tự: service → route → UI → tài liệu; sau Task 2 gọi được bằng curl, sau Task 3 chạy trọn trên giao diện.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-6.1 | Test service với client giả trả 3 phương án. Giao diện: Playwright chặn request `/design/options` (`page.route`) và trả JSON mẫu, chụp 3 thẻ; không thêm chế độ giả vào app. Hành vi Claude thật (bố cục khác nhau): chưa có API key, PR ghi cách tự kiểm. |
| AS-6.2 | Test service: phương án vượt tường / trần / sâu bị loại; phương án sai ràng buộc bị loại. |
| AS-6.3 | Playwright: bấm "Chọn" → xem trước + bảng cắt hiện, thiết kế chưa lưu; DB không có thiết kế mới. |
| AS-6.4 | Test route: `FakeSketchupClient` không nhận lệnh nào; số thiết kế trong DB không đổi. |
| AS-6.5 | Test service + route: tường 300 tủ áo → AI trả 0 phương án hợp lệ → 422 kèm lý do; tường < 150 → 422 không gọi AI. Playwright: thông báo lỗi hiện, nút bấm lại được. |

## Quyết định (theo hướng đề xuất)

1. **Kích thước tổng lấy từ `bounds` các tấm**, không từ trường spec, để dùng chung cho tủ và giường.
2. **Schema có thêm `note` (chuỗi)**: AI giải thích khi không thể gợi ý đủ (AS-6.5). `plan.md` chỉ ghi `{options}`; `note` là bổ sung nhỏ để báo lý do bằng lời.
3. **Tường < 150 mm báo lỗi ngay, không gọi AI** (150 là rộng tối thiểu trong `SpecValidator`).
4. **Chọn phương án = thiết kế mới chưa lưu** (bỏ chọn thiết kế đang mở), người dùng tự bấm lưu.
5. **System prompt riêng `OPTIONS_SYSTEM_PROMPT` = `SYSTEM_PROMPT` + phần hướng dẫn phương án**, vẫn là hằng số.

---

### Task 1: `DesignOptionsService` (T601)

**Files:**
- Create: `server/lib/ai_furniture/services/design_options_service.rb`
- Modify: `server/lib/ai_furniture/services/prompt.rb` (thêm `OPTIONS_SYSTEM_PROMPT`)
- Modify: `server/lib/ai_furniture/services/design_service.rb` (tách `workshop_context`/`mm` thành module dùng chung `WorkshopContext` hoặc gọi lại; không đổi hành vi)
- Test: `server/test/design_options_service_test.rb`

**Interfaces:**
- Produces: `DesignOptionsService.new(client:, model:, effort:)`; `#call(prompt:, room:, workshop:)` → `{ ok: true, options: [{ title:, reason:, spec:, panels:, bounds: }], note:, usage: }` hoặc `{ ok: false, errors: [String], usage: }`. `room` là Hash khoá Symbol `{wall_length:, ceiling_height: nil, max_depth: nil}` (mm, Numeric). `DesignOptionsService::Error` (lỗi API, như `DesignService::Error`).
- `MAX_OPTIONS = 3`, `MIN_OPTIONS = 2`, `CEILING_CLEARANCE = 50`, `MIN_WALL = 150`.

- [ ] **Step 1: Test đỏ** trong `design_options_service_test.rb` (client giả như `design_service_test.rb`, trả lần lượt các chuỗi JSON):
  - `test_returns_valid_options_with_workshop_applied`: 3 phương án tủ áo hợp lệ (rộng 1200/1600/2000, tường 2400) → `ok`, 3 options, mỗi option có `spec['material']['name']` của xưởng, `panels` không rỗng, `bounds`.
  - `test_drops_options_larger_than_room`: tường 1500, trần 2400, sâu 600; 3 phương án: rộng 1600 / cao 2400 (vượt 2350) / hợp lệ + 1 hợp lệ → còn 2, không gọi lại AI (`client.calls.size == 1`).
  - `test_retries_once_with_reasons_when_fewer_than_two`: lần 1 còn 1 hợp lệ, lần 2 trả 3 hợp lệ → 3 options, `client.calls.size == 2`, tin nhắn sửa chứa `"rộng 2500 mm > tường 2400 mm"`.
  - `test_returns_partial_with_note_after_retry`: hai lần đều còn 1 hợp lệ → `ok`, 1 option, `note` không rỗng.
  - `test_room_too_small_returns_reason`: tường 300, AI trả `options: []` và `note: "Tường 300 mm không đủ cho tủ áo"` cả hai lần → `ok: false`, `errors` chứa note.
  - `test_wall_below_minimum_fails_without_calling_ai`: tường 100 → `ok: false`, lỗi chứa "150", `client.calls` rỗng.
  - `test_keeps_at_most_three_options`: 5 phương án hợp lệ → 3.
  - `test_missing_ceiling_and_depth_do_not_filter`: chỉ có tường → phương án cao 2400, sâu 600 vẫn giữ.
  - `test_user_message_has_room_and_workshop_and_system_prompt_is_constant`: user message chứa "tường 2400 mm", "trần 2700 mm", "sâu tối đa 600 mm", "Xưởng đang dùng"; `system_` giống nhau giữa hai room khác nhau.
  - `test_schema_avoids_unsupported_array_keywords`: schema gửi đi không có `maxItems` và `minItems` > 1 (R1).
- [ ] **Step 2: Chạy, thấy đỏ** — `docker compose run --rm api bundle exec ruby -Itest test/design_options_service_test.rb`. Expected: lỗi `uninitialized constant DesignOptionsService`.
- [ ] **Step 3: Code.** Schema = `{type: object, required: [options, note], additionalProperties: false, properties: {options: {type: array, items: {type: object, required: [title, reason, spec], additionalProperties: false, properties: {title: string, reason: string, spec: <FurnitureSpec schema đã bỏ $schema/$id/title>}}}, note: string}}`. Mỗi option: `WorkshopProfile.apply` → `FurnitureFactory.build`; lỗi ràng buộc hoặc vượt phòng thành lý do dạng `"<title>: rộng 2500 mm > tường 2400 mm"`. Thử lại một lần như `DesignService` (assistant + user nội dung lý do). `OPTIONS_SYSTEM_PROMPT` dặn: trả 3 phương án khác nhau về bố cục (số khoang, cánh, hộc kéo, đợt), mỗi phương án nằm trong kích thước phòng, `title` ngắn, `reason` một dòng; không thể thì `options: []` và giải thích trong `note`.
- [ ] **Step 4: Chạy, thấy xanh** cùng `make test`. Expected: 0 failures.
- [ ] **Step 5: Commit** `feat(ai): design options service by room size [US-6]` kèm `[x] T601`.

### Task 2: Route `POST /api/v1/design/options` (T602)

**Files:**
- Modify: `server/lib/ai_furniture/routes/design.rb`, nơi khai báo `settings.design_service` (thêm `design_options_service`)
- Modify: `server/test/test_helper.rb` (`FakeDesignOptionsService`, `use_design_options_service`)
- Test: `server/test/routes/design_options_routes_test.rb`

**Interfaces:**
- Consumes: `DesignOptionsService#call` của Task 1.
- Produces: request `{prompt, room: {wall_length, ceiling_height?, max_depth?}}` → 200 `{ok: true, options: [{title, reason, spec, panels, bounds_mm}], note, usage}`; 422 `{ok: false, errors: {...}}` khi room sai; 422 `{ok: false, errors: [..]}` khi không có phương án; 502 khi lỗi API; 409 khi không có xưởng đang dùng.

- [ ] **Step 1: Test đỏ:**
  - `test_returns_options_with_panels_and_bounds` (service giả trả 2 options) → 200, `options[0]['bounds_mm']`, service nhận `room[:wall_length] == 2400.0` và xưởng đang dùng.
  - `test_does_not_save_or_build`: `FakeSketchupClient` không có lệnh; `DB[:designs].count` không đổi.
  - `test_wall_length_required_and_positive`: thiếu / 0 / "abc" / âm → 422 `errors['room.wall_length']`; `ceiling_height: -1` → 422 `errors['room.ceiling_height']`; service không được gọi.
  - `test_missing_prompt_is_400`.
  - `test_no_options_returns_422_with_reasons` (service giả `ok: false`) → 422 `errors` là mảng lý do.
- [ ] **Step 2: Chạy, thấy đỏ.** Expected: 404 cho đường dẫn mới.
- [ ] **Step 3: Code** route; số chấp nhận Integer/Float > 0, chuỗi bị từ chối.
- [ ] **Step 4: Xanh** + `make test`.
- [ ] **Step 5: Commit** `feat(api): design options route [US-6]` kèm `[x] T602`.

### Task 3: UI `OptionsPicker` (T603)

**Files:**
- Create: `ui/src/components/OptionsPicker.tsx`, `ui/src/components/ElevationView.tsx` (tách từ `PreviewPanel.tsx`, export `ElevationView`)
- Modify: `ui/src/components/PreviewPanel.tsx`, `ui/src/App.tsx`, `ui/src/api/client.ts` (`designOptions(prompt, room)`), `ui/src/types/index.ts` (`Room`, `DesignOption`, `DesignOptionsResult`), `ui/src/styles.css`

**Interfaces:**
- Consumes: route Task 2.
- Produces: `<OptionsPicker onPick={(spec) => void} />`; App `pickOption(spec)` = bỏ thiết kế đang mở, `setSpec(spec)`, ghi tin nhắn chat "Đã chọn phương án: <title>".

- [ ] **Step 1:** Tách `ElevationView` sang file riêng, `PreviewPanel` import lại; typecheck xanh, giao diện không đổi.
- [ ] **Step 2:** `OptionsPicker`: thẻ "Gợi ý phương án theo phòng" cạnh ô chat — ô mô tả, "Tường (mm)" bắt buộc, "Trần (mm)", "Sâu tối đa (mm)", nút "Gợi ý phương án" (khoá khi đang chạy, chữ "Đang gợi ý…"). Lỗi theo ô từ `fieldErrors`, lỗi chung hiện `error-text`. Tối đa 3 thẻ: tên, lý do, `ElevationView` thu nhỏ (giường nhìn bên hông như PreviewPanel), "R × S × C mm" từ `bounds_mm`, ghi chú xưởng, nút "Chọn". `note` hiện phía trên thẻ.
- [ ] **Step 3:** `make test` (typecheck) xanh.
- [ ] **Step 4:** `make restart`; Playwright với `page.route('**/api/v1/design/options')` trả JSON mẫu 3 phương án (lấy panels/bounds thật từ `/preview`): chụp 3 thẻ (AS-6.1); bấm "Chọn" → xem trước + bảng cắt, danh sách thiết kế không thêm (AS-6.3); trả 422 lý do → lỗi hiện, bấm lại được (AS-6.5). Ảnh vào `tmp/us6-kiem-chung/`.
- [ ] **Step 5: Commit** `feat(ui): room options picker [US-6]` kèm `[x] T603`.

### Task 4: README (T604)

**Files:** Modify `README.md`

- [ ] **Step 1:** Mục "Gợi ý phương án theo kích thước phòng": nhập gì (tường bắt buộc, trần / sâu tuỳ chọn, mm), AI trả tối đa 3 phương án theo xưởng đang dùng, cách lọc (trần chừa 50 mm), chọn = thiết kế mới chưa lưu, không gửi lệnh dựng khi chưa bấm dựng, khi phòng quá nhỏ.
- [ ] **Step 2: Commit** `docs: README room options [US-6]` kèm `[x] T604`.
