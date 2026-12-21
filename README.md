# SketchUp-AI-Demo — AI Furniture

Mô tả nội thất bằng lời ("tủ áo 3 cánh 1m5, khoang giữa 2 hộc kéo") → Claude điền thông số → SketchUp dựng mô hình 3D, mỗi tấm ván là một component.

Hỗ trợ 9 loại nội thất:

| Nhãn | `type` | Ghi chú |
|---|---|---|
| Tủ quần áo | `wardrobe` | Nhiều khoang: cánh, đợt, hộc kéo |
| Tủ bếp dưới | `kitchen_base` | Có mặt bàn bếp (không vào bảng cắt) |
| Tủ bếp trên | `kitchen_wall` | Treo tường |
| Kệ sách | `bookshelf` | Nhiều khoang đợt |
| Giường | `bed` | Đầu, cuối, thành, thanh đỡ, nan |
| Tủ giày | `shoe_cabinet` | Mặc định sâu 350 (gợi ý 300–380, không chặn), 4 tầng, 2 cánh |
| Bàn học | `desk` | Mặt bàn vào bảng cắt, vách yếm, hộc treo bên phải 0–2 |
| Tủ đầu giường | `nightstand` | Mặc định 2 hộc kéo, không cánh |
| Giường có ngăn kéo | `bed_drawers` | Như giường, 1–4 ngăn kéo, tối đa 2 mỗi bên; mỗi ngăn có 2 vách ray để bắt ray |

**Người dùng ở xưởng:** đọc [Hướng dẫn sử dụng](docs/huong-dan-su-dung.md) (cài đặt, quy trình hằng ngày, xử lý sự cố). Thay đổi theo phiên bản: [CHANGELOG](CHANGELOG.md).

Tài liệu kỹ thuật: [01 – phân tích khả thi](docs-AI/01-phan-tich-kha-thi-ai-sketchup.md) · [03 – thiết kế Docker + cầu nối](docs-AI/03-thiet-ke-docker-bridge.md) · [04 – plan triển khai](docs-AI/04-plan-implement-docker-bridge.md) · [SketchUp Ruby API trong dự án](docs-AI/sketchup-ruby-api/README.md)

## Kiến trúc

```
Trình duyệt ──► web (Vite, :5173) ──/api──► api (Sinatra, :4567) ──► Claude API
                  [Docker]                    [Docker]  │   └──► db (Postgres 16)
                                                        │ TCP + token (host.docker.internal:9876)
                                                        ▼
                                     SketchUp Pro trên máy thật — extension ai_cabinet (cầu nối)
```

Ruby, Node và Postgres chạy trong Docker, nên máy không cần cài Ruby. Chỉ SketchUp chạy trên máy thật, vì Ruby API chỉ hoạt động bên trong SketchUp. Mọi cổng chỉ mở trên `127.0.0.1`. Cầu nối chỉ nhận lệnh có token và chỉ chạy các lệnh được khai báo sẵn, không có `eval`.

| Thư mục | Nội dung |
|---|---|
| `extension/` | SketchUp extension (Ruby, không dùng gem). `core/` là Ruby thuần, server dùng lại; `bridge/` là cầu nối TCP |
| `server/` | Backend Sinatra `/api/v1`: Claude, lưu thiết kế (Sequel + Postgres), chuyển lệnh sang SketchUp |
| `ui/` | React + Vite + TypeScript, chỉ gọi backend |
| `shared/schema/` | JSON schema `FurnitureSpec` dùng chung |
| `mcp/` | MCP server (stdio, Node) cho Claude Desktop / Claude Code, gọi API trên `127.0.0.1` |
| `containers/` | Dockerfile của api / web, script khởi tạo Postgres |

## Yêu cầu

- Docker Desktop
- SketchUp **Pro** desktop 2024 trở lên, để dựng mô hình. Bản Free / Go không chạy được extension. Chưa có SketchUp vẫn dùng được UI, AI và lưu thiết kế; khi đó dùng `make bridge-fake` để thử phần dựng.
- `ANTHROPIC_API_KEY` trong `.env`

## Bắt đầu

```bash
make setup     # tạo .env, sinh SKETCHUP_BRIDGE_TOKEN, build image, cài gem + npm, in token
# điền ANTHROPIC_API_KEY vào .env
make up        # http://localhost:5173
```

Cài extension vào SketchUp (mở SketchUp ít nhất một lần trước đó):

