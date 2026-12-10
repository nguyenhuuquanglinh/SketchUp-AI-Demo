# US-1 – Bảng cắt ván và bảng kê vật tư · Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Từ thông số một món nội thất ra được bảng cắt ván gộp dòng, phần tổng hợp m² và mét chỉ, và file CSV / Excel mở được tại xưởng.

**Architecture:**
- Phần tính nằm ở lõi Ruby thuần (`extension/ai_cabinet/core/`):
  - `ProductionDefaults` và khối `production` trong spec;
  - `Panel` có thêm `edges` và `cut`;
  - `CutList.call(spec, panels)`.
- Server gắn `cut_list` vào `/preview` và có route xuất file; `caxlsx` chỉ dùng ở server.
- UI thêm tab "Bảng cắt" đọc từ `/preview`, nút xuất gọi route xuất.
- Không thêm lệnh nào cho cầu nối SketchUp.

**Tech Stack:** Ruby 3.2 (server, Docker) và Ruby 2.6 (lõi chạy trong SketchUp), Sinatra, Minitest, gem `caxlsx` (kéo theo `rubyzip`), React + TypeScript, json-schema-to-typescript.

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` (US-1, FR-05..FR-10, FR-12, FR-15, FR-15b). Plan kỹ thuật: `docs-AI/specs/giai-doan-2/plan.md`, mục "Thuật toán bảng cắt". Việc: `docs-AI/specs/giai-doan-2/tasks.md` T101–T108.

## Global Constraints

- File trong `extension/ai_cabinet/core/` phải chạy được trên **Ruby 2.6**: không dùng `=>` pattern matching, endless method, `_1`/`it`, hay `Hash#except`. Kiểm bằng `make check-core-syntax`.
- Lõi không `require` gem nào. `caxlsx` chỉ có ở `server/`.
- Xưởng mặc định (spec mục 6):
  - vật liệu "MDF thường" 17 mm và "MDF lõi xanh" 17 mm (ghi chú "chống ẩm"), khổ **2440 × 1220**;
  - hậu 6 mm;
  - `door_gap` **3**, `drawer_slide_gap` **13**, `drawer_slide_length` **350**;
  - `edge_banding` **"exposed"**.
- **Thiết kế cũ không đổi kích thước:** một spec đã lưu trước giai đoạn 2 (vật liệu 18 mm, không có `production`) phải cho ra đúng danh sách tấm như code hiện tại (R1, FR-15b).
- Dài / rộng / dày:
  - "Dài" là chiều lớn nhất, nằm dọc chiều dài khổ ván (`sheet_length`).
  - Gộp và hiển thị theo số làm tròn 0,1 mm.
  - Tổng m² và mét chỉ tính trên số chưa làm tròn, làm tròn 2 chữ số khi hiển thị.
- Dán cạnh "exposed" (spec mục 6):
  - dán cạnh trước của hông, nóc, đáy, đợt, vách;
  - dán 4 cạnh của cánh và mặt hộc kéo;
  - không dán hậu.
- Không vào bảng cắt (FR-10):
  - nệm (`cut: false`);
  - `countertop` → mục "Mặt bàn";
  - vật liệu `solid_wood` → mục "Gỗ thanh".
- Mọi chữ hiển thị cho người dùng, kể cả lỗi, bằng tiếng Việt. Response giữ dạng `{ok: true, ...}` / `{ok: false, errors: [...]}`.
- Commit: một tác giả `nguyenhuuquanglinh`, không co-author, không dòng "Generated with". Mỗi việc một commit (hoặc vài commit nhỏ), đánh `[x]` việc đó trong `tasks.md` **cùng commit**.
- Không bỏ, tắt hay nới test. Test cũ dựa vào mặc định 18 mm thì **ghim `material` 18 mm vào spec của test**; không sửa số kỳ vọng.

## Rủi ro

