# Implementation Plan: AI Furniture – giai đoạn 3 (xem trước 3D trên web)
> AI生成要確認 — bản nháp, chủ dự án (kiêm tech-lead) duyệt. Nguồn: docs-AI/specs/giai-doan-3/spec.md v0.1 · 2026-12-18

## Technical Context

- **Ngôn ngữ / phiên bản:** UI TypeScript 7 + React 19.3 (Vite 8). Không đổi server, lõi Ruby hay cầu nối.
- **Dependency mới (chỉ ở `ui/`):**

  | Gói | Phiên bản | Loại | Ghi chú |
  |---|---|---|---|
  | `three` | ^0.187 | dependency | engine WebGL |
  | `@react-three/fiber` | ^9.8 | dependency | peer `react >=19 <19.4`, `three >=0.156` — khớp React 19.3.1 trong lock |
  | `@react-three/drei` | ^10.7 | dependency | chỉ dùng `OrbitControls`, `Edges`; peer `@react-three/fiber ^9` |
  | `@types/three` | khớp `three` | devDependency | kiểu TS |
  | `vitest` | ^5.1 | devDependency | peer `vite ^8` — khung test UI, chỉ test logic thuần, môi trường `node` (không jsdom) |

  Lưu ý: `react` đang khai `^19.3.1`; fiber 9.8 chỉ nhận `< 19.4`. Lock đang giữ 19.3.1 nên không sao; khi nâng React lên 19.4 phải nâng fiber cùng lúc (ghi ở "Việc sau" của PR).
- **Cài gói:** trong container `web` (`docker compose run --rm --no-deps web npm install …`) để `package-lock.json` sinh từ cùng môi trường với `make test`; commit `package.json` + `package-lock.json`.
- **Kiểm thử:**
  - `vitest run` (script `npm test`) chạy trong `make test` sau `npm run typecheck`.
  - Hiển thị WebGL thật: Playwright (chromium headless + SwiftShader) ở bước kiểm chứng, không nằm trong `make test`.
- **Không có API mới:** `/preview`, `/designs/:id`, `/design/options` đã trả `panels[]` (góc nhỏ nhất `x,y,z` + `size_*`, mm — `Core::Panel#to_h`).

## Constitution Check

| Cổng | Kết quả |
|---|---|
| Cầu nối chỉ dùng lệnh whitelist, không eval, chỉ 127.0.0.1 | **PASS** — không chạm cầu nối |
| Lõi thuần Ruby, không phụ thuộc SketchUp | **PASS** — 3D dựng từ `panels[]` của lõi, không tính lại kích thước ở UI |
| Mỗi FR có ít nhất một test tự động | **PASS có điều kiện** — FR-27..FR-30, FR-33: vitest; FR-25, FR-31, FR-32: Playwright |
| Không thêm phụ thuộc ngoài kế hoạch | 5 gói ở bảng trên, chỉ trong `ui/` |

## Architecture

```mermaid
flowchart LR
  PREV[/preview · panels mm/] --> PP[PreviewPanel tab 3D]
  PP -- React.lazy --> P3D[Preview3D.tsx<br/>Canvas · OrbitControls · Edges]
  P3D --> SC[three/scene.ts — thuần<br/>panelToBox · sceneBounds · fitCamera<br/>roleStyle · sizeLabel]
  SC -.vitest.-> T[scene.test.ts]
```

### Cấu trúc file

```
ui/src/three/scene.ts          # logic thuần: đổi trục, khối bao, góc nhìn, màu, chữ kích thước
ui/src/three/scene.test.ts     # vitest
ui/src/components/Preview3D.tsx  # component 3D (chỉ import qua React.lazy)
ui/src/components/PreviewPanel.tsx  # thêm tab "3D"
ui/vitest.config.ts            # environment node, include src/**/*.test.ts
```

`scene.ts` **không import three** để test chạy nhanh và để chunk chính không kéo three vào. Nó trả số / mảng thuần; `Preview3D.tsx` đưa vào `<mesh position>` / `<boxGeometry args>`.

## Đổi trục và đơn vị (FR-27)

Lõi: X rộng (trái → phải), Y sâu (trước y = 0 → sau), Z cao (sàn → lên). three.js: Y lên, camera mặc định nhìn về −Z (người xem đứng phía +Z).

```
(x, y, z)ₗõᵢ  →  (X, Y, Z)₃D = (x, z, −y) / 1000      (mm → mét)
```

Ma trận [[1,0,0],[0,0,1],[0,−1,0]] có định thức +1 → phép quay, không lật gương (tấm "Hông trái" vẫn ở bên trái khi nhìn từ trước). Mặt trước tủ (y = 0) nằm ở Z₃D = 0, phần thân lùi về −Z, nên nhìn từ +Z là nhìn mặt trước.

