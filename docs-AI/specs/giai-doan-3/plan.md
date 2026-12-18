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
