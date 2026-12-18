# Implementation Plan: AI Furniture – giai đoạn 2 (từ mô hình đến sản xuất)
> AI生成要確認 — bản nháp, chủ dự án (kiêm tech-lead) duyệt. Nguồn: docs-AI/specs/giai-doan-2/spec.md v0.6 · tdx-dev:dev-plan · 2026-12-09

## Technical Context

- **Ngôn ngữ / phiên bản:**
  - Ruby 3.2 cho server (Docker).
  - Lõi `extension/ai_cabinet/core/` phải **giữ cú pháp chạy được trên Ruby 2.6**. Lý do: `bin/fake_bridge.rb` chạy bằng Ruby hệ thống của macOS, còn SketchUp nhúng Ruby riêng. Vì vậy không dùng `it`, endless method, pattern matching, `Hash#except` hay `filter_map`.
  - UI: TypeScript + React (Vite).
- **Dependency chính:**
  - Server: Sinatra 4, Sequel 5, pg, anthropic.
  - Gem mới duy nhất: **`caxlsx`** để xuất .xlsx, chỉ dùng ở `server/`. Extension không dùng gem.
  - CSV dùng thư viện chuẩn `csv`.
  - UI: không thêm thư viện.
- **Lưu trữ:**
  - Postgres 16.
  - Bảng mới `workshops`.
  - Thêm cột `designs.workshop_id`.
  - Migration `002`, có gán dữ liệu cũ.
- **Kiểm thử:**
  - Minitest cho extension và server, chạy trong `make test`.
  - UI chỉ kiểm kiểu bằng `tsc`, không thêm framework test UI. Các AS trên UI kiểm bằng playwright ở bước B4 của `/lam-chuc-nang`.
- **Nền tảng:** web local, máy macOS.
  - UI chạy ở :5173, API ở :4567.
  - Cầu nối chỉ nghe `127.0.0.1:9876`.
- **Mục tiêu hiệu năng:**
  - Bảng cắt tính trong < 50 ms cho một món (≤ 200 tấm), nên trả kèm ngay trong `/preview` mà không cần request riêng.
  - Xuất file < 1 s.
- **Ràng buộc:**
  - Cầu nối chỉ nhận lệnh trong whitelist, không `eval`.
  - Không cần SketchUp Pro.
  - Lõi tính toán dùng chung cho server và extension (server `require` thẳng từ `extension/ai_cabinet/core`).
  - System prompt của AI giữ cố định để prompt caching hoạt động. Mọi dữ liệu thay đổi theo xưởng đi vào user message.

## Constitution Check

Dự án chưa có `constitution.md`, nên đối chiếu với các quy tắc đang áp dụng (CLAUDE.md, docs-AI/03, skill `/lam-chuc-nang`):

| Cổng | Kết quả |
|---|---|
| Cầu nối chỉ dùng lệnh whitelist, không eval, chỉ 127.0.0.1 | **PASS.** Giai đoạn 2 không thêm lệnh cầu nối mới. Nhật ký lệnh nằm ở phía cầu nối **giả lập**, không đổi giao thức |
| Lõi thuần Ruby, không phụ thuộc SketchUp | **PASS.** Cut list, phụ kiện và thông số sản xuất đều nằm trong `core/` |
| Mỗi FR có ít nhất một test tự động (spec mục 5) | **PASS có điều kiện:** AS trên UI chỉ kiểm bằng playwright. FR-03 và FR-04 kiểm một phần bằng test API và tài liệu |
| Một tác giả commit, PR qua `/lam-chuc-nang` | Áp dụng khi hiện thực |
| Không thêm phụ thuộc ngoài kế hoạch | Gem mới duy nhất là `caxlsx` (ghi ở Complexity tracking) |

## Architecture & cấu trúc dự án

```mermaid
flowchart LR
  UI[ui/ React] -->|/api/v1/*| API[server/ Sinatra]
  API --> CORE[extension/ai_cabinet/core<br/>Defaults · SpecValidator · generators<br/>CutList · Hardware · ProductionDefaults]
  API --> DB[(Postgres<br/>workshops · designs · design_revisions)]
  API --> AI[Claude API]
  API -->|build_furniture| BR[Cầu nối 127.0.0.1:9876]
  BR --> EXT[Extension SketchUp<br/>FurnitureBuilder]
  BR -.giả lập.-> FAKE[bin/fake_bridge.rb + fake_sketchup<br/>ghi CallLog → tmp/bridge-logs/]
  FAKE --> VER[BuildVerifier<br/>log ↔ FurnitureFactory]
```