| # | Loại | Rủi ro | Cách giảm |
|---|---|---|---|
| R1 | Kỹ thuật | Đổi vật liệu mặc định (18 → 17 mm) và chuyển khe cánh sang `production` làm **đổi kích thước thiết kế cũ** mà không ai thấy | Việc 1, bước đầu tiên: chụp danh sách tấm của 3 spec cũ từ code **chưa sửa** thành fixture JSON. Test hồi quy chạy ở mọi việc sau |
| R2 | Phạm vi | Bảng cắt sai số mà test vẫn xanh: test sinh số kỳ vọng từ chính code, hoặc quy tắc dán cạnh mơ hồ (len chân, giường) | Test theo **số tính tay** cho tủ áo 3 cánh 2 hộc (số có sẵn trong plan, đã đối chiếu với generator hiện tại), cộng test bất biến cho mọi loại. Bảng cạnh dán theo vai trò được ghi tường minh (`FRONT_EDGE_AXIS`) |
| R3 | Phụ thuộc | Gem `caxlsx` cần build lại image Docker và cập nhật `Gemfile.lock`. File .xlsx "mở được bằng Excel / Google Sheets" không kiểm tự động hoàn toàn được | Thêm gem ở việc 7, chạy `make build` ngay. Test giải nén .xlsx (rubyzip) kiểm tên sheet và chuỗi tiếng Việt. Ở B4 tải file thật bằng playwright. Mở bằng Excel thật: ghi vào PR để chủ dự án tự mở |

## Review Focus

1. **Spec thiếu trường mới** (thiết kế đã lưu, JSON nhập tay không có `production` / `sheet_*`) → vẫn xem trước, ra bảng cắt theo mặc định, kích thước tấm không đổi. *Test ở Việc 1 và Việc 3.*
2. **Kích thước lẻ** (cánh 592,75 mm) → hiển thị 592,8; hai tấm chỉ lệch nhau dưới 0,05 mm gộp chung một dòng. *Test ở Việc 5.*
3. **Tấm vượt khổ**: hậu của tủ rộng 1800 có kích thước 1886 × 1766, rộng hơn khổ 1220 → có cảnh báo, không lỗi; tủ áo cao 2500 thì hông vượt chiều dài khổ. *Test ở Việc 5.*
4. **Tên thiết kế có dấu và ký tự đặc biệt** (`Tủ "áo"/2 cánh`) làm tên file tải → header `Content-Disposition` không vỡ, tên file vẫn đọc được. *Test ở Việc 7.*
5. **Spec không hợp lệ gửi tới route xuất file** → 422 kèm lỗi tiếng Việt như `/preview`, không 500; `format` lạ → 422. *Test ở Việc 7.*

## Thứ tự lát cắt dọc

1. **Nền:** Việc 1 → 2 → 3 → 4. Fixture hồi quy đi trước (R1).
2. **Đường xuyên suốt đầu tiên:** Việc 5 (`CutList`) → Việc 6 (`/preview` trả `cut_list`).
   - Từ đây gọi API thấy được bảng cắt.
3. **Xuất file:** Việc 7, tức CSV / xlsx và 2 route.
4. **UI:** Việc 8, gồm tab "Bảng cắt", nút xuất và README.

Mỗi việc để `make test` xanh.

## Cách kiểm chứng từng AS

| AS | Kiểm tự động | Kiểm ở B4 |
|---|---|---|
| AS-1.1 dòng gộp, tên "Hông × 2" | `cut_list_test` (số tính tay) | Playwright: tab Bảng cắt của tủ áo 3 cánh 2 hộc, chụp ảnh |
| AS-1.2 tổng m², mét chỉ, mặt bàn riêng | `cut_list_test`: tổng hợp + tủ bếp dưới | Ảnh chụp phần tổng hợp |
| AS-1.3 CSV / Excel, tiếng Việt | `cut_list_export_test` (BOM, sheet, chuỗi có dấu), `cut_list_routes_test` (content-type, tên file) | Playwright tải cả 2 file; chủ dự án mở bằng Excel / Google Sheets |
| AS-1.4 đổi thông số → bảng đổi | `core_routes_test`: hai lần `/preview` khác rộng | Playwright: đổi rộng 1200 → 1500, số trên bảng đổi |
| AS-1.5 thiết kế đã lưu | `cut_list_routes_test`: `GET /designs/:id/cut-list` | Playwright: mở thiết kế đã lưu → tab Bảng cắt → xuất |
| AS-1.6 giường, không có nệm | `cut_list_test`: giường mặc định | Ảnh chụp tab Bảng cắt của giường |
| AS-1.7 dài = chiều lớn, dọc khổ | `cut_list_test`: mọi dòng `length >= width` | – |
| AS-1.8 vượt khổ | `cut_list_test`: tủ 1800 (hậu) + tủ cao 2500 (hông) | Ảnh dòng tô màu |

