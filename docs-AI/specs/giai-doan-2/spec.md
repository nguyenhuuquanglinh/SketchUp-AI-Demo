> AI生成要確認 — bản nháp, chủ dự án duyệt trước khi chia việc. Nguồn: docs-AI/05-prompt-ke-hoach-chuc-nang.md mục 3 (F0–F5). Đã qua ba-spec-review lượt 1 (mục 7).

| Module | AI Furniture – giai đoạn 2: từ mô hình đến sản xuất |
|---|---|
| Trạng thái | Draft · v0.6 · 2026-12-09 |

## 1. Vấn đề & mục tiêu

Base code đã làm được: mô tả bằng lời → AI điền thông số → xem trước hình chiếu và danh sách tấm → dựng trong SketchUp, mỗi tấm ván là một component. Nhưng:

- Phần dựng **mới chạy trên SketchUp giả lập**, và hiện **chưa có SketchUp Pro**. Chưa có cách nào để người phát triển **xem lại lệnh đã gửi sang SketchUp** và đối chiếu với đầu vào.
- Kết quả dừng ở **mô hình 3D**. Xưởng cần **bảng cắt ván và bảng kê vật tư** để báo giá và sản xuất; hiện phải đo lại bằng tay.
- Độ dày ván, khe hở, quy ước dán cạnh đang **cố định trong code** (MDF trắng 18 mm, hậu 6 mm). Mỗi xưởng một thói quen khác nhau nên cần **cấu hình riêng từng xưởng**.
- Cấu tạo còn sơ lược: hộc kéo chỉ có mặt, không có hộp; không có phụ kiện (bản lề, ray, tay nắm).
- Chỉ có 5 loại nội thất; thiết kế đã lưu chưa dùng lại được như **mẫu** cho đơn sau.

Điểm khác biệt so với công cụ AI dựng khối chung (SketchUp Connector for Claude, Generate Object): **tủ có tham số, đúng cấu tạo tấm ván, ra được bảng cắt, theo thông lệ xưởng Việt Nam.**

**Mục tiêu:** một món nội thất mô tả bằng lời đi tới được **bảng cắt ván + bảng vật tư dùng được ngay tại xưởng**, theo thông số của xưởng; và **lệnh gửi sang SketchUp được chứng minh khớp đầu vào** mà chưa cần SketchUp Pro. Giữ nguyên: chạy local, cầu nối chỉ nhận lệnh khai báo sẵn, không chạy code tuỳ ý.

## 2. User story & kịch bản nghiệm thu

Vai trò:
- **Người thiết kế** = **chủ xưởng / thợ** (mỗi người gắn với một xưởng; một máy có thể có nhiều hồ sơ xưởng), vừa thiết kế vừa sản xuất. Mô tả món đồ, xem trước, dựng, rồi dùng bảng cắt để gửi đi cắt ván và tính vật tư. Giao diện ưu tiên số liệu sản xuất.
- **Người phát triển** = chủ dự án khi kiểm tra hệ thống.

### US-0 (P0, tiên quyết) – Kiểm chứng lệnh gửi SketchUp khi chưa có SketchUp Pro
**Là** người phát triển, **tôi muốn** xem và tự động đối chiếu những lệnh hệ thống gửi sang SketchUp với đầu vào **để** chắc chắn phần dựng đúng trước khi có SketchUp Pro.

Phạm vi kiểm chứng gồm hai lớp: (1) **lệnh cầu nối** backend gửi đi (`build_furniture` + spec); (2) **các lời gọi SketchUp API** mà extension sẽ thực hiện với lệnh đó (tạo group, tạo tấm, đùn, dời, gán vật liệu, mở/đóng bước Undo), ghi lại bằng SketchUp giả lập.

