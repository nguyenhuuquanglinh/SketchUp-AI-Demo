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
* **FR-36** `.skp`: `Model#save_copy` (không đổi đường dẫn / trạng thái lưu của model đang mở). `.dae`: `Model#export` với tuỳ chọn COLLADA cố định, không kèm texture (D32). Ảnh: `View#write_image` PNG **1920 × 1080**, khung nhìn hiện tại, không đổi camera của người dùng.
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
| D32 | (Bổ sung 2026-12-21) `.dae` kèm texture: SketchUp ghi ảnh vào thư mục riêng cạnh `.dae`, web chỉ tải về một file → mở ra thiếu ảnh. Xuất `.kmz` hay bỏ texture? | **Bỏ texture**: `texture_maps: false`, các tuỳ chọn COLLADA khác giữ nguyên | Nội thất do extension dựng chỉ tô màu, không dùng ảnh; file `.dae` tải về tự đủ, thư mục xuất không sinh thư mục ảnh thừa. Cần texture thì xuất `.skp` (ghi README). `.kmz` tốn thêm ~1 giờ và một định dạng nữa phải kiểm trên SketchUp thật |
| D33 | (Bổ sung 2026-12-21) Đang mở sửa bên trong một group thì xuất / chụp báo nhầm `empty_model` | Xuất và chụp đếm nội thất ở **cấp ngoài cùng** (`model.entities`); liệt kê / xoá vẫn theo ngữ cảnh đang sửa (`active_entities`) | Xuất / chụp lấy cả model nên không phụ thuộc người dùng đang sửa ở đâu. Chỉ kiểm bằng SketchUp giả lập (`Model#active_path=`); dòng kiểm tay thêm vào `docs-AI/kiem-tra-tay-sketchup-pro.md` |

---

# US-9 – Chụp khung nhìn gửi AI (bổ sung v0.3 · 2026-12-18)

> AI生成要確認 — bản nháp, chủ dự án duyệt. Nguồn: docs-AI/05-prompt-ke-hoach-chuc-nang.md dòng F6 ("Lệnh cầu nối `capture_view` (`view.write_image`), AI xem ảnh và đề xuất sửa spec"). Chủ dự án giao làm liền mạch, không dừng hỏi: các điểm cần quyết đã chốt theo phương án an toàn, ghi ở mục 9.6.

## 9.1 Vấn đề & mục tiêu

Sau khi dựng trong SketchUp, người thiết kế thường thấy chỗ chưa ổn bằng mắt (tủ lệch so với cửa sổ, khoang quá hẹp, cánh to bất thường…) nhưng phải tự diễn đạt lại bằng lời cho AI. **Mục tiêu:** một nút "Chụp và hỏi AI" chụp khung nhìn SketchUp hiện tại, gửi ảnh + spec đang mở + ghi chú tuỳ chọn cho AI; AI trả **spec đề xuất** (đã kiểm bằng lõi) kèm giải thích ngắn tiếng Việt; người dùng xem các trường thay đổi rồi tự quyết "Áp dụng" hay "Bỏ qua".

## 9.2 User story & kịch bản nghiệm thu

### US-9 (P2) – Chụp khung nhìn gửi AI
**Là** người thiết kế, **tôi muốn** gửi ảnh chụp khung nhìn SketchUp kèm thiết kế đang mở cho AI **để** nhận đề xuất sửa spec dựa trên cái tôi đang nhìn thấy, mà không phải mô tả lại bằng lời.

| # | Given | When | Then |
|---|---|---|---|
| AS-9.1 | SketchUp đã kết nối, model có món do AI Furniture dựng, spec trên web hợp lệ | Bấm "Chụp và hỏi AI" (có thể nhập ghi chú, vd "tủ trông thấp quá") | Hiện ảnh chụp thu nhỏ, đoạn giải thích tiếng Việt của AI và **bảng các trường thay đổi** (trường · hiện tại · đề xuất); form và xem trước **chưa đổi** |
| AS-9.2 | Đang xem đề xuất hợp lệ | Bấm "Áp dụng" | Spec đề xuất nạp vào form và khung Xem trước; **không** tự dựng trong SketchUp, không tự lưu (thiết kế đã lưu hiện "có thay đổi chưa lưu") |
| AS-9.3 | Đang xem đề xuất | Bấm "Bỏ qua" | Đề xuất biến mất, form giữ nguyên |
| AS-9.4 | AI trả spec sai ràng buộc lõi (vd rộng 9000 mm) | Bấm "Chụp và hỏi AI" | Báo lỗi tiếng Việt kèm danh sách lỗi kiểm tra; không có nút "Áp dụng", form giữ nguyên |
| AS-9.5 | SketchUp chưa kết nối | Xem khu "Chụp và hỏi AI" | Nút mờ, gợi ý tiếng Việt "Cần kết nối SketchUp để chụp khung nhìn…" |
| AS-9.6 | Đã kết nối nhưng model chưa có món nào do AI Furniture dựng | Bấm nút | Báo "Model chưa có món nội thất nào: bấm \"Dựng trong SketchUp\" trước" |
| AS-9.7 | Server chưa cấu hình Claude (không có `ANTHROPIC_API_KEY` / thông tin đăng nhập) | Bấm nút | Báo tiếng Việt cách điền `ANTHROPIC_API_KEY` trong `.env` rồi `make restart`; **không** gửi lệnh chụp tới cầu nối |
| AS-9.8 | Vừa hỏi xong chưa đủ 10 giây | Bấm lại | Báo "Vừa hỏi AI xong, đợi N giây rồi thử lại" (HTTP 429), không chụp, không gọi AI |
| AS-9.9 | Ảnh chụp vượt giới hạn, tên file sai, lệnh gửi cầu nối có tham số lạ | Cầu nối / server xử lý | Từ chối với mã lỗi (`invalid_params` / `too_large`), không ghi file ngoài thư mục chụp tạm, không giữ ảnh lại trên đĩa |