Story không đổi cách dựng (không thêm lệnh, không đổi `FurnitureBuilder`), nhưng đổi kích thước mặc định. Ở B4, chạy `make test` (gồm `build_verification_test` cho 5 loại) và dựng một tủ áo qua cầu nối giả lập rồi chạy `make verify-log` để có bằng chứng đối chiếu.

---

### Task 1 (T101): `ProductionDefaults`, khối `production` trong `Defaults`, fixture hồi quy · **M**

**Files:**
- Create: `extension/ai_cabinet/core/production_defaults.rb`
- Create: `extension/test/fixtures/legacy_panels.json`, `extension/test/legacy_regression_test.rb`
- Modify: `extension/ai_cabinet/core/defaults.rb`
- Modify: các test dựa vào mặc định 18 mm (`extension/test/furniture_factory_test.rb`, `extension/test/build_log_writer_test.rb` dòng ~100); ghim `material` 18 mm vào spec của test
- Test: `extension/test/defaults_test.rb` (mới)

**Interfaces:**
- Produces:
  - `AICabinet::Core::ProductionDefaults::MATERIALS`: mảng 2 Hash khoá String `{'name','color','thickness','sheet_length','sheet_width','note','default'}`:
    - "MDF thường" `#F2F0EB` 17, 2440 × 1220, note `""`, `default: true`;
    - "MDF lõi xanh" `#DDE5D8` 17, 2440 × 1220, note `"chống ẩm"`, `default: false`.
  - `ProductionDefaults::BACK_THICKNESS = 6`.
  - `ProductionDefaults::PRODUCTION = {'door_gap'=>3, 'drawer_slide_gap'=>13, 'drawer_slide_length'=>350, 'edge_banding'=>'exposed'}` (frozen).
  - `ProductionDefaults.material`: Hash `material` của spec, dựng từ vật liệu `default: true`:
    `{'name'=>'MDF thường','color'=>'#F2F0EB','thickness'=>17,'back_thickness'=>6,'door_thickness'=>17,'sheet_length'=>2440,'sheet_width'=>1220}`.
  - `Defaults.apply(spec)`:
    - `material` = `ProductionDefaults.material` trộn với material của spec. Spec cũ chỉ có 5 khoá thì nhận thêm `sheet_length` / `sheet_width`; độ dày đã lưu giữ nguyên.
    - `production` = `PRODUCTION` trộn với `spec['production']`.
    - `notes` = `Array(spec['notes'])`.

- [ ] **Step 1: Chụp fixture từ code chưa sửa.** Trên nhánh mới, trước mọi sửa đổi, ghi `extension/test/fixtures/legacy_panels.json` = `[{spec, panels: [Panel#to_h...]}]` cho 3 spec cũ.
  - 3 spec cũ là `Defaults.apply` hiện tại của `wardrobe`, `kitchen_base` và `bed`, tức material "MDF trắng" 18/6/18 và không có `production`.
  - Dùng một lệnh `ruby -Iextension -e …` một lần. Không commit script.
- [ ] **Step 2: Test hồi quy** `legacy_regression_test.rb`.
  - Với mỗi mục trong fixture: `FurnitureFactory.build(spec).panels.map(&:to_h)` chỉ lấy 9 khoá cũ, phải **bằng đúng** `panels` trong fixture (so từng tấm, sai số 0,01).
  - Chạy: xanh trên code cũ.
- [ ] **Step 3: Test đỏ** `defaults_test.rb`:
  - `Defaults.apply('type'=>'wardrobe')['material']` có `'thickness'=>17`, `'sheet_length'=>2440`, `'sheet_width'=>1220`, `'name'=>'MDF thường'`.
  - `['production']` == `{'door_gap'=>3,'drawer_slide_gap'=>13,'drawer_slide_length'=>350,'edge_banding'=>'exposed'}`.
  - `['notes'] == []`.
  - Spec có material 18 (5 khoá cũ) thì giữ 18 và có thêm khổ 2440 × 1220.
  - `production` một phần (`{'door_gap'=>4}`) thì các khoá còn lại lấy mặc định.
- [ ] **Step 4:** Viết `production_defaults.rb` và sửa `Defaults` (`MATERIAL` lấy từ `ProductionDefaults.material`). Ghim 18 mm vào các test cũ bị đỏ vì mặc định đổi.
- [ ] **Step 5:** `make test` xanh (gồm `legacy_regression_test`, `build_verification_test`) và `make check-core-syntax` OK.
- [ ] **Step 6: Commit** `feat(core): production defaults and legacy panel regression fixture [US-1]`, kèm `[x] T101`.

