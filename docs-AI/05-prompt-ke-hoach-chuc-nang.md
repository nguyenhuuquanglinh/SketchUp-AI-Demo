# 05 – Prompt lập kế hoạch chức năng và coding

- Ngày: 2026-12-08
- Trạng thái: **Nháp chờ duyệt.** Chưa chạy skill nào. Sửa trực tiếp file này, xong báo "chạy theo 05".
- Mục đích: từ base code đã dựng, liệt kê chức năng cần làm, chia thành việc có thứ tự, rồi code theo kế hoạch.

---

## 1. Skill và plugin có sẵn (đã kiểm tra)

| Plugin | Skill / agent dùng được | Dùng ở bước |
|---|---|---|
| **tdx-ba** | `ba-specify` (ý tưởng → spec có user story + Given/When/Then), `ba-spec-review` (cổng chất lượng spec) | A1, A2 |
| **tdx-dev** | `dev-plan` (spec → kế hoạch kỹ thuật: kiến trúc, dữ liệu, API), `dev-review-code` (review branch) | A3, B5 |
| **tdx-pm** | `pm-tasks` (spec → danh sách việc có thứ tự, gắn file), `pm-analyze` (đối chiếu spec ↔ việc, chỉ đọc) | A4, A5 |
| **tdx-techlead** | `techlead-deep-code-review` (PR nhạy cảm: cầu nối TCP, token) | B5 |
| **superpowers** | `writing-plans`, `using-git-worktrees`, `subagent-driven-development` / `executing-plans`, `test-driven-development`, `requesting-code-review`, `verification-before-completion`, `finishing-a-development-branch` | B1–B6 |
| **feature-dev** | agent `code-explorer`, `code-architect` (khi một chức năng chạm nhiều tầng) | B3 khi cần |
| **context7** | tra tài liệu thư viện mới nhất (Sinatra, Sequel, React, three.js) | B3 |
| **playwright** | kiểm tra UI web chạy thật | B4 |
| **code-review**, **code-simplifier** | review / dọn code trước PR | B5 |
| MCP **tdx-plane** | (tuỳ chọn) đẩy `tasks.md` thành issue trên Plane | A6 |

**Không dùng:** `pm-create-wbs` (Gantt/man-day, thừa cho dự án 1 người), `pm-init-project` / SPMP, `ba-basic-design` (cho khách Nhật), `tdx-reverse-spec:*` (sinh ngược từ code cũ), `pm-constitution` (CLAUDE.md + README đã đủ quy ước). `tdx-brse`, `tdx-tester` có trong danh sách cài nhưng không có skill nạp được.

---

## 2. Quy trình

```
Phần A – Định nghĩa (tdx)                         Phần B – Coding từng user story (superpowers)
A1 ba-specify ──► A2 ba-spec-review ──► (bạn duyệt)     B1 writing-plans (1 story)
A3 dev-plan ──► A4 pm-tasks ──► A5 pm-analyze ──► (bạn duyệt) ──► B2 nhánh riêng
                                     │                            B3 TDD + subagent
                                     └─ A6 Plane (tuỳ chọn)       B4 chạy thật
                                                                  B5 review ──► B6 PR
```

Hai điểm dừng cho bạn duyệt: sau A2 (spec) và sau A5 (kế hoạch + danh sách việc). Phần B lặp lại cho từng user story theo thứ tự MVP.

### Nơi lưu

```
docs-AI/specs/giai-doan-2/
├── spec.md       ← A1, sửa sau A2
├── plan.md       ← A3
└── tasks.md      ← A4
docs/superpowers/plans/YYYY-MM-DD-<story>.md   ← B1, mỗi story một file
```

---

## 3. Đầu vào cho A1 (`ba-specify`, track sản phẩm/PRD, tiếng Việt)

### Bối cảnh

- Sản phẩm: mô tả nội thất bằng lời → Claude điền `FurnitureSpec` → generator Ruby sinh tấm ván → dựng trong SketchUp qua cầu nối TCP. Chi tiết: `README.md`, `docs-AI/03`, `docs-AI/sketchup-ruby-api/`.
- Điểm khác biệt so với Trimble Connector / AI sinh khối: **tủ có tham số, đúng cấu tạo tấm ván, ra bảng cắt ván và vật tư, theo thông lệ xưởng Việt Nam.**
- Người dùng chính: _[bạn chọn: chính bạn / thợ-chủ xưởng / nhà thiết kế nội thất]_
- Ràng buộc: chạy local (Docker + SketchUp Pro 2024+ trên máy thật), một người phát triển, không eval, mọi cổng chỉ 127.0.0.1.

### Danh sách chức năng ứng viên

Đánh dấu ưu tiên: **P0** = MVP, **P1** = sau MVP, **P2** = để sau, **✗** = bỏ. Cột "Đề xuất" là ý của tôi, bạn sửa.

