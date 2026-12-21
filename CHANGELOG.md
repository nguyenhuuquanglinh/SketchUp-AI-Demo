# Changelog

Ghi theo [Keep a Changelog](https://keepachangelog.com/vi/1.1.0/), đánh số theo [SemVer](https://semver.org/lang/vi/). Version của extension chỉ khai báo ở `extension/ai_cabinet/version.rb`.

## 1.0.0 – 2026-12-21

Bản phát hành đầu tiên dành cho xưởng: mô tả bằng lời → thông số → xem trước 2D/3D → bảng cắt, bản vẽ PDF → dựng trong SketchUp. Hướng dẫn cho người dùng: [docs/huong-dan-su-dung.md](docs/huong-dan-su-dung.md).

### Nền tảng (PR #1–#2)

- Docker Compose gồm Postgres 16, API Sinatra `/api/v1` (cổng 4567) và web React + Vite (cổng 5173). Mọi cổng chỉ mở trên `127.0.0.1`.
- Extension SketchUp `ai_cabinet` có cầu nối TCP trên `127.0.0.1:9876`: bắt buộc token, chỉ nhận lệnh trong danh sách cho phép, không có `eval`. Menu **Extensions → AI Furniture** với Cài đặt kết nối, Bật / tắt cầu nối, Trạng thái cầu nối.
- Lưu thiết kế cùng lịch sử phiên bản (revision) trong Postgres. Claude điền `FurnitureSpec` từ mô tả bằng lời.
- Công cụ dev `sketchup-mcp2` (chỉ dùng khi phát triển, không nằm trong sản phẩm).

### Giai đoạn 2 (US-0 – US-6)

- **US-0 – Kiểm chứng lệnh dựng khi chưa có SketchUp Pro** (#7): `make bridge-fake` chạy cầu nối giả lập, ghi nhật ký vào `tmp/bridge-logs/`; `make verify-log` đối chiếu kích thước với kỳ vọng (sai lệch ≤ 0,5 mm), kiểm một bước Undo và `abort_operation` khi lỗi.
- **US-1 – Bảng cắt ván và bảng kê vật tư** (#8): gộp tấm giống nhau, quy ước dài / rộng theo khổ ván, dán cạnh lộ, tổng m² và mét chỉ dán; xuất CSV / Excel; tô đỏ tấm vượt khổ ván.
- **US-2 – Thông số riêng của từng xưởng** (#9, #10): quản lý nhiều xưởng (vật liệu, dày, khổ ván, hậu, khe cánh, khe ray, ray); thiết kế đã lưu giữ thông số lúc tạo; AI chỉ chọn vật liệu có trong xưởng và ưu tiên vật liệu chống ẩm cho đồ đặt nơi ẩm.
- **US-3 – Cấu tạo chi tiết hơn** (#12): hộp hộc kéo (2 thành, hậu, đáy) dựng sau mặt hộc; ray tự rút ngắn khi lòng tủ nông; bảng phụ kiện (bản lề theo chiều cao cánh, ray, tay nắm).
- **US-4 – Thư viện mẫu** (#13): lưu thành mẫu chỉ đọc, lọc theo xưởng / loại / tên, "Dùng mẫu này" tạo thiết kế mới; đổi tên và xoá mẫu.
- **US-5 – Thêm loại nội thất** (#14, #15): tủ giày, bàn học, tủ đầu giường, giường có ngăn kéo (có vách ray để bắt ray), nâng tổng số loại lên 9.
- **US-6 – Gợi ý phương án theo kích thước phòng** (#11): AI đưa tối đa 3 phương án vừa tường / trần / chiều sâu, theo xưởng đang dùng; chọn một phương án thì thành bản nháp chưa lưu.
- **Dọn dẹp giai đoạn 2** (#16): chặn hộc kéo khi ray ngắn hơn 250 mm (báo độ sâu tối thiểu); chỉ tính độ vừa của ray một lần mỗi lần dựng; sửa lỗi hiển thị ghi chú ray, chú thích phụ kiện, bộ lọc mẫu, số thực; bổ sung test bảng cắt hộc kéo của tủ đầu giường / giường.

### Giai đoạn 3 (US-7 – US-11)

- **US-7 – Xem trước 3D trên web** (#17): three.js chỉ tải khi mở tab 3D lần đầu; xoay, phóng to, dời; rê chuột vào tấm để xem tên và kích thước; báo lỗi tiếng Việt khi trình duyệt không có WebGL.
- **US-8 – Xuất file từ web qua cầu nối** (#18): `.skp` (bản sao, không đổi file đang mở), `.dae`, PNG 1920 × 1080; tên file do server sinh; bản sao giữ trong `~/Documents/AI-Furniture/exports/`; giới hạn 20 MiB.
- **US-9 – Chụp khung nhìn gửi AI** (#19): chụp PNG 1280 × 720, gửi Claude cùng spec và ghi chú; đề xuất đi qua cùng bước kiểm như `/design`; "Áp dụng" chỉ nạp vào form; tối đa 1 lần mỗi 10 giây; ảnh tạm bị xoá ngay sau khi đọc.
- **US-10 – MCP server cho Claude Desktop / Claude Code** (#20): 10 tool chỉ gọi API trên `127.0.0.1`; `make mcp-install` / `make mcp-config`; `delete_sketchup_furniture` có cờ `destructiveHint`.
- **US-11 – Bản vẽ 2D PDF** (#21): khổ A3 / A4 ngang; hình chiếu đứng, cạnh, bằng (góc chiếu thứ ba) có kích thước và khung tên; trang sau là bảng cắt và phụ kiện; font DejaVu nhúng sẵn.
- **Dọn dẹp giai đoạn 3** (#22):
  - nút xuất / chụp không còn báo nhầm "model trống" khi đang sửa bên trong một group;
  - `.dae` xuất không kèm texture nên file tải về tự đủ;
  - chữ trên PDF không còn đè nhau ở khoang hẹp hay tủ cao hẹp in A4;
  - chụp lỗi trước khi gọi AI thì trả lại lượt, thử lại không bị 429 "Vừa hỏi AI xong";
  - thêm tool MCP `get_drawing_pdf`, nâng tổng số tool lên 11.

### Phát hành 1.0.0

- Extension lên `1.0.0`. Loader `ai_cabinet.rb` đọc `AICabinet::VERSION` từ `ai_cabinet/version.rb`, nên version chỉ khai báo một chỗ.
- `make package` lấy danh sách file từ `bin/package_files.rb`. `PackageTest` (trong `make test`) dựng `.rbz` vào thư mục tạm rồi kiểm:
  - đủ file cần lúc nạp, đúng version;
  - mọi `require_relative` trỏ vào file có trong gói;
  - không lọt test, file ẩn, `tmp`, log hay tên file giống bí mật.
- `make check-core-syntax` kiểm toàn bộ file trong gói trên Ruby 2.6.
- Hướng dẫn sử dụng tiếng Việt kèm ảnh giao diện: `docs/huong-dan-su-dung.md`.

### Chưa kiểm trên SketchUp / Claude thật

Máy phát triển không có SketchUp Pro và không có `ANTHROPIC_API_KEY`. Mọi phần chạm SketchUp mới được kiểm bằng cầu nối giả lập và SketchUp giả trong test. Mọi lời gọi Claude mới được kiểm bằng Claude giả. Cụ thể chưa kiểm:

- cài `.rbz` qua Extension Manager;
- dựng thật: kích thước, hướng mặt ván, Undo, hiệu năng;
- `save_copy` / `export` / `write_image` ghi ra file thật;
- ảnh chụp thật gửi Claude thật;
- chạy trên Windows.

Danh sách kiểm tay: [docs-AI/kiem-tra-tay-sketchup-pro.md](docs-AI/kiem-tra-tay-sketchup-pro.md).