Một tấm (góc nhỏ nhất + kích thước):
- `size₃D = [size_x, size_z, size_y] / 1000`
- `center₃D = [x + size_x/2 − cx, z + size_z/2 − z_min, −(y + size_y/2) + cy] / 1000`
  với `cx`, `cy` là tâm khối bao theo X, Y của lõi, `z_min` là đáy khối bao → món đồ đứng giữa gốc toạ độ, đáy trên sàn.

## Góc nhìn mặc định (FR-29)

`fitCamera(bounds, fovDeg, aspect)`: bán kính cầu bao `r = ½·‖kích thước‖`, khoảng cách `d = r / sin(fov_hiệu_dụng/2) × 1.15`, với `fov_hiệu_dụng = min(fov_dọc, fov_ngang)`. Hướng nhìn chuẩn hoá từ (1, 0.8, 1.6) (trước – phải – trên). `target` = tâm khối bao. `near = d/100`, `far = d·10`. Test: khoảng cách từ camera tới tâm ≥ r / sin(fov/2) và camera nằm ở +Z (phía trước).

"Đặt lại góc nhìn": không remount `<Canvas>` (tạo lại context WebGL, chậm) mà dùng ref `OrbitControls`: đặt lại `camera.position`, `controls.target`, `controls.update()`. Khi `panels` đổi (AS-7.8) cũng chạy lại hàm này.

## Màu (FR-28)

`roleStyle(role) → { color, opacity }` theo bảng FR-28 (cùng giá trị CSS `.front-view .role-*`). Khối trong suốt dùng `transparent` + `depthWrite=false` để thấy bên trong. Viền: `<Edges>` của drei màu `#5b5b5b`. Tô sáng khi rê/bấm: `emissive` cam nhạt.

## Tải lười (FR-31)

`const Preview3D = lazy(() => import('./Preview3D'))`, bọc `<Suspense fallback="Đang tải 3D…">`, chỉ render khi tab = `3d`. Vite tách chunk tự động. Kiểm: `vite build` ra file chunk riêng chứa three; Playwright ghi request khi tải trang (không có chunk Preview3D) và sau khi bấm tab (có).

## WebGL không có (FR-32)

`<Canvas fallback={…}>` của fiber v9 hiển thị nội dung thay thế khi tạo context WebGL lỗi; thêm `ErrorBoundary` nhỏ quanh Canvas cho lỗi khi render. Chữ: "Trình duyệt không hiển thị được 3D (WebGL). Dùng tab Hình chiếu & chi tiết."

## Rủi ro

| # | Rủi ro | Giảm |
|---|---|---|
| R1 | Tương thích phiên bản (fiber 9 ↔ React 19.3 ↔ TS 7 ↔ Vite 8), JSX intrinsic `<mesh>` không có kiểu | Cài và dựng lát cắt dọc (một khối hộp hiển thị được) ngay việc thứ 2; `tsc -b` + `vite build` trước khi làm tiếp |
| R2 | Đổi trục sai (lật gương, giường nằm sai) mà mắt khó thấy | Test vitest cho từng trục + test "hông trái vẫn bên trái" + test giường; Playwright chụp 4 loại |
| R3 | Headless Chromium không có GPU → không kiểm được canvas | `--use-gl=swiftshader`; đo pixel khác nền; nếu vẫn trắng thì ghi rõ "chưa kiểm" trong PR |

## Cách kiểm từng AS

| AS | Kiểm |
|---|---|
| 7.1, 7.6 | vitest (`panelToBox`, `sceneBounds`) + Playwright mở tab 3D cho wardrobe, kitchen_base, bed_drawers, desk, đếm mesh = số tấm (qua `data-mesh-count`), chụp ảnh |
| 7.2 | Playwright kéo chuột trên canvas → ảnh khác trước |
| 7.3 | vitest `fitCamera`; Playwright: kéo rồi bấm "Đặt lại góc nhìn" → ảnh giống ảnh ban đầu (sai khác pixel nhỏ) |
| 7.4 | vitest `sizeLabel`; Playwright: bấm vào giữa canvas → dòng thông tin có tên tấm |
| 7.5 | vitest `roleStyle` |
| 7.7 | Playwright: mở một thiết kế đã lưu (tạo tạm rồi xoá) → tab 3D |
| 7.8 | Playwright: đổi rộng → số mesh / ảnh đổi |
| 7.9 | Playwright: danh sách request khi tải trang không có chunk Preview3D |
| 7.10 | Đọc code + Playwright chạy với `--disable-webgl` (nếu được) |

---

# US-8 – Xuất file (bổ sung · 2026-12-18)

## Technical Context