```bash
make link SKETCHUP_VERSION=2026    # symlink khi phát triển, hoặc:
make package                       # dist/ai_cabinet-<version>.rbz → Extension Manager → Install
```

Trong SketchUp, vào **Extensions → AI Furniture → Cài đặt kết nối…**, dán token lấy từ `make token`, rồi bật **Bật / tắt cầu nối**. Thanh trạng thái trên web sẽ chuyển sang "đã kết nối" và nút **Dựng trong SketchUp** bật lên.

Gói `.rbz` không phụ thuộc repo: extension lưu cổng / token / URL web bằng `Sketchup.write_default` (mục `AICabinet` trong cài đặt của SketchUp), không đọc `.env` hay đường dẫn dev; file xuất / ảnh chụp ghi vào `~/Documents/AI-Furniture/exports/`. `PackageTest` (trong `make test`) dựng gói vào thư mục tạm và kiểm: đủ file lúc nạp, mọi `require_relative` trỏ vào file có trong gói, không lọt test / file ẩn / tmp / log / tên giống bí mật, đúng version.

## Lệnh Makefile

| Lệnh | Việc |
|---|---|
| `make setup` | Tạo `.env`, sinh token (chỉ khi còn trống), build, cài phụ thuộc |
| `make up` / `down` / `restart` / `build` | Chạy / dừng / chạy lại / build lại image |
| `make logs s=api` | Xem log một service |
| `make api-connect` / `web-connect` / `db-connect` | Shell trong container, psql |
| `make db-migrate` / `db-reset` | Migration (dev + test) / tạo lại DB dev |
| `make test` | Test extension + server trên Ruby 3.2 (Docker), typecheck + vitest của UI và MCP server |
| `make token` | In token cầu nối |
| `make package` | Đóng gói `dist/ai_cabinet-<version>.rbz` (version lấy từ `extension/ai_cabinet/version.rb`; danh sách file do `bin/package_files.rb` quyết định, `ruby bin/package_files.rb` để xem) |
| `make link SKETCHUP_VERSION=2026` | Symlink extension vào thư mục Plugins |
| `make bridge-fake` | Cầu nối giả lập trên máy thật, thay SketchUp khi thử (dùng Ruby của máy) |
| `make verify-log` | Đối chiếu nhật ký dựng trong `tmp/bridge-logs/` với kích thước kỳ vọng |
| `make check-core-syntax` | Kiểm cú pháp toàn bộ extension (mọi file trong `.rbz`) bằng Ruby 2.6 hệ thống (chạy riêng, không nằm trong `make test`) |
| `make mcp-install` / `make mcp-config` | Cài MCP server trên máy thật / in cấu hình Claude Desktop và lệnh `claude mcp add` |

Kiểm tra nhanh:

```bash
curl -s localhost:4567/api/v1/health    # sketchup.connected, db.connected
```

## Kiểm chứng lệnh dựng

Chưa có SketchUp vẫn kiểm được lệnh dựng:

1. `make bridge-fake` chạy cầu nối giả lập.
2. Dựng món từ web như bình thường.
3. Xem `tmp/bridge-logs/*.txt` (bảng tấm ván và các lời gọi API theo thứ tự).
4. `make verify-log` đối chiếu nhật ký mới nhất với kích thước kỳ vọng (`FILE=...` để chọn file khác).

Giả lập không thay được SketchUp thật: xem [giới hạn và checklist kiểm tra tay](docs-AI/kiem-tra-tay-sketchup-pro.md).

## Thông số xưởng

Mỗi xưởng là một bộ thông số sản xuất. **Xưởng đang dùng** hiện ở thanh trên cùng ("Xưởng: <tên>"); chọn xưởng khác ở đó. Bấm **Quản lý xưởng** để xem danh sách, tạo, sửa, xoá xưởng.

| Thông số | Giá trị hợp lệ |
|---|---|
| Tên xưởng | Không rỗng, không trùng xưởng khác (không phân biệt hoa/thường, bỏ dấu cách đầu/cuối) |
| Vật liệu | Ít nhất một, đúng **một** vật liệu mặc định, tên không trùng trong xưởng |
| Dày vật liệu | 6–50 mm |
| Khổ ván dài × rộng | dài 300–5000 mm, rộng 300–2500 mm và không lớn hơn dài |
| Màu | Dạng `#RRGGBB` |
| Dày hậu | 2–25 mm |
| Khe hở cánh | 0–10 mm |
| Khe ray hộc kéo | 0–30 mm |
| Chiều dài ray | 250–650 mm, bước 50 |
| Dán cạnh | Hiện chỉ có "dán cạnh lộ" |

