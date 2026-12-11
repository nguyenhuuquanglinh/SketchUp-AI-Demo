# US-2b – Xưởng: AI theo xưởng và trang quản lý xưởng (Implementation Plan)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** AI chọn vật liệu trong danh sách của xưởng và nói rõ khi xưởng không có vật liệu được hỏi. Người dùng tạo, sửa, xoá xưởng trên giao diện, thấy lỗi theo từng ô. README có mục "Thông số xưởng".

**Architecture:**
- `SYSTEM_PROMPT` vẫn cố định để prompt caching hoạt động. Thông tin của xưởng (vật liệu, công dụng, khe, ray) đi vào **user message** qua `DesignService#call(workshop:)`.
- Route `/design` đưa xưởng vào: thiết kế mới dùng xưởng đang dùng, thiết kế đã lưu dùng xưởng của thiết kế.
- `WorkshopProfile.apply` (US-2a) vẫn là lưới an toàn: AI chọn sai tên thì vẫn rơi về vật liệu mặc định kèm ghi chú.
- UI: `WorkshopManager` mở từ thanh trên cùng, dùng các route `/api/v1/workshops` có sẵn từ US-2a.

**Tech Stack:** Sinatra + Sequel (Ruby 3.2), React + TypeScript. Không đổi lõi `extension/ai_cabinet/core/`.

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` (US-2: AS-2.1, 2.2, 2.3, 2.5, 2.6, 2.8, 2.9; FR-11, FR-13, FR-15). Việc: `tasks.md` T205, T208. Plan US-2a (đã merge, PR #9): `docs/superpowers/plans/2026-12-10-us-2a-xuong.md`.

Chủ dự án (2026-12-10) cho phép làm theo phương án đề xuất, không dừng duyệt plan ở US-2b. Vẫn dừng ở PR, không merge.

## Global Constraints

- `SYSTEM_PROMPT` không chứa dữ liệu thay đổi theo request (tên xưởng, vật liệu, số đo của xưởng). Hai lần gọi với hai xưởng khác nhau gửi `system_` giống hệt nhau.
- Ghi chú vật liệu thay thế có đúng dạng `Xưởng không có <X>, dùng <Y>` (giống `WorkshopProfile`), nằm trong `spec.notes`, không lặp.
- Lỗi kiểm tra xưởng từ API: 422 `{ok:false, errors:{"<trường>": "<thông báo>"}}`. Tên trường: `name`, `materials`, `materials[<i>].<khoá>`, `back_thickness`, `door_gap`, `drawer_slide_gap`, `drawer_slide_length`, `edge_banding`.
- Xoá xưởng: 409 khi xưởng cuối, xưởng đang dùng, hoặc còn thiết kế mà không có `move_to`. 422 khi `move_to` sai.
- Mọi chữ hiển thị bằng tiếng Việt. Không dùng `window.confirm` / `alert` (xác nhận ngay trên trang).
- Commit một tác giả `nguyenhuuquanglinh`, không co-author, không dòng "Generated with". Tick việc trong `tasks.md` cùng commit.
- Không bỏ, tắt hay nới test có sẵn.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Kỹ thuật | Chèn dữ liệu xưởng vào system prompt làm hỏng prompt caching, hoặc prompt cũ (MDF chống ẩm 18 mm) còn sót làm AI chọn sai | Task 1 làm đầu. Test: `system_` giống nhau giữa 2 xưởng, không còn "MDF chống ẩm" / "thickness 18" trong system prompt, user message có danh sách vật liệu |
| R2 | Kiểm chứng | Chưa có `ANTHROPIC_API_KEY` trong `.env`, nên AS-2.5 / AS-2.6 với Claude thật không chạy được ở B4 | Test bằng client giả (prompt đúng, ghi chú giữ nguyên qua route). PR ghi rõ phần chưa kiểm với Claude thật và cách tự kiểm |
| R3 | Phạm vi | Trang quản lý xưởng phình (nhân bản xưởng, nhập/xuất…) | Chỉ: danh sách, tạo (điền sẵn từ xưởng đang dùng), sửa, xoá kèm chuyển thiết kế, chọn dùng. Ý khác ghi "Việc sau" |

## Review Focus

1. **Tạo xưởng với lỗi ở vật liệu thứ 2** (`materials[1].thickness`): lỗi hiện đúng ô của dòng 2, không mất dữ liệu đã nhập.
2. **Xoá xưởng còn thiết kế**: phải chọn xưởng chuyển sang; danh sách chọn không có chính xưởng đó; sau khi xoá, danh sách xưởng và thanh trên cùng cập nhật.
3. **Sửa xưởng đang dùng** (vd khe 3 → 4): thiết kế mới đang mở xem trước lại theo thông số mới; thiết kế đã lưu không đổi.
4. **AI với thiết kế đã lưu ở xưởng khác**: user message mang xưởng của thiết kế, không phải xưởng đang dùng.
5. **AI trả vật liệu đúng tên xưởng nhưng khác hoa/thường**: không thêm ghi chú thừa (đã khớp nhờ `WorkshopProfile`).

---

### Task 1 (T205): AI theo xưởng · **M**

**Files:**
- Modify: `server/lib/ai_furniture/services/prompt.rb`, `server/lib/ai_furniture/services/design_service.rb`, `server/lib/ai_furniture/routes/design.rb`, `server/test/test_helper.rb` (`FakeDesignService#call` nhận và ghi lại `workshop:`)
- Test: `server/test/design_service_test.rb`, `server/test/routes/designs_routes_test.rb` (hoặc file route `/design` hiện có)