- **Không thêm dependency.** Extension dùng thư viện chuẩn Ruby (`fileutils`, `Array#pack('m0')`) — giữ cú pháp Ruby 2.6 vì `make bridge-fake` chạy bằng Ruby hệ thống 2.6. Server: Sinatra sẵn có. UI: `fetch` + `Blob` như "Tải CSV".
- **SketchUp API dùng mới** (SketchUp 2024+, chưa kiểm trên máy thật — xem `docs-AI/kiem-tra-tay-sketchup-pro.md`):

  | API | Dùng | Trả về |
  |---|---|---|
  | `Model#save_copy(path)` | `.skp` — bản sao, model đang mở giữ đường dẫn cũ | `true` / `false` |
  | `Model#export(path, options_hash)` | `.dae`, tuỳ chọn COLLADA: `triangulated_faces`, `doublesided_faces`, `edges`, `texture_maps`, `selectionset_only`, `preserve_instancing`, `hidden_geometry`, `author_attribution` | `true` / `false` |
  | `Model#active_view` → `View#write_image(options_hash)` | PNG: `filename`, `width`, `height`, `antialias`, `transparent` | `true` / `false` |

## Constitution Check

| Cổng | Kết quả |
|---|---|
| Cầu nối chỉ dùng lệnh whitelist, không eval, chỉ 127.0.0.1 | **PASS** — thêm một lệnh `export_model` vào `Commands::ALL`; không đổi cổng / host |
| Web không điều khiển đường dẫn trên máy | **PASS** — thư mục cố định, gốc tên kiểm regex, kiểm đường dẫn cuối nằm trong thư mục |
| Lõi thuần Ruby | **PASS** — không chạm `core/` |
| Mỗi FR có test tự động | FR-34..FR-38: test extension; FR-39: test route; FR-40: `tsc` + Playwright với cầu nối giả lập |

## Architecture

```mermaid
sequenceDiagram
  participant UI as Web (PreviewPanel)
  participant API as Sinatra (Docker)
  participant BR as Cầu nối (SketchUp, 127.0.0.1:9876)
  UI->>API: POST /api/v1/sketchup/export {format, name, design_id?}
  API->>API: kiểm format, sinh gốc tên "tu-ao-20261218-153000"
  API->>BR: {"command":"export_model","params":{"format":"skp","filename":"tu-ao-…"},"token":…}
  BR->>BR: kiểm format/filename → ~/Documents/AI-Furniture/exports/tu-ao-….skp<br/>save_copy / export / write_image
  BR-->>API: {"ok":true,"result":{"filename","bytes","saved_to","data_base64"}}
  API-->>UI: 200 file (Content-Disposition: attachment)
```

### File

```
extension/ai_cabinet/bridge/commands.rb      # class ExportModel, Commands::ALL
extension/test/support/fake_sketchup.rb      # Model#save_copy, #export, #active_view → View#write_image (ghi file giữ chỗ + call_log)
extension/test/bridge_export_test.rb         # test lệnh
bin/fake_bridge.rb                           # thư mục xuất của giả lập: tmp/bridge-exports/
server/lib/ai_furniture/services/sketchup_client.rb  # giới hạn kích thước phản hồi
server/lib/ai_furniture/routes/sketchup.rb   # POST /api/v1/sketchup/export
server/lib/ai_furniture/helpers.rb           # đổi mã lỗi empty_model / too_large
server/test/routes/sketchup_export_routes_test.rb
ui/src/api/client.ts, ui/src/components/ExportButtons.tsx, PreviewPanel.tsx, App.tsx
```

## Lệnh `export_model`

- `params.format` ∈ `FORMATS = { 'skp' => '.skp', 'dae' => '.dae', 'png' => '.png' }`, khác → `invalid_params`.
- `params.filename`: String khớp `/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/`, ≤ 80 ký tự, khác → `invalid_params`.
- Thư mục: `ExportModel.export_dir` (mặc định `File.join(Dir.home, 'Documents', 'AI-Furniture', 'exports')`; test và giả lập gán thư mục khác). `FileUtils.mkdir_p`.
- Đường dẫn: `File.expand_path(stem + ext, dir)`; `File.dirname(path) == File.expand_path(dir)` — không thì `invalid_params`. Trùng thì `-2`…`-99`.
- Model không có group mang `ai_cabinet/spec_json` → `empty_model`.
- Gọi API; trả `false` hoặc file không có / rỗng → `export_failed`.
- `File.size > MAX_BYTES (20 MiB)` → `too_large` (kèm `saved_to` trong thông báo). Không thì đọc `File.binread`, `[data].pack('m0')`.
- Kết quả: `{ format, filename, bytes, saved_to, data_base64 }`.

## Server