### Task 2 (T102): `SpecValidator`, schema JSON, kiểu TS · **M**

**Files:**
- Modify: `extension/ai_cabinet/core/spec_validator.rb`, `shared/schema/furniture_spec.schema.json`, `ui/src/types/furniture-spec.ts` (sinh bằng `npm run gen:types`, không sửa tay)
- Test: `extension/test/spec_validator_test.rb` (mới hoặc thêm)

**Interfaces:**
- Consumes: khối `production`, `material.sheet_*`, `notes` từ Task 1.
- Produces: các lỗi dưới đây (tiếng Việt, cùng kiểu câu với lỗi hiện có).
  - Giới hạn mới trong `LIMITS`:
    - `material.sheet_length` [300, 5000], `material.sheet_width` [300, 2500]; thêm lỗi nếu `sheet_width > sheet_length`;
    - `production.door_gap` [0, 10];
    - `production.drawer_slide_gap` [0, 30];
    - `production.drawer_slide_length` [250, 650] và phải là bội của 50.
  - `production.edge_banding` chỉ nhận `"exposed"`.
  - `notes` phải là mảng chuỗi.
  - Thiếu `production` → `'production là bắt buộc'`. (Sau `Defaults.apply` thì không thiếu; test gọi validator trực tiếp.)
  - Schema:
    - `material` thêm `sheet_length`, `sheet_width` (number, required);
    - thêm `production` object (4 trường, required, `additionalProperties: false`, `edge_banding` enum `["exposed"]`);
    - thêm `notes` array string;
    - thêm `production` và `notes` vào `required` gốc;
    - mô tả tiếng Việt cho mỗi trường mới.

- [ ] **Step 1: Test đỏ.**
  - Mỗi giới hạn mới có 1 ca biên trong và 1 ca ngoài khoảng.
  - `drawer_slide_length = 375` → lỗi "bội của 50".
  - `edge_banding = 'all'` → lỗi.
  - `sheet_width 2440, sheet_length 1220` → lỗi.
  - Spec mặc định của mọi `Catalog.types` → `[]`.
- [ ] **Step 2:** Sửa validator và schema, chạy `npm run gen:types` (qua `make test`, nó chạy typecheck).
- [ ] **Step 3:** `make test` xanh; `catalog_test` (enum khớp schema) vẫn xanh; `make check-core-syntax` OK.
- [ ] **Step 4: Commit** `feat(core): validate production block and sheet size [US-1]`, kèm `[x] T102`.

### Task 3 (T103): khe hở cánh lấy từ `spec['production']` · **S**

**Files:**
- Modify: `extension/ai_cabinet/core/generators/cabinet_generator.rb`. Bỏ hằng `DOOR_GAP`, đọc `@gap = spec['production']['door_gap'].to_f`.
- Test: `extension/test/furniture_factory_test.rb`

- [ ] **Step 1: Test đỏ.** Tủ áo 1 khoang 2 cánh, rộng 1200, t = 17, `production.door_gap = 4`. Hai cánh rộng đúng `(1200 / 2) − 4 = 596`; khoảng hở giữa hai cánh = 4.
- [ ] **Step 2:** Sửa generator (cánh và mặt hộc kéo).
- [ ] **Step 3:** `make test` xanh. Đặc biệt `legacy_regression_test` (spec cũ → khe 3 từ mặc định) và `build_verification_test`.
- [ ] **Step 4: Commit** `feat(core): door gap from production settings [US-1]`, kèm `[x] T103`.

### Task 4 (T104): `Panel#edges`, `Panel#cut`, generator gán theo vai trò · **M**

**Files:**
- Modify: `extension/ai_cabinet/core/panel.rb`, `core/generators/cabinet_generator.rb`, `core/generators/bed_generator.rb`
- Test: `extension/test/panel_test.rb` (mới)