Giá trị sai bị từ chối và báo lỗi ngay ở ô tương ứng.

- **Thiết kế mới, xem trước, bảng cắt, lệnh dựng** dùng vật liệu và thông số của xưởng đang dùng.
- **Thiết kế đã lưu** thuộc xưởng lúc tạo và giữ nguyên vật liệu, khe hở, ray lúc tạo. Sửa xưởng hay đổi xưởng đang dùng không làm đổi kích thước hay bảng cắt của nó.
- **AI** chỉ chọn vật liệu trong danh sách của xưởng. Tủ bếp hoặc đồ đặt nơi ẩm sẽ được chọn vật liệu có ghi chú "chống ẩm". Hỏi vật liệu xưởng không có, AI dùng vật liệu mặc định và ghi "Xưởng không có X, dùng Y".
- **Xoá xưởng:** không xoá được xưởng đang dùng hay xưởng cuối cùng. Xưởng còn thiết kế thì phải chọn xưởng để chuyển các thiết kế đó sang.

Xưởng mặc định có sẵn sau `make db-migrate`: "MDF thường" (mặc định) và "MDF lõi xanh" (chống ẩm), dày 17, khổ 2440 × 1220; hậu 6, khe cánh 3, khe ray 13, ray 350.

Trước khi chạy `make db-migrate` (hoặc khởi động lại api, vì api tự migrate) trên dữ liệu thật, sao lưu bằng `pg_dump`.

## Gợi ý phương án theo kích thước phòng

Ô **Gợi ý phương án theo phòng** (dưới ô mô tả bằng lời) giúp chốt bố cục với khách trước khi chốt kích thước và dựng.

1. Nhập mô tả (vd "tủ áo cho phòng ngủ vợ chồng") và kích thước chỗ đặt, đơn vị mm:
   - **Tường dài**: bắt buộc;
   - **Trần cao**, **Sâu tối đa**: tuỳ chọn.
2. Bấm **Gợi ý phương án**. AI trả tối đa 3 phương án theo vật liệu và thông số của **xưởng đang dùng**, khác nhau về số khoang, cánh, hộc kéo, đợt. Mỗi thẻ có tên, một dòng lý do, hình chiếu và kích thước tổng (rộng × sâu × cao).
3. Bấm **Chọn** ở một thẻ: phương án đó thành **bản nháp mới chưa lưu** (thiết kế đang mở không bị ghi đè). Sửa thông số nếu cần rồi **Lưu** hoặc **Dựng trong SketchUp**. Các phương án khác không được lưu.

Quy tắc:

- Phương án chỉ hiện khi hợp lệ và nằm gọn trong chỗ đặt: rộng ≤ tường, cao ≤ trần trừ 50 mm, sâu (gồm cả cánh) ≤ sâu tối đa. Ô bỏ trống thì không xét chiều đó.
- AI đưa ra chưa đủ 2 phương án hợp lệ thì được sửa thêm một lần; vẫn thiếu thì hiện những phương án có kèm lời giải thích.
- Chỗ đặt quá nhỏ (vd tường 300 cho tủ áo, hoặc tường dưới 150 mm): báo rõ lý do, không hiện phương án.
- Gợi ý phương án không lưu gì và không gửi lệnh dựng. Lệnh dựng chỉ gửi khi bấm **Dựng trong SketchUp**.
- Cần `ANTHROPIC_API_KEY` trong `.env` như phần mô tả bằng lời.

## Bảng cắt ván

Tab **Bảng cắt** trong khung xem trước liệt kê các tấm cần cắt, gộp tấm giống nhau, kèm tổng hợp theo vật liệu. Bảng đọc từ kết quả `/preview` nên tự cập nhật khi đổi thông số và có ngay khi mở thiết kế đã lưu.

**Quy ước dài / rộng.** "Dài" là chiều lớn nhất của tấm, nằm dọc chiều dài khổ ván (`sheet_length`, mặc định 2440 mm); "Rộng" là chiều còn lại, "Dày" theo vật liệu. Kích thước gộp và hiển thị theo số làm tròn 0,1 mm. Tấm vượt khổ ván được tô đỏ kèm cảnh báo; US-1 chỉ cảnh báo, không tự chia tấm.