| # | Given | When | Then |
|---|---|---|---|
| AS-0.1 | Cầu nối giả lập đang chạy, web chạy | Dựng một món từ thông số đã xem trước | Cầu nối giả lập ghi lại lệnh nhận được; spec trong lệnh **trùng** spec đã xem trước (sau khi điền mặc định và kiểm tra) |
| AS-0.2 | Như trên | Mở nhật ký của lần dựng đó | Thấy danh sách lời gọi SketchUp API theo thứ tự, mọi số đo đổi ra **mm**: mỗi tấm có tên, vai trò, vị trí, kích thước, vật liệu |
| AS-0.3 | Nhật ký một lần dựng | Chạy đối chiếu tự động | Mỗi tấm trong nhật ký khớp đúng một dòng của bảng xem trước (tên, vị trí, kích thước, vật liệu), sai lệch ≤ 0,5 mm; không thiếu, không thừa tấm |
| AS-0.4 | Nhật ký một lần dựng | Kiểm tra bước Undo | Đúng **một** cặp mở/đóng bước Undo bao toàn bộ lần dựng; lỗi giữa chừng thì bước đó bị huỷ |
| AS-0.5 | Mỗi loại nội thất (5 cũ + 4 mới ở US-5) với thông số mặc định và ít nhất một thông số biên | Chạy bộ test | Đối chiếu AS-0.3 và AS-0.4 đều đạt |
| AS-0.6 | Cầu nối tắt / sai token / không có model | Bấm dựng | Thông báo lỗi rõ ràng bằng tiếng Việt, web không treo |

### US-1 (P0) – Bảng cắt ván và bảng kê vật tư
**Là** người thiết kế, **tôi muốn** có bảng cắt ván và bảng vật tư cho món đồ đang thiết kế **để** báo giá và giao xưởng cắt mà không phải đo lại.

| # | Given | When | Then |
|---|---|---|---|
| AS-1.1 | Đã có thông số một tủ hợp lệ | Mở bảng cắt ván | Mỗi dòng: tên tấm, vật liệu, dày, dài, rộng, số lượng, cạnh dán chỉ. Tấm trùng vai trò + vật liệu + kích thước + cách dán cạnh được gộp, tên theo vai trò (vd "Hông × 2") |
| AS-1.2 | Như trên | Xem phần tổng hợp | Thấy tổng m² ván theo từng vật liệu + độ dày, tổng mét dài chỉ dán cạnh; mặt bàn (nếu có) ghi riêng "Mặt bàn dài × sâu" |
| AS-1.3 | Như trên | Bấm xuất CSV / Excel | Tải được file; mở bằng Excel và Google Sheets, tiếng Việt không lỗi font |
| AS-1.4 | Đổi thông số (vd rộng 1200 → 1500) | Mở lại bảng | Bảng cập nhật theo thông số mới, không cần dựng lại |
| AS-1.5 | Thiết kế đã lưu | Mở thiết kế | Xem và xuất được bảng của thiết kế đó |
| AS-1.6 | Giường | Mở bảng cắt | Có các chi tiết giường; khối nệm **không** nằm trong bảng |
| AS-1.7 | Mọi tấm | Mở bảng cắt | "Dài" là chiều lớn hơn của tấm, cắt theo **chiều dọc khổ ván** (vd khổ 1220 × 2440 thì "dài" nằm dọc cạnh 2440) |
| AS-1.8 | Một tấm dài hơn chiều dọc khổ ván hoặc rộng hơn chiều ngang khổ | Mở bảng cắt | Dòng đó bị đánh dấu cảnh báo "vượt khổ ván", kèm khổ ván của vật liệu |

### US-2 (P0) – Thông số riêng của từng xưởng
**Là** người thiết kế, **tôi muốn** mỗi xưởng có bộ thông số sản xuất riêng **để** thiết kế, bảng cắt và gợi ý của AI theo đúng thói quen của xưởng đang làm.