- `SketchupClient#call(..., max_bytes:)` (mặc định 32 MiB): buffer phản hồi vượt → `CommandError('response_too_large')` → 502.
- `POST /api/v1/sketchup/export`: `format` ∉ {skp, dae, png} → 422 không gọi cầu nối. Tên: `design_id` → tên thiết kế đã lưu (404 nếu không có); không thì `name`; slug ASCII (bỏ dấu, `đ` → `d`) ≤ 50 ký tự, rỗng → `thiet-ke`; + `-YYYYMMDD-HHMMSS`. `read_timeout` 120 s.
- Giải mã `data_base64` bằng `unpack1('m0')` (strict); sai base64 hoặc `bytes` không khớp → 502.
- Mã lỗi: `empty_model` → 409, `too_large` → 413, còn lại theo helper hiện có (`invalid_params` → 400, `no_model` → 409, khác → 502).
- MIME: skp `application/vnd.sketchup.skp`, dae `model/vnd.collada+xml`, png `image/png`.

## UI

`ExportButtons` (trong `PreviewPanel`, trên dãy tab): ba nút, `disabled` khi `!connected` hoặc đang xuất; gợi ý khi chưa kết nối; lỗi hiện dưới nút. Tải file bằng `Blob` + thẻ `<a download>` như `CutListPanel`. `App` truyền `connected` và tên thiết kế (`spec.name` → `design.name`).

## Rủi ro

| # | Rủi ro | Giảm |
|---|---|---|
| R4 | Chữ ký / hành vi API SketchUp thật khác giả lập (save_copy, export options, write_image) — không có SketchUp Pro để kiểm | Bám tài liệu Ruby API 2024; mỗi lời gọi kiểm giá trị trả về **và** file thật có trên đĩa; checklist kiểm tay bổ sung |
| R5 | Bảo mật: lệnh ghi file theo tên từ mạng → path traversal | Làm đầu tiên (T801), test đỏ trước cho `../`, `/`, `\`, chữ hoa, rỗng, quá dài, không phải String |
| R6 | File lớn qua base64 một dòng JSON làm đơ SketchUp / tốn RAM server | Trần 20 MiB phía extension, 32 MiB phía client; model nội thất thường < 1 MiB |

## Cách kiểm từng AS

| AS | Kiểm |
|---|---|
| 8.1 | test extension (skp: file trong thư mục xuất, base64 đúng, `save_copy` được gọi, không gọi `save`); test route; Playwright + cầu nối giả lập: tải về `.skp` |
| 8.2 | như 8.1 với `export` + tuỳ chọn COLLADA |
| 8.3 | test extension: `write_image` nhận `width 1920`, `height 1080`; Playwright tải `.png` |
| 8.4 | Playwright: cầu nối tắt → ba nút `disabled`, có gợi ý |
| 8.5 | test extension `empty_model`; test route 409; Playwright với model giả lập rỗng |
| 8.6 | test extension (tên xấu, định dạng lạ, file quá lớn, không file ngoài thư mục); test client trần phản hồi; test route 422 |
| 8.7 | test route: `design_id` → tên file theo tên thiết kế đã lưu |

---

# US-9 – Chụp khung nhìn gửi AI (bổ sung · 2026-12-18)

## Technical Context

- **Không thêm dependency.** Extension: thư viện chuẩn Ruby, cú pháp Ruby 2.6. Server: gem `anthropic` sẵn có (`client.beta.messages.create` như `DesignService`). UI: React sẵn có.
- **Claude API — ảnh:** khối nội dung `{ type: 'image', source: { type: 'base64', media_type: 'image/png', data: <base64> } }` đặt **trước** khối text trong cùng một tin nhắn user. Model: `Config.claude_model` (`CLAUDE_MODEL`, mặc định `claude-opus-5-5`), effort `CLAUDE_EFFORT`. Đầu ra ép bằng `output_config.format_ = json_schema`.
- **SketchUp API:** `Model#active_view` → `View#write_image(filename:, width: 1280, height: 720, antialias: true, transparent: false)` (đã dùng ở US-8, chưa kiểm trên máy thật).

## Constitution Check

| Cổng | Kết quả |
|---|---|
| Cầu nối chỉ dùng lệnh whitelist, không eval, chỉ 127.0.0.1 | **PASS** — thêm `capture_view` vào `Commands::ALL`; tham số duy nhất là gốc tên do server sinh |
| Lõi thuần Ruby | **PASS** — không chạm `core/`; spec đề xuất kiểm bằng `FurnitureFactory` / `SpecValidator` sẵn có |
| AI chỉ điền spec | **PASS** — đầu ra AI = `{explanation, spec}` theo schema, spec qua lõi; server không làm gì khác theo đầu ra AI |
| Mỗi FR có test tự động | FR-41, FR-42: test extension; FR-43..FR-45: test service + route (Claude giả, cầu nối giả); FR-46: `tsc` + Playwright (`page.route`); FR-47: vitest |

## Architecture