**Quy ước dán cạnh lộ ra ngoài** (`production.edge_banding = "exposed"`):
- dán cạnh trước của hông, nóc, đáy, đợt, vách;
- dán cả 4 cạnh của cánh và mặt hộc kéo;
- len chân dán 1 cạnh dài;
- không dán hậu.

Tổng m² và tổng mét chỉ tính trên số chưa làm tròn, hiển thị 2 chữ số thập phân.

**Không vào bảng cắt:** nệm (`cut: false`); mặt bàn (`countertop`) có mục "Mặt bàn" riêng; vật liệu gỗ thanh (`solid_wood`) có mục "Gỗ thanh" riêng.

**Xuất file.** Nút **Tải CSV** / **Tải Excel** gọi:

```bash
# spec gửi trong body
curl -X POST 'localhost:4567/api/v1/cut-list/export?format=xlsx' \
  -H 'Content-Type: application/json' -d '{"spec": {...}}' -o bang-cat.xlsx
# thiết kế đã lưu (format=json|csv|xlsx, mặc định json)
curl 'localhost:4567/api/v1/designs/1/cut-list?format=csv' -o bang-cat.csv
```

CSV dùng dấu chấm thập phân (để Excel và script đọc đúng số); giao diện web hiển thị dấu phẩy. Excel có các sheet "Bảng cắt", "Tổng hợp", "Gỗ thanh".

## Bản vẽ 2D PDF

Nút **Tải bản vẽ PDF** (tab **Bảng cắt**, chọn khổ **A3 ngang** – mặc định – hoặc **A4 ngang**) tải về `<tên> - bản vẽ.pdf`, dựng ở server từ đúng danh sách tấm của lõi (không cần SketchUp):

- **Trang 1:** hình chiếu **đứng** (nhìn trước), **cạnh** (nhìn từ phải) và **bằng** (nhìn từ trên), bố cục góc chiếu thứ ba (bằng ở trên, cạnh ở bên phải hình đứng). Kích thước (mm): bao rộng / cao / sâu, sâu thùng, rộng lòng từng khoang, lòng giữa các đợt và cao mặt hộc (đặt dọc giữa khoang), chiều cao đầu / cuối / thành với giường. Cánh và mặt hộc vẽ nét đứt để thấy đợt phía sau. Tỉ lệ tự chọn: tỉ lệ lớn nhất trong 1:1, 1:2, 1:5, 1:10, 1:15, 1:20, 1:25, 1:30, 1:40, 1:50, 1:75, 1:100 mà cả 3 hình vừa khung vẽ. Khung tên: tên thiết kế, loại, xưởng, vật liệu, ngày, tỉ lệ, khổ, số trang.
- **Trang 2+:** bảng cắt (cùng cột với CSV), tổng hợp vật liệu, mặt bàn, gỗ thanh, phụ kiện, ghi chú.

```bash
# spec chưa lưu (áp xưởng đang dùng; có design_id thì giữ thông số đã lưu của thiết kế)
curl -X POST 'localhost:4567/api/v1/drawing.pdf?paper=a3' \
  -H 'Content-Type: application/json' -d '{"spec": {"type": "wardrobe"}}' -o ban-ve.pdf
# thiết kế đã lưu
curl 'localhost:4567/api/v1/designs/1/drawing.pdf?paper=a4' -o ban-ve.pdf
```

`paper` khác `a3` / `a4` hoặc spec sai → 422; thiết kế không có → 404. PDF dựng bằng gem `prawn` + `prawn-table`, font **DejaVu Sans Condensed** nhúng sẵn (`server/assets/fonts/`, giấy phép `LICENSE-DejaVu.txt`). Mã hình học / bố cục ở `server/lib/ai_furniture/drawing/`. Chữ số kích thước luôn cỡ 7 pt: chữ không vừa giữa hai đường dóng (khoang hẹp) được xếp so le hai hàng hoặc đưa ra ngoài đầu đường đo, kèm đường dẫn; bố cục tính cả bề rộng tên hình chiếu nên tủ cao, hẹp in A4 không bị đè tên. Xuất file LayOut (`.layout`) cần SketchUp Pro nên chưa làm.

## Hộp hộc kéo và phụ kiện

Mỗi hộc kéo có mặt hộc (phủ ngoài, dán 4 cạnh) và **hộp hộc** dựng sau mặt: 2 thành, hậu hộp, đáy. Cả hộp dùng **ván thân**; hậu 6 mm chỉ dùng cho hậu tủ áp tường. Hộp không dán cạnh.

