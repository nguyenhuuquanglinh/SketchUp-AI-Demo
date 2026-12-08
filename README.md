# SketchUp-AI-Demo — AI Furniture

Mô tả nội thất bằng lời ("tủ áo 3 cánh 1m5, khoang giữa 2 hộc kéo") → Claude điền thông số → SketchUp dựng mô hình 3D, mỗi tấm ván là một component.

Hỗ trợ: tủ quần áo, tủ bếp dưới, tủ bếp trên, kệ sách, giường.

Tài liệu: [01 – phân tích khả thi](docs-AI/01-phan-tich-kha-thi-ai-sketchup.md) · [03 – thiết kế Docker + cầu nối](docs-AI/03-thiet-ke-docker-bridge.md) · [04 – plan triển khai](docs-AI/04-plan-implement-docker-bridge.md)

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

## Lệnh Makefile

| Lệnh | Việc |
|---|---|
| `make setup` | Tạo `.env`, sinh token (chỉ khi còn trống), build, cài phụ thuộc |
| `make up` / `down` / `restart` / `build` | Chạy / dừng / chạy lại / build lại image |
| `make logs s=api` | Xem log một service |
| `make api-connect` / `web-connect` / `db-connect` | Shell trong container, psql |
| `make db-migrate` / `db-reset` | Migration (dev + test) / tạo lại DB dev |
| `make test` | Test extension + server trên Ruby 3.2 (Docker) và typecheck UI |
| `make token` | In token cầu nối |
| `make package` | Đóng gói `dist/ai_cabinet-<version>.rbz` |
| `make link SKETCHUP_VERSION=2026` | Symlink extension vào thư mục Plugins |
| `make bridge-fake` | Cầu nối giả lập trên máy thật, thay SketchUp khi thử (dùng Ruby của máy) |

Kiểm tra nhanh:

```bash
curl -s localhost:4567/api/v1/health    # sketchup.connected, db.connected
```

## Phát triển

- Nạp lại code Ruby trong SketchUp mà không phải khởi động lại: gõ `AICabinet.reload` trong Ruby Console.
- UI có hot reload: sửa `ui/src`, trình duyệt tự cập nhật. Giao diện cũng mở được trong SketchUp qua **Mở giao diện trong SketchUp**; dialog này nạp `http://localhost:5173`.
- Backend đọc lại code khi container `api` khởi động lại: `make restart`.

### Thêm loại nội thất

1. Thêm giá trị vào `type.enum` trong `shared/schema/furniture_spec.schema.json` (và object tham số nếu cần). `make test` sẽ sinh lại type cho UI.
2. Thêm mặc định vào `Core::Defaults::BY_TYPE`, nhãn vào `Core::Catalog::LABELS`, ràng buộc vào `Core::SpecValidator`.
3. Viết generator có `.call(spec) → [Panel]`, đăng ký vào `Core::FurnitureFactory::REGISTRY`, kèm test. `catalog_test` kiểm tra schema, nhãn và registry có khớp nhau không.
4. Bổ sung quy ước kích thước cho AI trong `server/lib/ai_furniture/services/prompt.rb`.

UI tự hiện loại mới vì danh sách loại lấy từ `GET /api/v1/catalog`.

### Thêm lệnh cầu nối

1. Thêm class có `NAME` và `call(params, model)` trong `extension/ai_cabinet/bridge/commands.rb`, đưa vào `Commands::ALL`. Lỗi thì raise `CommandError.new(code, message)`.
2. Viết test trong `extension/test/bridge_commands_test.rb` (dùng SketchUp giả trong `test/support/fake_sketchup.rb`).
3. Thêm route trong `server/lib/ai_furniture/routes/sketchup.rb`, gọi `sketchup('<NAME>', params)`. Helper này tự đổi lỗi cầu nối thành mã HTTP.

### Thêm bảng DB

1. Tạo migration `server/db/migrations/00N_<tên>.rb` (Sequel).
2. Viết repository trong `server/lib/ai_furniture/repositories/`, test với `DBTestHelpers` (mỗi test chạy trong transaction rồi rollback).
3. Chạy `make db-migrate`, migration chạy cho cả DB dev và DB test.