```mermaid
sequenceDiagram
  participant UI as Web (ViewReview)
  participant API as Sinatra (Docker)
  participant BR as Cầu nối (SketchUp, 127.0.0.1:9876)
  participant AI as Claude API
  UI->>API: POST /api/v1/sketchup/review {spec, note?, design_id?}
  API->>API: kiểm spec (lõi) · note ≤ 500 · Claude đã cấu hình? · 10 s/lần
  API->>BR: {"command":"capture_view","params":{"filename":"anh-chup-…"}}
  BR->>BR: write_image 1280×720 → exports/captures/… → đọc → xoá
  BR-->>API: {"ok":true,"result":{"format":"png","filename","bytes","data_base64"}}
  API->>AI: [image base64 png] + [xưởng · spec hiện tại · ghi chú] (json_schema)
  AI-->>API: {"explanation":"…","spec":{…}}
  API->>API: áp xưởng / giữ vật liệu đã khoá → SpecValidator (sai → 422)
  API-->>UI: {ok, explanation, spec, image_base64, usage}
  UI->>UI: bảng trường thay đổi (specDiff) · Áp dụng → setSpec · Bỏ qua
```

### File

```
extension/ai_cabinet/bridge/commands.rb        # class CaptureView < ExportModel, Commands::ALL
extension/test/bridge_capture_test.rb          # test lệnh
server/lib/ai_furniture/services/prompt.rb     # REVIEW_SYSTEM_PROMPT
server/lib/ai_furniture/services/view_review_service.rb  # ảnh + spec → {explanation, spec}
server/lib/ai_furniture/services/rate_limiter.rb          # 1 lần / N giây
server/lib/ai_furniture/routes/sketchup.rb     # POST /api/v1/sketchup/review
server/app.rb                                  # settings view_review_service, review_limiter
server/test/view_review_service_test.rb, server/test/routes/sketchup_review_routes_test.rb
ui/src/specDiff.ts (+ .test.ts), ui/src/api/client.ts, ui/src/types/index.ts,
ui/src/components/ViewReview.tsx, ui/src/App.tsx, ui/src/styles.css
```

## Lệnh `capture_view`

- Kế thừa `ExportModel`: cùng kiểm `filename` (regex, ≤ 80), `empty_model`, `target_path` (thư mục cố định, không symlink, không ghi đè), `export_failed` khi `write_image` trả `false` / file rỗng.
- Thư mục: `CaptureView.export_dir` = `File.join(ExportModel.export_dir, 'captures')` (giả lập: `tmp/bridge-exports/captures/`).
- Trần `MAX_BYTES = 5 MiB` → `too_large`. `ensure` xoá file vừa ghi (chỉ file thường, không xoá symlink).
- Kết quả: `{ format: 'png', filename, bytes, data_base64 }`.

## Server

- `ViewReviewService < DesignService`: `call(image_png:, current_spec:, note:, workshop:)`; `configured?` = có `ANTHROPIC_API_KEY` hoặc `ANTHROPIC_AUTH_TOKEN` hoặc thư mục `~/.config/anthropic` (đăng nhập `ant auth login`), hoặc đã tiêm client (test). Schema `{explanation, spec}`; một lần gọi (D16). Trả `{ ok: true, explanation, spec (thô), usage }`; lỗi API → `DesignService::Error`.
- `RateLimiter.new(interval: 10, clock:)`: `acquire` → `nil` (được) hoặc số giây còn chờ.
- Route `POST /api/v1/sketchup/review` theo thứ tự: spec (Hash, hợp lệ qua `spec_for_request!`) → note → `configured?` (503) → limiter (429) → `capture_view` (`read_timeout` 60, trần 8 MiB) → `decode_export` + chữ ký PNG (502) → AI (502 khi lỗi) → `spec_for_request!` cho spec đề xuất (422) → 200.
- `SketchupClient#call` nhận thêm `max_bytes:` từng lời gọi (mặc định giữ 32 MiB).

## UI

- `specDiff(before, after)` → `[{ path, before, after }]`, duyệt đệ quy object / mảng, giá trị lá so bằng `===`; chỉ liệt kê lá khác nhau (thêm / bớt phần tử mảng hiện `—`).
- `ViewReview` (trong cột giữa, dưới `PreviewPanel`): props `connected`, `spec`, `specValid`, `designId`, `onApply(spec)`. Giữ `base` = spec lúc gửi để so sánh. `explanation` hiện bằng text React (không `dangerouslySetInnerHTML`).

## Rủi ro