- Rộng hộp = lòng khoang − 2 × khe ray; cao hộp = cao hộc − 40; sâu hộp = chiều dài ray của xưởng.
- Lòng tủ không đủ sâu cho ray: dùng ray bội 50 dài nhất vừa lòng (lòng sâu − 10) và ghi chú "Ray X mm không vừa lòng …, dùng ray Y mm".
- **Ray ngắn nhất 250 mm**: có hộc kéo mà lòng sâu dưới 260 mm (vd tủ sâu dưới 266 với hậu 6) thì spec bị báo lỗi, không dựng.
- Hộc quá thấp hay khoang quá hẹp để làm hộp: chỉ có mặt hộc, kèm ghi chú; không tính ray cho hộc đó.
- Giường có ngăn kéo: hộp mở ngang giường, thêm 2 **vách ray** ở hai đầu mỗi ô để bắt ray.

**Phụ kiện** nằm trong bảng riêng dưới bảng cắt (tab **Bảng cắt**), không vào bảng cắt ván, không dựng thành tấm:

| Phụ kiện | Quy tắc |
|---|---|
| Bản lề | Theo chiều cao cánh: ≤ 900 → 2; ≤ 1500 → 3; ≤ 2000 → 4; cao hơn → 5 cái / cánh |
| Ray hộc kéo | 1 cặp / hộc có hộp, ghi chiều dài ray |
| Tay nắm | 1 cái cho mỗi cánh và mỗi mặt hộc |

Excel có thêm sheet "Phụ kiện" khi danh sách không rỗng.

## Thư viện mẫu

Mẫu là bản sao chỉ đọc của một thiết kế, để tái dùng bố cục hay làm.

- **Lưu thành mẫu**: đặt tên rồi lưu; thiết kế đang mở giữ nguyên. Mẫu thuộc **xưởng của thiết kế được lưu** (thường là xưởng đang dùng) và giữ vật liệu, thông số lúc tạo.
- **Thư viện mẫu** (cột trái) tách khỏi "Thiết kế đã lưu": mặc định hiện mẫu của xưởng đang dùng; lọc theo xưởng khác, theo loại, tìm theo tên. Xưởng đang lọc bị xoá thì quay về xưởng đang dùng.
- **Dùng mẫu này**: tạo thiết kế mới ở xưởng của mẫu (mang theo phần đang sửa nếu có); mẫu gốc không đổi. Nhắn AI khi đang xem mẫu cũng tạo thiết kế mới.
- **Đổi tên**, **Xoá** mẫu: thiết kế đã tạo từ mẫu vẫn giữ nguyên. Nội dung mẫu không sửa được; muốn đổi thì lưu mẫu mới.

## Xem trước 3D

Tab **3D** trong khung Xem trước dựng món đồ trên web từ đúng danh sách tấm của `/preview` — không cần SketchUp, không có API riêng.

- Mỗi tấm là một khối hộp, màu theo vai trò như hình chiếu 2D; cánh và mặt hộc kéo ở trạng thái đóng, hơi trong để thấy đợt, hộp hộc bên trong.
- Kéo để xoay, lăn chuột để phóng to, chuột phải (hoặc Shift + kéo) để dời; **Đặt lại góc nhìn** về góc trước – phải – trên.
- Rê chuột hoặc bấm vào một tấm: tô sáng và hiện tên + kích thước (rộng × sâu × cao, mm).
- Dùng cho mọi đường vào: mô tả, sửa thông số, thiết kế đã lưu, mẫu, phương án vừa chọn ở "Gợi ý phương án".
- Thư viện three.js chỉ tải khi mở tab 3D lần đầu. Trình duyệt không bật được WebGL thì tab báo lỗi tiếng Việt, các tab khác vẫn dùng được.
- Hệ trục: lõi (X rộng, Y sâu từ mặt trước, Z cao, mm) đổi sang three.js (Y lên, mét) bằng (x, y, z) → (x, z, −y) / 1000; logic này nằm trong `ui/src/three/scene.ts` và có test vitest (`npm test` trong `ui/`, chạy trong `make test`).

## Xuất file (.skp / .dae / ảnh)

Khung Xem trước có ba nút **Xuất .skp**, **Xuất .dae**, **Xuất ảnh**: lấy **toàn bộ model đang mở trong SketchUp** (dựng món đồ trước) và tải thẳng về trình duyệt. Cần SketchUp đã kết nối; chưa kết nối thì nút mờ kèm gợi ý.