**Interfaces:**
- Produces:
  - `Panel = Struct.new(... 9 trường cũ ..., :edges, :cut)`. `Panel.new` 9 tham số vẫn chạy: `edges` = nil (không dán), `cut` = nil.
  - `Panel#cut?`: `cut != false`.
  - `Panel#to_h` thêm `edges: edges && edges.to_s` (`"front"` / `"all"` / nil) và `cut: cut?`.
  - Gán trong generator:
    - `:side, :top, :bottom, :shelf, :divider, :plinth, :headboard, :footboard, :side_rail` → `:front`;
    - `:door, :drawer_front` → `:all`;
    - `:back`, `:countertop`, gỗ thanh → nil;
    - nệm → `cut: false`.
  - Giữ nguyên tên, vị trí, kích thước mọi tấm.

- [ ] **Step 1: Test đỏ.**
  - `Panel.new` 9 tham số → `edges` nil, `cut?` true, `to_h[:cut] == true`.
  - Tủ áo mặc định: mọi hông có `edges == :front`, mọi cánh `:all`, hậu nil.
  - Giường mặc định: nệm có `cut? == false`; đầu giường `:front`; thanh đỡ nil.
- [ ] **Step 2:** Sửa `Panel` và 2 generator (thêm tham số `edges:` / `cut:` cho hàm `add`).
- [ ] **Step 3:** `make test` xanh (hồi quy so 9 khoá cũ nên không đỏ vì khoá mới); `make check-core-syntax` OK.
- [ ] **Step 4: Commit** `feat(core): panel edge banding and cut flag [US-1]`, kèm `[x] T104`.

### Task 5 (T105): `CutList.call(spec, panels)` · **L**

**Files:**
- Create: `extension/ai_cabinet/core/cut_list.rb`
- Test: `extension/test/cut_list_test.rb`

**Interfaces:**
- Consumes: `Panel#cut?`, `Panel#edges`, `Panel#cut_size`, `spec['material']` (gồm `sheet_*`, `back_thickness`).
- Produces: `CutList.call(spec, panels)` trả về Hash khoá Symbol:
  ```
  { rows: [{name:, role:, material:, thickness:, length:, width:, quantity:,
            edges:,                 # "4 cạnh" | "1 dài" | "1 ngắn" | ""
            edge_length_mm:,        # tổng cho cả dòng
            oversize:, warning: }], # warning: nil | "Vượt khổ ván 2440 × 1220"
    summary: [{material:, thickness:, area_m2:, edge_banding_m:}],   # nhóm theo (vật liệu, dày)
    countertop: [{name: "Mặt bàn", length:, depth:, thickness:, quantity:}],
    solid_wood: [{name:, length:, section: "30 × 30", quantity:}],
    warnings: ["Hậu: 1886 × 1766 vượt khổ ván 2440 × 1220", ...] }
  ```
  - Số trong `rows` / `countertop` / `solid_wood` làm tròn 0,1. `area_m2`, `edge_banding_m` làm tròn 2 chữ số, nhưng tổng tính trên số chưa làm tròn.
  - `CutList::ROLE_LABELS`:
    - side "Hông", top "Nóc", bottom "Đáy", back "Hậu", plinth "Len chân", divider "Vách", shelf "Đợt", door "Cánh", drawer_front "Mặt hộc";
    - headboard "Đầu giường", footboard "Cuối giường", side_rail "Thành giường";
    - ledger "Thanh đỡ", slat "Nan", center_beam "Đà giữa", leg "Chân giữa", countertop "Mặt bàn".
  - Vai trò không có trong bảng thì dùng chính tên vai trò.
  - `name` dòng = nhãn + `" × n"` khi số lượng > 1.
  - `CutList::FRONT_EDGE_AXIS` (cạnh dán của tấm `:front`):
    - `side` và `divider` → `:z`;
    - `top`, `bottom`, `shelf`, `plinth`, `headboard`, `footboard` → `:x`;
    - `side_rail` → `:y`.
  - Độ dài cạnh dán:
    - "1 dài" nếu cạnh đó bằng `length` (sai số 0,05), ngược lại "1 ngắn";
    - `:all` → 2 × (dài + rộng).
  - Vật liệu:
    - tấm `carcass` / `door` → `material.name`, dày = kích thước thật nhỏ nhất của tấm;
    - `back` → cùng tên, dày `back_thickness`.
  - Khoá gộp = (role, material, dày, dài, rộng làm tròn 0,1, edges).
  - Thứ tự dòng: theo thứ tự xuất hiện đầu tiên trong `panels`.

