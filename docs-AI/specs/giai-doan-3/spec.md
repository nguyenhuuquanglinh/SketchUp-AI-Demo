> AI生成要確認 — bản nháp, chủ dự án duyệt. Nguồn: docs-AI/05-prompt-ke-hoach-chuc-nang.md dòng F7 ("react-three-fiber từ danh sách tấm ván, không cần SketchUp"). Chủ dự án giao làm liền mạch, không dừng hỏi: các điểm cần quyết đã chốt theo phương án an toàn, ghi ở mục 6.

| Module | AI Furniture – giai đoạn 3: xem trước 3D trên web |
|---|---|
| Trạng thái | Draft · v0.1 · 2026-12-18 |

## 1. Vấn đề & mục tiêu

Sau giai đoạn 2, người thiết kế xem trước món đồ bằng **một hình chiếu 2D** (tủ nhìn từ trước, giường nhìn từ hông) và danh sách tấm. Hình chiếu không cho thấy chiều sâu: đợt, vách, hậu, hộp hộc kéo, thanh đỡ giường bị che hoặc chồng lên nhau. Muốn xem khối 3D phải dựng sang SketchUp — mà hiện **chưa có SketchUp Pro**, và khách ngồi cạnh thường chỉ có trình duyệt.

**Mục tiêu:** xem được món đồ dạng **khối 3D xoay được ngay trên web**, dựng từ đúng danh sách tấm mà `/preview` đã trả về (cùng nguồn với bảng cắt và lệnh dựng), không cần SketchUp, không cần API mới.

## 2. User story & kịch bản nghiệm thu

Vai trò: **Người thiết kế** = chủ xưởng / thợ (như giai đoạn 2).

### US-7 (P2) – Xem trước 3D trên web
**Là** người thiết kế, **tôi muốn** xoay, phóng to và soi từng tấm của món đồ dưới dạng 3D ngay trên web **để** kiểm tra cấu tạo và cho khách xem mà không cần mở SketchUp.

| # | Given | When | Then |
|---|---|---|---|
| AS-7.1 | Xem trước hợp lệ của một tủ áo | Bấm tab "3D" trong khung Xem trước | Hiện khung 3D; **mỗi tấm** trong danh sách chi tiết là **một khối hộp**, đúng vị trí và kích thước (mm), mặt trước tủ quay về phía người xem |
| AS-7.2 | Đang xem 3D | Kéo chuột / lăn chuột / kéo chuột phải (hoặc Shift + kéo) | Xoay quanh món đồ / phóng to – thu nhỏ / dời khung nhìn |
| AS-7.3 | Đã xoay, phóng to | Bấm "Đặt lại góc nhìn" | Về góc nhìn mặc định: nhìn chéo từ trước – phải – trên, thấy trọn món đồ |
| AS-7.4 | Đang xem 3D | Rê chuột lên một tấm (hoặc bấm vào tấm) | Tấm được tô sáng; dòng thông tin dưới khung hiện **tên tấm** và **kích thước** "rộng × sâu × cao mm" |
| AS-7.5 | Món có cánh / hộc kéo | Xem 3D | Cánh và mặt hộc kéo ở **trạng thái đóng**, tô màu xanh nhạt hơi trong như hình chiếu 2D (thấy lờ mờ đợt, hộp hộc bên trong); hậu, mặt đá, nệm tô màu giống hình chiếu 2D |
| AS-7.6 | Mỗi loại đã đăng ký (tủ áo, tủ bếp, kệ sách, tủ giày, tủ đầu giường, bàn học, giường, giường có ngăn kéo…) | Xem 3D với thông số mặc định | Hiện đủ khối, không lỗi; giường đặt nằm đúng trên sàn |
| AS-7.7 | Thiết kế đã lưu, hoặc phương án vừa "Chọn" ở Gợi ý phương án | Mở / chọn rồi bấm tab "3D" | Hiện 3D của đúng thiết kế / phương án đó |
| AS-7.8 | Đổi thông số (vd rộng 1200 → 1500) rồi xem trước lại | Đang ở tab 3D | Khối 3D cập nhật theo thông số mới, khung nhìn tự vừa món đồ mới |
| AS-7.9 | Mở trang, chưa bấm tab "3D" | Tải trang | Thư viện 3D **chưa tải** (tải riêng khi mở tab lần đầu); trang 2D không chậm thêm |
| AS-7.10 | Trình duyệt không bật được WebGL | Bấm tab "3D" | Báo bằng tiếng Việt "Trình duyệt không hiển thị được 3D (WebGL)…", các tab khác vẫn dùng được |