- `.skp`: bản sao (`save_copy`) — file đang mở trong SketchUp giữ nguyên đường dẫn. `.dae`: COLLADA, mở được ở phần mềm 3D khác; **không kèm texture** (nội thất chỉ tô màu, nên file tải về tự đủ) — cần texture thì dùng `.skp`. Ảnh: PNG 1920 × 1080 của khung nhìn hiện tại, không đổi camera.
- Tên file: `<tên thiết kế không dấu>-<yyyymmdd-hhmmss>` (thiết kế đã lưu thì theo tên đã lưu). Server sinh tên; web không gửi được đường dẫn.
- Extension giữ một bản sao trong `~/Documents/AI-Furniture/exports/` (không tự xoá — dọn tay khi cần). File > 20 MiB không gửi qua cầu nối được: web báo lỗi kèm đường dẫn bản sao.
- Cầu nối giả lập (`make bridge-fake`) ghi **file giữ chỗ** vào `tmp/bridge-exports/` — đủ để thử luồng web → server → cầu nối, không phải file SketchUp thật.

```bash
# format: skp | dae | png; name hoặc design_id (thiết kế đã lưu) để đặt tên file
curl -X POST localhost:4567/api/v1/sketchup/export -H 'Content-Type: application/json' \
  -d '{"format":"skp","name":"Tủ áo"}' -OJ
```

## Chụp và hỏi AI

Dưới khung Xem trước có khu **Chụp và hỏi AI**: server chụp **khung nhìn SketchUp hiện tại** (PNG 1280 × 720) qua cầu nối, gửi ảnh cùng spec đang mở và ghi chú (không bắt buộc, ≤ 500 ký tự) cho Claude. AI trả **spec đề xuất** kèm giải thích ngắn tiếng Việt; web hiện ảnh thu nhỏ, giải thích và bảng các trường thay đổi.

- **Áp dụng**: nạp spec đề xuất vào form và xem trước — chưa lưu, chưa dựng; kiểm tra rồi bấm Lưu / Dựng như thường. **Bỏ qua**: giữ nguyên form.
- Spec AI đề xuất đi qua cùng đường kiểm như `/design` (áp xưởng / giữ vật liệu đã khoá, rồi SpecValidator). Sai thì web báo lỗi, không áp dụng gì.
- Cần: SketchUp đã kết nối và model có món do AI Furniture dựng; Claude đã cấu hình (`ANTHROPIC_API_KEY` trong `.env`, hoặc mount `~/.config/anthropic` sau `ant auth login`, rồi `make restart`). Chưa cấu hình thì server báo cách điền key và **không** chụp.
- Tối đa 1 lần mỗi 10 giây (chụp lỗi — SketchUp chưa kết nối, model trống, ảnh lỗi — không tính lượt, sửa xong thử lại ngay được). Ảnh chỉ ghi tạm vào `~/Documents/AI-Furniture/exports/captures/` và bị xoá ngay sau khi đọc (giả lập: `tmp/bridge-exports/captures/`); ảnh > 5 MiB bị từ chối.
- Cầu nối giả lập chỉ trả **ảnh giữ chỗ** (không phải ảnh thật) — đủ để thử luồng, không đủ để thử AI xem ảnh.

```bash
curl -X POST localhost:4567/api/v1/sketchup/review -H 'Content-Type: application/json' \
  -d '{"spec": {...spec đang mở...}, "note": "tủ trông thấp quá"}'
# → {"ok":true,"explanation":"…","spec":{…đề xuất…},"current":{…},"image_base64":"…","usage":{…}}
```

## MCP server cho Claude Desktop / Claude Code

`mcp/` là MCP server (stdio) để **Claude Desktop** hoặc **Claude Code** dùng AI Furniture bằng hội thoại: "xem trước tủ áo 1m6", "dựng thử rồi chụp cho tôi xem", "xoá cái giường vừa dựng". Server chạy bằng Node trên máy thật và **chỉ gọi API AI Furniture trên `127.0.0.1:4567`** — cùng đường kiểm với web (áp xưởng, SpecValidator, lệnh cầu nối whitelist, trần kích thước). Không gọi cầu nối trực tiếp, không biết token cầu nối, không `eval`, không shell, không nhận đường dẫn file.