- [ ] **Step 1: Test đỏ theo số tính tay.**
  - Spec dùng cho test:
    ```ruby
    { 'type'=>'wardrobe','name'=>'Tủ áo 3 cánh 2 hộc',
      'material'=>{'thickness'=>17,'door_thickness'=>17,'back_thickness'=>6},
      'cabinet'=>{'width'=>1800,'height'=>2000,'depth'=>580,'plinth_height'=>80,
        'sections'=>[{'width_ratio'=>2,'shelves'=>3,'doors'=>2},
                     {'width_ratio'=>1,'shelves'=>2,'doors'=>1,'drawers'=>2,'drawer_height'=>200}]} }
    ```
  - Kỳ vọng ghi thẳng trong test, không tính bằng code:

    | name | dày | dài × rộng | edges | cạnh (mm) |
    |---|---|---|---|---|
    | Hông × 2 | 17 | 2000 × 580 | 1 dài | 4000 |
    | Đáy | 17 | 1766 × 580 | 1 dài | 1766 |
    | Nóc | 17 | 1766 × 580 | 1 dài | 1766 |
    | Hậu | 6 | 1886 × 1766 | "" | 0 (**vượt khổ**: rộng 1766 > 1220) |
    | Len chân | 17 | 1766 × 80 | 1 dài | 1766 |
    | Đợt × 3 | 17 | 1166 × 554 | 1 dài | 3498 |
    | Cánh × 2 | 17 | 1917 × 592.8 | 4 cạnh | 10039 |
    | Mặt hộc × 2 | 17 | 605.5 × 197 | 4 cạnh | 3210 |
    | Đợt | 17 | 583 × 574 | 1 dài | 583 |
    | Đợt × 2 | 17 | 583 × 554 | 1 dài | 1166 |
    | Cánh | 17 | 1517 × 605.5 | 4 cạnh | 4245 |
    | Vách | 17 | 1886 × 574 | 1 dài | 1886 |

  - Tổng hợp:
    - Σ số lượng = 18;
    - MDF thường 17 mm: **11,94 m²** (11 940 616 mm²);
    - MDF thường 6 mm: **3,33 m²**;
    - mét chỉ tổng **33,93 m** (33 925 mm);
    - `warnings.size == 1`.
- [ ] **Step 2: Test đỏ cho các ca khác.**
  - **Giường mặc định:** `rows` có "Đầu giường", "Cuối giường", "Thành giường × 2"; không dòng nào chứa "Nệm"; `solid_wood` có "Thanh đỡ" (qty 2, `section "30 × 30"`), "Nan" (qty 12, `"70 × 15"`), "Đà giữa", "Chân giữa" (AS-1.6).
  - **Tủ bếp dưới mặc định:** `countertop` 1 mục "Mặt bàn" dài 800; không dòng `rows` nào có role `countertop` (AS-1.2).
  - **Tủ áo cao 2500:** dòng "Hông × 2" có `oversize` true (AS-1.8).
  - **Bất biến cho mỗi `Catalog.types`:**
    - mặc định + 1 spec biên lấy từ `EDGE_SPECS` của `build_verification_test` (dùng lại nếu tách được, nếu không thì chép);
    - Σ quantity = số tấm `cut?` không phải countertop / solid_wood;
    - Σ m² khớp Σ dài × rộng tính lại từ `panels` (sai số 0,01 m²);
    - mọi dòng `length >= width` (AS-1.7).
  - **Hai cánh lệch 0,04 mm** (dựng `Panel` tay) gộp một dòng.
- [ ] **Step 3:** Viết `cut_list.rb`.
- [ ] **Step 4:** `make test` xanh; `make check-core-syntax` OK.
- [ ] **Step 5: Commit** `feat(core): cut list with grouping, edge banding and summary [US-1]`, kèm `[x] T105`.

### Task 6 (T106): `/api/v1/preview` trả `cut_list` · **S**

**Files:**
- Modify: `server/lib/ai_furniture/routes/core.rb`, cùng chỗ `require` lõi ở server nếu cần nạp `cut_list.rb`
- Test: `server/test/routes/core_routes_test.rb`

**Interfaces:**
- Produces: response `/preview` thêm `cut_list` (đúng shape của Task 5, khoá JSON dạng chuỗi) và `notes` (`spec['notes']`). Spec sai vẫn trả 422 như cũ, không có `cut_list`.

- [ ] **Step 1: Test đỏ.**
  - `/preview` tủ áo mặc định → `cut_list.rows` không rỗng, có dòng `name == "Hông × 2"`.
  - Hai lần preview rộng 1200 và 1500 → dòng "Nóc" dài khác nhau (AS-1.4).
  - Spec sai → 422, body không có `cut_list`.
