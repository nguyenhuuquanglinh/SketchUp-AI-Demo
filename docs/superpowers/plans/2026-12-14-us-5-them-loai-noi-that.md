# US-5 Thêm loại nội thất – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Thêm 4 loại: tủ giày (`shoe_cabinet`), tủ đầu giường (`nightstand`), bàn học (`desk`), giường có ngăn kéo (`bed_drawers`, 1–4 ngăn). Mỗi loại có mặc định, ràng buộc, xem trước, lệnh dựng, bảng cắt và phụ kiện. Danh sách loại trên giao diện tự cập nhật.

**Architecture:** Lõi thuần Ruby (`extension/ai_cabinet/core/`).
- `shoe_cabinet` và `nightstand` chỉ cần mặc định, vì đều dùng `CabinetGenerator`.
- `desk` có generator mới `DeskGenerator` và dùng lại khối `cabinet` của spec (rộng / cao / sâu, đúng 1 khoang mô tả hộc treo).
- `bed_drawers` dùng `BedGenerator` với `bed.drawers` 1–4.
- Hộp hộc kéo của US-3 tách thành `Generators::DrawerParts` để tủ, bàn và giường dùng chung.
- `DrawerSlide` tính lòng sâu cho ray theo từng loại.
- Schema, prompt và kiểu TS (sinh từ schema) thêm enum loại và `bed.drawers`.