## 9.3 Yêu cầu chức năng

* **FR-41** Cầu nối có lệnh whitelist mới **`capture_view`**, `params = { filename: <gốc tên do server sinh> }`. Dùng lại cơ chế của `export_model` (regex gốc tên, thư mục cố định, đường dẫn cuối nằm trong thư mục, không ghi xuyên symlink, model rỗng → `empty_model`). Không nhận đường dẫn, kích thước hay định dạng từ mạng.
* **FR-42** Ảnh: `View#write_image` PNG **1280 × 720**, khung nhìn hiện tại, không đổi camera. Ghi vào thư mục tạm cố định `~/Documents/AI-Furniture/exports/captures/`, đọc xong **xoá ngay** (kể cả khi lỗi). Ảnh > **5 MiB** → `too_large`. Kết quả: `{ format: "png", filename, bytes, data_base64 }` (không kèm `saved_to` vì file không còn).
* **FR-43** Server có route **`POST /api/v1/sketchup/review`** (`{ spec, note?, design_id? }`): kiểm spec hiện tại bằng lõi (sai → 422, không chụp); `note` là chuỗi ≤ 500 ký tự (sai → 400); chưa cấu hình Claude → 503 kèm hướng dẫn `ANTHROPIC_API_KEY`, không chụp; giới hạn **một lần mỗi 10 giây** cho cả server (→ 429; chụp hỏng trước khi gọi AI thì trả lại lượt — D34); gọi `capture_view` với trần phản hồi 8 MiB, kiểm ảnh là PNG (chữ ký 8 byte); gọi AI; trả `{ ok, explanation, spec, image_base64, usage }`.
* **FR-44** Dịch vụ AI gửi **một** tin nhắn user gồm khối ảnh `{"type":"image","source":{"type":"base64","media_type":"image/png","data":…}}` và khối text (thông số xưởng, spec hiện tại, ghi chú). Model giữ theo cấu hình hiện có (`CLAUDE_MODEL`, mặc định `claude-opus-5-5`). Đầu ra ép theo JSON schema `{ explanation: string, spec: FurnitureSpec }`.
* **FR-45** Spec đề xuất đi qua **cùng đường kiểm** như `/design`: áp xưởng đang dùng (thiết kế đã lưu: giữ vật liệu đã khoá) rồi `SpecValidator`. Sai → 422 với danh sách lỗi, không trả spec. Server **không** lưu thiết kế, không gửi lệnh dựng.
* **FR-46** UI: khu **"Chụp và hỏi AI"** dưới khung Xem trước: ô ghi chú (≤ 500 ký tự), nút "Chụp và hỏi AI" (mờ khi chưa kết nối / spec sai / đang chờ), ảnh thu nhỏ, giải thích, bảng trường thay đổi (so với spec lúc gửi), nút **"Áp dụng"** và **"Bỏ qua"**; lỗi hiện tiếng Việt.
* **FR-47** Logic so sánh spec (danh sách trường thay đổi theo đường dẫn `cabinet.sections[0].shelves`) là hàm thuần có test vitest chạy trong `make test`.

## 9.4 Ngoài phạm vi (US-9)

Chọn góc chụp / đổi camera / chụp nhiều góc · gửi ảnh từ khung 3D trên web · lưu ảnh chụp vào thiết kế hoặc lịch sử revision · hội thoại nhiều lượt về ảnh · AI tự dựng lại trong SketchUp · giới hạn tần suất theo người dùng (app một người dùng, chạy local) · chọn từng trường để áp dụng một phần.

