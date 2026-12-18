# Tasks: AI Furniture – giai đoạn 3 (xem trước 3D trên web)
> AI生成要確認 — bản nháp, chủ dự án duyệt. Nguồn: spec.md v0.1 + plan.md · 2026-12-18

## Cách đọc

- **Định dạng:** `- [ ] T### [P?] [US-x] việc — file (FR/AS)`, giống giai đoạn 2.
- **TDD:** logic thuần viết test vitest trước; phần component kiểm bằng `tsc` + Playwright. `/lam-chuc-nang` đánh `[x]` cùng commit của việc.
- **Đánh số:** US-7 bắt đầu từ T701, ≤ 8 việc.

---

## US-7 (P2) – Xem trước 3D trên web
**Mục tiêu:** xoay, phóng to, soi từng tấm của món đồ ở dạng 3D ngay trên web, dựng từ `panels[]` của `/preview`.
**Kiểm độc lập:** xem trước một tủ áo → tab "3D" → thấy khối 3D xoay được, rê chuột lên tấm thấy tên + kích thước; `make test` chạy cả test vitest.

- [x] T701 [US-7] Khung test UI: thêm `vitest` (devDependency), script `npm test`, `ui/vitest.config.ts`, `make test` chạy `npm test` sau typecheck; logic đổi trục `panelToBox` + `sceneBounds` (mm → m, (x,y,z) → (x,z,−y), đặt giữa, đáy trên sàn) — `ui/src/three/scene.ts`, test `ui/src/three/scene.test.ts`, `ui/package.json`, `Makefile` (FR-27, FR-33, AS-7.1, AS-7.6)
- [x] T702 [US-7] Lát cắt dọc: cài `three`, `@react-three/fiber`, `@react-three/drei`, `@types/three`; `Preview3D` vẽ mỗi tấm một khối hộp + `OrbitControls`; tab "3D" trong `PreviewPanel` tải lười qua `React.lazy` — `ui/src/components/Preview3D.tsx`, `ui/src/components/PreviewPanel.tsx`, `ui/src/styles.css`, `ui/package.json`, `ui/package-lock.json` (FR-25, FR-26, FR-29, FR-31, AS-7.1, AS-7.2, AS-7.7, AS-7.9)
- [x] T703 [US-7] Màu theo vai trò + viền cạnh: `roleStyle(role)` cùng bảng màu hình chiếu 2D, cánh/mặt hộc trong suốt 0,75, nệm 0,85; `<Edges>` — `ui/src/three/scene.ts`, `ui/src/components/Preview3D.tsx`, test `ui/src/three/scene.test.ts` (FR-28, AS-7.5)
- [x] T704 [US-7] Góc nhìn mặc định + "Đặt lại góc nhìn": `fitCamera(bounds, fov, aspect)`; tự vừa lại khi `panels` đổi — `ui/src/three/scene.ts`, `ui/src/components/Preview3D.tsx`, test `ui/src/three/scene.test.ts` (FR-29, AS-7.3, AS-7.8)
- [x] T705 [US-7] Rê / bấm tấm: tô sáng, dòng thông tin "tên: rộng × sâu × cao mm" — `sizeLabel(panel)` — `ui/src/three/scene.ts`, `ui/src/components/Preview3D.tsx`, test `ui/src/three/scene.test.ts` (FR-30, AS-7.4)
- [x] T706 [US-7] Không có WebGL: `fallback` của `<Canvas>` + `ErrorBoundary`, báo tiếng Việt; README mục "Xem trước 3D" — `ui/src/components/Preview3D.tsx`, `README.md` (FR-32, AS-7.10)

**Checkpoint:** Playwright mở tab 3D cho tủ áo, tủ bếp dưới, giường có ngăn kéo, bàn học — canvas có hình, số khối = số tấm.

## Phụ thuộc