| # | Rủi ro | Giảm |
|---|---|---|
| R7 | Định dạng khối ảnh / structured output với ảnh sai → chỉ lộ ra khi có key thật | Test service khẳng định đúng cấu trúc khối theo tài liệu Messages API; checklist kiểm tay với key thật |
| R8 | Prompt injection qua chữ trong ảnh / ghi chú | Đầu ra ép schema; spec qua SpecValidator + áp xưởng; không tool; explanation chỉ hiện text; giới hạn ghi chú 500 ký tự |
| R9 | `write_image` trên SketchUp thật khác giả lập (kích thước, thời gian chụp lâu) | Kiểm giá trị trả về + file trên đĩa; `read_timeout` 60 s; checklist kiểm tay |

## Cách kiểm từng AS

| AS | Kiểm |
|---|---|
| 9.1 | test route (ảnh + spec gửi AI, trả explanation/spec/image); vitest `specDiff`; Playwright `page.route` → thấy ảnh, giải thích, bảng |
| 9.2, 9.3 | Playwright: "Áp dụng" → ô rộng trong form đổi; "Bỏ qua" → giữ nguyên |
| 9.4 | test route 422 không có `spec`; Playwright mock 422 → lỗi hiện, không có "Áp dụng" |
| 9.5 | Playwright: status giả "chưa kết nối" → nút mờ + gợi ý |
| 9.6 | test extension `empty_model`; test route 409 |
| 9.7 | test route: chưa cấu hình → 503, cầu nối giả không nhận lệnh nào; Playwright mock 503 |
| 9.8 | test route 429 lần hai |
| 9.9 | test extension (tên xấu, quá lớn, thư mục chụp rỗng sau lệnh); test route ảnh không phải PNG → 502, tham số gửi cầu nối chỉ có `filename` |

---

# US-10 – MCP server riêng (bổ sung · 2026-12-18)

## Technical Context

- **Thư mục mới `mcp/`**, Node ≥ 22.18 (máy đang có 24; container `node:24-alpine`). Chạy thẳng file `.ts` bằng tính năng bỏ kiểu của Node (chỉ cú pháp "erasable": `import type`, không `enum` / `namespace`), import tương đối có đuôi `.ts`.
- **Phụ thuộc chạy:** `@modelcontextprotocol/sdk` `1.32.3`, `zod` `4.x` (ghim chính xác). **Dev:** `typescript` (cùng bản với `ui/`), `vitest`, `@types/node`. `package-lock.json` commit.
- **HTTP:** `node:http` (không dùng `fetch` để tự đặt header, không gửi `Origin`, đếm byte khi đọc để chặn trần).
- **SDK:** `McpServer.registerTool(name, { title, description, inputSchema, annotations }, handler)`, `StdioServerTransport`; test tích hợp dùng `Client` + `StdioClientTransport`.

## Constitution Check

| Cổng | Kết quả |
|---|---|
| Cầu nối chỉ dùng lệnh whitelist, không eval, chỉ 127.0.0.1 | **PASS** — MCP không nói chuyện với cầu nối; route mới `/sketchup/capture` dùng lệnh `capture_view` có sẵn; API URL bị khoá vào loopback |
| Lõi thuần Ruby | **PASS** — không chạm `core/` |
| AI chỉ điền spec | **PASS** — spec Claude Desktop đưa vào đi qua `/preview` / `/sketchup/build` → áp xưởng + SpecValidator như web |
| Mỗi FR có test tự động | FR-48..FR-52, FR-54: vitest `mcp/test/*.test.ts`; FR-53: test route server; FR-55: `make test` chạy cả `mcp` |

## Architecture

```mermaid
sequenceDiagram
  participant CD as Claude Desktop / Claude Code
  participant MCP as mcp/ (Node, stdio, máy thật)
  participant API as Sinatra (Docker, 127.0.0.1:4567)
  participant BR as Cầu nối (SketchUp, 127.0.0.1:9876)
  CD->>MCP: tools/call build_in_sketchup {spec}
  MCP->>MCP: zod: spec object ≤ 64 KiB, khoá lạ → từ chối
  MCP->>API: POST /api/v1/sketchup/build {spec}
  API->>API: áp xưởng · SpecValidator
  API->>BR: build_furniture (token)
  BR-->>API: {persistent_id,…}
  API-->>MCP: 200 {ok, …}
  MCP-->>CD: content: text JSON
```

### File

```
mcp/package.json, mcp/package-lock.json, mcp/tsconfig.json, mcp/vitest.config.ts
mcp/src/config.ts      # đọc AI_FURNITURE_API_URL, khoá loopback
mcp/src/http.ts        # ApiClient (node:http): timeout, trần byte, JSON / nhị phân
mcp/src/tools.ts       # 10 tool: schema zod, annotations, handler (api) → CallToolResult
mcp/src/server.ts      # createServer(api) → McpServer đã đăng ký tool
mcp/src/index.ts       # điểm vào stdio
mcp/test/*.test.ts     # unit (HTTP giả) + tích hợp stdio (API giả trên 127.0.0.1:cổng ngẫu nhiên)
server/lib/ai_furniture/routes/sketchup.rb      # POST /api/v1/sketchup/capture
server/test/routes/sketchup_capture_routes_test.rb
docker-compose.yml (service `mcp`, profile `tools`), Makefile (test, mcp-install, mcp-config)
README.md (mục "MCP server cho Claude Desktop"), docs-AI/kiem-tra-tay-sketchup-pro.md
```