## 9.5 Tiêu chí thành công (đo được)

* Test extension: `capture_view` gọi `write_image` đúng 1280 × 720, trả base64 đúng nội dung, **thư mục chụp rỗng sau lệnh** (cả khi lỗi); tên sai / model rỗng / ảnh quá lớn bị từ chối; lệnh nằm trong whitelist.
* Test server (Claude và cầu nối đều giả): tin nhắn gửi AI có khối ảnh base64 `image/png` + spec hiện tại + ghi chú; spec AI sai → 422 không có `spec`; chưa cấu hình → 503 và **không** gọi cầu nối; lần hai trong 10 s → 429; ảnh không phải PNG → 502.
* vitest cho hàm so sánh spec; `tsc` + oxlint sạch (trừ cảnh báo cũ).
* Playwright trên stack dev với `page.route` giả `/api/v1/sketchup/review` và `/api/v1/sketchup/status`: thấy ảnh, giải thích, bảng thay đổi; "Áp dụng" đổi form; "Bỏ qua" giữ form; lỗi 422 / 503 hiện tiếng Việt.
* `make test` xanh.

## 9.6 Quyết định đã chốt (thay cho câu hỏi — chủ dự án giao làm không dừng, 2026-12-18)

| # | Câu hỏi | Chốt | Lý do |
|---|---|---|---|
| D13 | Lệnh mới hay dùng `export_model` format png? | Lệnh mới `capture_view`, **kế thừa** `ExportModel` (dùng lại kiểm tên, thư mục, symlink, base64) | Khác kích thước, trần và vòng đời file; tách lệnh để `export_model` giữ nguyên hành vi đã kiểm, không thêm tham số kích thước nhận từ mạng |
| D14 | Kích thước ảnh, trần | 1280 × 720, trần 5 MiB ở extension, 8 MiB phản hồi ở server | Đủ rõ cho AI xem bố cục, nhỏ hơn giới hạn ảnh của Claude API (5 MB/ảnh), ít token hơn 1920 × 1080 |
| D15 | Giữ ảnh trên máy? | Không: ghi vào `exports/captures/` rồi xoá ngay sau khi đọc | Ảnh chỉ để hỏi AI một lần; không để rác, không lộ ảnh cũ |
| D16 | AI trả spec sai thì sao? | Một lần gọi, không gửi ảnh lại để AI sửa; trả 422 với lỗi kiểm tra | Mỗi lần gửi ảnh tốn token; người dùng có thể bấm lại hoặc sửa tay |
| D17 | Áp dụng thế nào? | Nạp spec đề xuất vào form + xem trước; không tự lưu, không tự dựng | Người dùng kiểm lại rồi mới "Lưu" / "Dựng" như mọi đường khác |
| D18 | Prompt injection qua ảnh / ghi chú | Ảnh và ghi chú chỉ là dữ liệu cho một lời gọi AI có đầu ra ép theo JSON schema; server chỉ đọc `explanation` (hiện dạng text, không HTML) và `spec` (qua SpecValidator); không có tool, không lệnh nào khác được chạy theo đầu ra AI | Nội dung trong ảnh hay ghi chú không làm server làm gì ngoài trả một spec đã kiểm |
| D19 | Giới hạn tần suất | 1 lần / 10 s cho cả server (trong bộ nhớ tiến trình); ghi chú ≤ 500 ký tự | App local một người dùng; chặn bấm liên tục tốn token / làm đơ SketchUp |
| D34 | (Bổ sung 2026-12-21) Chụp lỗi rồi thử lại vẫn bị 429 | Chụp hỏng **trước khi gọi AI** (cầu nối tắt 503, model trống 409, ảnh quá lớn 413, ảnh lỗi 502) thì **trả lại lượt** (`RateLimiter#release`); đã gọi AI (thành công, lỗi AI, spec AI sai) thì lượt vẫn tính | Giới hạn để chặn tốn token / làm đơ SketchUp; lần chụp hỏng chưa tốn token nên không bắt người dùng đợi. `release` chỉ trả lượt nếu chưa có lượt mới hơn (chụp chậm hơn 10 s) |

---

# US-10 – MCP server riêng (bổ sung v0.4 · 2026-12-18)

> AI生成要確認 — bản nháp, chủ dự án duyệt. Nguồn: docs-AI/05-prompt-ke-hoach-chuc-nang.md dòng F10 ("Bọc lệnh cầu nối cho Claude Desktop, không eval"). Chủ dự án giao làm liền mạch, không dừng hỏi: các điểm cần quyết đã chốt theo phương án an toàn, ghi ở mục 10.6.

## 10.1 Vấn đề & mục tiêu