- **US-7** không phụ thuộc story nào đang dở: chỉ cần `panels[]` của `/preview` (có từ base code) và khung Xem trước có tab (US-1, đã merge).
- Không story nào phụ thuộc US-7.
- Thứ tự trong story: T701 → T702 (lát cắt dọc, rủi ro tương thích R1) → T703 → T704 → T705 → T706.

---

## US-8 (P2) – Xuất file
**Mục tiêu:** bấm "Xuất .skp" / "Xuất .dae" / "Xuất ảnh" trên web, nhận file của model đang mở trong SketchUp qua lệnh whitelist `export_model`.
**Kiểm độc lập:** `make bridge-fake` → dựng một món từ web → bấm ba nút → nhận ba file; tắt cầu nối → nút mờ có gợi ý. `make test` xanh.

- [x] T801 [US-8] Lệnh cầu nối `export_model` định dạng `.skp` + mọi kiểm tra an toàn (định dạng whitelist, regex gốc tên, thư mục cố định, đường dẫn nằm trong thư mục, không ghi đè, model rỗng, trần 20 MiB, base64); SketchUp giả `Model#save_copy`; giả lập ghi vào `tmp/bridge-exports/` — `extension/ai_cabinet/bridge/commands.rb`, `extension/test/support/fake_sketchup.rb`, `extension/test/bridge_export_test.rb`, `bin/fake_bridge.rb` (FR-34, FR-35, FR-36, FR-37, FR-38, AS-8.1, AS-8.5, AS-8.6)
- [x] T802 [US-8] Server: trần kích thước phản hồi của `SketchupClient`; route `POST /api/v1/sketchup/export` (kiểm format, sinh gốc tên từ `design_id` / `name`, giải mã base64, trả file); đổi mã lỗi `empty_model` / `too_large` — `server/lib/ai_furniture/services/sketchup_client.rb`, `server/lib/ai_furniture/routes/sketchup.rb`, `server/lib/ai_furniture/helpers.rb`, `server/test/routes/sketchup_export_routes_test.rb`, `server/test/sketchup_client_test.rb` (FR-37, FR-39, AS-8.1, AS-8.5, AS-8.6, AS-8.7)
- [x] T803 [US-8] UI: `api.exportModel`, `ExportButtons` trong khung Xem trước (mờ + gợi ý khi chưa kết nối, lỗi tiếng Việt) — `ui/src/api/client.ts`, `ui/src/components/ExportButtons.tsx`, `ui/src/components/PreviewPanel.tsx`, `ui/src/App.tsx`, `ui/src/styles.css` (FR-40, AS-8.1, AS-8.4, AS-8.7)
- [x] T804 [US-8] Định dạng `.dae` (`Model#export` + tuỳ chọn COLLADA) và ảnh PNG 1920 × 1080 (`View#write_image`); SketchUp giả `Model#export`, `Model#active_view`, `View#write_image` — `extension/ai_cabinet/bridge/commands.rb`, `extension/test/support/fake_sketchup.rb`, `extension/test/bridge_export_test.rb` (FR-36, AS-8.2, AS-8.3)
- [x] T805 [US-8] Tài liệu: README mục "Xuất file", bảng lệnh cầu nối trong `docs-AI/03-thiet-ke-docker-bridge.md`, `docs-AI/sketchup-ruby-api/04-huong-mo-rong.md`, checklist kiểm tay `docs-AI/kiem-tra-tay-sketchup-pro.md` (FR-34..FR-40)

**Checkpoint:** Playwright + cầu nối giả lập: ba file tải về đúng đuôi; cầu nối tắt → ba nút mờ.

### Phụ thuộc US-8

- Không phụ thuộc story đang dở: cần cầu nối (base code), `build_furniture` (base code), khung Xem trước (US-1/US-7, đã merge).
- Thứ tự: T801 (rủi ro bảo mật R5 trước) → T802 → T803 (lát cắt dọc `.skp` web → server → cầu nối giả lập) → T804 (mở rộng định dạng) → T805.