### Thay đổi theo thành phần

**Lõi (`extension/ai_cabinet/core/`):**

| Thành phần | Mới / sửa | Việc | FR |
|---|---|---|---|
| `defaults.rb` | sửa | Thêm khối `production`: `door_gap` **3** (Q2), `drawer_slide_gap` 13, `drawer_slide_length` **350** (Q3), `edge_banding` `"exposed"`. Vật liệu mặc định đổi thành **MDF thường 17**, khổ 2440 × 1220. Loại mới của US-5. Spec cũ thiếu `production` được điền mặc định | FR-12, FR-15b, FR-20 |
| `production_defaults.rb` | mới | Hằng số "xưởng mặc định" (mục 6 spec) dùng chung cho Defaults, migration seed và test | FR-12, FR-15b |
| `spec_validator.rb` | sửa | Kiểm `production.*`, khổ ván, loại mới | FR-15, FR-20 |
| `panel.rb` | sửa | Thêm `edges` (tập cạnh dán chỉ: `:front` hoặc `:all`) và `cut` (false = không vào bảng cắt). `to_h` xuất thêm hai trường này. Giữ `Struct` và thêm trường cuối có mặc định để không vỡ code gọi `Panel.new` 9 tham số | FR-06, FR-10 |
| `generators/cabinet_generator.rb` | sửa | Lấy khe hở cánh và khe ray từ `spec['production']` thay cho hằng `DOOR_GAP`. Gán `edges` theo vai trò. Hộp hộc kéo đầy đủ (US-3) | FR-12, FR-16 |
| `generators/bed_generator.rb` | sửa | `cut: false` cho nệm; `edges` cho đầu, cuối, thành giường. Biến thể có 2 ngăn kéo (US-5) | FR-10, FR-20 |
| `generators/desk_generator.rb` | mới | Bàn học: mặt bàn, 2 hông ván, vách yếm, hộc kéo treo dùng lại phần hộc kéo của US-3 | FR-20 |
| `cut_list.rb` | mới | `CutList.call(spec, panels)` trả về `{rows, summary, countertop, solid_wood, warnings}`. Xem thuật toán bên dưới | FR-05..10 |
| `hardware.rb` | mới | `Hardware.call(spec, panels)` trả về danh sách bản lề, ray, tay nắm (US-3) | FR-17 |
| `catalog.rb`, `furniture_factory.rb` | sửa | Đăng ký 4 loại mới | FR-20, FR-21 |

**Extension và giả lập (US-0):**

| Thành phần | Việc | FR |
|---|---|---|
| `extension/test/support/fake_sketchup.rb` | Thêm `CallLog`. Mỗi lời gọi `start/commit/abort_operation`, `add_group`, `definitions.add`, `add_face`, `pushpull`, `add_instance` (kèm translation), `material=`, `name=`, `set_attribute`, `transform!` được ghi theo thứ tự, số đo đổi sang **mm** (`.to_mm`). `Model#call_log` | FR-01 |
| `extension/test/support/build_verifier.rb` (mới) | `BuildVerifier.verify(log, spec)` chạy `FurnitureFactory.build(spec)` rồi ghép từng tấm trong log (definition + instance, vị trí = translation của instance + translation của group − origin) với từng `Panel` theo tên. So vị trí, kích thước và vật liệu với sai số ≤ 0,5 mm. Báo thiếu, thừa, lệch, và số cặp start/commit (phải bằng 1). Panel `cut: false` vẫn được dựng nên vẫn so | FR-02 |
| `extension/test/build_verification_test.rb` (mới) | Với mỗi `Catalog.types`, chạy cả spec mặc định lẫn ≥ 1 spec biên: dựng bằng `FurnitureBuilder` thật trên fake model rồi `BuildVerifier` phải đạt. Thêm ca lỗi giữa chừng (stub `pushpull` ném lỗi) → có `abort`, không có `commit` | FR-02, AS-0.4, AS-0.5 |
| `bin/fake_bridge.rb` | Sau mỗi lệnh `build_furniture`, ghi `tmp/bridge-logs/<thời-gian>-<tên>.json` (lệnh + params + call log) và `.txt` (bảng dễ đọc), in đường dẫn ra console | FR-01, AS-0.1, AS-0.2 |
| `bin/verify_build_log.rb` (mới) + `make verify-log FILE=…` | Chạy `BuildVerifier` trên một file nhật ký đã lưu. Spec để so lấy từ params của lệnh trong log; AS-0.1 so spec đó với spec đã xem trước | AS-0.1, AS-0.3 |
| `docs-AI/kiem-tra-tay-sketchup-pro.md` (mới) | Giới hạn của giả lập và danh sách kiểm tra tay khi có SketchUp Pro | FR-04 |