| # | Given | When | Then |
|---|---|---|---|
| AS-2.1 | Lần đầu mở | Mở trang xưởng | Có sẵn **một xưởng mặc định** với thông số mặc định (mục 6) và đang được chọn |
| AS-2.2 | Có xưởng mặc định | Tạo xưởng mới "Xưởng A", đổi khe hở cánh 4 mm, vật liệu chỉ MDF lõi xanh 17 mm | Lưu được; xưởng mặc định không đổi |
| AS-2.3 | Có 2 xưởng | Chọn "Xưởng A" làm xưởng đang dùng | Thiết kế mới, bảng cắt, gợi ý của AI dùng thông số Xưởng A; giao diện luôn hiện tên xưởng đang dùng |
| AS-2.4 | Đang dùng Xưởng A (khe hở 4 mm) | Tạo tủ có cánh | Kích thước cánh trong bảng cắt và trong lệnh dựng phản ánh khe hở 4 mm |
| AS-2.5 | Danh sách vật liệu của xưởng có MDF thường và MDF lõi xanh | Mô tả "tủ bếp chống ẩm" | AI chọn MDF lõi xanh; độ dày lấy theo vật liệu đó |
| AS-2.6 | Như trên | Mô tả vật liệu không có trong danh sách (vd "gỗ sồi") | AI dùng vật liệu mặc định của xưởng và nói rõ "xưởng không có X, dùng Y" |
| AS-2.7 | Thiết kế tạo ở Xưởng A, sau đó sửa thông số Xưởng A hoặc chuyển sang xưởng khác | Mở lại thiết kế đó | Thiết kế vẫn ghi thuộc Xưởng A; bảng cắt và lệnh dựng **giữ nguyên** theo thông số lúc tạo |
| AS-2.8 | Nhập giá trị vô lý (dày 0, âm, > 50 mm; khổ ván ≤ 0) hoặc tên xưởng trùng | Lưu | Bị từ chối, báo rõ trường nào |
| AS-2.9 | Xưởng đã có thiết kế | Xoá xưởng | Không cho xoá khi còn thiết kế/mẫu thuộc xưởng (hoặc phải xác nhận chuyển sang xưởng khác); không xoá được xưởng cuối cùng |

### US-3 (P1) – Cấu tạo chi tiết hơn
**Là** người thiết kế, **tôi muốn** hộc kéo có hộp đầy đủ và tủ có phụ kiện **để** bảng cắt và bảng vật tư đủ cho sản xuất.

| # | Given | When | Then |
|---|---|---|---|
| AS-3.1 | Tủ có hộc kéo | Xem trước / dựng | Mỗi hộc có mặt, 2 thành, hậu, đáy; hộp lọt lòng khoang trừ khe ray |
| AS-3.2 | Như trên | Mở bảng vật tư | Có ray (theo cặp, chiều dài theo chiều sâu tủ), tay nắm theo số mặt hộc |
| AS-3.3 | Tủ có cánh | Mở bảng vật tư | Có bản lề (số lượng theo chiều cao cánh), tay nắm theo số cánh |
| AS-3.4 | Có phụ kiện | Mở bảng cắt | Phụ kiện nằm ở bảng vật tư, **không** nằm trong bảng cắt ván; lệnh dựng không bắt buộc dựng hình phụ kiện |

### US-4 (P1) – Thư viện mẫu
**Là** người thiết kế, **tôi muốn** lưu thiết kế thành mẫu và áp mẫu cho đơn mới **để** khỏi mô tả lại những món làm thường xuyên.

| # | Given | When | Then |
|---|---|---|---|
| AS-4.1 | Đang có một thiết kế | Bấm "Lưu thành mẫu", đặt tên | Mẫu xuất hiện trong thư viện mẫu **của xưởng chứa thiết kế** (thường là xưởng đang dùng — FR-18, chủ dự án duyệt 2026-12-18), tách khỏi danh sách thiết kế thường |
| AS-4.2 | Có vài mẫu ở 2 xưởng | Mở thư viện, lọc theo loại hoặc gõ tên | Mặc định chỉ hiện mẫu của xưởng đang dùng và khớp bộ lọc |
| AS-4.3 | Chọn một mẫu | "Dùng mẫu này", đổi chiều rộng | Tạo thiết kế mới; mẫu gốc không đổi; bố cục khoang giữ tỉ lệ |
| AS-4.4 | Chọn một mẫu | Chat "như mẫu này nhưng 4 cánh" | AI sửa dựa trên mẫu, tạo thiết kế mới |
| AS-4.5 | Có một mẫu | Đổi tên / xoá | Thư viện cập nhật; thiết kế đã tạo từ mẫu không bị ảnh hưởng |

