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
- [ ] T704 [US-7] Góc nhìn mặc định + "Đặt lại góc nhìn": `fitCamera(bounds, fov, aspect)`; tự vừa lại khi `panels` đổi — `ui/src/three/scene.ts`, `ui/src/components/Preview3D.tsx`, test `ui/src/three/scene.test.ts` (FR-29, AS-7.3, AS-7.8)
- [ ] T705 [US-7] Rê / bấm tấm: tô sáng, dòng thông tin "tên: rộng × sâu × cao mm" — `sizeLabel(panel)` — `ui/src/three/scene.ts`, `ui/src/components/Preview3D.tsx`, test `ui/src/three/scene.test.ts` (FR-30, AS-7.4)
- [ ] T706 [US-7] Không có WebGL: `fallback` của `<Canvas>` + `ErrorBoundary`, báo tiếng Việt; README mục "Xem trước 3D" — `ui/src/components/Preview3D.tsx`, `README.md` (FR-32, AS-7.10)

**Checkpoint:** Playwright mở tab 3D cho tủ áo, tủ bếp dưới, giường có ngăn kéo, bàn học — canvas có hình, số khối = số tấm.

## Phụ thuộc

- **US-7** không phụ thuộc story nào đang dở: chỉ cần `panels[]` của `/preview` (có từ base code) và khung Xem trước có tab (US-1, đã merge).
- Không story nào phụ thuộc US-7.
- Thứ tự trong story: T701 → T702 (lát cắt dọc, rủi ro tương thích R1) → T703 → T704 → T705 → T706.