Hiện chỉ dùng được AI Furniture qua web. Người thiết kế muốn trò chuyện với **Claude Desktop** (hoặc Claude Code) — "dựng thử tủ áo 1m6 rồi chụp cho tôi xem", "xoá cái giường vừa dựng" — mà không phải chép spec qua lại. Công cụ `sketchup-mcp2` có sẵn chỉ là công cụ dev, có `eval_ruby`, không biết spec / xưởng / bảng cắt.

**Mục tiêu:** một **MCP server riêng** (stdio, chạy trên máy thật) mà Claude Desktop / Claude Code khởi chạy được, đưa ra một bộ **tool có kiểu, ít và rõ**: xem loại nội thất, xem trước spec (bảng cắt, phụ kiện), xem thiết kế đã lưu, dựng / liệt kê / xoá món trong SketchUp, xuất file, chụp khung nhìn (trả ảnh). Mọi tool đi qua **API sẵn có trên `127.0.0.1:4567`** — cùng một đường kiểm (xưởng, SpecValidator, whitelist cầu nối, trần kích thước) với web; không `eval`, không shell, không nhận đường dẫn file.

## 10.2 User story & kịch bản nghiệm thu

### US-10 (P2) – MCP server cho Claude Desktop
**Là** người thiết kế, **tôi muốn** dùng Claude Desktop để xem trước, dựng, liệt kê, xoá, xuất và chụp món nội thất trong SketchUp **để** làm việc bằng hội thoại mà vẫn qua đúng các kiểm tra an toàn của AI Furniture.

| # | Given | When | Then |
|---|---|---|---|
| AS-10.1 | Đã cấu hình MCP server trong Claude Desktop, `make up` đang chạy | Claude Desktop khởi động | Server `ai-furniture` kết nối, liệt kê đúng 11 tool (10 tool FR-49 + `get_drawing_pdf`, D35) với mô tả tiếng Việt và annotation (chỉ đọc / phá huỷ) |
| AS-10.2 | Như trên | Gọi `list_furniture_types` | Trả 9 loại nội thất (`type`, nhãn, mặc định) từ `/api/v1/catalog` |
| AS-10.3 | Như trên | Gọi `preview_design` với spec tủ áo hợp lệ | Trả spec đã chuẩn hoá (áp xưởng đang dùng), kích thước bao, bảng cắt, phụ kiện, số tấm; spec sai → kết quả lỗi (`isError`) kèm danh sách lỗi kiểm tra tiếng Việt |
| AS-10.4 | Có thiết kế đã lưu | Gọi `list_designs` (lọc `type` / `q` / `template`) rồi `get_design` với `id` | Trả danh sách / chi tiết thiết kế; `id` không có → lỗi "Không có thiết kế này" |
| AS-10.5 | SketchUp (hoặc cầu nối giả lập) đã kết nối | Gọi `build_in_sketchup` với spec hợp lệ, rồi `list_sketchup_furniture` | Món được dựng; danh sách có món vừa dựng kèm `persistent_id` |
| AS-10.6 | Có món trong model | Gọi `delete_sketchup_furniture` với `persistent_id` | Món bị xoá; tool mang annotation `destructiveHint: true`; thiếu id / id không phải số nguyên dương → bị từ chối **trước** khi gọi API; id không có → "Không có món nội thất #id" |
| AS-10.7 | Model có món | Gọi `export_model` với `format` ∈ {skp, dae, png} | Trả tên file, số byte và nơi lưu bản sao (`~/Documents/AI-Furniture/exports/`); không nhận đường dẫn hay tên file tự do |
| AS-10.8 | Model có món | Gọi `capture_view` | Trả **ảnh PNG** (nội dung `image`) của khung nhìn hiện tại để Claude xem; ảnh không giữ lại trên đĩa |
| AS-10.9 | API chưa chạy / SketchUp chưa kết nối | Gọi một tool | Kết quả lỗi tiếng Việt có hướng dẫn (`make up` / bật cầu nối), MCP server không chết |
| AS-10.10 | Cấu hình `AI_FURNITURE_API_URL` trỏ ra ngoài máy (vd `http://192.168.1.5:4567`) hoặc tham số lạ | Khởi động / gọi tool | Server từ chối khởi động với thông báo rõ; tham số ngoài schema bị từ chối, không có tool nào chạy code / shell / đọc ghi file theo đường dẫn |

## 10.3 Yêu cầu chức năng