## 3. Yêu cầu chức năng

* **FR-25** Khung Xem trước có thêm tab **"3D"** cạnh "Hình chiếu & chi tiết" và "Bảng cắt".
* **FR-26** Khung 3D dựng **mỗi tấm thành một khối hộp** từ `panels[]` của `/preview` (góc nhỏ nhất `x, y, z` + `size_x, size_y, size_z`, mm). Không thêm endpoint, không đổi response của server.
* **FR-27** Hệ trục: lõi dùng X rộng (trái → phải), Y sâu (trước y = 0 → sau), Z cao (sàn → lên); khung 3D dùng trục đứng là Y. Đổi trục là **phép quay** (không lật gương): (x, y, z)ₗõᵢ → (x, z, −y)₃D, đơn vị cảnh = mét. Món đồ được đặt giữa theo phương ngang, đáy nằm trên sàn (y₃D = 0 tại z nhỏ nhất).
* **FR-28** Màu theo **vai trò**, cùng bảng màu với hình chiếu 2D: mặc định be `#e9dfcf`; hậu `#d6ccbb`; cánh, mặt hộc kéo xanh nhạt `#c8dceb` độ trong 0,75; mặt đá `#4a4a4a`; nệm trắng độ trong 0,85. Mọi khối có viền cạnh tối để phân biệt tấm sát nhau.
* **FR-29** Điều khiển: xoay / phóng to / dời bằng chuột (OrbitControls), nút **"Đặt lại góc nhìn"**. Góc nhìn mặc định tự tính từ khối bao để thấy trọn món đồ.
* **FR-30** Rê chuột hoặc bấm vào một tấm: tô sáng tấm, hiện tên + kích thước (rộng × sâu × cao theo trục lõi, làm tròn mm).
* **FR-31** Thư viện 3D (three, @react-three/fiber, @react-three/drei) được **tải lười**: chỉ tải khi mở tab 3D lần đầu, nằm ở file JS riêng khi build.
* **FR-32** Không bật được WebGL thì báo lỗi tiếng Việt trong khung 3D, không làm hỏng trang.
* **FR-33** Logic thuần (đổi trục, màu theo vai trò, khối bao, góc nhìn mặc định, chữ kích thước) có **test tự động chạy trong `make test`**.

## 4. Ngoài phạm vi (giai đoạn 3 / US-7)

Vân gỗ, texture, ánh sáng thật · xuất ảnh / .glb / .skp từ khung 3D · hoạt ảnh mở cánh, kéo hộc · sửa thông số hoặc kéo thả tấm trong 3D · khung 3D trên từng thẻ phương án (thẻ vẫn dùng hình chiếu 2D thu nhỏ; phương án đã "Chọn" xem 3D ở khung Xem trước) · đo khoảng cách trong 3D · màu theo vật liệu xưởng · thiết bị cảm ứng (chạm hai ngón) — dùng được nhờ OrbitControls nhưng không kiểm.

## 5. Tiêu chí thành công (đo được)

* Với mọi loại trong `Catalog.types`, thông số mặc định: số khối trong cảnh 3D = số tấm trong `/preview`; khung 3D không trắng (có điểm ảnh khác nền) — kiểm bằng Playwright cho tủ áo, tủ bếp, giường có ngăn kéo, bàn học.
* Test tự động: mỗi tấm sau đổi trục có tâm và kích thước đúng công thức FR-27 (sai lệch < 1e-9 m); hướng mặt trước tủ (y = 0) quay về +Z₃D; góc nhìn mặc định chứa trọn khối bao.
* Bundle 3D nằm ở chunk riêng; trang mở lần đầu không tải chunk đó (kiểm bằng danh sách request của Playwright).
* `make test` xanh, gồm test UI mới.

## 6. Quyết định đã chốt (thay cho câu hỏi — chủ dự án giao làm không dừng, 2026-12-18)

| # | Câu hỏi | Chốt | Lý do |
|---|---|---|---|
| D1 | 3D đặt ở đâu? | Tab thứ ba trong khung Xem trước | Mọi đường vào (mô tả, sửa thông số, thiết kế đã lưu, mẫu, phương án đã chọn) đều dẫn tới khung Xem trước → một chỗ phủ hết AS-7.7 |
| D2 | Có cần API mới? | Không | `/preview` đã trả `panels[]` với góc nhỏ nhất + kích thước (mm) |
| D3 | Màu theo vai trò hay vật liệu? | Theo vai trò, giống 2D | Nhất quán với hình chiếu; vật liệu xưởng chỉ khác tên/màu ghi chú, chưa có màu hiển thị chuẩn |
| D4 | Cánh trong suốt? | Có, độ trong 0,75 như 2D | Nhìn được cấu tạo bên trong mà không cần hoạt ảnh mở cánh |
| D5 | 3D trên thẻ phương án? | Không | 3 khung WebGL cùng lúc nặng; phương án đã chọn xem 3D ở Xem trước |
| D6 | Khung test UI | Thêm **vitest** (devDependency), chỉ test logic thuần, chạy trong `make test` | Plan giai đoạn 2 không có test UI; logic đổi trục dễ sai lặng lẽ nên cần test tự động |