**Interfaces:**
- `DesignService#call(prompt:, current_spec: nil, workshop: nil)`. `workshop` là Hash xưởng như `WorkshopRepository` trả về (khoá Symbol, `materials` là mảng Hash).
- User message khi có `workshop`: một khối mở đầu, rồi phần cũ (spec hiện tại + yêu cầu). Khối mở đầu gồm:
  - `Xưởng đang dùng: <tên>`;
  - mỗi vật liệu một dòng: tên, màu, dày, khổ, ghi chú công dụng, đánh dấu "(mặc định)";
  - dày hậu, khe cánh, khe ray, chiều dài ray.
- `SYSTEM_PROMPT`:
  - bỏ "Vật liệu mặc định … MDF chống ẩm … thickness 18 …" và bảng màu gỗ sồi / óc chó;
  - thêm quy tắc:
    1. `material.name` phải đúng tên một vật liệu trong danh sách xưởng ở tin nhắn; màu, độ dày, khổ lấy theo vật liệu đó; `back_thickness` theo xưởng.
    2. Tủ bếp, nơi ẩm, hoặc người dùng nói "chống ẩm" → chọn vật liệu có ghi chú chống ẩm nếu xưởng có.
    3. Người dùng muốn vật liệu không có trong danh sách → dùng vật liệu mặc định và thêm vào `notes` đúng câu "Xưởng không có <X>, dùng <Y>".
    4. Không có danh sách xưởng trong tin nhắn → dùng "MDF thường", màu `#F2F0EB`, dày 17, hậu 6.
- Route `/design`: thiết kế mới → `workshops.active!(count: false)`; có `design_id` → `workshops.find(existing[:workshop_id])`. Truyền vào `design_service.call(..., workshop:)`. Phần áp / giữ ảnh chụp sau đó giữ nguyên như US-2a.

- [ ] **Step 1: Test đỏ `design_service_test`:**
  - Có workshop 2 vật liệu (MDF thường mặc định, MDF lõi xanh "chống ẩm") → `client.calls.first[:messages].first[:content]` chứa "MDF lõi xanh", "chống ẩm", "(mặc định)", "Xưởng đang dùng: Xưởng A".
  - `system_` của 2 lần gọi với 2 xưởng khác nhau bằng nhau; không chứa "MDF chống ẩm", "thickness 18", "Gỗ sồi '#C8A165'"; có chứa "Xưởng không có".
  - Không truyền workshop → user message như cũ (`prompt` hoặc "Spec hiện tại…").