### US-5 (P1) – Thêm loại nội thất
**Là** người thiết kế, **tôi muốn** tạo được tủ giày, bàn học, tủ đầu giường, giường có ngăn kéo **để** phủ thêm các món xưởng hay nhận.

| # | Given | When | Then |
|---|---|---|---|
| AS-5.1 | – | "tủ giày 1m, cao 1m, 4 tầng" | AI nhận đúng loại; xem trước, bảng cắt và lệnh dựng đầy đủ |
| AS-5.2 | – | "bàn học 1m2 có 1 hộc kéo" | Mặt bàn, 2 hông ván, hộc kéo theo US-3 |
| AS-5.3 | – | "tủ đầu giường 2 hộc" | Có mặc định hợp lý, dựng được |
| AS-5.4 | – | "giường 1m6 có 2 ngăn kéo" | 2 ngăn kéo ở hai bên, phía chân giường, không chạm thanh đỡ |
| AS-5.5 | Thông số vô lý cho loại mới | Xem trước | Báo lỗi ràng buộc rõ ràng như các loại cũ |

### US-6 (P1, làm ngay sau US-2) – Gợi ý phương án theo kích thước phòng
**Là** người thiết kế, **tôi muốn** nhập kích thước chỗ đặt (chiều dài tường, chiều cao trần, chiều sâu tối đa) và nhận vài phương án bố trí để chọn **để** chốt thiết kế với khách trước, rồi mới chốt kích thước và dựng trong SketchUp.

| # | Given | When | Then |
|---|---|---|---|
| AS-6.1 | Đang dùng một xưởng | Nhập "tủ áo cho tường 2m4, trần 2m7, sâu tối đa 60 phân" | Thấy **3 phương án** khác nhau về bố cục (số khoang, cánh, hộc kéo, đợt), mỗi phương án có tên, một dòng lý do, hình chiếu đứng và kích thước tổng |
| AS-6.2 | Như trên | Xem các phương án | Mọi phương án nằm trong kích thước đã nhập và hợp lệ theo ràng buộc; phương án không hợp lệ không được hiện |
| AS-6.3 | Có 3 phương án | Chọn một phương án | Phương án đó thành thiết kế đang làm (xem trước, bảng cắt, sửa thông số được); các phương án còn lại không lưu |
| AS-6.4 | Đã chọn phương án | Sửa kích thước rồi bấm dựng | Chỉ lúc này mới gửi lệnh sang SketchUp; trước khi chọn không có lệnh dựng nào được gửi |
| AS-6.5 | Kích thước phòng quá nhỏ cho loại đồ (vd tường 300 cho tủ áo) | Xin phương án | Báo rõ vì sao không gợi ý được, không treo giao diện |

## 3. Yêu cầu chức năng

**Kiểm chứng lệnh dựng (US-0)**
* **FR-01** Cầu nối giả lập ghi **nhật ký mỗi lần dựng**: lệnh nhận được và chuỗi lời gọi SketchUp API tương ứng, số đo bằng mm. Nhật ký xem được dạng dễ đọc và lưu thành file.
* **FR-02** Có **đối chiếu tự động** giữa nhật ký và bảng xem trước (tấm, vị trí, kích thước, vật liệu, một bước Undo), chạy trong `make test` cho mọi loại nội thất.
* **FR-03** Lỗi kết nối cầu nối được báo bằng tiếng Việt, không làm treo giao diện.
* **FR-04** Giới hạn đã biết được ghi rõ trong tài liệu: SketchUp giả lập không chứng minh được hình dựng ra trong SketchUp thật (hướng mặt, đơn vị nội bộ, khác biệt phiên bản). Danh sách kiểm tra tay khi có SketchUp Pro được lưu sẵn.