* **FR-48** Thư mục `mcp/`: MCP server **stdio** viết bằng TypeScript chạy thẳng bằng Node ≥ 22.18 (bỏ kiểu sẵn có của Node, không bước build), SDK chính thức `@modelcontextprotocol/sdk` và `zod` **ghim phiên bản chính xác** + `package-lock.json`. Tên server `ai-furniture`, phiên bản theo `package.json`.
* **FR-49** Bộ tool (đúng 10, thêm `get_drawing_pdf` thành 11 từ 2026-12-21 — D35): `list_furniture_types`, `preview_design`, `list_designs`, `get_design`, `sketchup_status`, `build_in_sketchup`, `list_sketchup_furniture`, `delete_sketchup_furniture`, `export_model`, `capture_view`. Mỗi tool có `inputSchema` chặt (không nhận khoá lạ), mô tả tiếng Việt, `annotations` (`readOnlyHint`, `destructiveHint`, `idempotentHint`, `openWorldHint: false`).
* **FR-50** Mọi tool chỉ gọi HTTP tới API AI Furniture (`AI_FURNITURE_API_URL`, mặc định `http://127.0.0.1:4567`); URL phải là `http` tới `127.0.0.1` / `localhost` / `::1`, sai thì không khởi động. Đường dẫn API là hằng số trong code; phần biến duy nhất trong đường dẫn là số nguyên dương đã kiểm (`id`, `persistent_id`). Không gọi cầu nối SketchUp trực tiếp, không đọc token cầu nối.
* **FR-51** Kiểm đầu vào trước khi gọi API: `spec` là object JSON ≤ 64 KiB; `design_id` / `id` / `persistent_id` số nguyên dương; `format` ∈ {skp, dae, png}; `name` ≤ 100 ký tự; `type` khớp `^[a-z_]{1,40}$`; `q` ≤ 100 ký tự; `template` boolean. Sai → lỗi, không gọi API.
* **FR-52** Phản hồi: lỗi API (`{ok:false, errors}`) và lỗi kết nối → kết quả `isError: true` với thông báo tiếng Việt (kèm mã HTTP); không ném lỗi làm chết tiến trình. Thời gian chờ theo tool (mặc định 30 s, dựng 70 s, chụp 70 s, xuất 130 s); trần thân phản hồi 32 MiB. `preview_design` bỏ mảng `panels` (thay bằng `panel_count`) để tiết kiệm ngữ cảnh.
* **FR-53** Server có route mới **`POST /api/v1/sketchup/capture`** (body rỗng `{}`): gọi lệnh whitelist `capture_view` có sẵn (US-9) với gốc tên do server sinh, trần phản hồi 8 MiB, kiểm chữ ký PNG; trả `{ ok, format: "png", bytes, image_base64 }`. Không gọi AI, không lưu ảnh.
* **FR-54** `export_model` dùng `POST /api/v1/sketchup/export` sẵn có và chỉ trả tên file (từ `Content-Disposition`, kiểm bằng regex gốc tên an toàn), số byte, nơi lưu bản sao — không trả nội dung file, MCP server không ghi file.
* **FR-55** `make test` chạy test của `mcp/` trong Docker (typecheck + vitest): test từng tool (kiểm đầu vào, ánh xạ sang lời gọi HTTP với HTTP giả) và một test tích hợp khởi động server qua stdio, `initialize` → `tools/list` → `tools/call` với API giả. README có mục cấu hình Claude Desktop (`claude_desktop_config.json`) và Claude Code (`claude mcp add`).

## 10.4 Ngoài phạm vi (US-10)

Lưu / sửa / xoá thiết kế trong DB qua MCP · gọi `/design` (AI trong AI) và `/sketchup/review` · resource / prompt MCP · transport HTTP/SSE · chạy MCP server trong Docker · đóng gói `.mcpb` / npm publish · sửa cấu hình Claude Desktop thật của người dùng.

## 10.5 Tiêu chí thành công (đo được)

* vitest trong `mcp/`: mỗi tool có test kiểm đầu vào sai bị từ chối không gọi HTTP, và ánh xạ đúng method / path / body / timeout; lỗi API và lỗi kết nối thành `isError`.
* Test tích hợp stdio: `initialize` trả `serverInfo.name = ai-furniture`; `tools/list` có 11 tool (D35), `delete_sketchup_furniture` có `destructiveHint: true`; `tools/call list_sketchup_furniture` và `capture_view` trả đúng dữ liệu từ API giả.
* Test server: `/sketchup/capture` gửi `capture_view` với chỉ `filename`, trả base64 PNG; ảnh không phải PNG → 502; cầu nối tắt → 503.
* Chạy MCP server thật với `make up` + `bin/fake_bridge.rb`: `build_in_sketchup` → `list_sketchup_furniture` thấy món → `delete_sketchup_furniture` xoá được ("đã kiểm bằng cầu nối giả lập").
* `make test` xanh.

## 10.6 Quyết định đã chốt (thay cho câu hỏi — chủ dự án giao làm không dừng, 2026-12-18)