---

# US-8 – Xuất file (bổ sung v0.2 · 2026-12-18)

> AI生成要確認 — bản nháp, chủ dự án duyệt. Nguồn: docs-AI/05-prompt-ke-hoach-chuc-nang.md dòng F8 ("`.skp` / `.dae` / ảnh từ web qua cầu nối"). Chủ dự án giao làm liền mạch, không dừng hỏi: các điểm cần quyết đã chốt theo phương án an toàn, ghi ở mục 8.6.

## 8.1 Vấn đề & mục tiêu

Sau khi dựng món đồ vào SketchUp, muốn gửi khách file `.skp`, file `.dae` (mở được ở phần mềm 3D khác) hay một ảnh thì người thiết kế phải chuyển sang SketchUp, tự chọn File → Save As / Export, tự đặt tên. **Mục tiêu:** bấm một nút trên web để lấy file `.skp`, `.dae` hoặc ảnh PNG của model đang mở trong SketchUp, tải thẳng về trình duyệt; cầu nối vẫn chỉ nhận lệnh trong whitelist, web không chọn được đường dẫn trên máy.

## 8.2 User story & kịch bản nghiệm thu

### US-8 (P2) – Xuất file từ web qua cầu nối
**Là** người thiết kế, **tôi muốn** bấm "Xuất .skp", "Xuất .dae" hoặc "Xuất ảnh" ngay trên web **để** có file gửi khách / đưa sang phần mềm khác mà không phải thao tác trong SketchUp.

| # | Given | When | Then |
|---|---|---|---|
| AS-8.1 | SketchUp đã kết nối, model đang mở có ít nhất một món do AI Furniture dựng | Bấm "Xuất .skp" trong khung Xem trước | Trình duyệt tải về file `<tên-thiết-kế>-<yyyymmdd-hhmmss>.skp` (bản sao toàn bộ model đang mở); một bản sao nằm trong `~/Documents/AI-Furniture/exports/` trên máy chạy SketchUp; file model đang mở **không** đổi đường dẫn |
| AS-8.2 | Như AS-8.1 | Bấm "Xuất .dae" | Tải về file `.dae` (COLLADA) của toàn bộ model |
| AS-8.3 | Như AS-8.1 | Bấm "Xuất ảnh" | Tải về ảnh PNG 1920 × 1080 của khung nhìn SketchUp hiện tại |
| AS-8.4 | SketchUp chưa kết nối (cầu nối tắt / sai token) | Xem khung Xem trước | Ba nút xuất bị mờ, có dòng gợi ý tiếng Việt "Cần kết nối SketchUp để xuất file…" |
| AS-8.5 | Đã kết nối nhưng model chưa có món nào do AI Furniture dựng | Bấm một nút xuất | Báo tiếng Việt "Model chưa có món nội thất nào: bấm \"Dựng trong SketchUp\" trước", không tải file |
| AS-8.6 | Lệnh xuất gửi tới cầu nối có định dạng lạ, tên file có `../`, `/`, ký tự lạ, hoặc file xuất vượt giới hạn | Cầu nối xử lý | Từ chối với mã lỗi (`invalid_params` / `too_large`), không ghi file nào ra ngoài thư mục xuất cố định; web báo lỗi tiếng Việt |
| AS-8.7 | Đang mở một thiết kế đã lưu tên "Tủ áo phòng ngủ" | Bấm "Xuất .skp" | Tên file tải về bắt đầu bằng `tu-ao-phong-ngu-` |

## 8.3 Yêu cầu chức năng