- [ ] **Step 2: Test đỏ route:**
  - `/design` không `design_id` → service nhận `workshop[:name] == "Xưởng mặc định"` (đang dùng).
  - `/design` với `design_id` của thiết kế lưu ở Xưởng A, trong khi xưởng mặc định đang dùng → service nhận Xưởng A.
  - AS-2.6 qua route: service giả trả spec vật liệu "MDF thường" và `notes: ["Xưởng không có gỗ sồi, dùng MDF thường"]` → response `spec.notes` có đúng câu đó một lần, không thêm "Xưởng không có MDF thường…".
  - AS-2.5 qua route: service giả trả vật liệu "mdf lõi xanh" (khác hoa/thường) ở xưởng có MDF lõi xanh → response vật liệu "MDF lõi xanh", dày theo xưởng, không có ghi chú.
- [ ] **Step 3:** Viết code.
- [ ] **Step 4:** `make test` xanh.
- [ ] **Step 5: Commit** `feat(ai): workshop materials and rules in design prompt [US-2]`, kèm `[x] T205`.

### Task 2 (T208 phần 1): trang quản lý xưởng – danh sách, tạo, sửa · **L**

**Files:**
- Create: `ui/src/components/WorkshopManager.tsx`, `ui/src/components/WorkshopForm.tsx`
- Modify: `ui/src/api/client.ts`, `ui/src/types/index.ts`, `ui/src/components/StatusBar.tsx`, `ui/src/App.tsx`, `ui/src/styles.css`

**Interfaces:**
- `ApiResult` lỗi thêm `fieldErrors?: Record<string, string>`:
  - khi `errors` của backend là object → `fieldErrors` = object đó;
  - `errors` = các thông báo của nó.
  - Chỗ dùng cũ không đổi.
- `api.createWorkshop(attrs: WorkshopInput)`, `api.updateWorkshop(id, attrs: WorkshopInput)`, `api.deleteWorkshop(id, moveTo?: number)`. `WorkshopInput` = `Workshop` bỏ `id`, `is_active`, `design_count`.
- Thanh trên cùng có nút "Quản lý xưởng" mở `WorkshopManager` thay cho vùng làm việc chính; nút "Đóng" quay lại.
- `WorkshopManager`:
  - danh sách xưởng: tên, nhãn "Đang dùng", số thiết kế;
  - nút "Dùng xưởng này" (gọi `onSwitch` có sẵn), "Sửa", "Xoá" (Task 3);
  - nút "+ Xưởng mới" mở form điền sẵn bản sao xưởng đang dùng, tên để trống.
- `WorkshopForm`:
  - ô tên, dày hậu, khe cánh, khe ray;
  - chiều dài ray: chọn 250…650 bước 50;
  - dán cạnh: chỉ hiện "Dán cạnh lộ" (`exposed`), chưa có lựa chọn khác;
  - bảng vật liệu: tên, màu, dày, khổ dài, khổ rộng, ghi chú, mặc định (radio), xoá dòng; nút "+ Thêm vật liệu";
  - lỗi theo trường hiện ngay dưới ô có khoá tương ứng; lỗi `materials` hiện trên bảng;
  - lưu thành công → gọi `onSaved()` để App tải lại xưởng (xem trước chạy lại vì `workshop` đổi).

- [ ] **Step 1:** Viết code theo các điểm trên.
- [ ] **Step 2:** `make test` xanh (typecheck UI).
- [ ] **Step 3:** `make restart`. Kiểm bằng playwright:
  - mở trang xưởng thấy "Xưởng mặc định" đang dùng (AS-2.1);
  - tạo "Xưởng B" khe 4 chỉ MDF lõi xanh → có trong danh sách, xưởng mặc định không đổi (AS-2.2);
  - nhập dày 0 ở vật liệu → lỗi hiện đúng ô (AS-2.8).
- [ ] **Step 4: Commit** `feat(ui): workshop manager with create and edit [US-2]` (chưa tick T208).

### Task 3 (T208 phần 2): xoá xưởng, README · **M**

**Files:**
- Modify: `ui/src/components/WorkshopManager.tsx`, `ui/src/styles.css`, `README.md`