| # | Câu hỏi | Chốt | Lý do |
|---|---|---|---|
| D20 | MCP server nói chuyện với cầu nối trực tiếp hay qua API? | Qua API `127.0.0.1:4567` | Một đường an ninh duy nhất: áp xưởng, SpecValidator, whitelist, trần kích thước, mã lỗi tiếng Việt đã có và đã test; MCP không cần biết token cầu nối |
| D21 | Ngôn ngữ / SDK | TypeScript + `@modelcontextprotocol/sdk` (ghim `1.32.3`) + `zod` (ghim), chạy bằng Node trên máy thật, không bước build | Ruby của máy là 2.6, gem `mcp` cần Ruby ≥ 2.7; Node 24 đã có (dùng cho `ui/`); Claude Desktop khởi chạy được bằng đường dẫn tuyệt đối tới `node` |
| D22 | Bộ tool | 10 tool ở FR-49; không lưu / xoá thiết kế DB, không gọi AI của server | Đủ cho vòng "xem trước → dựng → xem → xoá / xuất"; ghi DB và tiêu token Claude để story sau |
| D23 | Chụp khung nhìn trả gì? | Route mới `/sketchup/capture` dùng `capture_view` (1280 × 720, xoá ngay), MCP trả nội dung `image` | Claude Desktop tự là AI xem ảnh; dùng `export_model png` sẽ để lại bản sao 1920 × 1080 trên đĩa và nặng hơn |
| D24 | Tool phá huỷ | `delete_sketchup_furniture` `destructiveHint: true`, bắt buộc `persistent_id` số nguyên dương, một món mỗi lần, không có "xoá tất cả" | Client hỏi xác nhận theo annotation; xoá trong SketchUp vẫn Undo được |
| D25 | API URL | Chỉ `http://127.0.0.1|localhost|[::1]:<cổng>`; sai thì thoát với lỗi | API không có đăng nhập; trỏ MCP ra máy khác là rò spec / điều khiển SketchUp người khác |
| D35 | (Bổ sung 2026-12-21) Tool MCP tải bản vẽ PDF | Thêm `get_drawing_pdf` (bộ tool 10 → 11): đầu vào `design_id` **hoặc** `spec` (đúng một), `paper` `a3` (mặc định) / `a4`, schema chặt, `readOnlyHint`; gọi `GET /designs/:id/drawing.pdf` / `POST /drawing.pdf`; trả JSON `{ filename, paper, bytes, pages }` + khối `resource` (`uri ai-furniture://drawing/<design-N|spec>-<khổ>.pdf`, `mimeType application/pdf`, `blob` base64) | SDK 1.32.3 có `EmbeddedResource` với `blob` (đã kiểm qua test stdio); số trang đếm `/Type /Page` trong file (API không có header số trang, PDF Prawn không dùng object stream); trần phản hồi PDF 16 MiB (bản vẽ thật ~100 KiB) — không cần nâng trần chung 32 MiB; không ghi file ra đĩa (MCP server không ghi file theo đường dẫn) |

---

# US-11 – Bản vẽ 2D PDF (bổ sung v0.5 · 2026-12-18)

> AI生成要確認 — bản nháp, chủ dự án duyệt. Nguồn: docs-AI/05-prompt-ke-hoach-chuc-nang.md dòng F9 ("Bản vẽ 2D (LayOut): Hình chiếu có kích thước + bảng vật tư"). Chủ dự án giao làm liền mạch, không dừng hỏi: các điểm cần quyết đã chốt theo phương án an toàn, ghi ở mục 11.6.

## 11.1 Vấn đề & mục tiêu

Xưởng cần **một tờ bản vẽ in được** để thợ cắt, lắp và để gửi khách duyệt: hình chiếu có ghi kích thước và bảng vật tư. Hiện web chỉ có hình chiếu 2D trên màn hình (không kích thước) và file CSV / Excel bảng cắt. F9 gợi ý LayOut, nhưng LayOut Ruby API cần **SketchUp Pro**, máy chủ dự án chưa có nên không kiểm được.

**Mục tiêu:** bấm "Tải bản vẽ PDF" trên web → nhận **file PDF** dựng từ đúng danh sách tấm của lõi (cùng nguồn với xem trước, bảng cắt, lệnh dựng): trang 1 có **hình chiếu đứng, cạnh, bằng** với kích thước bao và kích thước chính, khung tên; các trang sau có **bảng cắt + phụ kiện**. Không cần SketchUp.

## 11.2 User story & kịch bản nghiệm thu

### US-11 (P2) – Bản vẽ 2D PDF
**Là** người thiết kế, **tôi muốn** tải bản vẽ PDF có hình chiếu ghi kích thước và bảng vật tư **để** in cho thợ làm và gửi khách duyệt mà không cần SketchUp / LayOut.