* **FR-34** Cầu nối có lệnh whitelist mới **`export_model`** với `params = { format: "skp" | "dae" | "png", filename: <gốc tên do server sinh> }`. Không nhận đường dẫn, không `eval`.
* **FR-35** Extension chỉ ghi vào **thư mục xuất cố định** `~/Documents/AI-Furniture/exports/`. `filename` phải khớp `\A[a-z0-9]+(-[a-z0-9]+)*\z`, dài ≤ 80; phần đuôi (`.skp` / `.dae` / `.png`) do extension gắn theo `format`. Đường dẫn cuối phải nằm đúng trong thư mục xuất. Trùng tên thì thêm `-2`, `-3`… không ghi đè.
* **FR-36** `.skp`: `Model#save_copy` (không đổi đường dẫn / trạng thái lưu của model đang mở). `.dae`: `Model#export` với tuỳ chọn COLLADA cố định. Ảnh: `View#write_image` PNG **1920 × 1080**, khung nhìn hiện tại, không đổi camera của người dùng.
* **FR-37** Kết quả trả qua đúng giao thức một dòng JSON hiện có: nội dung file mã hoá base64 (`data_base64`) kèm `filename`, `bytes`, `saved_to`. File > **20 MiB** thì không gửi nội dung, trả lỗi `too_large` (file vẫn nằm trong thư mục xuất). Server từ chối phản hồi cầu nối > 32 MiB.
* **FR-38** Model không có món nào do AI Furniture dựng → lỗi `empty_model`.
* **FR-39** Server có route `POST /api/v1/sketchup/export` (`{ format, name?, design_id? }`): kiểm `format`, sinh gốc tên file an toàn từ tên thiết kế đã lưu (`design_id`) hoặc `name` + thời điểm, gọi `export_model`, trả file tải về (`Content-Disposition: attachment`). Lỗi cầu nối đổi thành mã HTTP + thông báo tiếng Việt như các route SketchUp khác.
* **FR-40** UI: khung Xem trước có ba nút **"Xuất .skp"**, **"Xuất .dae"**, **"Xuất ảnh"**; mờ kèm gợi ý khi SketchUp chưa kết nối; đang xuất thì mờ cả ba; lỗi hiện tiếng Việt dưới nút.

## 8.4 Ngoài phạm vi (US-8)

Xuất riêng một món (chỉ xuất toàn bộ model đang mở) · chọn kích thước ảnh, góc nhìn ảnh, ảnh nền trong suốt · xuất `.obj` / `.stl` / `.glb` / PDF / bản vẽ LayOut · xuất từ khung 3D trên web (không cần SketchUp) · tự xoá file cũ trong thư mục xuất · chọn thư mục xuất.

## 8.5 Tiêu chí thành công (đo được)

* Test extension: mỗi định dạng ghi đúng một file vào thư mục xuất (SketchUp giả lập), trả base64 giải mã ra đúng nội dung; tên file sai / định dạng lạ / file quá lớn / model rỗng đều bị từ chối, thư mục ngoài không có file mới.
* Test server: route trả đúng `Content-Type`, `Content-Disposition`, nội dung; `format` lạ → 422 và không gọi cầu nối; lỗi cầu nối → mã HTTP + tiếng Việt.
* Playwright với **cầu nối giả lập** (`make bridge-fake`): dựng một món → bấm ba nút → trình duyệt nhận ba file; cầu nối tắt → ba nút mờ có gợi ý.
* `make test` xanh.

## 8.6 Quyết định đã chốt (thay cho câu hỏi — chủ dự án giao làm không dừng, 2026-12-18)

| # | Câu hỏi | Chốt | Lý do |
|---|---|---|---|
| D7 | Xuất cái gì: một món hay cả model? | **Toàn bộ model đang mở** | Thường cả phòng là thứ gửi khách; xuất riêng một món cần chọn / ẩn tạm thực thể — thêm API chưa kiểm được khi không có SketchUp Pro |
| D8 | Chuyển file từ máy SketchUp về server (Docker) thế nào? | **Base64 trong phản hồi JSON của cầu nối**, giới hạn 20 MiB file | Giữ nguyên giao thức một dòng JSON; server chạy trong Docker không đọc được đường dẫn trên máy nếu không mount thêm thư mục |
| D9 | Thư mục và tên file | Thư mục cố định `~/Documents/AI-Furniture/exports/`; gốc tên do **server** sinh (slug ASCII + thời điểm), extension kiểm lại bằng regex | Web không bao giờ gửi đường dẫn; kiểm hai lớp chống `../` |
| D10 | `.skp` bằng `save` hay `save_copy`? | `save_copy` | `save` đổi đường dẫn file đang mở của người dùng sang thư mục xuất |
| D11 | Ảnh kích thước nào, góc nào? | PNG 1920 × 1080, khung nhìn hiện tại | Không đổi camera người dùng đang đặt; một nút, không thêm lựa chọn |
| D12 | Giữ bản sao trên máy? | Giữ trong thư mục xuất, không tự xoá | Có bản dự phòng khi tải về lỗi; dọn tay khi cần (ghi README) |
