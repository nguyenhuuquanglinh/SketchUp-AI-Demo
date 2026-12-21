# Hướng dẫn sử dụng AI Furniture 1.0.0

Tài liệu cho người làm ở xưởng nội thất, không cần biết lập trình. Bạn mô tả món đồ bằng lời (ví dụ "tủ áo 3 cánh 1m5, khoang giữa 2 hộc kéo"). AI điền thông số, bạn xem trước 2D/3D, lấy bảng cắt ván và bản vẽ PDF, rồi dựng mô hình trong SketchUp. Mỗi tấm ván là một component.

> Phiên bản 1.0.0 mới được kiểm bằng **cầu nối giả lập** (thay SketchUp) và **Claude giả** trong test. Phần dựng, xuất file và chụp khung nhìn chưa được chạy trên SketchUp Pro thật. Xem mục [Giới hạn](#9-giới-hạn-của-bản-100).

Mục lục: [1. Cần chuẩn bị](#1-cần-chuẩn-bị) · [2. Cài đặt](#2-cài-đặt-làm-một-lần) · [3. Mở và kết nối](#3-mỗi-ngày-mở-chương-trình) · [4. Thiết kế một món](#4-thiết-kế-một-món-đồ) · [5. Sản xuất](#5-lấy-bảng-cắt-và-bản-vẽ) · [6. Làm việc với SketchUp](#6-làm-việc-với-sketchup) · [7. Dùng qua Claude Desktop / Claude Code](#7-dùng-qua-claude-desktop--claude-code-mcp) · [8. Xử lý sự cố](#8-xử-lý-sự-cố) · [9. Giới hạn](#9-giới-hạn-của-bản-100)

---

## 1. Cần chuẩn bị

| Thứ cần | Ghi chú |
|---|---|
| Máy **macOS** hoặc **Windows** | macOS là môi trường đã dùng khi phát triển. Trên Windows, các lệnh `make` cần chạy trong **WSL2** hoặc **Git Bash** có `make`. Chưa kiểm trên Windows. |
| **Docker Desktop** | Chạy cơ sở dữ liệu, máy chủ (API) và giao diện web. Phải mở Docker Desktop trước khi chạy lệnh. |
| **SketchUp Pro 2024 trở lên** (bản cài trên máy) | Chỉ cần khi **dựng mô hình**, **xuất file** và **chụp khung nhìn**. Bản SketchUp Free / Go (chạy trên web) không chạy được extension. Chưa có SketchUp vẫn dùng được mô tả bằng lời, xem trước, bảng cắt, bản vẽ PDF và lưu thiết kế. |
| **Khoá API Anthropic** (`ANTHROPIC_API_KEY`), không bắt buộc | Cần cho các việc có AI: mô tả bằng lời, gợi ý phương án, chụp và hỏi AI. Không có khoá thì vẫn nhập tay thông số, xem trước, lấy bảng cắt và bản vẽ được. |
| **Node 22.18 trở lên**, không bắt buộc | Chỉ cần nếu muốn dùng qua Claude Desktop / Claude Code ([mục 7](#7-dùng-qua-claude-desktop--claude-code-mcp)). |

Toàn bộ chương trình chạy trên máy của bạn. Mọi cổng chỉ mở cho chính máy này (`127.0.0.1`), máy khác trong mạng không truy cập được.

## 2. Cài đặt (làm một lần)

### 2.1 Chạy phần máy chủ và giao diện web

Mở Terminal trong thư mục dự án `AI-Thietke` rồi chạy:

```bash
make setup     # tạo file .env, sinh token cầu nối, tải và cài các thành phần (lần đầu mất vài phút)
```

Cuối lệnh, màn hình in ra **token cầu nối SketchUp**, một dãy ký tự dài. Muốn xem lại thì chạy `make token`.

Nếu dùng AI: mở file `.env` trong thư mục dự án và điền khoá vào dòng

```
ANTHROPIC_API_KEY=<khoá của bạn>
```

Không gửi file `.env` cho người khác và không đưa nó lên mạng, vì file này chứa khoá API và token.

Sau đó chạy:

```bash
make up        # bật cơ sở dữ liệu, máy chủ, giao diện web
```

Mở trình duyệt ở **http://localhost:5173**.

### 2.2 Cài extension vào SketchUp

1. Lấy file cài `ai_cabinet-1.0.0.rbz`. Nếu chưa có, chạy `make package` để tạo file trong thư mục `dist/`.
2. Mở SketchUp, vào **Window → Extension Manager → Install Extension**, chọn file `.rbz`, đồng ý cài.
3. Menu **Extensions → AI Furniture** xuất hiện. Thanh công cụ **AI Furniture** có thể chưa tự hiện (nút chưa có biểu tượng); nếu không thấy, bật trong **View → Toolbars**, hoặc chỉ dùng menu.

### 2.3 Dán token để SketchUp nhận lệnh

1. Trong SketchUp, vào **Extensions → AI Furniture → Cài đặt kết nối…**. Hộp thoại có 3 ô:
   - **Cổng cầu nối**: để nguyên `9876`, trừ khi đổi `SKETCHUP_PORT` trong `.env`.
   - **Token (SKETCHUP_BRIDGE_TOKEN trong .env)**: dán token lấy từ `make token`.
   - **URL giao diện web**: để nguyên `http://localhost:5173`, trừ khi đổi `WEB_PORT`.
2. Bấm OK. Hộp thoại báo "Đã lưu. Cầu nối: Đang chạy ở 127.0.0.1:9876".
3. Trên web, dòng trên cùng chuyển từ **SketchUp chưa kết nối** sang **SketchUp … đã kết nối · extension v1.0.0**. Nếu chưa đổi, bấm **Kiểm tra lại**.

**Token được lưu ở đâu.** Extension lưu cổng, token và URL trong phần cài đặt riêng của SketchUp (mục `AICabinet`). Extension không đọc file `.env` hay thư mục dự án, nên cài từ `.rbz` ở bất kỳ đâu cũng chạy được. Lần sau mở SketchUp, cầu nối tự bật nếu đã có token. Nếu chạy lại `make setup` trên máy mới, hoặc sửa `SKETCHUP_BRIDGE_TOKEN` trong `.env`, thì phải dán lại token mới.

Các mục khác trong menu **Extensions → AI Furniture**:

| Mục | Việc |
|---|---|
| **Mở giao diện trong SketchUp** | Mở giao diện web trong một cửa sổ của SketchUp. Nút trên thanh công cụ làm cùng việc này. |
| **Mở trong trình duyệt** | Mở giao diện web bằng trình duyệt mặc định |
| **Bật / tắt cầu nối** | Bật hoặc tắt việc nhận lệnh. Có dấu tick khi đang bật. |
| **Trạng thái cầu nối** | Báo cầu nối đang chạy ở cổng nào, hay đang tắt |

## 3. Mỗi ngày: mở chương trình

1. Mở **Docker Desktop**, chạy `make up` (nếu đã tắt máy hoặc đã chạy `make down`).
2. Mở **SketchUp**. Cầu nối tự bật.
3. Mở **http://localhost:5173**, hoặc trong SketchUp vào **Extensions → AI Furniture → Mở giao diện trong SketchUp**.

Cuối ngày có thể chạy `make down` để tắt máy chủ. Thiết kế đã lưu vẫn còn.

## 4. Thiết kế một món đồ

Hỗ trợ 9 loại: tủ quần áo, tủ bếp dưới, tủ bếp trên, kệ sách, tủ giày, tủ đầu giường, bàn học, giường, giường có ngăn kéo.

### 4.1 Mô tả bằng lời (cần khoá API)

![Ô mô tả bằng lời](images/01-mo-ta-bang-loi.png)

Gõ mô tả vào ô **Mô tả bằng lời** rồi bấm **Gửi cho AI (⌘/Ctrl + Enter)**. Có thể bấm một câu mẫu có sẵn để thử. Muốn sửa tiếp thì gửi thêm câu khác, ví dụ "thêm 1 hộc kéo".

### 4.2 Gợi ý phương án theo kích thước phòng (cần khoá API)

![Gợi ý phương án theo phòng](images/02-goi-y-phuong-an.png)

Dùng khi muốn chốt bố cục với khách trước:

1. Nhập **Tường dài (mm)** (bắt buộc). **Trần cao (mm)** và **Sâu tối đa (mm)** không bắt buộc.
2. Bấm **Gợi ý phương án**. AI đưa tối đa 3 phương án vừa chỗ đặt, dùng vật liệu của xưởng đang chọn.
3. Bấm **Chọn** ở phương án ưng ý. Phương án đó thành bản nháp mới, chưa lưu. Gợi ý không tự lưu và không tự dựng gì.

### 4.3 Sửa thông số bằng tay

![Khung Thông số](images/03-thong-so.png)

Khung **Thông số** có loại, tên, vật liệu của xưởng, kích thước tủ (rộng, cao, sâu, len chân, mặt bàn) và từng khoang (tỉ lệ rộng, đợt, cánh, hộc kéo, cao hộc). Bấm **+ Thêm khoang** để chia thêm khoang. Không có khoá API vẫn làm được phần này.

Thông số sai (ví dụ tủ quá nông cho hộc kéo) thì khung Xem trước báo **Spec chưa hợp lệ** kèm lý do. Nút **Dựng trong SketchUp** bị khoá cho tới khi sửa xong.

### 4.4 Xem trước 2D và 3D

![Xem trước 2D](images/04-xem-truoc-2d.png)

Tab **Hình chiếu & chi tiết** hiện hình nhìn từ phía trước, kích thước bao và danh sách chi tiết.

![Xem trước 3D](images/05-xem-truoc-3d.png)

Tab **3D** dựng món đồ ngay trên web, không cần SketchUp:

- kéo chuột để xoay;
- lăn chuột để phóng to;
- chuột phải, hoặc Shift + kéo, để dời;
- **Đặt lại góc nhìn** để về góc nhìn ban đầu;
- rê chuột vào một tấm để xem tên và kích thước tấm đó.

### 4.5 Lưu, lưu thành mẫu, thiết kế mới

- **Lưu**: lưu thiết kế vào danh sách **Thiết kế đã lưu** ở cột trái. Mỗi lần lưu thành một bản trong lịch sử, có thể khôi phục bản cũ.
- **Lưu thành mẫu**: đặt tên rồi bấm **Lưu mẫu**. Mẫu vào **Thư viện mẫu** ở cột trái. Có thể lọc mẫu theo xưởng và loại, hoặc tìm theo tên. Mở một mẫu rồi **Dùng mẫu này** để tạo thiết kế mới từ mẫu; mẫu gốc không đổi.
- **+ Thiết kế mới**: bắt đầu bản nháp trống.

### 4.6 Thông số xưởng

Thanh trên cùng có ô **Xưởng:** để chọn xưởng đang dùng. Bấm **Quản lý xưởng** để tạo, sửa hoặc xoá xưởng. Mỗi xưởng có:

- danh sách vật liệu (đúng một vật liệu mặc định);
- độ dày ván, khổ ván, màu;
- dày hậu, khe hở cánh, khe ray hộc kéo, chiều dài ray.

Quy tắc khi dùng xưởng:

- Thiết kế mới, xem trước và bảng cắt dùng thông số của xưởng đang chọn.
- Thiết kế đã lưu giữ nguyên thông số lúc tạo. Sửa xưởng sau đó không làm đổi bảng cắt của thiết kế cũ.
- AI chỉ chọn vật liệu có trong xưởng. Đồ đặt nơi ẩm, như tủ bếp, được chọn vật liệu ghi chú "chống ẩm".

Xưởng mặc định có hai vật liệu: "MDF thường" và "MDF lõi xanh" (chống ẩm), dày 17 mm, khổ 2440 × 1220 mm.

## 5. Lấy bảng cắt và bản vẽ

![Bảng cắt](images/06-bang-cat.png)

Tab **Bảng cắt** trong khung Xem trước có:

- **Danh sách tấm cần cắt**: dài, rộng, dày, số lượng, dán cạnh. Tấm giống nhau được gộp. Tấm vượt khổ ván được tô đỏ.
- **Tổng hợp**: diện tích theo vật liệu và tổng chỉ dán cạnh.
- **Phụ kiện**: bản lề, ray hộc kéo, tay nắm. Phần này không nằm trong bảng cắt ván.
- **Tải CSV** / **Tải Excel**: tải bảng cắt để đưa cho thợ hoặc máy cắt. File CSV dùng dấu chấm thập phân.
- **Tải bản vẽ PDF**: chọn khổ **A3 ngang** (mặc định) hoặc **A4 ngang** rồi bấm tải. Trang 1 có hình chiếu đứng, cạnh, bằng, kèm kích thước và khung tên. Các trang sau là bảng cắt và phụ kiện. Không cần SketchUp.

Quy ước dán cạnh: dán cạnh trước của hông, nóc, đáy, đợt, vách; dán 4 cạnh cánh và mặt hộc; dán 1 cạnh dài của len chân; không dán hậu.

## 6. Làm việc với SketchUp

Phần này cần SketchUp đang mở và web báo **đã kết nối**.

### 6.1 Dựng mô hình

Bấm **Dựng trong SketchUp**. Món đồ được thêm vào model đang mở, mỗi tấm là một component có tên và vật liệu riêng. Nhấn **Undo** (Cmd/Ctrl + Z) một lần để gỡ cả món. Danh sách **Đã dựng trong SketchUp** ở cột trái liệt kê các món đã dựng và cho phép xoá từng món.

### 6.2 Xuất file

Trong khung Xem trước có ba nút. Cả ba đều lấy **toàn bộ model đang mở** trong SketchUp, nên phải dựng món đồ trước:

- **Xuất .skp**: bản sao file SketchUp. File đang mở vẫn giữ nguyên chỗ lưu cũ.
- **Xuất .dae**: file COLLADA, mở được bằng phần mềm 3D khác. File không kèm texture, chỉ có màu.
- **Xuất ảnh**: ảnh PNG 1920 × 1080 của khung nhìn hiện tại.

File tải thẳng về trình duyệt. Một bản sao được giữ trong thư mục `Documents/AI-Furniture/exports/` của bạn. Thư mục này không tự dọn, thỉnh thoảng nên xoá bớt.

### 6.3 Chụp và hỏi AI (cần khoá API)

![Chụp và hỏi AI](images/07-chup-va-hoi-ai.png)

1. Xoay khung nhìn trong SketchUp tới góc muốn hỏi.
2. Ghi chú (không bắt buộc, tối đa 500 ký tự), ví dụ "tủ trông thấp so với trần".
3. Bấm **Chụp và hỏi AI**. AI xem ảnh và thiết kế đang mở, rồi đề xuất thông số mới kèm giải thích.
4. Bấm **Áp dụng** để nạp đề xuất vào form, hoặc **Bỏ qua**. Áp dụng không tự lưu hay tự dựng; bạn kiểm tra rồi mới bấm Lưu hoặc Dựng.

Mỗi 10 giây chỉ hỏi được một lần. Nếu lần chụp bị lỗi (chưa kết nối, model trống) thì lần đó không tính, sửa xong thử lại được ngay.

## 7. Dùng qua Claude Desktop / Claude Code (MCP)

Có thể làm việc bằng hội thoại với Claude: "xem trước tủ áo 1m6", "dựng thử rồi chụp cho tôi xem", "lấy bản vẽ PDF thiết kế số 3".

1. Cài Node 22.18 trở lên. Chạy `make up` để máy chủ đang chạy.
2. Chạy `make mcp-install`. Lệnh này cài và in ra đoạn cấu hình. Muốn in lại cấu hình thì chạy `make mcp-config`.
3. **Claude Desktop**: vào **Settings → Developer → Edit Config**, gộp đoạn JSON vừa in vào file cấu hình, rồi thoát hẳn và mở lại Claude Desktop.
4. **Claude Code**: chạy lệnh `claude mcp add …` vừa in ra.

Claude dùng được 11 công cụ:

| Công cụ | Việc |
|---|---|
| `list_furniture_types` | Xem các loại nội thất |
| `preview_design` | Xem trước một thiết kế |
| `list_designs`, `get_design` | Xem thiết kế đã lưu |
| `sketchup_status` | Kiểm tra SketchUp đã kết nối chưa |
| `build_in_sketchup` | Dựng một món trong SketchUp |
| `list_sketchup_furniture` | Liệt kê các món đã dựng |
| `delete_sketchup_furniture` | Xoá một món đã dựng. Claude sẽ hỏi bạn xác nhận trước. |
| `export_model` | Xuất file .skp / .dae / ảnh |
| `capture_view` | Chụp khung nhìn SketchUp |
| `get_drawing_pdf` | Lấy bản vẽ PDF |

Claude chỉ gọi máy chủ trên chính máy này và đi qua cùng các bước kiểm tra như web.

## 8. Xử lý sự cố

| Hiện tượng | Cách xử lý |
|---|---|
| Web báo **SketchUp chưa kết nối — SketchUp chưa mở hoặc cầu nối chưa bật** | Mở SketchUp. Vào **Extensions → AI Furniture → Trạng thái cầu nối**; nếu "Đang tắt" thì bấm **Bật / tắt cầu nối**. Sau đó bấm **Kiểm tra lại** trên web. |
| SketchUp báo **Chưa có token. Vào Extensions → AI Furniture → Cài đặt kết nối…** | Chạy `make token` và dán token vào **Cài đặt kết nối…** ([mục 2.3](#23-dán-token-để-sketchup-nhận-lệnh)). |
| Web báo **Token không khớp: dán SKETCHUP_BRIDGE_TOKEN (trong .env) vào Extensions → AI Furniture → Cài đặt kết nối** | Token trong SketchUp khác token trong `.env`, thường do đã chạy `make setup` lại hoặc sửa `.env`. Chạy `make token`, dán lại, bấm OK. |
| SketchUp báo **Không mở được cổng 9876: …** | Có chương trình khác đang dùng cổng 9876, ví dụ một cửa sổ SketchUp khác hay `make bridge-fake` còn chạy. Tắt chương trình đó, hoặc đổi cổng: sửa **Cổng cầu nối** trong **Cài đặt kết nối…** và sửa `SKETCHUP_PORT` trong `.env` cho giống nhau, rồi chạy `make restart`. |
| `make up` báo cổng đã bị dùng (`port is already allocated`) | Đổi `WEB_PORT` (mặc định 5173), `API_PORT` (4567) hoặc `DB_PORT` (55432) trong `.env` rồi chạy `make up`. Nếu đổi `WEB_PORT`, sửa luôn **URL giao diện web** trong **Cài đặt kết nối…**. |
| Web báo **Chưa cấu hình Claude: điền ANTHROPIC_API_KEY trong .env…** | Điền khoá vào `.env`, rồi chạy `make restart`. Các việc không cần AI vẫn dùng bình thường. |
| Xuất file hoặc chụp báo **Model chưa có món nội thất nào: bấm "Dựng trong SketchUp" trước** | Model đang mở chưa có món nào do AI Furniture dựng. Dựng một món rồi thử lại. |
| Báo **Vừa hỏi AI xong, đợi N giây rồi thử lại** | Mỗi 10 giây chỉ hỏi AI được một lần. Đợi hết thời gian rồi bấm lại. |
| Báo **cabinet.depth = … quá nông cho hộc kéo: ray ngắn nhất 250 mm cần lòng sâu >= 260 mm** (giường thì báo `bed.mattress_width … quá hẹp cho hộc kéo`) | Ray ngắn nhất là 250 mm, nên tủ phải đủ sâu. Tăng **Sâu** tới con số ghi trong ngoặc, hoặc bỏ hộc kéo ở khoang đó. |
| Ghi chú **Ray X mm không vừa lòng …, dùng ray Y mm** | Không phải lỗi. Tủ nông hơn ray của xưởng nên chương trình tự chọn ray ngắn hơn cho vừa. |
| Tải file báo **lớn hơn 20 MiB** | File quá lớn để gửi qua cầu nối. Lấy bản sao trong `Documents/AI-Furniture/exports/` theo đường dẫn ghi trong thông báo. |
| Trang web không mở được | Kiểm tra Docker Desktop đang chạy, rồi chạy `make up`. Xem lỗi bằng `make logs s=api` hoặc `make logs s=web`. |
| Tab **3D** báo lỗi WebGL | Trình duyệt hoặc máy không bật được WebGL. Thử trình duyệt khác. Các tab khác vẫn dùng được. |

## 9. Giới hạn của bản 1.0.0

Những phần dưới đây **chỉ được kiểm bằng cầu nối giả lập** (`make bridge-fake`) và **Claude giả** trong test, **chưa chạy trên SketchUp Pro thật hay với khoá Claude thật**:

- cài `.rbz` qua Extension Manager, menu và cài đặt kết nối;
- dựng mô hình: kích thước đo bằng Tape Measure, hướng mặt ván, một bước Undo, tốc độ với món lớn;
- xuất `.skp` / `.dae` / ảnh: file thật có mở được không, có làm đổi file đang mở không;
- chụp khung nhìn và hỏi AI: ảnh thật, đề xuất của Claude thật, thời gian và chi phí mỗi lần hỏi;
- chạy trên Windows (đường dẫn `Documents`, lệnh `make`).

Danh sách việc cần kiểm tay khi có SketchUp Pro: [docs-AI/kiem-tra-tay-sketchup-pro.md](../docs-AI/kiem-tra-tay-sketchup-pro.md). Gặp lỗi khác thì ghi lại thông báo trên web, nội dung Ruby Console của SketchUp (**Window → Ruby Console**) và log `make logs s=api`.

Chưa làm trong bản này: xuất file LayOut (`.layout`), tự chia tấm vượt khổ ván, tối ưu xếp tấm trên khổ ván.