**Tech Stack:** Ruby 2.6 core (`make check-core-syntax`), Sinatra server, React + TS, Minitest, cầu nối SketchUp giả lập (US-0).

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` US-5 (AS-5.1..AS-5.5, FR-20, FR-21), tiêu chí thành công mục 5 (9 loại, đối chiếu 100 %); `docs-AI/specs/giai-doan-2/plan.md` mục "Loại mới (US-5)", Q5 (mặt bàn học vào bảng cắt).

## Global Constraints

- Loại và nhãn: `shoe_cabinet` "Tủ giày", `desk` "Bàn học", `nightstand` "Tủ đầu giường", `bed_drawers` "Giường có ngăn kéo".
- Mặc định:
  - `shoe_cabinet`: rộng 1000, cao 1000, sâu 350, len chân 50; 1 khoang `shelves` 3 (4 tầng), `doors` 2.
  - `nightstand`: rộng 450, cao 550, sâu 400, len chân 50; 1 khoang `drawers` 2, `drawer_height` 230, `doors` 0, `shelves` 0.
  - `desk`: rộng 1200, cao 750, sâu 600, `plinth_height` 0, `countertop` false; 1 khoang `drawers` 1, `drawer_height` 140, `doors` 0, `shelves` 0.
  - `bed_drawers`: như `bed` nhưng `frame_height` 450 và `drawers` 2 (1 mỗi bên). `bed` có `drawers` 0.
- Bàn học: mặt bàn vai trò `:desk_top`, vật liệu thùng, **vào bảng cắt**, dán 4 cạnh. Khác `:countertop` của tủ bếp, vốn không vào bảng cắt. Vai trò mới `:modesty` có nhãn bảng cắt "Vách yếm".
- Ràng buộc mới (thông báo tiếng Việt, có tên trường):
  - `desk`:
    - đúng 1 khoang, `shelves` 0, `doors` 0, `drawers` 0–2, `plinth_height` 0, `countertop` false;
    - cao 600–900, sâu 400–900;
    - rộng ≥ 2 × dày + 400 (cột hộc) + dày + 500 (chỗ để chân) khi có hộc;
    - tổng cao hộc ≤ cao − dày − 450 (khoảng để chân).
  - `bed_drawers`: `frame_height` ≥ 420; `bed.drawers` nguyên 1–4 (với `bed` phải = 0); đỉnh hộp hộc thấp hơn đáy thanh đỡ ≥ 10 mm.
- Ray hộc theo từng loại:
  - tủ: lòng sâu = sâu − dày hậu;
  - bàn: lòng sâu = sâu − dày ván (vách yếm);
  - giường: lòng sâu = nửa rộng khung − 15 (nửa đà giữa) − dày mặt hộc.
  - Mọi loại đều trừ 10 và làm tròn xuống bội 50, như US-3.
- Spec cũ (thiết kế đã lưu, chưa có `bed.drawers`) cho đúng danh sách tấm cũ: `legacy_regression_test` giữ nguyên.
- Core chạy trên Ruby 2.6. Commit một tác giả `nguyenhuuquanglinh`, không co-author.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Kỹ thuật | Hộc ngăn kéo giường chồng lên thanh đỡ, đà giữa, chân giữa hay hộc bên kia; hộc treo của bàn chồng lên mặt bàn, vách yếm | Test bất biến: không cặp tấm nào giao thể tích (trừ cặp tiếp xúc mặt), áp cho mặc định và biên của cả hai loại. Làm giường và bàn trước phần đăng ký UI. |
| R2 | Kỹ thuật | Tách `DrawerParts` khỏi `CabinetGenerator` làm lệch hộp hộc US-3 | Tách trong Task 2 với `drawer_box_test`, `cut_list_test` và đối chiếu US-0 giữ nguyên, không sửa số. |
| R3 | Phạm vi | Bàn học dùng khối `cabinet` nên form hiện cả "Len chân", "Mặt đá", "Cánh", "Đợt" vô nghĩa | Form ẩn các trường đó khi `type = desk` (Task 3). Validator vẫn chặn nếu AI hoặc API gửi lên. |

## Review Focus

1. Bàn 600 mm có 1 hộc (dưới mức rộng tối thiểu): báo lỗi rõ về chỗ để chân, không sinh tấm âm.
2. Giường đơn hẹp nhất (nệm 700), nệm dài ngắn nhất (1600) với 4 ngăn kéo: các hộp không chồng nhau, không chạm chân giữa, và không chạm đà giữa; ray rút còn bội 50 kèm ghi chú.
3. Giường `bed_drawers` cao 700 (biên trên): hộc vẫn dưới thanh đỡ ≥ 10 mm, mặt hộc không trùm thành giường.
4. Thiết kế giường cũ không có `bed.drawers`: mở lại vẫn hợp lệ, cùng danh sách tấm.
5. AI trả `type: "desk"` có `doors` > 0 hoặc 2 khoang: thông báo đúng trường bị sai, không lỗi 500.

## Ước lượng và thứ tự lát cắt dọc

| Task | Việc | Ước lượng |
|---|---|---|
| 1 | T504 + T505: `bed_drawers` (rủi ro hình học cao nhất) + đăng ký | L (~3.5h) |
| 2 | T502: `DrawerParts` + `DeskGenerator` + ràng buộc | L (~3.5h) |
| 3 | T503: đăng ký `desk` + form ẩn trường | M (~2h) |
| 4 | T501: `shoe_cabinet`, `nightstand` | S (~1h) |
| 5 | T506: đối chiếu US-0 + bảng cắt đủ 9 loại | S (~1h) |
| 6 | T507: README 9 loại | S (~0.5h) |

Tổng khoảng 12h, vượt 1 ngày công. Chủ dự án đã duyệt 2026-12-17: **giữ một story, một nhánh, một PR**.

Thứ tự theo rủi ro: giường → bàn → hai loại tủ chỉ có mặc định → đối chiếu toàn bộ → README. Mỗi task kết thúc thì loại đó đã có từ core qua API tới UI: danh sách loại đọc từ `Catalog`, nên đăng ký xong là xuất hiện trên giao diện.

## Kiểm chứng từng AS

| AS | Cách kiểm |
|---|---|
| AS-5.1 | `catalog_test` (mặc định hợp lệ, enum khớp schema); test tủ giày 1000 × 1000 có 3 đợt, 2 cánh; đối chiếu lệnh dựng bằng cầu nối giả lập (Task 5). Prompt có mô tả "tủ giày". Playwright: chọn loại "Tủ giày", ảnh xem trước và bảng cắt. Chat AI thật chưa kiểm được (chưa có key); test route với client giả trả `shoe_cabinet`. |
| AS-5.2 | `desk_generator_test`: có "Mặt bàn" (`desk_top`, vào bảng cắt, không nằm ở mục mặt đá), 2 hông, vách yếm, 1 hộp hộc theo US-3 (mặt, 2 thành, hậu, đáy), ray 1 cặp. Ảnh bàn học. |
| AS-5.3 | `catalog_test`: mặc định `nightstand` hợp lệ; test 2 hộp hộc, 0 cánh; đối chiếu lệnh dựng. |
| AS-5.4 | `bed_drawers_test`: nệm 1600 mặc định → 2 hộp ở x đối xứng, y trong 750 mm đầu phía chân; 4 ngăn → 2 mỗi bên, ngăn thứ hai sau ngăn thứ nhất; 1 và 3 ngăn → xếp trái, phải, trái; khe đỉnh hộp ↔ đáy thanh đỡ ≥ 10; không giao thể tích với thanh đỡ, nan, đà, chân giữa. Ảnh nhìn bên hông. |
| AS-5.5 | `spec_validator_test`: bàn hẹp, bàn có cánh, `frame_height` 400 cho `bed_drawers`, `bed.drawers` 0 hoặc 5 → lỗi tiếng Việt nêu trường. Playwright: nhập giá trị vô lý, thấy lỗi. |

## Quyết định (chủ dự án duyệt 2026-12-17)

1. **Bàn học dùng khối `cabinet`**, không thêm khối `desk` vào schema. `sections[0].drawers` là số hộc treo. Plan giai đoạn 2 chỉ nêu `bed.drawers`. Lý do: không đổi `required` của schema gửi cho Claude; form, bảng cắt và ray dùng lại được.
2. **Hình học bàn học:**
   - 2 hông cao bằng chiều cao trừ dày mặt; mặt bàn đặt trên 2 hông.
   - Vách yếm cao 350, sát mép sau, dưới mặt bàn.
   - Cột hộc treo rộng lòng 400 ở **bên phải**, có "Vách treo" (vai trò `:divider`) ngăn với chỗ để chân.
   - Hộc xếp từ trên xuống. Mặt hộc phủ ngoài như tủ; hộp hộc theo US-3 (cao = hộc − 40).
3. **Hình học ngăn kéo giường:**
   - Mặt hộc nằm dưới thành giường, sát mặt ngoài: trái x 0..dày mặt hộc, phải đối xứng.
   - Mặt hộc cao từ 20 mm trên sàn tới đáy thành giường (trừ khe cánh).
   - Người dùng chọn 1–4 ngăn (mặc định 2), tối đa 2 ngăn mỗi bên. Ngăn thứ i (đếm từ 0) ở bên trái nếu i chẵn, bên phải nếu i lẻ; vị trí trên bên đó là `i / 2` (0 = phía chân).
   - Mỗi ngăn chiếm một ô dài 700 mm theo chiều dài giường. Ô đầu tiên cách mặt trong cuối giường 50 mm, ô thứ hai nằm ngay sau. Mặt hộc thu vào `door_gap / 2` ở mỗi đầu ô.
   - Hộp hộc mở theo phương ngang giường. Đỉnh hộp = đáy thành giường − 20.
4. **Tủ giày sâu 300–380 chỉ là hướng dẫn cho AI và giá trị mặc định**, validator không chặn: khách vẫn có thể đặt tủ giày sâu 400.
5. Form có ô "Số ngăn kéo" (1–4) khi loại là giường có ngăn kéo. Giường thường không có ô này (`drawers` luôn 0).
6. Xem trước nhìn bên hông khi spec có khối `bed` (thay cho `type === 'bed'`), để giường có ngăn kéo cũng nhìn từ bên hông.

---

### Task 1: Giường có ngăn kéo (T504, T505)

**Files:**
- Modify: `ui/src/components/SpecForm.tsx` (ô "Số ngăn kéo" 1–4 khi `type = bed_drawers`), `extension/ai_cabinet/core/generators/bed_generator.rb`, `extension/ai_cabinet/core/drawer_slide.rb`, `extension/ai_cabinet/core/spec_validator.rb`, `extension/ai_cabinet/core/defaults.rb`, `extension/ai_cabinet/core/catalog.rb`, `extension/ai_cabinet/core/furniture_factory.rb`, `shared/schema/furniture_spec.schema.json` (enum + `bed.drawers` integer, có trong `required`), `server/lib/ai_furniture/services/prompt.rb`, `ui/src/components/PreviewPanel.tsx`, `ui/src/components/OptionsPicker.tsx`, `docs-AI/specs/giai-doan-2/tasks.md`
- Test: `extension/test/bed_drawers_test.rb` (mới), `extension/test/spec_validator_test.rb`, `extension/test/hardware_test.rb`

**Interfaces:**
- Produces:
  - `DrawerSlide.available_depth(spec) -> Float`, dùng trong `fit(spec)` cho cả ba nhóm loại;
  - `DrawerSlide.drawers?(spec)` đúng cả khi `bed.drawers > 0`;
  - `BedGenerator::DRAWER_FLOOR_GAP = 20`, `DRAWER_LENGTH = 700`, `DRAWER_FOOT_OFFSET = 50`;
  - `BedGenerator.drawer_box_top(frame_height) -> Float` và `BedGenerator.ledger_bottom(frame_height) -> Float`; validator gọi hai hàm này.
- Vai trò tấm: `:drawer_front`, `:drawer_side`, `:drawer_back`, `:drawer_bottom` (như US-3).

- [ ] Step 1: Viết `bed_drawers_test.rb` (đỏ). Các test:
  - `test_default_has_two_drawers_at_foot_end`: 2 `drawer_front`, 2 `drawer_bottom`; mặt hộc trái min_x = 0, phải max_x = rộng khung; y ⊂ [dày + 50, dày + 750].
  - `test_four_drawers_two_per_side`: `drawers` 4 → mỗi bên 2 mặt hộc, ô thứ hai y ⊂ [dày + 750, dày + 1450]; `drawers` 1 → chỉ bên trái; `drawers` 3 → trái 2, phải 1.
  - `test_boxes_clear_ledgers`: với `frame_height` 420 và 700, max_z hộp ≤ min_z thanh đỡ − 10.
  - `test_no_overlap`: nệm 700 / 1600 / 2400, `frame_height` 420 / 700; không tấm nào giao thể tích dương với tấm khác (trừ nệm).
  - `test_slide_length_fits_half_width`: nệm 700 → ray ≤ (rộng khung / 2 − 15 − dày mặt − 10), bội 50, ghi chú ray.
  - `test_plain_bed_unchanged`: `bed` mặc định cùng danh sách tấm như trước.
- [ ] Step 2: Chạy `docker compose run --rm --no-deps -w /app/extension api ruby -Itest test/bed_drawers_test.rb` → Expected: FAIL (`type 'bed_drawers' không hỗ trợ`).
- [ ] Step 3: Validator test (đỏ):
  - `frame_height` 400 → "bed.frame_height = 400 phải >= 420 với giường có ngăn kéo";
  - `bed_drawers` có `drawers` 0 hoặc 5 → "bed.drawers = 5 nằm ngoài khoảng 1..4"; `bed` có `drawers` 2 → lỗi;
  - `drawers` dạng chuỗi → "phải là số nguyên".
- [ ] Step 4: Cài đặt theo Global Constraints và Quyết định 3. Defaults của `bed` thêm `drawers` 0. Đăng ký vào `REGISTRY`, `LABELS`, `TYPES`, schema, prompt. Thêm dòng prompt: `bed_drawers: giường có ngăn kéo (hộc kéo dưới giường), frame_height 420-500, bed.drawers 1-4 theo mô tả (mặc định 2), cabinet = null`; với `bed` thường `bed.drawers = 0`.
- [ ] Step 5: `make test` → Expected: xanh. TS sinh lại có `"bed_drawers"` và `drawers`. `make check-core-syntax` xanh.
- [ ] Step 6: Commit `feat: bed with drawers [US-5]`, đánh `[x] T504`, `[x] T505`.

### Task 2: DrawerParts + DeskGenerator (T502)

**Files:**
- Create: `extension/ai_cabinet/core/generators/drawer_parts.rb`, `extension/ai_cabinet/core/generators/desk_generator.rb`
- Modify: `extension/ai_cabinet/core/generators/cabinet_generator.rb` (dùng `DrawerParts`, không đổi kết quả), `extension/ai_cabinet/core/generators/bed_generator.rb` (dùng `DrawerParts`), `extension/ai_cabinet/core/spec_validator.rb`, `extension/ai_cabinet/core/drawer_slide.rb`
- Test: `extension/test/desk_generator_test.rb` (mới), `extension/test/spec_validator_test.rb`

**Interfaces:**
- Produces:
  - `DrawerParts.box(label, origin:, width:, depth:, height:, thickness:, axis:) -> [Panel]`, với `axis` là `:y` (tủ, bàn) hoặc `:x` (giường); trả 4 tấm theo đúng tên và vai trò của US-3;
  - `DeskGenerator.call(spec) -> [Panel]`;
  - hằng `DeskGenerator::DRAWER_COLUMN = 400`, `MODESTY_HEIGHT = 350`, `KNEE_CLEARANCE = 450`, `MIN_LEG_ROOM = 500`.
- Consumes: `DrawerSlide.fit(spec)` từ Task 1.

- [ ] Step 1: Tách `DrawerParts`; `drawer_box_test`, `cut_list_test`, `build_verification_test`, `bed_drawers_test` xanh, không sửa số.
- [ ] Step 2: Viết `desk_generator_test.rb` (đỏ):
  - mặc định có "Mặt bàn" 1200 × 600 × dày, vai trò `desk_top`, `cut?` true, z = 750 − dày;
  - 2 hông; "Vách yếm" cao 350 sát sau;
  - "Vách treo" ở x = 1200 − dày − 400 − dày;
  - 1 mặt hộc và 1 hộp (cao 100);
  - bảng cắt có dòng "Mặt bàn" và "Vách yếm", mục `countertop` rỗng;
  - `drawers` 0 → không có vách treo, không hộp, phụ kiện không có ray;
  - không giao thể tích (mặc định, `drawers` 2, rộng 2400).
- [ ] Step 3: Validator test (đỏ):
  - bàn rộng 900 có 1 hộc → lỗi chứa "chỗ để chân";
  - `drawers` 3, `doors` 1, 2 khoang, `plinth_height` 50, cao 1000 → mỗi trường một lỗi;
  - tổng cao hộc 2 × 200 ở bàn cao 750 → lỗi "khoảng để chân".
- [ ] Step 4: Cài đặt theo Global Constraints và Quyết định 2. `DrawerSlide.available_depth` cho `desk` = sâu − dày. `CutList::ROLE_LABELS` thêm `desk_top` "Mặt bàn" và `modesty` "Vách yếm". `desk` tạm thời chưa vào `REGISTRY` (Task 3); test gọi `DeskGenerator` trực tiếp sau `Defaults.apply` với base của bàn.
- [ ] Step 5: `make test` → Expected: xanh.
- [ ] Step 6: Commit `feat: desk generator with hanging drawers [US-5]`, `[x] T502`.

### Task 3: Đăng ký `desk` (T503)

**Files:** `core/defaults.rb`, `core/catalog.rb`, `core/furniture_factory.rb`, `core/spec_validator.rb` (TYPES), schema, `prompt.rb`, `ui/src/components/SpecForm.tsx`; test `catalog_test.rb`, `ui` typecheck.

- [ ] Step 1: `catalog_test` có `test_new_types_have_vietnamese_labels` cho cả 4 nhãn (đỏ với `desk`).
- [ ] Step 2: Đăng ký. Prompt: `desk: bàn học, bàn làm việc. Cao 720-760, sâu 500-650; cabinet.sections đúng 1 khoang, drawers 0-2 (hộc treo bên phải), drawer_height 120-150, doors = 0, shelves = 0, plinth_height = 0, countertop = false`.
- [ ] Step 3: `SpecForm` với `desk`: ẩn "Len chân", "Mặt đá", "+ Thêm khoang", "Đợt", "Cánh"; giữ Rộng / Cao / Sâu, số hộc, cao hộc.
- [ ] Step 4: `make test` xanh; oxlint không có cảnh báo mới. Playwright: chọn "Bàn học", ảnh xem trước + bảng cắt vào `tmp/us5-kiem-chung/`.
- [ ] Step 5: Commit `feat: register desk type [US-5]`, `[x] T503`.

### Task 4: Tủ giày, tủ đầu giường (T501)

**Files:** `core/defaults.rb`, `core/catalog.rb`, `core/furniture_factory.rb`, `core/spec_validator.rb` (TYPES), schema, `prompt.rb`; test `catalog_test.rb`, `furniture_factory_test.rb`.

- [ ] Step 1: Test đỏ:
  - `test_shoe_cabinet_default`: 3 đợt, 2 cánh, sâu 350;
  - `test_nightstand_default`: 2 mặt hộc, 2 hộp, 0 cánh, rộng 450, cao 550, sâu 400;
  - `test_shoe_cabinet_from_ai_text`: spec `{type: shoe_cabinet, cabinet: {width: 1000, height: 1000}}` hợp lệ.
- [ ] Step 2: Đăng ký theo Global Constraints. Prompt: `shoe_cabinet: tủ giày. Sâu 300-380, "N tầng" = shelves N-1`; `nightstand: tủ đầu giường, tab đầu giường. 400-500 × 500-600 × 350-450, hộc kéo, doors = 0`.
- [ ] Step 3: `make test` xanh. Commit `feat: shoe cabinet and nightstand types [US-5]`, `[x] T501`.

### Task 5: Đối chiếu đủ 9 loại (T506)

**Files:** `extension/test/build_verification_test.rb`, `extension/test/cut_list_test.rb`

- [ ] Step 1: `EDGE_SPECS` thêm 4 loại mới:
  - `shoe_cabinet` sâu 300, 8 đợt;
  - `nightstand` rộng 300, 2 hộc cao 60;
  - `desk` rộng 2400, cao 900, `drawers` 2;
  - `bed_drawers` nệm 700 dài 1600, `frame_height` 700, `drawers` 4.
- [ ] Step 2: Thêm `test_every_type_verified` để kiểm `Catalog.types.size == 9` và mỗi loại có `EDGE_SPECS`. `cut_list_test` thêm 1 ca mỗi loại mới (bàn có dòng "Mặt bàn", giường ngăn kéo có "Mặt hộc").
- [ ] Step 3: `make test` xanh (mặc định + biên × 9 loại, sai lệch ≤ 0,5 mm, một bước Undo). Commit `test: build verification for all nine types [US-5]`, `[x] T506`.

### Task 6: README (T507)

- [ ] Bảng loại nội thất trong `README.md` thành 9 dòng (nhãn, `type`, ghi chú). Commit `docs: nine furniture types [US-5]`, `[x] T507`.