| Tool | Việc | API |
|---|---|---|
| `list_furniture_types` | Loại nội thất + spec mặc định | `GET /catalog` |
| `preview_design` | Kiểm spec, bảng cắt, phụ kiện, số tấm (không cần SketchUp) | `POST /preview` |
| `list_designs` / `get_design` | Thiết kế đã lưu (lọc `template`, `type`, `q`) / một thiết kế theo `id` | `GET /designs`, `GET /designs/:id` |
| `sketchup_status` | SketchUp + cầu nối đã sẵn sàng chưa | `GET /sketchup/status` |
| `build_in_sketchup` | Dựng một món theo spec (thêm vào model) | `POST /sketchup/build` |
| `list_sketchup_furniture` | Các món AI Furniture trong model, kèm `persistent_id` | `GET /sketchup/furniture` |
| `delete_sketchup_furniture` | **Xoá** một món theo `persistent_id` (annotation `destructiveHint`) | `DELETE /sketchup/furniture/:id` |
| `export_model` | Xuất `.skp` / `.dae` / `.png`, trả tên file + số byte (bản sao trong `~/Documents/AI-Furniture/exports/`) | `POST /sketchup/export` |
| `capture_view` | Ảnh PNG 1280 × 720 của khung nhìn hiện tại, trả thẳng cho Claude xem (không lưu) | `POST /sketchup/capture` |
| `get_drawing_pdf` | Bản vẽ 2D PDF theo `design_id` **hoặc** `spec`, khổ `a3` (mặc định) / `a4`: trả tên file, số byte, số trang và file PDF dạng resource `application/pdf` (không cần SketchUp, chỉ đọc) | `GET /designs/:id/drawing.pdf`, `POST /drawing.pdf` |

Cài (một lần, cần Node ≥ 22.18 — Node chạy thẳng file `.ts`, không có bước build):

```bash
make up            # MCP server cần API đang chạy
make mcp-install   # npm ci trong mcp/ rồi in cấu hình (make mcp-config để in lại)
```

**Claude Desktop:** Settings → Developer → Edit Config, gộp đoạn `make mcp-config` in ra vào `claude_desktop_config.json`, thoát hẳn rồi mở lại. Dùng **đường dẫn tuyệt đối** tới `node` (Claude Desktop không đọc PATH của nvm / shell):

```json
{
  "mcpServers": {
    "ai-furniture": {
      "command": "/Users/<bạn>/.nvm/versions/node/v24.x.y/bin/node",
      "args": ["/đường/dẫn/tới/AI-Thietke/mcp/src/index.ts"],
      "env": { "AI_FURNITURE_API_URL": "http://127.0.0.1:4567" }
    }
  }
}
```

**Claude Code:**

```bash
claude mcp add --transport stdio --scope user --env AI_FURNITURE_API_URL=http://127.0.0.1:4567 \
  ai-furniture -- "$(command -v node)" "$PWD/mcp/src/index.ts"
```

- `AI_FURNITURE_API_URL` chỉ nhận `http://127.0.0.1|localhost|[::1]:<cổng>`; khác thì server không khởi động (API không có đăng nhập).
- `delete_sketchup_furniture` xoá đúng một món mỗi lần (Undo trong SketchUp để khôi phục); client sẽ hỏi xác nhận theo annotation.
- Lỗi (API chưa chạy, SketchUp chưa kết nối, spec sai) trả về dạng kết quả lỗi tiếng Việt, server không tắt.
- Repo nằm trong `~/Desktop` / `~/Documents`: macOS có thể hỏi quyền cho Claude truy cập thư mục đó lần đầu.
- Test: `make test` chạy typecheck + vitest của `mcp/` trong Docker (unit từng tool với HTTP giả, tích hợp stdio `initialize` → `tools/list` → `tools/call` với API giả).

## Phát triển

- Nạp lại code Ruby trong SketchUp mà không phải khởi động lại: gõ `AICabinet.reload` trong Ruby Console.
- UI có hot reload: sửa `ui/src`, trình duyệt tự cập nhật. Giao diện cũng mở được trong SketchUp qua **Mở giao diện trong SketchUp**; dialog này nạp `http://localhost:5173`.
- Backend đọc lại code khi container `api` khởi động lại: `make restart`.

### Công cụ dev: Claude Code điều khiển SketchUp (sketchup-mcp2)