**Bảng cắt ván và vật tư (US-1)**
* **FR-05** Bảng cắt ván tính **từ thông số**, không cần SketchUp; xem được ngay sau khi xem trước.
* **FR-06** Mỗi dòng: tên theo vai trò, vật liệu, dày, dài, rộng, số lượng, cạnh dán chỉ. Gộp khi trùng vai trò + vật liệu + kích thước + cách dán cạnh.
* **FR-07** Quy ước chiều: "dài" là chiều lớn hơn của tấm, cắt theo **chiều dọc khổ ván** của vật liệu. Tấm vượt khổ ván được cảnh báo. (Ván phổ biến cho CNC là MDF, không có vân gỗ thật nên không cần quy tắc vân theo từng tấm.)
* **FR-08** Tổng hợp: m² ván theo vật liệu + độ dày, mét dài chỉ dán cạnh.
* **FR-09** Xuất **CSV (UTF-8)** và **Excel (.xlsx)**, cột chuẩn, chưa theo phần mềm xếp tấm nào.
* **FR-10** Không đưa vào bảng cắt: khối chỉ để xem (nệm), mặt đá tủ bếp (ghi riêng ở vật tư), gỗ thanh của giường (thanh đỡ, nan, đà, chân — liệt kê riêng mục "Gỗ thanh"), phụ kiện. **Mặt bàn học bằng ván vẫn vào bảng cắt.**

**Thông số riêng của từng xưởng (US-2)**
* **FR-11** Quản lý **nhiều xưởng**: thêm, sửa, đổi tên, xoá (có ràng buộc AS-2.9), chọn xưởng đang dùng. Không có đăng nhập; chọn xưởng là chọn hồ sơ cấu hình.
* **FR-12** Mỗi xưởng có: tên; danh sách vật liệu (tên, màu, độ dày, khổ ván dài × rộng, một vật liệu mặc định, ghi chú công dụng — vd "chống ẩm"); độ dày hậu mặc định; khe hở cánh; khe ray hộc kéo; chiều dài ray hộc kéo; quy ước dán cạnh.
* **FR-13** Thông số của xưởng đang dùng là mặc định cho thiết kế mới, cho bảng cắt, và được đưa vào hướng dẫn cho AI (gồm danh sách vật liệu và công dụng).
* **FR-14** Mỗi thiết kế ghi **thuộc xưởng nào** và **chép** các thông số ảnh hưởng tới kích thước và bảng cắt lúc tạo; sửa thông số xưởng hoặc đổi xưởng đang dùng không làm đổi thiết kế cũ.
* **FR-15** Giá trị thông số được kiểm tra hợp lệ trước khi lưu; tên xưởng không trùng.
* **FR-15b** Thiết kế lưu trước giai đoạn 2 (thiếu trường mới) được gán vào xưởng mặc định, nhận thông số của xưởng mặc định (khe hở cánh 3 mm như trước), và vẫn mở, xem trước, dựng, ra bảng cắt với kích thước không đổi.

**Cấu tạo (US-3)**
* **FR-16** Hộc kéo sinh đủ mặt, 2 thành, hậu, đáy.
* **FR-17** Phụ kiện (bản lề, ray, tay nắm) tính số lượng theo quy tắc cố định, nằm trong bảng vật tư.

**Thư viện mẫu (US-4)**
* **FR-18** Lưu thiết kế thành mẫu **thuộc xưởng của thiết kế được lưu** (thường là xưởng đang dùng; nếu thiết kế thuộc xưởng khác thì mẫu vào xưởng đó, không vào xưởng đang dùng — chủ dự án duyệt 2026-12-18); liệt kê, lọc theo loại, tìm theo tên, đổi tên, xoá mẫu. Sửa nội dung mẫu: ngoài phạm vi (lưu mẫu mới thay thế).
* **FR-19** Dùng mẫu tạo ra thiết kế mới, độc lập với mẫu.