---

## US-9 (P2) – Chụp khung nhìn gửi AI
**Mục tiêu:** bấm "Chụp và hỏi AI": server chụp khung nhìn SketchUp qua lệnh whitelist `capture_view`, gửi ảnh + spec + ghi chú cho Claude, trả spec đề xuất đã kiểm; người dùng xem bảng thay đổi rồi "Áp dụng" / "Bỏ qua".
**Kiểm độc lập:** test extension + server với cầu nối và Claude giả; Playwright với `page.route` giả `/sketchup/review`. `make test` xanh.

- [x] T901 [US-9] Lệnh cầu nối `capture_view` kế thừa `ExportModel`: PNG 1280 × 720 vào `exports/captures/`, đọc base64 rồi xoá file, trần 5 MiB, model rỗng / tên sai bị từ chối — `extension/ai_cabinet/bridge/commands.rb`, `extension/test/bridge_capture_test.rb` (FR-41, FR-42, AS-9.6, AS-9.9)
- [x] T902 [US-9] `ViewReviewService`: tin nhắn có khối ảnh base64 PNG + spec + ghi chú, schema `{explanation, spec}`, `configured?`; `REVIEW_SYSTEM_PROMPT` — `server/lib/ai_furniture/services/view_review_service.rb`, `server/lib/ai_furniture/services/prompt.rb`, `server/test/view_review_service_test.rb` (FR-44, AS-9.1, AS-9.7)
- [x] T903 [US-9] Route `POST /api/v1/sketchup/review` + `RateLimiter` + `max_bytes` từng lời gọi của `SketchupClient`; kiểm spec, ghi chú, cấu hình, PNG, spec đề xuất — `server/lib/ai_furniture/routes/sketchup.rb`, `server/lib/ai_furniture/services/rate_limiter.rb`, `server/lib/ai_furniture/services/sketchup_client.rb`, `server/app.rb`, `server/test/routes/sketchup_review_routes_test.rb`, `server/test/test_helper.rb` (FR-43, FR-45, AS-9.1, AS-9.4, AS-9.6..AS-9.9)
- [x] T904 [P] [US-9] Hàm thuần `specDiff` + vitest — `ui/src/specDiff.ts`, `ui/src/specDiff.test.ts` (FR-47, AS-9.1)
- [x] T905 [US-9] UI: `api.reviewView`, `ViewReview` (ghi chú, nút, ảnh thu nhỏ, giải thích, bảng thay đổi, Áp dụng / Bỏ qua, lỗi tiếng Việt) trong `App` — `ui/src/api/client.ts`, `ui/src/types/index.ts`, `ui/src/components/ViewReview.tsx`, `ui/src/App.tsx`, `ui/src/styles.css` (FR-46, AS-9.1..AS-9.5, AS-9.7)
- [x] T906 [US-9] Tài liệu: README mục "Chụp và hỏi AI", bảng lệnh cầu nối `docs-AI/03-thiet-ke-docker-bridge.md`, `docs-AI/sketchup-ruby-api/04-huong-mo-rong.md`, checklist kiểm tay `docs-AI/kiem-tra-tay-sketchup-pro.md` (FR-41..FR-47)

**Checkpoint:** Playwright (mock `/sketchup/review`): ảnh + giải thích + bảng thay đổi; Áp dụng đổi form; lỗi 422 / 503 tiếng Việt.

### Phụ thuộc US-9

- Cần `export_model` (US-8, đã merge) để kế thừa; `DesignService` / `WorkshopProfile` (giai đoạn 2, đã merge).
- Thứ tự: T901 (cầu nối, chặn file) → T902 (rủi ro R7 định dạng ảnh) → T903 (lát cắt dọc server) → T904 → T905 (UI) → T906.

---