**Interfaces:**
- Nút "Xoá":
  - **Xưởng đang dùng:** khoá nút, kèm gợi ý "Chọn xưởng khác trước khi xoá".
  - **Xưởng cuối cùng:** khoá nút.
  - **Xưởng còn thiết kế** (`design_count > 0`): bấm Xoá mở hộp xác nhận ngay trên dòng: "Chuyển N thiết kế sang: [chọn xưởng khác]" + "Xoá xưởng" + "Huỷ". Không có thiết kế thì chỉ cần "Xoá xưởng" / "Huỷ".
  - **Lỗi 409 / 422:** hiện thông báo trên dòng đó.
  - **Xoá thành công:** gọi `onSaved()`.
- README:
  - thay đoạn "Xưởng đang dùng" bằng mục **"Thông số xưởng"**:
    - các trường và khoảng hợp lệ: dày 6–50, khổ dài 300–5000, khổ rộng 300–2500 và không lớn hơn khổ dài, khe cánh 0–10, khe ray 0–30, ray 250–650 bước 50, đúng một vật liệu mặc định, tên không trùng;
    - chọn và quản lý xưởng;
    - thiết kế đã lưu giữ thông số lúc tạo;
    - xoá phải chuyển thiết kế, không xoá được xưởng đang dùng / xưởng cuối;
    - AI chọn vật liệu theo danh sách và công dụng ("chống ẩm");
  - giữ dòng nhắc `pg_dump`.

- [ ] **Step 1:** Viết code.
- [ ] **Step 2:** `make test` xanh.
- [ ] **Step 3:** Playwright: xoá xưởng có thiết kế → bắt chọn xưởng chuyển sang → xoá được, thiết kế chuyển sang (AS-2.9); xưởng đang dùng không xoá được.
- [ ] **Step 4: Commit** `feat(ui): delete workshop with design move, README workshop settings [US-2]`, kèm `[x] T208`.

## Ước lượng

| Việc | Cỡ |
|---|---|
| 1 T205 AI theo xưởng | M |
| 2 Trang quản lý: danh sách, tạo, sửa | L |
| 3 Xoá xưởng + README | M |
| **Tổng** | M: 2 · L: 1 → **~7–9 giờ** người làm tay |

## Lát cắt dọc và kiểm chứng AS

Thứ tự: AI theo xưởng (server, rủi ro prompt) → quản lý xưởng tạo/sửa (UI dùng API có sẵn) → xoá + tài liệu.

| AS | Kiểm chứng ở US-2b |
|---|---|
| AS-2.1 | Ảnh trang quản lý: "Xưởng mặc định" đang dùng |
| AS-2.2 | Ảnh tạo Xưởng B trên giao diện; xưởng mặc định không đổi |
| AS-2.3 | Test route `/design` nhận xưởng đang dùng (phần AI còn thiếu ở 2a) |
| AS-2.5 | Test prompt (danh sách + quy tắc chống ẩm) + test route khớp vật liệu. Claude thật: chưa có API key, PR ghi cách tự kiểm |
| AS-2.6 | Test route: ghi chú của AI giữ nguyên, không lặp |
| AS-2.8 | Ảnh lỗi theo ô khi nhập dày 0 |
| AS-2.9 | Ảnh xoá xưởng phải chọn xưởng chuyển sang; xưởng đang dùng bị khoá |

## Quyết định đã ghi

1. **Xưởng đưa cho AI khi sửa thiết kế đã lưu là xưởng của thiết kế**, không phải xưởng đang dùng: vật liệu của thiết kế đã lưu được giữ theo ảnh chụp, nên AI cần thấy đúng danh sách đó.
2. **Tạo xưởng mới điền sẵn từ xưởng đang dùng**, cho nhanh (AS-2.2 chỉ đổi khe và vật liệu).
3. **Không có bước xác nhận khi lưu sửa xưởng**: sửa xưởng không đổi thiết kế đã lưu (AS-2.7), chỉ ảnh hưởng thiết kế mới.
4. **Dán cạnh chỉ có "exposed"** vì lõi chỉ hỗ trợ một kiểu. Ô hiện chỉ đọc.
5. **Ghi chú "Xưởng không có…" vẫn lưu trong spec** của thiết kế: đó là thông tin cho người làm, không ảnh hưởng kích thước.