## Tool → API

| Tool | HTTP | Annotations |
|---|---|---|
| `list_furniture_types` | `GET /api/v1/catalog` | chỉ đọc |
| `preview_design` | `POST /api/v1/preview {spec, design_id?}` | chỉ đọc (bỏ `panels`, thêm `panel_count`) |
| `list_designs` | `GET /api/v1/designs?template&type&q` | chỉ đọc |
| `get_design` | `GET /api/v1/designs/:id` | chỉ đọc |
| `sketchup_status` | `GET /api/v1/sketchup/status` | chỉ đọc |
| `build_in_sketchup` | `POST /api/v1/sketchup/build {spec, design_id?}` | ghi, không phá huỷ, không idempotent |
| `list_sketchup_furniture` | `GET /api/v1/sketchup/furniture` | chỉ đọc |
| `delete_sketchup_furniture` | `DELETE /api/v1/sketchup/furniture/:persistent_id` | **phá huỷ**, idempotent |
| `export_model` | `POST /api/v1/sketchup/export {format, design_id?, name?}` | ghi (bản sao trong thư mục xuất), không phá huỷ |
| `capture_view` | `POST /api/v1/sketchup/capture {}` | chỉ đọc (ảnh tạm bị xoá) |

## Rủi ro

| # | Rủi ro | Giảm |
|---|---|---|
| R10 | Claude Desktop khởi chạy với PATH tối giản (không thấy `node` của nvm), Node < 22.18 không chạy được `.ts` | README dùng đường dẫn tuyệt đối; `make mcp-config` in sẵn đoạn JSON với `$(command -v node)` và kiểm phiên bản Node; checklist kiểm tay |
| R11 | Rack::Protection của API (`reaction: :deny`) chặn request từ Node nếu có `Origin` lạ | Dùng `node:http`, không gửi `Origin`; kiểm với API dev thật (`make up`) |
| R12 | Tool bị Claude gọi với tham số do prompt injection | Schema chặt, id số nguyên, không đường dẫn / lệnh tự do; mọi spec qua SpecValidator; tool phá huỷ có `destructiveHint` để client hỏi xác nhận |

## Cách kiểm từng AS

| AS | Kiểm |
|---|---|
| 10.1 | test tích hợp stdio: `initialize`, `tools/list` 10 tool + annotations; checklist Claude Desktop thật |
| 10.2–10.4 | vitest từng tool (path, query, body, bỏ `panels`); 404 → `isError` |
| 10.5, 10.6 | vitest (`persistent_id` sai bị chặn, không gọi HTTP); chạy thật với `make up` + `bin/fake_bridge.rb` |
| 10.7 | vitest: tên file lấy từ `Content-Disposition`, tên xấu → lỗi |
| 10.8 | test route `/sketchup/capture`; vitest + tích hợp: nội dung `image` `image/png` |
| 10.9 | vitest: ECONNREFUSED / 503 → `isError` tiếng Việt |
| 10.10 | vitest `config`: URL không loopback / không http bị từ chối; khoá lạ bị schema từ chối |

---

# US-11 – Bản vẽ 2D PDF (bổ sung · 2026-12-18)

## Technical Context

- **Server Ruby 3.2** (container `api`); gem mới: `prawn` `2.5.0`, `prawn-table` `0.2.2` (chạy), `pdf-reader` `2.16.0` (nhóm `test`), ghim trong `Gemfile` + `Gemfile.lock`. Gem cài vào volume `bundle` lúc container chạy (`bundle install` trong lệnh của `api` / `make test`) → không phải build lại image.
- **Font:** `server/assets/fonts/DejaVuSansCondensed.ttf`, `DejaVuSansCondensed-Bold.ttf` (DejaVu 2.37, không sửa) + `server/assets/fonts/LICENSE-DejaVu.txt`. Prawn nhúng tập con glyph nên PDF nhỏ.
- **Không đụng `core/`**: dùng `FurnitureFactory`, `CutList`, `Hardware`, `Catalog` sẵn có.

## Constitution Check

| Cổng | Kết quả |
|---|---|
| Cầu nối chỉ dùng lệnh whitelist, không eval, chỉ 127.0.0.1 | **PASS** — không chạm cầu nối |
| Lõi thuần Ruby | **PASS** — không sửa `core/`; hình học bản vẽ là Ruby thuần ở server |
| AI chỉ điền spec | **PASS** — bản vẽ dựng từ `panels` của lõi sau SpecValidator + áp xưởng |
| Mỗi FR có test tự động | FR-56..58: `drawing_geometry_test.rb`, `drawing_layout_test.rb`; FR-59/60: `drawing_pdf_test.rb` (pdf-reader); FR-61: `drawing_routes_test.rb`; FR-62: `tsc` + Playwright |