## US-10 (P2) – MCP server riêng
**Mục tiêu:** Claude Desktop / Claude Code gọi được 10 tool có kiểu (xem trước, thiết kế đã lưu, dựng / liệt kê / xoá / xuất / chụp trong SketchUp) qua MCP server stdio `mcp/`, mọi tool đi qua API `127.0.0.1:4567`.
**Kiểm độc lập:** `make test` chạy vitest của `mcp/` (unit + tích hợp stdio với API giả); chạy thật với `make up` + `bin/fake_bridge.rb`.

- [x] T1001 [US-10] Khung `mcp/`: `package.json` (ghim SDK + zod), lockfile, `tsconfig`, `vitest.config.ts`; `config.ts` (khoá URL loopback) + test; service `mcp` (profile `tools`) trong `docker-compose.yml`, `make test` chạy typecheck + vitest của `mcp/` — `mcp/*`, `mcp/src/config.ts`, `mcp/test/config.test.ts`, `docker-compose.yml`, `Makefile`, `.gitignore` (FR-48, FR-50, FR-55, AS-10.10)
- [x] T1002 [US-10] `ApiClient` bằng `node:http`: JSON / nhị phân, timeout, trần byte, lỗi kết nối → lỗi tiếng Việt — `mcp/src/http.ts`, `mcp/test/http.test.ts` (FR-50, FR-52, AS-10.9)
- [x] T1003 [US-10] Lát cắt dọc: `createServer` + `index.ts` stdio + tool `list_sketchup_furniture`, `build_in_sketchup`, `delete_sketchup_furniture` (destructive); test tích hợp stdio `initialize` → `tools/list` → `tools/call` với API giả — `mcp/src/tools.ts`, `mcp/src/server.ts`, `mcp/src/index.ts`, `mcp/test/tools.test.ts`, `mcp/test/stdio.test.ts` (FR-49, FR-51, FR-52, AS-10.1, AS-10.5, AS-10.6)
- [x] T1004 [US-10] Tool đọc: `list_furniture_types`, `preview_design` (bỏ `panels`), `list_designs`, `get_design`, `sketchup_status` — `mcp/src/tools.ts`, `mcp/test/tools.test.ts` (FR-49, FR-51, FR-52, AS-10.2..AS-10.4)
- [x] T1005 [US-10] Route `POST /api/v1/sketchup/capture` (lệnh `capture_view`, 8 MiB, chữ ký PNG) — `server/lib/ai_furniture/routes/sketchup.rb`, `server/test/routes/sketchup_capture_routes_test.rb` (FR-53, AS-10.8)
- [x] T1006 [US-10] Tool `export_model` (tên file từ `Content-Disposition`) và `capture_view` (nội dung `image`) — `mcp/src/tools.ts`, `mcp/test/tools.test.ts`, `mcp/test/stdio.test.ts` (FR-49, FR-54, AS-10.7, AS-10.8)
- [x] T1007 [US-10] Tài liệu: README mục "MCP server cho Claude Desktop" (cấu hình `claude_desktop_config.json`, `claude mcp add`), `make mcp-install` / `make mcp-config`, bảng an ninh trong `docs-AI/03-thiet-ke-docker-bridge.md`, checklist kiểm tay `docs-AI/kiem-tra-tay-sketchup-pro.md` — `README.md`, `Makefile`, `docs-AI/*` (FR-55, AS-10.1)

**Checkpoint:** `make up` + `ruby bin/fake_bridge.rb`: chạy `node mcp/src/index.ts` qua client MCP → `build_in_sketchup` → `list_sketchup_furniture` thấy món → `delete_sketchup_furniture` xoá được.

### Phụ thuộc US-10

- Cần API sẵn có (base code, US-4 thiết kế đã lưu, US-8 `/sketchup/export`, US-9 lệnh `capture_view`) — đều đã merge.
- Thứ tự: T1001 (R10 môi trường chạy) → T1002 (R11 header / Origin) → T1003 (lát cắt dọc stdio, rủi ro SDK) → T1004 → T1005 → T1006 → T1007.