| # | Given | When | Then |
|---|---|---|---|
| AS-11.1 | Xem trước hợp lệ của một tủ áo (chưa lưu) | Bấm "Tải bản vẽ PDF" trong tab Bảng cắt | Trình duyệt tải về file `<tên> - bản vẽ.pdf` (A3 ngang); trang 1 có 3 hình chiếu: **đứng** (nhìn trước), **cạnh** (nhìn từ phải), **bằng** (nhìn từ trên), mỗi tấm là một hình chữ nhật |
| AS-11.2 | Như trên | Mở trang 1 | Có kích thước bao **rộng / cao / sâu**; hình chiếu đứng có **rộng lòng từng khoang**, **chiều cao lòng giữa các đợt** và **chiều cao mặt hộc**; số đúng với spec (mm, làm tròn số nguyên) |
| AS-11.3 | Như trên | Xem khung tên | Có tên thiết kế, loại nội thất, xưởng, vật liệu (tên + dày), ngày, **tỉ lệ** (vd 1:20), khổ giấy, đơn vị mm, số trang; chữ tiếng Việt có dấu hiển thị đúng |
| AS-11.4 | Như trên | Xem trang 2 trở đi | Bảng cắt (cùng cột với file CSV), tổng hợp vật liệu, mặt bàn / gỗ thanh nếu có, phụ kiện nếu có, ghi chú của spec |
| AS-11.5 | Món nhỏ nhất (tủ đầu giường 450 mm) và lớn nhất cho phép (tủ 6000 × 3000 × 1200, giường 2400 × 2400) | Tải bản vẽ A3 và A4 | Tỉ lệ được chọn trong dãy chuẩn (1:1, 1:2, 1:5, 1:10, 1:15, 1:20, 1:25, 1:30, 1:40, 1:50, 1:75, 1:100) là tỉ lệ **lớn nhất** mà cả 3 hình chiếu + đường kích thước vừa khung vẽ; không hình nào tràn ra ngoài hay đè khung tên |
| AS-11.6 | Thiết kế đã lưu | `GET /api/v1/designs/:id/drawing.pdf` | PDF của thiết kế với vật liệu / thông số đã lưu và tên xưởng của thiết kế; `id` không có → 404 "Không có thiết kế này" |
| AS-11.7 | Spec sai (vd rộng 50 mm) hoặc `paper` ngoài {a3, a4} | Gọi route PDF | 422 kèm lỗi tiếng Việt, không trả PDF |
| AS-11.8 | Chọn khổ "A4" cạnh nút | Bấm "Tải bản vẽ PDF" | PDF khổ A4 ngang, tỉ lệ tự chọn lại cho vừa |

## 11.3 Yêu cầu chức năng

* **FR-56** Hình học bản vẽ (Ruby thuần trong `server/lib/ai_furniture/drawing/`, có unit test, không phụ thuộc thư viện PDF): chiếu mỗi `Panel` thành một hình chữ nhật trong 3 hình chiếu — **đứng** (ngang = x, đứng = z, nhìn từ trước, tấm gần vẽ sau), **cạnh phải** (ngang = y, mặt trước bên trái, đứng = z), **bằng** (ngang = x, đứng = y, mặt trước ở dưới, nhìn từ trên). Mọi tấm có trong cả 3 hình chiếu.
* **FR-57** Kích thước (mm, số nguyên): mỗi hình chiếu có kích thước bao ngang (dưới) và đứng (trái). Hình chiếu đứng: rộng lòng từng khoang (giữa hai hông / vách liền kề), trong mỗi khoang: chiều cao lòng giữa các tấm nằm ngang (đáy, đợt, nóc) phía trên vùng hộc và chiều cao từng mặt hộc. Hình chiếu cạnh: sâu thùng (hông) khi khác sâu bao, và chiều cao đầu / cuối / thành giường với giường.
* **FR-58** Khổ giấy A3 ngang (mặc định) hoặc A4 ngang; lề 10 mm; khung tên ở góc dưới phải. Bố cục kiểu góc chiếu thứ ba: hình chiếu bằng nằm trên hình chiếu đứng, hình chiếu cạnh nằm bên phải hình chiếu đứng. Tỉ lệ chọn tự động: tỉ lệ lớn nhất trong dãy chuẩn của AS-11.5 mà mọi hình chiếu + kích thước vừa khung vẽ (không vừa ở 1:100 thì dùng 1:100); cùng một tỉ lệ cho cả 3 hình chiếu.
* **FR-59** PDF dựng bằng gem `prawn` + `prawn-table` (ghim phiên bản), font **DejaVu Sans Condensed** (giấy phép Bitstream Vera / DejaVu cho phép phân phối lại, file giấy phép commit cạnh font) nhúng để hiện tiếng Việt. Tấm tô màu nhạt theo vai trò (cùng bảng màu hình chiếu web), cánh / mặt hộc chỉ vẽ viền nét đứt để thấy đợt phía sau.
* **FR-60** Trang 2+: bảng cắt dùng lại `Core::CutList` và cột của `CutListExport` (CSV), tổng hợp vật liệu, mặt bàn, gỗ thanh, phụ kiện (`Core::Hardware`), ghi chú `spec.notes`; tiêu đề bảng lặp lại khi sang trang; chân trang "Trang x/y".
* **FR-61** Route **`POST /api/v1/drawing.pdf?paper=a3|a4`** body `{spec, design_id?}` (áp xưởng / giữ thông số đã lưu như `/cut-list/export`) và **`GET /api/v1/designs/:id/drawing.pdf?paper=a3|a4`**; trả `application/pdf` + `Content-Disposition` (`ban-ve.pdf`, `filename*` UTF-8 `<tên> - bản vẽ.pdf`). Spec sai / `paper` sai → 422, thiết kế không có → 404.
* **FR-62** UI: nút **"Tải bản vẽ PDF"** và chọn khổ A3 / A4 cạnh "Tải CSV" / "Tải Excel" trong tab Bảng cắt; lỗi hiện tiếng Việt như nút CSV.

