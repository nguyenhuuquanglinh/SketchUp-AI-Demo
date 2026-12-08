# Phân tích khả thi: Dùng AI tạo bản vẽ / mô hình SketchUp

- Ngày: 2026-12-08
- Nguồn tham khảo: [SketchUp Ruby API](https://ruby.sketchup.com/top-level-namespace.html). Các trang đã đọc: top-level namespace, trang chủ, `Sketchup::Entities`, `Sketchup::Model`, `Sketchup::Face`, `Geom::Transformation`.
- Những trang chưa đọc trực tiếp (`UI::HtmlDialog`, `SketchupExtension`, `Sketchup::View`…) được ghi chú rõ ở chỗ liên quan.

## Kết luận: ý tưởng làm được, nhưng nên giới hạn phạm vi

Dùng AI để dựng mô hình SketchUp từ mô tả bằng lời là **làm được về mặt kỹ thuật**. Ruby API của SketchUp có đủ lệnh để dựng hình bằng code: vẽ cạnh và mặt, kéo khối, gom nhóm, tạo component, gán vật liệu, dịch/xoay/co giãn, và gộp cả lần dựng thành một bước Undo.

Phần khó không nằm ở API. Cái khó là AI hay sai về hình học và vị trí trong không gian, và API có một số ràng buộc phải thiết kế để tránh. Hợp lý nhất là bắt đầu với mức "khối thô / mặt bằng đơn giản" (tường, phòng, cửa, bàn ghế dạng hộp). Mức "bản vẽ kiến trúc chi tiết, đúng kích thước" khó hơn nhiều, chưa nên nhắm tới ngay.

---

## 1. Những gì đọc được từ tài liệu

### 1.1. Các lệnh chính

| Nhu cầu | Lệnh trong API |
|---|---|
| Điểm vào | `Sketchup.active_model`, rồi `model.entities` / `active_entities` |
| Vẽ hình | `add_line`, `add_edges`, `add_face`, `add_circle`, `add_arc`, `add_ngon`, `add_curve` |
| Tạo khối 3D | `Face#pushpull(distance)`, `Face#followme(edges)` |
| Gom nhóm, tái sử dụng | `add_group`, `add_instance(definition, transform)`, `model.definitions` |
| Dịch, xoay, co giãn | `Geom::Transformation.translation / rotation / scaling`, `transform_entities` |
| Vật liệu, tag | `Face#material=`, `model.materials`, `model.layers` / `tags` |
| Undo, xử lý lỗi | `start_operation` → `commit_operation`, gặp lỗi thì `abort_operation` |
| Lưu, xuất file | `model.save`, `export`, `import` |
| Hằng số trục | `ORIGIN`, `X_AXIS`, `Y_AXIS`, `Z_AXIS`, `IDENTITY` (ở top-level namespace) |

### 1.2. Top-level namespace

- Module: `Geom`, `Layout`, `Sketchup`, `UI`
- Class: `Array`, `LanguageHandler`, `Length`, `Numeric`, `SketchupExtension`, `String`
- Hằng số hình học: `ORIGIN`, `X_AXIS`, `Y_AXIS`, `Z_AXIS`, `IDENTITY` (và các bản 2D)
- Hàm top-level: `file_loaded(filename)`, `file_loaded?(filename)`, `inputbox(*args)`

### 1.3. Các ràng buộc ảnh hưởng trực tiếp đến thiết kế

1. **API chỉ chạy bên trong SketchUp, và chỉ trên luồng chính.** Tài liệu ghi: *"All interactions with the SketchUp Ruby API must be performed from the main thread."* Vì vậy AI không thể tự gọi API từ bên ngoài. Bắt buộc phải có một extension Ruby chạy trong SketchUp làm cầu nối.
2. **`add_face` trả về `nil` và hủy cả operation đang mở** nếu các điểm không cùng mặt phẳng hoặc không khép kín. AI rất hay mắc lỗi này.
3. **Mặt nằm trên mặt đất luôn quay pháp tuyến xuống dưới**, nên `pushpull` với số dương sẽ đùn khối xuống dưới mặt đất. Phải chuẩn hóa hướng mặt trước khi kéo khối.
4. **Đơn vị bên trong SketchUp là inch** (ví dụ `area` trả về inch vuông). AI làm việc với mét hay mm thì phải quy đổi.
5. **Tính năng thay đổi theo phiên bản.** Ví dụ `add_copy` cần bản 2027, còn `inverse` báo lỗi với phép biến đổi không đảo được kể từ bản 2026. Cần chốt phiên bản SketchUp tối thiểu.

---

## 2. Kiến trúc đề xuất

```
┌──────────────┐   prompt    ┌─────────────────┐  tool call (JSON)  ┌──────────────────┐
│ Người dùng    │ ──────────▶ │  LLM (Claude)    │ ─────────────────▶ │  Cầu nối          │
│ (HtmlDialog  │ ◀────────── │  + system prompt │ ◀───────────────── │  (MCP server /    │
│  hoặc Claude │   kết quả   │  + JSON schema   │  kết quả + ảnh     │   backend proxy)  │
│  Desktop)    │             └─────────────────┘                    └────────┬─────────┘
└──────────────┘                                                    TCP/HTTP │ localhost
                                                                    ┌────────▼─────────┐
                                                                    │ Extension Ruby    │
                                                                    │ trong SketchUp    │
                                                                    │ • hàng đợi lệnh    │
                                                                    │   (chạy trên luồng │
                                                                    │   chính bằng timer)│
                                                                    │ • kiểm tra JSON    │
                                                                    │ • builder → API    │
                                                                    │ • start/commit_op │
                                                                    │ • chụp ảnh → AI    │
                                                                    └──────────────────┘
```

### 2.1. Quyết định quan trọng nhất: AI sinh ra cái gì?

| Cách | Ưu | Nhược | Đề xuất |
|---|---|---|---|
| **A. AI viết thẳng code Ruby, extension chạy bằng `eval`** | Linh hoạt tối đa | Không an toàn vì code tùy ý chạy trong SketchUp, hay lỗi hình học, khó kiểm soát | Chỉ dùng như chế độ "nâng cao" cho nhà phát triển |
| **B. AI xuất JSON theo một bộ lệnh định sẵn** (`wall`, `room`, `box`, `opening`, `component`…) qua tool use; Ruby đọc JSON rồi gọi API | An toàn, kiểm tra trước được, tự xử lý đơn vị/hướng mặt/mặt phẳng, dễ test | Phải tự thiết kế và mở rộng bộ lệnh | ✅ **Làm lõi theo cách này** |
| **C. Kết hợp:** cách B là chính, thêm một công cụ `run_ruby` có giới hạn cho trường hợp lạ | Cân bằng | Phức tạp hơn | Giai đoạn 2 |

### 2.2. Vòng tự sửa

Sau mỗi lần dựng, extension gửi lại cho AI kích thước bao (`bounds`), danh sách lỗi, và một ảnh chụp màn hình của view. AI nhìn ảnh, so với yêu cầu rồi sửa tiếp. Đây là cách bù cho điểm yếu không gian của AI. (Phần chụp ảnh view dựa vào kiến thức chung về API, không nằm trong các trang đã đọc.)

---

## 3. Công nghệ đề xuất

| Lớp | Công nghệ |
|---|---|
| Extension | **Ruby** (dùng bản Ruby nhúng sẵn trong SketchUp), đóng gói **`.rbz`**, đăng ký qua `SketchupExtension` |
| Giao diện trong SketchUp | **`UI::HtmlDialog`** + HTML/JS (React hoặc Vue nếu cần). Trang này chưa đọc trực tiếp. |
| Kết nối bên ngoài | Socket TCP trên localhost trong Ruby, lệnh đưa vào hàng đợi và chạy bằng `UI.start_timer` để đúng luồng chính |
| AI | **Claude API** với tool use và JSON schema. Dùng `claude-sonnet-5-5` cho tốc độ và chi phí, `claude-opus-5-5` cho yêu cầu khó. Model đọc được ảnh, nên dùng được cho vòng tự sửa. |
| Cầu nối (hai hướng) | **(1) MCP server** (Python hoặc TypeScript MCP SDK) để dùng ngay từ Claude Desktop hoặc Claude Code. Đây là cách nhanh nhất để thử (PoC). **(2) Backend proxy** (FastAPI hoặc Node) để giữ API key khi phát hành cho người dùng cuối. |
| Kiểm thử | **TestUp** (bộ test chính thức cho Ruby API), cộng unit test cho bộ kiểm tra JSON |
| Dữ liệu tham chiếu | Thư viện component dựng sẵn (`.skp`) để AI gọi theo tên, thay vì tự dựng từng mặt |

---

## 4. Rủi ro và cách giảm

| Rủi ro | Cách giảm |
|---|---|
| AI sai kích thước hoặc vị trí | Bộ lệnh mức cao (tường, phòng) thay vì từng điểm, chặn giá trị vượt giới hạn, vòng tự sửa bằng ảnh |
| Mặt không phẳng làm `add_face` thất bại | Builder tự chiếu điểm lên mặt phẳng, AI không đưa thẳng tọa độ thô |
| Chạy code tùy ý | Mặc định dùng cách B, không dùng `eval` |
| Chi phí và độ trễ API | Mỗi yêu cầu một lần gọi, cache prompt hệ thống, chỉ gửi ảnh khi cần |
| Khác biệt giữa các phiên bản SketchUp | Chốt phiên bản tối thiểu, kiểm tra `Sketchup.version` khi khởi động |
| "Bản vẽ" theo nghĩa 2D kỹ thuật (mặt bằng có kích thước) | Cần LayOut API (có từ bản 2018). Phạm vi này lớn, nên để giai đoạn sau. |

---

## 5. Lộ trình gợi ý

1. **Thử nghiệm (khoảng 1 tuần):** extension Ruby có socket và 5–6 lệnh (`box`, `wall`, `room`, `opening`, `move`, `material`), cộng một MCP server, điều khiển từ Claude Desktop.
2. **MVP:** chat trong HtmlDialog qua backend proxy, vòng tự sửa bằng ảnh, thư viện component.
3. **Mở rộng:** công cụ `run_ruby` có giới hạn, xuất bản vẽ 2D bằng LayOut, mẫu riêng theo loại công trình.

**Nên xem lại khi hệ thống lớn lên:** bộ lệnh JSON (sẽ phình ra), việc có cho phép `eval` hay không, và việc chuyển từ localhost sang triển khai nhiều người dùng.

---

## 6. Câu hỏi còn mở

- "Bản vẽ" là **mô hình 3D** hay **bản vẽ kỹ thuật 2D**?
- Người dùng chính là **bạn hoặc đội dev** (đi theo hướng MCP) hay **người dùng cuối** (đi theo hướng extension có giao diện chat)?
- Phiên bản SketchUp tối thiểu cần hỗ trợ là bản nào?