---

## US-11 (P2) – Bản vẽ 2D PDF
**Mục tiêu:** bấm "Tải bản vẽ PDF" trên web (hoặc gọi API) → PDF A3/A4 có hình chiếu đứng / cạnh / bằng ghi kích thước, khung tên, bảng cắt + phụ kiện; dựng từ `panels` của lõi, không cần SketchUp.
**Kiểm độc lập:** `make test` (unit hình học + layout, pdf-reader đọc chữ, route); Playwright tải PDF từ dev stack vào `tmp/us11/`.

- [x] T1101 [US-11] Gem `prawn`, `prawn-table`, `pdf-reader` (test) ghim + `Gemfile.lock`; font DejaVu Sans Condensed + giấy phép; `PdfRenderer.font_setup` + test đọc lại chữ tiếng Việt có dấu từ PDF — `server/Gemfile*`, `server/assets/fonts/*`, `server/lib/ai_furniture/drawing/pdf_renderer.rb`, `server/test/drawing_pdf_test.rb` (FR-59, AS-11.3)
- [x] T1102 [US-11] `Drawing::Geometry`: 3 hình chiếu, mỗi tấm một hình, thứ tự xa → gần, bao — `server/lib/ai_furniture/drawing/geometry.rb`, `server/test/drawing_geometry_test.rb` (FR-56, AS-11.1)
- [x] T1103 [US-11] `Drawing::Dimensions`: bao, lòng khoang, lòng giữa đợt, mặt hộc, sâu thùng, chiều cao giường — `server/lib/ai_furniture/drawing/dimensions.rb`, `server/test/drawing_dimensions_test.rb` (FR-57, AS-11.2)
- [x] T1104 [US-11] `Drawing::Layout`: khổ A3/A4, dãy tỉ lệ, đặt 3 hình, vừa khung cho min/max mọi loại — `server/lib/ai_furniture/drawing/layout.rb`, `server/test/drawing_layout_test.rb` (FR-58, AS-11.5, AS-11.8)
- [ ] T1105 [US-11] `PdfRenderer`: trang 1 hình + kích thước + khung tên, trang 2+ bảng cắt / tổng hợp / mặt bàn / gỗ thanh / phụ kiện / ghi chú, chân trang — `server/lib/ai_furniture/drawing/pdf_renderer.rb`, `server/test/drawing_pdf_test.rb` (FR-59, FR-60, AS-11.1..AS-11.4)
- [ ] T1106 [US-11] Route `POST /api/v1/drawing.pdf`, `GET /api/v1/designs/:id/drawing.pdf` (`paper`, xưởng, 404 / 422, `Content-Disposition`) — `server/lib/ai_furniture/routes/drawing.rb`, `server/lib/ai_furniture/helpers.rb`, `server/app.rb`, `server/test/routes/drawing_routes_test.rb` (FR-61, AS-11.6, AS-11.7, AS-11.8)
- [ ] T1107 [US-11] UI nút "Tải bản vẽ PDF" + chọn A3/A4 (`api.exportDrawing`); README mục "Bản vẽ 2D PDF" — `ui/src/api/client.ts`, `ui/src/components/CutListPanel.tsx`, `README.md` (FR-62, AS-11.1, AS-11.8)

**Checkpoint:** Playwright tải PDF tủ áo, tủ bếp dưới, giường có ngăn kéo (A3) và tủ áo A4 vào `tmp/us11/`.

### Phụ thuộc US-11

- Cần lõi (`FurnitureFactory`, `CutList`, `Hardware`, `Catalog`), áp xưởng / thiết kế đã lưu (giai đoạn 2), route bảng cắt (US-1) — đều đã merge.
- Thứ tự: T1101 (R13 font / gem trước) → T1102 → T1103 → T1104 (R14) → T1105 → T1106 (lát cắt dọc API) → T1107.