| # | Chức năng | Phạm vi chính | Đề xuất |
|---|---|---|---|
| F0 | **Chạy thử trên SketchUp thật** | Cài `.rbz`, dựng đủ 5 loại, sửa lỗi phát sinh. Base code mới chạy giả lập | P0 (tiên quyết) |
| F1 | **Bảng cắt ván + bảng kê vật tư** | Tính từ spec trong `core/` (Ruby thuần): tên tấm, dài × rộng × dày, số lượng, vật liệu, cạnh dán chỉ, m² ván, mét chỉ. Xem trên web, xuất CSV/Excel | P0 |
| F2 | **Thông số xưởng** | Độ dày ván (17/18/25), loại ván (MFC, MDF, plywood), độ dày hậu, khe hở cánh, quy ước chỉ dán cạnh. Lưu Postgres, AI và generator dùng | P0 |
| F3 | **Cấu tạo chi tiết hơn** | Hộp ngăn kéo đầy đủ (thành, đáy, hậu), tay nắm, bản lề, ray dạng phụ kiện trong bảng vật tư | P1 |
| F4 | **Thư viện mẫu của xưởng** | Lưu spec thành mẫu, tìm, áp lại với kích thước mới. Có bảng `designs`, cần thêm khái niệm "mẫu" | P1 |
| F5 | **Thêm loại nội thất** | Tủ giày, bàn học, tủ đầu giường, giường có ngăn kéo | P1 |
| F6 | **Chụp viewport gửi lại AI** | Lệnh cầu nối `capture_view` (`view.write_image`), AI xem ảnh và đề xuất sửa spec | P2 |
| F7 | **Xem trước 3D trên web** | react-three-fiber từ danh sách tấm ván, không cần SketchUp | P2 |
| F8 | **Xuất file** | `.skp` / `.dae` / ảnh từ web qua cầu nối | P2 |
| F9 | **Bản vẽ 2D (LayOut)** | Hình chiếu có kích thước + bảng vật tư | P2 |
| F10 | **MCP server riêng** | Bọc lệnh cầu nối cho Claude Desktop, không eval | P2 |

### Không làm

Triển khai lên server, đăng nhập, nhiều người dùng, thanh toán, Redis (theo `docs-AI/03`).

### Câu hỏi để `ba-specify` hỏi lại nếu bạn chưa điền

1. Người dùng chính là ai, và họ dùng kết quả để làm gì (báo giá, cắt ván, trình khách)?
2. Bảng cắt ván cần khớp với phần mềm / máy cắt nào không (định dạng file)?
3. Phiên bản SketchUp tối thiểu: 2024 hay 2026 (F6 cần 2026 nếu muốn ảnh đẹp)?
4. Quy ước chỉ dán cạnh và đơn vị tính giá của xưởng bạn?

---

## 4. Prompt chạy (sau khi bạn duyệt)

```text
Phần A
1. /ba-specify  track=product, lang=vi
   Đầu vào: docs-AI/05-prompt-ke-hoach-chuc-nang.md mục 3 (chỉ các chức năng P0 + P1).
   Lưu: docs-AI/specs/giai-doan-2/spec.md. Mỗi chức năng = 1 user story có ưu tiên, tiêu chí Given/When/Then.
2. /ba-spec-review  docs-AI/specs/giai-doan-2/spec.md  → sửa spec theo các điểm được bạn chấp nhận.
   ── DỪNG: bạn duyệt spec ──
3. /dev-plan  --spec docs-AI/specs/giai-doan-2/spec.md
   Bám kiến trúc hiện có: core/ Ruby thuần, lệnh cầu nối trong Commands::ALL, route /api/v1, Sequel migration,
   schema chung shared/schema. Lưu plan.md cạnh spec.
4. /pm-tasks  --spec docs-AI/specs/giai-doan-2/spec.md  (dùng cả plan.md)
   Thứ tự: F0 → P0 → P1. Mỗi việc ghi file cụ thể và test đi kèm.
5. /pm-analyze  spec.md + tasks.md  → sửa đến khi không còn lỗi chặn.
   ── DỪNG: bạn duyệt plan.md + tasks.md ──
6. (tuỳ chọn) đẩy tasks.md lên Plane.

Phần B – mỗi user story, theo thứ tự trong tasks.md
1. superpowers:writing-plans cho story đó → docs/superpowers/plans/
2. Nhánh riêng feature/<story> từ main
3. superpowers:subagent-driven-development + test-driven-development; `make test` xanh sau mỗi việc
4. Chạy thật: make up + SketchUp (hoặc make bridge-fake), kiểm UI bằng playwright
5. dev-review-code; story chạm bridge/ hoặc token → thêm techlead-deep-code-review
6. verification-before-completion → commit (tác giả nguyenhuuquanglinh, không co-author)
   → PR theo .github/pull_request_template.md
```

---

## 5. Cần bạn quyết trước khi chạy

- [ ] Sửa cột "Đề xuất" ưu tiên ở mục 3
- [ ] Điền "Người dùng chính"
- [ ] Nơi lưu `docs-AI/specs/giai-doan-2/` có ổn không
- [ ] Có đẩy việc lên Plane không (A6)
- [ ] Phần B: tôi tự chạy liên tục từng story, hay dừng hỏi sau mỗi story