## 11.4 Ngoài phạm vi (US-11)

Xuất file LayOut `.layout` / dùng LayOut Ruby API (cần SketchUp Pro — **việc sau**) · DXF / DWG · mặt cắt, chi tiết liên kết, ký hiệu khoan · hình chiếu từng tấm (bản vẽ chi tiết tấm) · sửa kích thước trên bản vẽ · ~~tool MCP tải bản vẽ~~ (đã thêm 2026-12-21: `get_drawing_pdf`, D35) · logo / thông tin liên hệ xưởng trong khung tên.

## 11.5 Tiêu chí thành công (đo được)

* Unit test hình học: mỗi loại trong `Catalog.types` có 3 hình chiếu chứa đủ `panels.size` hình; kích thước bao bằng spec (tủ áo 1200 / 2000 / 580 sâu thùng); rộng lòng khoang = rộng − 2 × dày; tỉ lệ vừa khung cho món nhỏ nhất và lớn nhất trên A3 và A4.
* Test route: `application/pdf`, bắt đầu `%PDF-`, ≥ 2 trang; 404 / 422 đúng.
* Test đọc chữ (gem `pdf-reader`, chỉ nhóm test): có "Hình chiếu đứng", "Bảng cắt", tên thiết kế tiếng Việt có dấu, "1:", và các số 1200, 2000, 580.
* Playwright: tải PDF cho tủ áo, tủ bếp dưới, giường có ngăn kéo từ dev stack; lưu vào `tmp/us11/`.
* `make test` xanh.

## 11.6 Quyết định đã chốt (thay cho câu hỏi — chủ dự án giao làm không dừng, 2026-12-18)

| # | Câu hỏi | Chốt | Lý do |
|---|---|---|---|
| D26 | LayOut hay PDF? | **PDF dựng ở server** từ danh sách tấm; LayOut `.layout` là việc sau | LayOut Ruby API cần SketchUp Pro, máy hiện không có nên không kiểm được; PDF in được ngay, test tự động được, không cần SketchUp mở |
| D27 | Thư viện PDF | `prawn` 2.5 + `prawn-table` 0.2 (Ruby thuần, ghim), `pdf-reader` chỉ để test | Hợp stack Sinatra; không cần headless Chrome / binary hệ thống; vẽ vector, nhúng font TTF |
| D28 | Font | DejaVu Sans Condensed (thường + đậm) commit ở `server/assets/fonts/` kèm `LICENSE` | Đủ dấu tiếng Việt; giấy phép cho phép phân phối lại; bản Condensed vừa bảng nhiều cột |
| D29 | Khổ / chiếu | A3 ngang mặc định, A4 ngang tuỳ chọn; góc chiếu thứ ba (bằng ở trên, cạnh phải ở bên phải) | Bố cục quen với xưởng nhỏ đọc bản vẽ từ phần mềm; đứng + cạnh + bằng thẳng hàng nên dóng kích thước dễ |
| D30 | Kích thước nào? | Bao + lòng khoang + lòng giữa đợt + cao mặt hộc + sâu thùng + chiều cao đầu / cuối / thành giường | Đủ để thợ kiểm và khách duyệt; chi tiết từng tấm đã có ở bảng cắt; thêm nữa làm rối bản vẽ |
| D31 | Code hình học đặt đâu? | `server/lib/ai_furniture/drawing/` (Ruby 3.2) | Chỉ server dùng; giữ `core/` gọn và tương thích Ruby 2.6 của SketchUp cũ |
