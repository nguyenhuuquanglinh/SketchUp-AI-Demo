# US-3 Cấu tạo chi tiết hơn (hộp hộc kéo + phụ kiện) – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mỗi hộc kéo có hộp đầy đủ (mặt, 2 thành, hậu, đáy) trong xem trước, lệnh dựng và bảng cắt; tủ có bảng vật tư phụ kiện (bản lề, ray, tay nắm) tách khỏi bảng cắt ván.

**Architecture:** Lõi thuần Ruby (Ruby 2.6, `extension/ai_cabinet/core/`): `DrawerSlide.fit(spec)` tính chiều dài ray vừa lòng tủ; `CabinetGenerator` sinh hộp hộc; `FurnitureFactory` thêm ghi chú ray; `Hardware.call(spec, panels)` đếm phụ kiện từ danh sách tấm. Server trả `hardware` trong `/preview` và thêm sheet "Phụ kiện" vào file Excel. UI thêm bảng "Phụ kiện" dưới bảng cắt.

**Tech Stack:** Ruby 2.6 core (kiểm bằng `make check-core-syntax`), Sinatra server, React + TypeScript, Minitest, SketchUp giả lập (US-0).

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` mục US-3 (AS-3.1..AS-3.4, FR-16, FR-17); thiết kế `docs-AI/specs/giai-doan-2/plan.md` mục "Hộp hộc kéo và phụ kiện (US-3)" và mục bảng cắt (dán cạnh: không dán thành / đáy hộp hộc).

## Global Constraints

- Hộp hộc: rộng ngoài = lòng khoang − 2 × `production.drawer_slide_gap`; cao = `drawer_height` − 40; sâu = `production.drawer_slide_length`; lòng tủ không đủ (lòng sâu − 10 < ray) → bội 50 lớn nhất vừa lòng tủ + ghi chú.
- Vai trò mới: `:drawer_side` (2 thành), `:drawer_back` (hậu hộp), `:drawer_bottom` (đáy). Cả ba dùng vật liệu thùng (`carcass`, dày `material.thickness`). Ván hậu (`back`) chỉ dùng cho tấm hậu tủ giáp tường. Không dán cạnh cả ba.
- Bản lề / cánh theo chiều cao cánh: ≤ 900 → 2; ≤ 1500 → 3; ≤ 2000 → 4; > 2000 → 5. Ray: 1 cặp / hộc, ghi chiều dài. Tay nắm: 1 / cánh + 1 / mặt hộc. Hằng số trong `Hardware`.
- Phụ kiện không vào bảng cắt; lệnh dựng không dựng hình phụ kiện (AS-3.4).
- Core chạy được trên Ruby 2.6 (không dùng cú pháp mới hơn). Chữ hiển thị tiếng Việt.
- Thiết kế lưu trước giai đoạn 2 không có hộc kéo vẫn cho đúng danh sách tấm cũ (`legacy_regression_test` giữ nguyên).
- Commit một tác giả `nguyenhuuquanglinh`, không co-author.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Kỹ thuật | Hộp hộc chồng lên đáy tủ, đợt cố định, vách hay hộp bên cạnh khi ván dày / hộc thấp / khoang hẹp | Test bất biến: với mọi spec biên, không tấm hộp hộc nào giao thể tích với tấm thùng hay hộp khác; khoang quá hẹp thì không sinh hộp. Làm Task 1 trước. |
| R2 | Phạm vi | Test cũ ghim số tấm / số dòng bảng cắt (tủ áo 3 cánh 2 hộc tính tay, đối chiếu US-0) sẽ đổi | Cập nhật bằng số **tính tay** của hộp hộc (ghi phép tính trong test), không nới điều kiện. |
| R3 | Kỹ thuật | Ghi chú "ray không vừa" lặp lại hoặc còn sót sau khi sửa chiều sâu, vì spec đi vòng UI ↔ server nhiều lần | `FurnitureFactory` gỡ ghi chú ray cũ rồi mới thêm ghi chú đúng (nếu cần). Test lặp build 2 lần và test tăng chiều sâu. |

## Review Focus

1. Ván dày 50 mm, hộc cao 60 mm (hộp cao 20 mm, thấp hơn dày đáy hộp): không sinh hộp, thêm ghi chú "Hộc K1-1 quá thấp để làm hộp với ván 50 mm"; các trường hợp khác hộp không chồng lên đáy tủ hay đợt cố định phía trên.
2. Tủ nông có hộc (kitchen_wall sâu 150): ray rút còn bội 50 vừa lòng, đúng một ghi chú, phụ kiện ghi đúng chiều dài ray đã rút.
3. Build lại spec đã có ghi chú ray, hoặc tăng chiều sâu cho đủ ray: không lặp ghi chú, ghi chú cũ biến mất.
4. Khoang hẹp hơn 2 × khe ray + 2 × dày ván: không sinh hộp (không tấm âm / không tấm thành thiếu đáy), không lỗi.
5. Giường và tủ không cánh, không hộc: danh sách phụ kiện rỗng, bảng UI ghi "Không có phụ kiện".

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T301 hộp hộc + `DrawerSlide` + ghi chú ray (rủi ro nhất) | L (~3h) |
| 2 | T302 `Hardware` | M (~1.5h) |
| 3 | T303 `/preview` trả `hardware`, sheet Excel "Phụ kiện" | M (~1.5h) |
| 4 | T304 đối chiếu US-0 có ca hộp hộc | S (~1h) |
| 5 | T305 UI bảng "Phụ kiện" | M (~1.5h) |

Tổng ~8.5h (≈ 1 ngày công), 5 việc → không tách. Thứ tự: core (hộp hộc → phụ kiện) → API / file xuất → đối chiếu lệnh dựng → UI. Sau Task 1 xem trước và bảng cắt đã có hộp hộc; sau Task 3 API có phụ kiện; Task 5 hoàn tất giao diện.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-3.1 | `drawer_box_test`: kích thước hộp theo công thức tay; bất biến không chồng tấm. Bảng cắt có "Thành hộc", "Hậu hộc", "Đáy hộc". Đối chiếu lệnh dựng (cầu nối giả lập) có hộp hộc và khớp (Task 4). Ảnh xem trước. |
| AS-3.2 | `hardware_test`: ray theo cặp, chiều dài = ray đã chọn; tay nắm theo số mặt hộc. Ảnh bảng "Phụ kiện". |
| AS-3.3 | `hardware_test`: bản lề theo các ngưỡng 900 / 1500 / 2000 (cánh đúng ngưỡng và vượt 1 mm); tay nắm theo số cánh. |
| AS-3.4 | Test bảng cắt không có dòng phụ kiện; route `/preview` có `hardware` riêng; Excel có sheet "Phụ kiện", CSV chỉ có tấm cắt; đối chiếu lệnh dựng không có hình phụ kiện. |

## Quyết định (theo hướng đề xuất)

1. **Vật liệu hộp (chủ dự án chốt 2026-12-11):** 2 thành, hậu hộp và đáy hộp đều dùng ván thùng (`carcass`). Ván hậu chỉ dùng cho tấm hậu tủ giáp tường. Khác `plan.md` (đáy dùng vật liệu hậu) và `tasks.md` T301 ("vật liệu hậu"); quyết định của chủ dự án thay cho hai chỗ đó.
2. **Vị trí hộp:** mặt trước hộp ở y = 0 (ngay sau mặt hộc), x lùi khe ray mỗi bên, z = đáy ô hộc + 20 (ô đầu tiên không thấp hơn mặt trên đáy tủ). Đáy hộp (dày ván thùng) nằm giữa 2 thành, dưới cùng, dài tới mặt trước hậu hộp; hậu hộp nằm giữa 2 thành, đặt trên đáy.
3. **Ghi chú ray:** "Ray <X> mm không vừa lòng tủ sâu <D> mm, dùng ray <Y> mm". Nằm trong `notes` của spec (giống ghi chú vật liệu US-2), gỡ và tính lại mỗi lần build.
4. **CSV giữ nguyên chỉ có tấm cắt** (dùng cho phần mềm cắt); phụ kiện chỉ thêm vào Excel (sheet "Phụ kiện") và màn hình.
5. **Phụ kiện dạng dòng** `{name, unit, quantity, detail}`: "Bản lề" (cái), "Ray hộc kéo <L> mm" (cặp), "Tay nắm" (cái); bỏ dòng số lượng 0.

---

### Task 1: Hộp hộc kéo (T301)

**Files:**
- Create: `extension/ai_cabinet/core/drawer_slide.rb`
- Modify: `extension/ai_cabinet/core/generators/cabinet_generator.rb`, `extension/ai_cabinet/core/furniture_factory.rb`, `extension/ai_cabinet/core/cut_list.rb` (`ROLE_LABELS`: `drawer_side` "Thành hộc", `drawer_back` "Hậu hộc", `drawer_bottom` "Đáy hộc")
- Test: `extension/test/drawer_box_test.rb`; cập nhật số tính tay trong `extension/test/cut_list_test.rb`, `extension/test/furniture_factory_test.rb` nếu chúng ghim số tấm có hộc

**Interfaces:**
- Produces: `DrawerSlide.fit(spec) → [length_mm, note_or_nil]` (spec đã qua `Defaults.apply`); `DrawerSlide::NOTE_PATTERN` (Regexp nhận ghi chú ray). Panel roles `:drawer_side`, `:drawer_back`, `:drawer_bottom`, tên "Thành hộc K1-1 trái" / "Thành hộc K1-1 phải" / "Hậu hộc K1-1" / "Đáy hộc K1-1".

- [ ] **Step 1: Test đỏ** (`drawer_box_test.rb`), tủ áo 1 khoang rộng 600, ván 17, hậu 6, sâu 580, khe ray 13, ray 350, 2 hộc cao 200:
  - `test_each_drawer_has_front_two_sides_back_and_bottom`: mỗi hộc đủ 4 vai trò + 1 mặt.
  - `test_box_size_by_hand`: lòng khoang = 600 − 2×17 = 566 → rộng ngoài 566 − 26 = 540; cao 160; thành 17 × 350 × 160; hậu hộp (540 − 34) × 17 × (160 − 17); đáy (540 − 34) × (350 − 17) × 17. Cả bốn tấm vật liệu `carcass`, không tấm hộp nào vật liệu `back`.
  - `test_box_parts_have_no_edge_banding`.
  - `test_slide_shortened_when_cabinet_too_shallow`: sâu 300 (lòng 294 − 10 = 284) → ray 250, ghi chú "Ray 350 mm không vừa lòng tủ sâu 294 mm, dùng ray 250 mm" đúng một lần.
  - `test_note_not_duplicated_and_removed_when_deep_enough`: build lại spec kết quả → vẫn 1 ghi chú; tăng sâu lên 580 → không còn ghi chú ray, ghi chú khác giữ nguyên.
  - `test_no_box_when_section_too_narrow`: khoang lòng ≤ 2 × khe + 2 × dày → chỉ có mặt hộc.
  - `test_no_box_when_drawer_too_low_for_board`: ván 50, hộc cao 60 (hộp 20 ≤ dày đáy 50) → chỉ có mặt hộc, có ghi chú hộc quá thấp.
  - `test_boxes_do_not_overlap_carcass_or_each_other`: với spec mặc định mọi loại tủ, spec biên wardrobe 3 khoang × 2 hộc, và spec ván 50 / hộc 60: không cặp (tấm hộp, tấm khác trừ mặt hộc) nào giao thể tích > 0,01 mm³.
- [ ] **Step 2: Chạy, thấy đỏ:** `make test-core` hoặc lệnh test extension hiện có (xem Makefile). Expected: thiếu tấm `drawer_side`.
- [ ] **Step 3: Code** theo Quyết định 1–3. `FurnitureFactory.build` gỡ ghi chú khớp `NOTE_PATTERN` rồi thêm ghi chú của `DrawerSlide.fit` khi tủ có hộc.
- [ ] **Step 4: Xanh** cả `make test` và `make check-core-syntax`. Test cũ đổi vì có thêm tấm: sửa số kỳ vọng bằng phép tính tay ghi trong test.
- [ ] **Step 5: Commit** `feat(core): full drawer boxes with slide fit note [US-3]` kèm `[x] T301`.

### Task 2: Phụ kiện (T302)

**Files:** Create `extension/ai_cabinet/core/hardware.rb`; Test `extension/test/hardware_test.rb`

**Interfaces:**
- Consumes: `DrawerSlide.fit`, panel roles `:door`, `:drawer_front`.
- Produces: `Hardware.call(spec, panels) → [{ name:, unit:, quantity:, detail: }]`; `Hardware::HINGE_RULES = [[900, 2], [1500, 3], [2000, 4]]`, quá 2000 → 5.

- [ ] **Step 1: Test đỏ:** cánh cao 900 → 2, 901 → 3, 1500 → 3, 2000 → 4, 2001 → 5 bản lề; tủ 2 cánh cao 1917 + 2 hộc → "Bản lề" 8 cái, "Ray hộc kéo 350 mm" 2 cặp, "Tay nắm" 4 cái; tủ nông → tên ray theo chiều dài đã rút; giường và kệ không cánh → `[]`; `detail` của bản lề ghi số cánh theo nhóm chiều cao (vd "2 cánh × 4").
- [ ] **Step 2: Đỏ.** **Step 3: Code.** **Step 4: Xanh** + `make check-core-syntax`.
- [ ] **Step 5: Commit** `feat(core): hardware list by fixed rules [US-3]` kèm `[x] T302`.

### Task 3: API và file xuất (T303)

**Files:** `server/lib/ai_furniture/routes/core.rb`, `server/lib/ai_furniture/routes/cut_list.rb`, `server/lib/ai_furniture/services/cut_list_export.rb`; tests `server/test/cut_list_export_test.rb`, `server/test/routes/core_routes_test.rb`

**Interfaces:** `/preview` thêm `hardware: [...]`; `CutListExport.to_xlsx(cut_list, title:, hardware: [])` thêm sheet "Phụ kiện" (cột: Tên, Quy cách, Đơn vị, Số lượng) khi có phụ kiện; `GET /designs/:id/cut-list?format=json` thêm `hardware`.

- [ ] **Step 1: Test đỏ:** `/preview` tủ có cánh + hộc trả `hardware` đúng; bảng cắt trong cùng response không có dòng tên "Bản lề"/"Ray"/"Tay nắm"; xlsx có sheet "Phụ kiện" với 3 dòng; CSV không có chữ "Bản lề"; giường → `hardware: []`, không có sheet.
- [ ] **Step 2–4:** đỏ → code → xanh `make test`.
- [ ] **Step 5: Commit** `feat(api): hardware in preview and Excel export [US-3]` kèm `[x] T303`.

### Task 4: Đối chiếu lệnh dựng (T304)

**Files:** `extension/test/build_verification_test.rb`

- [ ] **Step 1:** Thêm ca `kitchen_base` 2 khoang, khoang trái 3 hộc; khẳng định nhật ký dựng có đủ "Thành hộc", "Hậu hộc", "Đáy hộc" của cả 3 hộc, đối chiếu ĐẠT (số tấm, vị trí, kích thước, vật liệu, một bước Undo) và không có tấm nào tên phụ kiện.
- [ ] **Step 2:** Chạy; nếu ĐẠT ngay (cơ chế đối chiếu đã bao mọi tấm) thì ghi nhận là test ghim, không sửa builder. `make test` xanh; `make bridge-fake` + `make verify-log` bằng tay cho ca này, lưu nhật ký vào `tmp/us3-kiem-chung/`.
- [ ] **Step 3: Commit** `test(bridge): build verification covers drawer boxes [US-3]` kèm `[x] T304`.

### Task 5: UI bảng phụ kiện (T305)

**Files:** Create `ui/src/components/HardwareList.tsx`; modify `ui/src/components/CutListPanel.tsx`, `ui/src/components/PreviewPanel.tsx` (truyền `hardware`), `ui/src/types/index.ts` (`HardwareItem`, `PreviewResult.hardware`), `ui/src/styles.css`

- [ ] **Step 1:** Bảng "Phụ kiện" dưới bảng cắt (tab "Bảng cắt"): cột Tên, Quy cách, Đơn vị, Số lượng; rỗng → "Không có phụ kiện". Ghi chú dưới bảng: "Phụ kiện không nằm trong bảng cắt ván."
- [ ] **Step 2:** `make test` (typecheck) xanh.
- [ ] **Step 3:** `make restart`, kiểm bằng Playwright: tủ áo 3 khoang có 2 hộc ở khoang giữa → xem trước có hộp hộc (danh sách chi tiết), tab bảng cắt có "Thành hộc/Hậu hộc/Đáy hộc" và bảng "Phụ kiện" đúng số; giường → "Không có phụ kiện". Ảnh vào `tmp/us3-kiem-chung/`.
- [ ] **Step 4: Commit** `feat(ui): hardware list under cut list [US-3]` kèm `[x] T305`.