**Loại nội thất mới (US-5)**
* **FR-20** Thêm 4 loại: tủ giày, bàn học (hông ván), tủ đầu giường, giường có ngăn kéo hai bên phía chân giường (người dùng chọn 1–4 ngăn, tối đa 2 ngăn mỗi bên; mặc định 2) — mỗi loại có mặc định, ràng buộc, xem trước, lệnh dựng, bảng cắt.
* **FR-21** Danh sách loại trên giao diện tự cập nhật.

**Gợi ý phương án (US-6)**
* **FR-22** Nhập kích thước chỗ đặt: chiều dài tường (bắt buộc), chiều cao trần, chiều sâu tối đa (tuỳ chọn), kèm mô tả bằng lời.
* **FR-23** AI trả về 2–3 phương án hợp lệ theo thông số xưởng đang dùng và nằm trong kích thước phòng; mỗi phương án có tên, lý do ngắn, hình chiếu và kích thước tổng.
* **FR-24** Chọn một phương án thì nó thành thiết kế đang làm; chưa chọn thì không lưu và không gửi lệnh dựng.

## 4. Ngoài phạm vi (giai đoạn 2)

**Chạy và kiểm tra trên SketchUp Pro thật** (để khi có máy; danh sách kiểm tra tay có sẵn theo FR-04) · xem trước 3D trên web · chụp viewport gửi lại AI · xuất .skp/.dae từ web · bản vẽ 2D LayOut · MCP server riêng · tối ưu xếp tấm trên khổ ván · báo giá tiền · sửa dán cạnh từng tấm · đăng nhập / phân quyền / chia sẻ xưởng giữa nhiều máy · ván có vân gỗ (MFC, veneer) và quy tắc vân theo từng tấm · triển khai lên server · Dynamic Components.

## 5. Tiêu chí thành công (đo được)

* 9 loại nội thất (5 cũ + 4 mới): đối chiếu tự động nhật ký lệnh ↔ bảng xem trước đạt 100%, sai lệch ≤ 0,5 mm, đúng một bước Undo mỗi lần dựng.
* Bảng cắt đúng theo kiểm tra tự động: số tấm, m², mét chỉ khớp với danh sách tấm; kích thước cánh và hộp hộc kéo đúng công thức khe hở / ray của xưởng. Chủ dự án duyệt bằng mắt bảng cắt của một tủ áo 3 cánh 2 hộc kéo trên giao diện. (Không có file số liệu chuẩn vì kích thước mỗi đơn theo phòng thực tế — chốt 2026-12-09.)
* Từ câu mô tả đến file bảng cắt: ≤ 3 thao tác sau khi AI trả lời.
* Nhập kích thước phòng → có 3 phương án hợp lệ để chọn trong một lần hỏi AI (US-6).
* Hai xưởng khác khe hở cánh cho ra kích thước cánh khác nhau với cùng một mô tả; thiết kế cũ giữ nguyên khi sửa xưởng (AS-2.4, AS-2.7).
* `make test` xanh; mỗi FR có ít nhất một test tự động. Ngoại lệ: FR-04 là tài liệu (kiểm khi review PR); phần giao diện của FR-03 kiểm bằng playwright.

## 6. Đã làm rõ (2026-12-08)

* Người dùng chính: **chủ xưởng / thợ**; bảng cắt để gửi đi cắt và tính vật tư.
* Định dạng xuất: **CSV UTF-8 + Excel (.xlsx)** cột chuẩn.
* Dán cạnh mặc định: **cạnh lộ ra ngoài** — cạnh trước của hông, nóc, đáy, đợt, vách; 4 cạnh của cánh và mặt hộc kéo. Hậu, đáy và thành hộp hộc kéo không dán. Sửa được trong thông số xưởng, chưa sửa từng tấm.
* **Mỗi xưởng một cấu hình riêng** (nhiều hồ sơ xưởng, chọn xưởng đang dùng; mẫu thuộc từng xưởng).
* **Vật liệu mặc định của xưởng mới**: MDF thường 17 mm và **MDF lõi xanh chống ẩm** 17 mm (dùng cho tủ bếp, nơi ẩm), khổ 1220 × 2440; hậu MDF 6 mm; khe hở cánh **3 mm** (như code hiện tại, sửa được theo từng xưởng — chốt 2026-12-09); khe ray 13 mm mỗi bên; **chiều dài ray 350 mm** (sửa được theo từng xưởng — chốt 2026-12-09); dán cạnh lộ ra ngoài. **Cắt theo chiều dọc khổ ván.**
* **Chưa có SketchUp Pro**: vẫn làm đủ tính năng; kiểm chứng bằng nhật ký lệnh của cầu nối giả lập (US-0). Chạy thật để sau.