Chỉ dùng khi phát triển, **không** thuộc sản phẩm. [zinin/sketchup-mcp2](https://github.com/zinin/sketchup-mcp2) (MIT) cho Claude Code đọc model đang mở, đo kích thước, chụp viewport (SketchUp 2026+), xuất file. Nhờ vậy kiểm tra generator nhanh hơn. `.mcp.json` ở gốc repo đã khai báo server `sketchup-dev`, ghim phiên bản `0.5.0`.

Cài một lần trên máy có SketchUp Pro:

1. Cài [uv](https://docs.astral.sh/uv/) (`brew install uv`).
2. Tải `mcp_for_sketchup_v0.5.0-signed.rbz` ở [Releases](https://github.com/zinin/sketchup-mcp2/releases/tag/v0.5.0), cài bằng **Window → Extension Manager → Install Extension**, khởi động lại SketchUp.
3. Vào **Extensions → MCP Server → Settings…**:
   - **Port = `9877`**: cổng `9876` đã dành cho cầu nối `ai_cabinet`.
   - **Bỏ chọn "Enable Ruby evaluation"**: tool `eval_ruby` chạy Ruby tùy ý, bản này để bật sẵn.
   - Bấm **Copy** cạnh **MCP token**.
4. Thêm vào `~/.zshrc` (không commit token): `export SKETCHUP_MCP_TOKEN=<token vừa copy>`, mở terminal mới.
5. **Extensions → MCP Server → Start Server**, rồi chạy `claude` trong repo và duyệt server `sketchup-dev` khi được hỏi. Kiểm tra bằng `/mcp`.

Hai extension chạy song song được: `ai_cabinet` dựng tủ (cổng 9876), MCP để Claude Code soi model (cổng 9877). Đổi cổng khác thì đặt `SKETCHUP_MCP_PORT`. Chưa có token thì mọi tool chỉ trả về hướng dẫn, không kết nối.

### Thêm loại nội thất

1. Thêm giá trị vào `type.enum` trong `shared/schema/furniture_spec.schema.json` (và object tham số nếu cần). `make test` sẽ sinh lại type cho UI.
2. Thêm mặc định vào `Core::Defaults::BY_TYPE`, nhãn vào `Core::Catalog::LABELS`, ràng buộc vào `Core::SpecValidator`.
3. Viết generator có `.call(spec) → [Panel]`, đăng ký vào `Core::FurnitureFactory::REGISTRY`, kèm test. `catalog_test` kiểm tra schema, nhãn và registry có khớp nhau không. Thêm loại vào `SpecValidator::TYPES` và một spec biên vào `EDGE_SPECS` của `extension/test/build_verification_test.rb` và `extension/test/cut_list_test.rb` (`test_every_type_verified` sẽ đỏ nếu thiếu).
4. Bổ sung quy ước kích thước cho AI trong `server/lib/ai_furniture/services/prompt.rb`.

UI tự hiện loại mới vì danh sách loại lấy từ `GET /api/v1/catalog`.

### Thêm lệnh cầu nối

1. Thêm class có `NAME` và `call(params, model)` trong `extension/ai_cabinet/bridge/commands.rb`, đưa vào `Commands::ALL`. Lỗi thì raise `CommandError.new(code, message)`.
2. Viết test trong `extension/test/bridge_commands_test.rb` (dùng SketchUp giả trong `test/support/fake_sketchup.rb`).
3. Thêm route trong `server/lib/ai_furniture/routes/sketchup.rb`, gọi `sketchup('<NAME>', params)`. Helper này tự đổi lỗi cầu nối thành mã HTTP.

### Thêm tool MCP

1. Thêm một mục vào `TOOLS` trong `mcp/src/tools.ts`: schema `z.strictObject(...)` (id là số nguyên dương, không nhận đường dẫn / tên file tự do), `annotations` đúng (`readOnlyHint` / `destructiveHint`), handler chỉ gọi `api.call(...)` tới một route `/api/v1/...` đã có.
2. Viết test trong `mcp/test/tools.test.ts` (tham số sai bị chặn, không gọi HTTP; đúng method / path / body). Cập nhật số tool trong `mcp/test/stdio.test.ts`.
3. Cần việc mới ở SketchUp thì thêm lệnh cầu nối + route trước (mục trên); MCP không gọi cầu nối trực tiếp.

### Thêm bảng DB

1. Tạo migration `server/db/migrations/00N_<tên>.rb` (Sequel).
2. Viết repository trong `server/lib/ai_furniture/repositories/`, test với `DBTestHelpers` (mỗi test chạy trong transaction rồi rollback).
3. Chạy `make db-migrate`, migration chạy cho cả DB dev và DB test.