**Server (`server/`):**

| Thành phần | Việc | FR |
|---|---|---|
| `db/migrations/002_create_workshops.rb` | Tạo bảng `workshops`, seed "Xưởng mặc định", thêm `designs.workshop_id` (NOT NULL sau khi backfill), FK `ON DELETE RESTRICT` | FR-11, FR-14, FR-15b |
| `repositories/workshop_repository.rb` | CRUD, `active`, `activate(id)` (trong transaction), `delete(id, move_to:)` | FR-11 |
| `validators/workshop_validator.rb` | Độ dày > 0 và ≤ 50; khổ ván > 0; đúng một vật liệu mặc định; tên vật liệu không trùng; tên xưởng không trùng (kèm unique index). Báo tên trường bị sai | FR-15, AS-2.8 |
| `services/workshop_profile.rb` | `apply(spec, workshop)`: **luôn** ghi đè `production` và chọn vật liệu theo xưởng. Vật liệu có trong xưởng thì lấy độ dày và khổ của xưởng; vật liệu lạ thì dùng vật liệu mặc định và thêm `notes << "Xưởng không có X, dùng Y"`.<br>**Quy tắc áp dụng (sửa sau pm-analyze #1):** request về một **thiết kế chưa lưu** (không có `design_id`) → luôn áp xưởng đang dùng ở `/preview`, `/design`, `/design/options`, `/cut-list/export`, `/sketchup/build`. Request có `design_id` → dùng nguyên spec đã lưu, **không** áp xưởng (AS-2.7).<br>Lý do: `Defaults` điền sẵn `production` cho mọi spec (kể cả spec mặc định của `/catalog`), nên không thể dựa vào "spec chưa có `production`" để nhận ra thiết kế mới | FR-13, FR-14, AS-2.3, AS-2.4, AS-2.6, AS-2.7 |
| `services/prompt.rb` + `design_service.rb` | System prompt bỏ đoạn vật liệu cố định, thay bằng quy tắc "chọn vật liệu trong danh sách xưởng; nơi ẩm, bếp → vật liệu có ghi chú chống ẩm". Danh sách vật liệu của xưởng đưa vào **user message**. Sau khi AI trả về, chạy `WorkshopProfile.apply` | FR-13, AS-2.5, AS-2.6 |
| `services/cut_list_export.rb` | `to_csv` (UTF-8 có BOM để Excel đọc đúng tiếng Việt, dấu phân cách `,`) và `to_xlsx` (caxlsx, sheet "Bảng cắt", "Tổng hợp", "Vật tư") | FR-09 |
| `routes/core.rb` | `/preview` trả thêm `cut_list` và `hardware`; nhận `design_id` tuỳ chọn (xem quy tắc ở `WorkshopProfile`) | FR-05 |
| `routes/cut_list.rb` (mới) | Xuất file. Ghi cả design (`workshop_id`) và lệnh dựng | FR-09, AS-1.5 |
| `routes/workshops.rb` (mới) | Xem mục API | FR-11 |
| `routes/designs.rb` + repository | Gắn `workshop_id` khi tạo; lọc mẫu; lưu thành mẫu; dùng mẫu | FR-14, FR-18, FR-19 |
| `routes/sketchup.rb` / `sketchup_client.rb` | Rà lại thông báo lỗi tiếng Việt cho 3 ca (cầu nối tắt, sai token, không có model); thêm test | FR-03, AS-0.6 |

**UI (`ui/src/`):**

| Thành phần | Việc |
|---|---|
| `components/WorkshopSwitcher.tsx` | Tên xưởng đang dùng luôn hiện trên thanh trên cùng; chọn xưởng (AS-2.3) |
| `components/WorkshopManager.tsx` | Danh sách xưởng; form tạo, sửa (vật liệu dạng bảng); xoá kèm lựa chọn chuyển thiết kế |
| `components/CutListPanel.tsx` | Tab "Bảng cắt" cạnh danh sách tấm: bảng gộp, tổng hợp, dòng cảnh báo vượt khổ được tô màu, nút **CSV** và **Excel**. Đổi thông số thì cập nhật theo `/preview` (AS-1.4) |
| `components/HardwareList.tsx` | Bảng vật tư phụ kiện (US-3) |
| `components/TemplateLibrary.tsx` | Tách khỏi `SavedDesigns`: lọc loại, tìm tên, đổi tên, xoá, "Dùng mẫu này", "Lưu thành mẫu" |
| `api/client.ts`, `types/` | Kiểu `Workshop`, `CutList`, `HardwareItem`; hàm gọi API mới |

### Thuật toán bảng cắt (`CutList`)

1. **Lọc tấm:**
   - Bỏ tấm `cut: false` (nệm).
   - Vai trò `countertop` đưa sang mục `countertop`, ghi "Mặt bàn dài × sâu".
   - Tấm có vật liệu `solid_wood` (thanh đỡ, nan, đà, chân giường) đưa sang mục `solid_wood` (gỗ thanh, liệt kê riêng) — đã chốt Q1.
2. **Kích thước cắt:** sắp `[size_x, size_y, size_z]` giảm dần thành `[dài, rộng, dày]` (đã có `Panel#cut_size`). "Dài" là chiều lớn, đặt dọc khổ ván (AS-1.7).
3. **Vật liệu thực:** khoá vật liệu của panel (`carcass`, `door`, `back`) map sang vật liệu trong spec:
   - `carcass` và `door` → `spec.material`; cả hộp hộc kéo (thành, hậu, đáy) dùng `carcass`;
   - `back` → vật liệu hậu: cùng tên, dày `back_thickness` — chỉ hậu tủ áp tường (chủ dự án duyệt 2026-12-11: hộp hộc dùng ván thân, không dùng hậu 6 mm).
4. **Dán cạnh**, theo vai trò và quy ước `production.edge_banding = "exposed"`:
   - `:front`: hông, nóc, đáy, đợt, vách, len chân, thành và đầu/cuối giường dán **1 cạnh** (cạnh trước, hoặc cạnh trên với giường).
     - Độ dài cạnh này là chiều của tấm không trùng với độ dày và không trùng trục Y (chiều sâu). Với giường là chiều ngang.
     - Ghi dạng "1 dài" hoặc "1 ngắn" tuỳ cạnh đó là dài hay rộng của kích thước cắt.
   - `:all`: cánh và mặt hộc kéo dán **4 cạnh**.
   - Không dán: hậu, đáy hộp, thành hộp hộc kéo.
5. **Gộp:**
   - Khoá gộp = (vai trò, vật liệu, dày, dài, rộng làm tròn 0,1 mm, mã dán cạnh).
   - Tên dòng theo vai trò, vd "Hông × 2". Bảng tên vai trò tiếng Việt nằm ở `CutList::ROLE_LABELS`.
6. **Cảnh báo vượt khổ:** dài > `sheet_length` hoặc rộng > `sheet_width` → `warnings` kèm khổ của vật liệu đó (AS-1.8).
7. **Tổng hợp:**
   - m² = Σ dài × rộng × số lượng / 10⁶, nhóm theo (vật liệu, dày).
   - Mét chỉ = Σ độ dài các cạnh dán / 1000.
   - Làm tròn 2 chữ số khi hiển thị; khi tính giữ nguyên.
8. **Kiểm tra tự động bằng bất biến** (không có file số liệu chuẩn, Q4): Σ số lượng các dòng = số tấm cắt; m² và mét chỉ khớp tính lại từ danh sách tấm; rộng cánh = (vùng phủ − số cánh × khe) / số cánh; hộp hộc = lòng khoang − 2 × khe ray. Thêm test so với **công thức tay** cho 1 tủ áo 3 cánh 2 hộc (số tính tay trong test, không sinh từ code).

### Hộp hộc kéo và phụ kiện (US-3)

- **Hộp hộc kéo:**
  - Rộng = lòng khoang − 2 × `drawer_slide_gap`.
  - Cao = `drawer_height` − 40.
  - Sâu = `production.drawer_slide_length` của xưởng (mặc định 350). Nếu lòng tủ không đủ (lòng sâu − 10 < ray) thì dùng bội 50 lớn nhất vừa lòng tủ và thêm `notes` "ray X không vừa, dùng Y" (chỉ khi có ít nhất một hộp hộc). Ray ngắn nhất 250 mm: lòng sâu < 260 mm mà có hộc kéo thì `SpecValidator` báo lỗi (chủ dự án duyệt 2026-12-18).
  - Gồm: 2 thành (`:drawer_side`), hậu hộp (`:drawer_back`) và đáy (`:drawer_bottom`), cả hộp dùng ván thân (vật liệu `carcass`; chủ dự án duyệt 2026-12-11). "Mặt" là `drawer_front` đã có.
  - Vị trí lọt trong khoang, sau mặt hộc.
- **Phụ kiện:**
  - Bản lề / cánh theo chiều cao cánh: ≤ 900 → 2; ≤ 1500 → 3; ≤ 2000 → 4; > 2000 → 5.
  - Ray: 1 cặp / hộc, ghi chiều dài ray.
  - Tay nắm: 1 / cánh + 1 / mặt hộc.
  - Các quy tắc là hằng số trong `Hardware` (FR-17: "quy tắc cố định").

### Gợi ý phương án theo kích thước phòng (US-6)

- `services/design_options_service.rb` (mới): gọi Claude một lần với structured output.
  - Schema `{options: [{title, reason, spec: FurnitureSpec}]}`, tối đa 3 phương án.
  - User message gồm mô tả, kích thước phòng (`room: {wall_length, ceiling_height?, max_depth?}`) và thông số / vật liệu xưởng.
  - Mỗi spec được `WorkshopProfile.apply` rồi chạy `FurnitureFactory.build`.
  - Loại phương án không hợp lệ hoặc vượt kích thước phòng: rộng > `wall_length`, cao > `ceiling_height` − 50, sâu > `max_depth`.
  - Còn < 2 phương án thì gửi lỗi cho AI sửa **một lần** (như `DesignService`). Vẫn không đủ thì trả về những gì có kèm lý do (AS-6.5).
- `POST /api/v1/design/options` `{prompt, room}` → `{options: [{title, reason, spec, panels, bounds_mm}]}`. Không lưu DB, không gọi cầu nối (AS-6.4).
- UI `components/OptionsPicker.tsx`:
  - form kích thước phòng cạnh ô chat;
  - 3 thẻ phương án, mỗi thẻ có hình chiếu thu nhỏ dùng lại phần vẽ của `PreviewPanel`;
  - nút "Chọn" → đặt làm spec hiện tại (AS-6.3).
- Kiểm thử: service với client giả (lọc vượt kích thước, thử lại một lần, lỗi khi phòng quá nhỏ); route không gọi `SketchupClient`.

### Loại mới (US-5)

| type | Nhãn | Generator | Ghi chú |
|---|---|---|---|
| `shoe_cabinet` | Tủ giày | CabinetGenerator | Sâu 300–380 (gợi ý cho AI và mặc định 350, không chặn: sâu 400 vẫn hợp lệ — chủ dự án duyệt 2026-12-17), mặc định 4 tầng (shelves = 3), 2 cánh |
| `desk` | Bàn học | DeskGenerator | Mặt bàn ván (`:desk_top`, **vào bảng cắt**, khác `countertop` của bếp), 2 hông, vách yếm, hộc kéo treo 0–2 |
| `nightstand` | Tủ đầu giường | CabinetGenerator | 450 × 550 × 400, 2 hộc kéo, không cánh |
| `bed_drawers` | Giường có ngăn kéo | BedGenerator (`bed.drawers` 1–4, mặc định 2) | Ngăn kéo hai bên, phía chân giường, nằm dưới thanh đỡ; người dùng chọn 1–4 ngăn, tối đa 2 ngăn mỗi bên, xếp lần lượt trái, phải, trái, phải; ngăn thứ hai mỗi bên nằm sau ngăn thứ nhất (về phía đầu giường). Mỗi ô có 2 vách ray đứng (`:drawer_runner`, "Vách ray", ván thùng) ở hai đầu ô, cao từ 20 mm trên sàn tới đáy thành giường, sâu bằng ray; hộp nằm giữa, cách mỗi vách một khe ray (chủ dự án duyệt 2026-12-17). `frame_height` tối thiểu 420. Validator kiểm khoảng hở giữa đỉnh hộc và đáy thanh đỡ ≥ 10 mm (AS-5.4) |

## Data model

```mermaid
erDiagram
  workshops ||--o{ designs : "workshop_id (RESTRICT)"
  designs ||--o{ design_revisions : "design_id (CASCADE)"
  workshops {
    int id PK
    string name UK "không trùng"
    jsonb materials "[{key,name,color,thickness,sheet_length,sheet_width,is_default,note}]"
    numeric back_thickness "6"
    numeric door_gap "3 (mặc định, sửa được theo xưởng)"
    numeric drawer_slide_gap "13"
    numeric drawer_slide_length "350"
    string edge_banding "exposed"
    bool is_active "partial unique index: chỉ 1 dòng true"
    timestamp created_at
    timestamp updated_at
  }
  designs {
    int id PK
    int workshop_id FK "mới, NOT NULL"
    string name
    string furniture_type
    jsonb spec "có thêm production + material.sheet_*"
    bool is_template
  }
```

- **Ảnh chụp thông số (FR-14):** thông số ảnh hưởng tới kích thước nằm **trong `designs.spec`**: `material` (gồm khổ ván, `back_thickness`) và `production`. Vì vậy thiết kế cũ không đổi khi sửa xưởng, và không cần bảng ảnh chụp riêng. `workshop_id` chỉ để ghi thuộc xưởng nào và để lọc.
- **Thêm vào `shared/schema/furniture_spec.schema.json`:**
  - `material.sheet_length`, `material.sheet_width`;
  - `production { door_gap, drawer_slide_gap, drawer_slide_length, edge_banding }`;
  - `notes: string[]`;
  - enum loại mới;
  - `cabinet.sections[].drawers` dùng cho US-3, `bed.drawers` dùng cho `bed_drawers`.
  - Lưu ý với structured output: `production` vẫn có trong schema, nhưng server **luôn ghi đè** bằng giá trị của xưởng cho thiết kế mới, nên AI có điền gì cũng không ảnh hưởng.
- **Migration 002** (một transaction):
  1. Tạo `workshops`.
  2. Insert "Xưởng mặc định" (`is_active = true`) từ `ProductionDefaults`.
  3. `ALTER designs ADD workshop_id`, rồi `UPDATE` gán xưởng mặc định.
  4. Đặt `NOT NULL` và FK.
  - Thiết kế cũ (thiếu `production`) được migration **chép thông số của xưởng mặc định** vào spec (khe cánh 3 mm, khe ray 13, dán cạnh lộ). Từ đó chúng có ảnh chụp thông số như mọi thiết kế khác (FR-14, FR-15b). Defaults vẫn điền `production` lúc đọc nếu gặp spec thiếu (vd JSON nhập tay).

## API contracts

Mọi response giữ dạng `{ ok: true, ... }` / `{ ok: false, error: "..." }` như hiện có.

| Method + đường dẫn | Request | Response | FR / AS |
|---|---|---|---|
| `POST /api/v1/preview` | `{spec, design_id?}` | thêm `cut_list: {rows[], summary[], countertop[], solid_wood[], warnings[]}`, `hardware: []`, `notes: []` | FR-05, FR-08, FR-17 |
| `POST /api/v1/cut-list/export?format=csv\|xlsx` | `{spec, design_id?}` | file (`text/csv; charset=utf-8` / `application/vnd.openxmlformats-officedocument.spreadsheetml.sheet`), `Content-Disposition` tên theo `spec.name` | FR-09, AS-1.3 |
| `GET /api/v1/designs/:id/cut-list?format=json\|csv\|xlsx` | – | như trên, tính từ spec đã lưu | AS-1.5 |
| `GET /api/v1/workshops` | – | `workshops[]` (kèm `is_active`, `design_count`) | FR-11 |
| `GET /api/v1/workshops/active` | – | `workshop` | AS-2.3 |
| `POST /api/v1/workshops` | `{name, materials[], back_thickness, door_gap, drawer_slide_gap, drawer_slide_length, edge_banding}` | 201 `workshop`; 422 `{errors: {field: msg}}` | FR-12, FR-15, AS-2.8 |
| `PATCH /api/v1/workshops/:id` | các trường như trên | `workshop` | FR-11 |
| `POST /api/v1/workshops/:id/activate` | – | `workshop` | AS-2.3 |
| `DELETE /api/v1/workshops/:id?move_to=<id>` | – | 204; 409 nếu còn thiết kế/mẫu mà không có `move_to`, hoặc là xưởng cuối cùng | AS-2.9 |
| `POST /api/v1/design/options` (mới) | `{prompt, room: {wall_length, ceiling_height?, max_depth?}}` | `options[]` (2–3, đã kiểm tra hợp lệ), không lưu, không dựng; 422 kèm lý do nếu phòng quá nhỏ | FR-22..24, AS-6.1..6.5 |
| `POST /api/v1/design` (sửa) | như cũ | spec đã áp xưởng đang dùng + `notes[]` | FR-13, AS-2.5, AS-2.6 |
| `POST /api/v1/designs` (sửa) | như cũ | gắn `workshop_id` của xưởng đang dùng | FR-14 |
| `GET /api/v1/designs?template=true&workshop_id=&type=&q=` | – | lọc mẫu | FR-18, AS-4.2 |
| `POST /api/v1/designs/:id/template` | `{name}` | 201 mẫu mới (bản sao spec, cùng xưởng) | AS-4.1 |
| `POST /api/v1/designs/:id/use` | `{spec_overrides?}` | 201 thiết kế mới (không phải mẫu), mẫu gốc không đổi | FR-19, AS-4.3 |
| Đổi tên / xoá mẫu | dùng `PATCH` / `DELETE /api/v1/designs/:id` sẵn có | – | AS-4.5 |
| `POST /api/v1/sketchup/build` (sửa) | `{spec, design_id?}` | spec gửi sang cầu nối = spec `/preview` trả về cho cùng đầu vào (AS-0.1) | AS-0.1, AS-2.7 |
| Cầu nối | **không thêm lệnh**. `build_furniture` nhận spec có thêm `production` (đã qua Defaults nên tương thích ngược) | – | – |

AS-4.4 ("như mẫu này nhưng 4 cánh") dùng `POST /api/v1/design` với `current_spec` là spec của mẫu, rồi `POST /api/v1/designs` lưu thành thiết kế mới. Không cần API riêng.

## Thứ tự hiện thực gợi ý (cho pm-tasks)

1. **US-0**:
   - `CallLog` trong fake SketchUp;
   - `BuildVerifier` và test cho 5 loại cũ;
   - nhật ký trong `fake_bridge`;
   - lệnh `make verify-log`;
   - tài liệu FR-04;
   - test lỗi tiếng Việt (FR-03).
2. **Nền cho US-1 và US-2:**
   - `ProductionDefaults` và khối `production` trong schema, Defaults, Validator;
   - generator đọc khe hở từ spec;
   - `Panel.edges` và `Panel.cut`.
   - Phần này chạm đầu ra của mọi loại, nên US-0 phải xanh trước.
3. **US-1:** `CutList` → `/preview` → export → `CutListPanel` → test bất biến + công thức tay.
4. **US-2:** migration 002 → repository + validator → routes → `WorkshopProfile` + prompt → UI xưởng.
5. **US-6:** `DesignOptionsService` → route `/design/options` → `OptionsPicker`. Cần US-2 (thông số xưởng đưa vào AI).
6. **US-3:** hộp hộc kéo → `Hardware` → UI vật tư.
7. **US-4:** routes mẫu → `TemplateLibrary`.
8. **US-5:** `shoe_cabinet`, `nightstand` (chỉ cần Defaults) → `desk` → `bed_drawers`. Mỗi loại tự động có thêm ca kiểm trong test đối chiếu của US-0.

US-1 và US-2 phụ thuộc chung vào bước 2. US-3 cần bước 2 (khe ray). US-5 (`desk`) cần US-3 (hộc kéo).

## Rủi ro

| # | Rủi ro | Cách giảm |
|---|---|---|
| R1 | Đổi mặc định làm **đổi kích thước** thiết kế cũ khi mở lại | Khe cánh mặc định giữ **3 mm** như code cũ (Q2). Spec cũ đã lưu `thickness = 18` nên giữ. Test hồi quy: một spec cũ cho ra đúng danh sách tấm như trước giai đoạn 2 |
| R2 | Ghép tấm trong `BuildVerifier` theo tên dễ sai khi hai tấm trùng tên | Generator đảm bảo tên tấm duy nhất trong một món. Validator test thêm assert "tên duy nhất" cho mọi loại |
| R3 | Structured output: schema lớn hơn, enum mới, AI điền `production` linh tinh | Server ghi đè `production`. Test `DesignService` với client giả |
| R4 | Fake SketchUp quá dễ dãi nên verifier xanh nhưng SketchUp thật sai | Chấp nhận (FR-04), có danh sách kiểm tra tay. Fake giữ kiểm tra pháp tuyến trước pushpull như hiện tại |
| R5 | Cú pháp Ruby mới lọt vào `core/` làm hỏng `fake_bridge` trên Ruby 2.6 | Bước B4 chạy thêm `ruby -c` hoặc smoke test `fake_bridge` bằng Ruby hệ thống — ghi vào quy trình |

## Complexity tracking

| Vi phạm / thêm mới | Vì sao cần | Phương án đơn giản đã loại & lý do |
|---|---|---|
| Gem `caxlsx` ở server | FR-09 yêu cầu .xlsx thật, mở được bằng Excel và Google Sheets | Chỉ CSV: không đạt FR-09. Tự sinh XML trong zip: dễ hỏng định dạng, tốn công |
| Bảng `workshops` với `materials` jsonb (không có bảng con) | Vật liệu luôn đọc và sửa cùng xưởng, ít dòng (< 20) | Bảng `workshop_materials`: thêm migration, join, repository, mà không có truy vấn nào cần |
| Ảnh chụp thông số nằm trong `designs.spec` | FR-14 không cần bảng riêng | Bảng `design_workshop_snapshots`: trùng dữ liệu với spec |
| `BuildVerifier` nằm trong `extension/test/support` (code test dùng ở `bin/`) | `fake_bridge` vốn đã nạp `fake_sketchup` từ đó | Đặt vào `core/`: kéo code chỉ dùng cho kiểm thử vào extension phát hành |

## Điểm đã chốt (2026-12-09)

Tất cả do chủ dự án chốt ngày 2026-12-09.

| # | Câu hỏi | Quyết định |
|---|---|---|
| Q1 | Thanh đỡ, nan, đà giữa, chân giường (gỗ `solid_wood`) có vào bảng cắt ván không? | **Đã chốt – phương án A.** Không vào bảng cắt ván; liệt kê riêng mục "Gỗ thanh" trong bảng vật tư (dài × tiết diện × số lượng); không tính m² ván |
| Q2 | Thiết kế cũ (thiếu `production`) dùng khe cánh 3 mm (như code cũ) hay 2 mm (mặc định mới)? | **Đã chốt: 3 mm**, và là **thông số `door_gap` của từng xưởng** (sửa ở trang xưởng). Xưởng mặc định = 3 mm. Thiết kế cũ được gán vào xưởng mặc định và chép 3 mm vào spec |
| Q3 | Chiều dài ray | **350 mm mặc định, là thông số `drawer_slide_length` của từng xưởng.** Lòng tủ không đủ thì lùi xuống bội 50 vừa nhất và ghi chú |
| Q4 | File số liệu chuẩn "tủ áo 3 cánh 2 hộc" | **Không có file chuẩn** (kích thước theo phòng thực tế). Thay bằng kiểm tra bất biến và test theo công thức tay. Phát sinh **US-6**: nhập kích thước phòng → AI gợi ý 3 phương án → chọn rồi mới chốt kích thước và dựng |
| Q5 | Bàn học: mặt bàn có vào bảng cắt không? | **Có** (`desk_top`, ván MDF). Mặt đá tủ bếp (`countertop`) không vào bảng cắt, ghi riêng |