## 7. Kết quả ba-spec-review lượt 1

| # | Vấn đề | Xử lý |
|---|---|---|
| 1 | US-0 cần SketchUp Pro, chưa có | Đổi US-0 thành kiểm chứng lệnh bằng cầu nối giả lập; chạy thật ra ngoài phạm vi (FR-01–04) |
| 2 | Thông số xưởng: mâu thuẫn với thiết kế cũ; mỗi xưởng khác nhau | Nhiều xưởng, thiết kế gắn xưởng + chép thông số (FR-11–15b, AS-2.1–2.9) |
| 3 | Phụ kiện ở P0 nhưng thuộc US-3 (P1) | Bỏ phụ kiện khỏi US-1 (AS-1.2, FR-08, FR-10) |
| 4 | Thiết kế cũ thiếu trường mới | FR-15 |
| 5 | Vật liệu không có trong danh sách | AS-2.6 |
| 6 | Chiều vân từng tấm chưa rõ | Ván CNC phổ biến là MDF, cắt theo chiều dọc khổ ván; bỏ quy tắc vân (FR-07, AS-1.7, AS-1.8) |
| 7 | Quy tắc gộp tấm | FR-06, AS-1.1 |
| 8 | Mặt bàn trong bảng cắt? | Ghi riêng ở vật tư (FR-10, AS-1.2) |
| 9 | Bàn học, giường ngăn kéo mơ hồ | FR-20, AS-5.2, AS-5.4 |
| 10 | Chưa có số liệu chuẩn để nghiệm thu | Mục 5 |
| 11 | Mẫu thiếu đổi tên | FR-18, AS-4.5 |

---
*Ghi chú kỹ thuật — cho dev:*
- Đã có sẵn: `Core::Panel#cut_size`, bảng danh sách tấm trong `ui/src/components/PreviewPanel.tsx`, cột `designs.is_template` (chưa có giao diện), bảng `design_revisions`, `bin/fake_bridge.rb` (dùng đúng `CommandRouter` + `Server` của extension trên `extension/test/support/fake_sketchup.rb`).
- US-0: cho `fake_sketchup.rb` ghi lại lời gọi API (add_group, definitions.add, add_face, pushpull, add_instance + transformation, material, start/commit/abort_operation); `fake_bridge.rb` lưu nhật ký JSON + bản dễ đọc. Đối chiếu nên là test Ruby chạy builder thật trên SketchUp giả lập rồi so với `FurnitureFactory` (không cần mạng).
- Cut list là module Ruby thuần trong `extension/ai_cabinet/core/` để server và extension dùng chung. Panel cần thêm: cạnh lộ (dán chỉ), cờ "không cắt" (không cần hướng/vân — FR-07). Phụ kiện là danh sách riêng.
- Xưởng: bảng `workshops` mới (vật liệu lưu jsonb hoặc bảng con), `designs.workshop_id`; xưởng đang dùng lưu phía server (một máy, không đăng nhập). Spec thiết kế thêm phần thông số sản xuất (khe hở, khe ray, quy ước dán cạnh, khổ ván) — mở rộng `shared/schema`, Defaults, SpecValidator. Migration gán thiết kế cũ vào xưởng mặc định.
- Xuất .xlsx ở server (gem được phép trong `server/`, extension không dùng gem).
- Loại mới theo quy trình "Thêm loại nội thất" trong README.