## Architecture

```
spec ─► FurnitureFactory (+ áp xưởng) ─► panels ─┬─► Drawing::Geometry.views(panels)      → 3 View {rects, bounds}
                                                 ├─► Drawing::Dimensions.for(view, panels) → [Dim]
                                                 ├─► Drawing::Layout.fit(views, dims, paper) → tỉ lệ + vị trí từng hình (mm giấy)
                                                 └─► CutList / Hardware
                                                        │
                         Drawing::PdfRenderer.render(...) (Prawn) ◄┘ → bytes PDF
```

### File

```
server/Gemfile, server/Gemfile.lock
server/assets/fonts/DejaVuSansCondensed{,-Bold}.ttf, server/assets/fonts/LICENSE-DejaVu.txt
server/lib/ai_furniture/drawing/geometry.rb     # View, Rect; chiếu 3 hình
server/lib/ai_furniture/drawing/dimensions.rb   # Dim (ngoài: cạnh + bậc; trong: toạ độ dóng)
server/lib/ai_furniture/drawing/layout.rb       # khổ giấy, dãy tỉ lệ, đặt 3 hình
server/lib/ai_furniture/drawing/pdf_renderer.rb # Prawn: hình, kích thước, khung tên, bảng
server/lib/ai_furniture/routes/drawing.rb       # GET /designs/:id/drawing.pdf, POST /drawing.pdf
server/test/drawing_*_test.rb, server/test/routes/drawing_routes_test.rb
ui/src/api/client.ts, ui/src/components/CutListPanel.tsx
README.md (mục "Bản vẽ 2D PDF")
```

## Hệ trục hình chiếu

| Hình chiếu | Ngang (u) | Đứng (v) | Độ sâu (vẽ xa trước, gần sau) |
|---|---|---|---|
| Đứng (nhìn trước) | x | z | y giảm dần (y nhỏ = gần) |
| Cạnh phải | y (trước ở trái) | z | x tăng dần (x lớn = gần) |
| Bằng (nhìn trên) | x | y (trước ở dưới → v = −y) | z tăng dần (z lớn = gần) |

## Bố cục và tỉ lệ

- Khung vẽ = trang − lề 10 mm − dải khung tên cao 32 mm ở đáy (A3: 400 × 245; A4: 277 × 158).
- Mỗi hình chiếu chiếm (rộng/s + chỗ kích thước trái + phải) × (cao/s + dưới + trên); mỗi bậc kích thước 7 mm, cách hình 6 mm; khe giữa hai hình 12 mm; nhãn hình chiếu 6 mm.
- Thử tỉ lệ từ lớn tới nhỏ trong dãy chuẩn, lấy tỉ lệ đầu tiên vừa; không vừa → 1:100. Căn khối 3 hình vào giữa khung vẽ.

## Rủi ro

| # | Rủi ro | Giảm |
|---|---|---|
| R13 | Tiếng Việt trong PDF lỗi glyph / font không nhúng / pdf-reader không đọc lại được chữ | T1101 làm trước: gem + font + test đọc chữ có dấu từ PDF tối thiểu |
| R14 | Kích thước chồng chéo / tràn khung với món rất lớn hoặc nhiều khoang (12 khoang) | Layout thuần có test cho min/max mọi loại trên A3, A4; kích thước trong khoang đặt dọc giữa khoang, không chiếm lề |
| R15 | Phạm vi phình (LayOut, mặt cắt, chi tiết tấm) | Ghi "việc sau"; ≤ 7 việc |

## Cách kiểm từng AS

| AS | Kiểm |
|---|---|
| 11.1 | `drawing_geometry_test` (3 hình, mỗi tấm một hình); route test; Playwright tải file |
| 11.2 | `drawing_dimensions_test` (bao, lòng khoang, lòng đợt, mặt hộc = spec); pdf-reader thấy số |
| 11.3 | `drawing_pdf_test`: pdf-reader thấy tên có dấu, "Tỉ lệ 1:", tên xưởng, vật liệu |
| 11.4 | `drawing_pdf_test`: trang 2 có "Bảng cắt", tên tấm, "Phụ kiện" |
| 11.5 | `drawing_layout_test`: mọi loại × min/max × A3/A4 → vừa khung, tỉ lệ trong dãy |
| 11.6, 11.7 | `drawing_routes_test` (404, 422 spec / paper) |
| 11.8 | route test `paper=a4` (MediaBox 842 × 595); Playwright chọn A4 |