- [ ] **Step 2:** Sửa route.
- [ ] **Step 3:** `make test` xanh.
- [ ] **Step 4: Commit** `feat(api): preview returns cut list [US-1]`, kèm `[x] T106`.

### Task 7 (T107): xuất CSV / xlsx và 2 route · **M**

**Files:**
- Modify: `server/Gemfile`, `server/Gemfile.lock` (thêm `gem 'caxlsx', '~> 4.1'`, chạy `bundle install` trong container), `server/app.rb`
- Create: `server/lib/ai_furniture/services/cut_list_export.rb`, `server/lib/ai_furniture/routes/cut_list.rb`
- Test: `server/test/cut_list_export_test.rb`, `server/test/routes/cut_list_routes_test.rb`

**Interfaces:**
- Consumes: `CutList.call`, `validated_spec!`, `find_design!`.
- Produces:
  - `CutListExport.to_csv(cut_list) → String` (UTF-8, bắt đầu bằng BOM `"﻿"`, phân cách `,`). Header đúng thứ tự:
    `STT,Tên,Vật liệu,Dày (mm),Dài (mm),Rộng (mm),Số lượng,Dán cạnh,Mét chỉ,Ghi chú`.
    - Mỗi dòng `rows` là một dòng CSV; `Ghi chú` = `warning`.
    - CSV chỉ chứa bảng cắt.
  - `CutListExport.to_xlsx(cut_list, title:) → String` (nhị phân). Ba sheet theo đúng tên:
    - "Bảng cắt": cột như CSV, số là ô số;
    - "Tổng hợp": vật liệu, dày, m², mét chỉ, dòng tổng, rồi mục "Mặt bàn" nếu có;
    - "Gỗ thanh": tên, dài, tiết diện, số lượng; sheet vẫn có header khi rỗng.
  - `POST /api/v1/cut-list/export?format=csv|xlsx` body `{spec}`.
  - `GET /api/v1/designs/:id/cut-list?format=json|csv|xlsx` tính từ spec đã lưu.
  - Content-Type:
    - `text/csv; charset=utf-8`;
    - `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`;
    - `json` → `{ok: true, cut_list: ...}`.
  - `Content-Disposition: attachment; filename="bang-cat.<ext>"; filename*=UTF-8''<percent-encode("<spec.name> - bảng cắt.<ext>")>`. Ký tự `"`, `/`, `\` trong tên thay bằng `-` trước khi encode.
  - `format` khác → 422 `["format phải là csv hoặc xlsx"]` (GET thêm `json`). Spec sai → 422 như `/preview`. Design không có → 404 như route designs hiện có.

- [ ] **Step 1:** Thêm gem, `make build` (hoặc `bundle install` trong container api) để `Gemfile.lock` cập nhật; `make test` vẫn xanh.
- [ ] **Step 2: Test đỏ** `cut_list_export_test`:
  - CSV bắt đầu bằng BOM, header đúng, có dòng chứa `Hông × 2`, đọc lại bằng `CSV.parse` ra đúng số dòng.
  - xlsx: chuỗi bắt đầu bằng `PK`; mở bằng `Zip::File`, `xl/workbook.xml` có 3 tên sheet; `xl/sharedStrings.xml` chứa `Hông × 2` đúng UTF-8.
- [ ] **Step 3: Test đỏ** `cut_list_routes_test`:
  - POST csv / xlsx → 200, đúng content-type, `Content-Disposition` có `filename*=UTF-8''` với tên của `Tủ "áo"/2 cánh` đã thay ký tự.
  - `format=pdf` → 422.
  - Spec sai → 422.
  - GET design đã lưu (`db_test_helper`) json / csv → 200; id không có → 404.
- [ ] **Step 4:** Viết service và route; đăng ký route trong `app.rb`.
- [ ] **Step 5:** `make test` xanh.
- [ ] **Step 6: Commit** `feat(api): export cut list as CSV and Excel [US-1]`, kèm `[x] T107`.

### Task 8 (T108): UI tab "Bảng cắt" và README · **M**

**Files:**
- Create: `ui/src/components/CutListPanel.tsx`
- Modify: `ui/src/components/PreviewPanel.tsx`, `ui/src/api/client.ts`, `ui/src/types/index.ts`, `ui/src/styles.css`, `README.md`

**Interfaces:**
- Consumes: `PreviewResult.cut_list` (thêm kiểu `CutList`, `CutListRow`, `CutListSummary`, `CountertopItem`, `SolidWoodItem` trong `types/index.ts` khớp shape Task 5); route xuất của Task 7.
- Produces:
  - `api.exportCutList(spec, format: 'csv' | 'xlsx'): Promise<ApiResult<{blob: Blob; filename: string}>>`: POST, đọc `filename*` từ header.
  - UI tạo `<a download>` từ `URL.createObjectURL` rồi thu hồi URL.
  - Lỗi hiển thị bằng tiếng Việt như các lỗi API khác.

- [ ] **Step 1:** `PreviewPanel` có 2 tab "Hình chiếu & chi tiết" (nội dung hiện có) và "Bảng cắt". `CutListPanel` gồm:
  - bảng dòng (Tên, Vật liệu, Dày, Dài, Rộng, SL, Dán cạnh);
  - dòng có `oversize` thì gắn class `oversize` và hiện `warning`;
  - phần "Tổng hợp": m² theo vật liệu + dày, tổng mét chỉ;
  - mục "Mặt bàn" và "Gỗ thanh" chỉ hiện khi có;
  - hai nút **Tải CSV** / **Tải Excel**.
  - Số hiển thị: bỏ `.0`, dấu thập phân `,`.
- [ ] **Step 2:** Bảng đọc từ kết quả `/preview` hiện có, nên đổi thông số là bảng tự cập nhật (AS-1.4) và mở thiết kế đã lưu là có bảng (AS-1.5). Không thêm request riêng cho bảng.
- [ ] **Step 3:** README thêm mục "Bảng cắt ván":
  - quy ước dài / rộng theo khổ ván;
  - quy ước dán cạnh lộ ra ngoài;
  - những gì không vào bảng cắt;
  - cách xuất CSV / Excel và 2 endpoint;
  - CSV dùng dấu chấm thập phân.
- [ ] **Step 4:** `make test` xanh (gồm typecheck UI).
- [ ] **Step 5: Commit** `feat(ui): cut list tab with CSV and Excel export [US-1]`, kèm `[x] T108`.

## Ước lượng

| Việc | Cỡ |
|---|---|
| 1 T101 | M |
| 2 T102 | M |
| 3 T103 | S |
| 4 T104 | M |
| 5 T105 | L |
| 6 T106 | S |
| 7 T107 | M |
| 8 T108 | M |
| **Tổng** | S: 2 · M: 5 · L: 1 → **~12–16 giờ** người làm tay |

## Quyết định đã ghi (đổi được nếu chủ dự án không đồng ý)

1. **Len chân dán 1 cạnh dài (cạnh ngang).** Plan.md xếp len chân vào nhóm "dán 1 cạnh", nhưng quy tắc "không trùng độ dày, không trùng trục Y" không chọn được cạnh nào cho len chân, vì độ dày của nó nằm theo trục Y.
2. **Xlsx dùng tên sheet theo `tasks.md`:** "Bảng cắt", "Tổng hợp", "Gỗ thanh". Plan.md ghi sheet thứ 3 là "Vật tư"; mặt bàn đưa vào sheet "Tổng hợp".
3. **`summary` là mảng theo (vật liệu, dày), mỗi phần tử có `edge_banding_m`.** Tổng mét chỉ là tổng các phần tử, nên giữ đúng hợp đồng API `summary[]`.
4. **UI luôn xuất bằng `POST /cut-list/export` với spec đang xem.** `GET /designs/:id/cut-list` có và được test ở API. Việc UI gửi `design_id` thuộc T206 (US-2).
5. **`edge_banding` chỉ nhận `"exposed"`** ở US-1. Giá trị khác thêm khi US-2 cần.

## Chủ dự án đã duyệt (2026-12-09)

- Không tách story, làm 1 PR.
- Len chân dán 1 cạnh dài (quyết định 1). Chủ dự án có thể chỉnh sau.
- Tủ rộng hơn ~1250 mm cần chia thành nhiều hộp dựng đứng ghép lại với nhau. Việc này **ngoài phạm vi US-1** vì đổi cấu tạo generator và spec, nên ghi vào "Việc sau" của PR. Trong US-1, tấm vượt khổ chỉ được cảnh báo (AS-1.8).
