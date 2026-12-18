# Thiết kế: chạy bằng Docker, UI web, backend điều khiển SketchUp (phương án A)

- Ngày: 2026-12-08
- Trạng thái: **đã duyệt** (2026-12-08), có bổ sung lưu trữ PostgreSQL
- Liên quan: [01 – phân tích khả thi](01-phan-tich-kha-thi-ai-sketchup.md), [02 – plan base code](02-plan-base-code-ai-tu.md)

## 1. Mục đích

Base code để dùng AI tạo nội thất (tủ, giường, kệ…) trong SketchUp. Stack chỉ gồm **Ruby + React**. Người dùng làm việc trên **trình duyệt**. Backend Ruby nhận yêu cầu, gọi Claude, rồi **chuyển lệnh sang SketchUp** để dựng mô hình.

Lý do có Docker: trên máy chỉ có Ruby 2.6 của hệ thống. Không muốn cài và quản lý nhiều bản Ruby/Node; mọi thứ ngoài SketchUp chạy trong container.

### Mục tiêu
- `make setup && make up` là chạy được UI web và backend, không cần cài Ruby/Node trên máy.
- Từ trình duyệt: mô tả → AI sinh thông số → xem trước → bấm dựng → mô hình xuất hiện trong SketchUp đang mở.
- Dễ mở rộng: thêm loại nội thất, thêm lệnh SketchUp, thêm API mà không phải sửa nhiều chỗ.
- Test chạy được trong Docker, kể cả test phần lõi trên đúng bản Ruby mà SketchUp dùng.

- Lưu **lịch sử thiết kế** (mỗi lần AI hoặc người dùng sửa thông số) và **thư viện mẫu** vào PostgreSQL.

### Không làm (lần này)
- Triển khai lên server, đăng nhập người dùng, giới hạn số lần gọi, `docker-compose-prod.yml`.
- Redis: chưa có cache, hàng đợi hay session nào cần đến.
- MCP server, xem trước 3D, chụp ảnh view gửi lại AI, LayOut.
- Chạy SketchUp trong Docker (không khả thi).

### Thất bại dù vẫn chạy được nếu
- Máy khác trong mạng LAN gửi được lệnh vào SketchUp.
- SketchUp bị treo hoặc giật khi chờ lệnh.
- Code lõi chạy đúng trong Docker nhưng lỗi trong SketchUp vì khác bản Ruby.

## 2. Ràng buộc

- SketchUp chạy trên máy thật (macOS, Intel x86_64), dùng Ruby nhúng sẵn: SketchUp 2024–2026 dùng Ruby 3.2. Extension không dùng gem ngoài.
- Ruby 3.2 không còn WEBrick trong thư viện chuẩn → server bên trong SketchUp dùng `TCPServer` (thư viện `socket`).
- Mọi lệnh gọi SketchUp API phải chạy trên luồng chính → không dùng Thread để xử lý lệnh; nhận và xử lý bằng `UI.start_timer`.
- Docker Desktop 24 trên Mac: container đi tới dịch vụ trên máy thật qua `host.docker.internal`.
- Gem `anthropic` cần Ruby ≥ 3.2.

## 3. Các phương án đã cân nhắc

| | Phương án | Đánh đổi | Kết quả |
|---|---|---|---|
| **A** | UI web trong Docker → backend Sinatra trong Docker → cầu nối TCP trong extension SketchUp | Đúng ý "mở cổng chạy web, BE điều hướng sang SketchUp". Extension mỏng, mở rộng bằng lệnh. Phải viết server socket nhỏ và xử lý khi SketchUp chưa mở | **Đã chọn** |
| B | Giữ UI trong HtmlDialog, Docker chỉ chạy backend AI | Ít thay đổi nhưng phải mở SketchUp mới thấy UI, không đúng ý | Loại |
| C | Trình duyệt gọi thẳng vào SketchUp | Đơn giản, nhưng backend mất vai trò điều phối | Loại |

## 4. Kiến trúc

```
┌──────────────────────── Docker (docker-compose) ────────────────────────┐
│  web  (node:24)      :5173  Vite dev server, UI React                    │
│      │  fetch /api/v1/*  (Vite proxy → api:4567)                         │
│  api  (ruby:3.2)     :4567  Sinatra: AI, xem trước, chuyển lệnh           │
│      │  TCP JSON  →  host.docker.internal:9876  (kèm token)              │
└──────┼───────────────────────────────────────────────────────────────────┘
       ▼
┌──────────────────────── Máy thật ───────────────────────────────────────┐
│  SketchUp + extension ai_cabinet                                         │
│   bridge/server.rb   TCPServer 127.0.0.1:9876, poll bằng UI.start_timer  │
│   bridge/commands    ping, model_info, build_furniture, list_furniture,  │
│                      delete_furniture, export_model, capture_view        │
│   core/              tính tấm ván (dùng chung với api)                   │
│   sketchup/          FurnitureBuilder (gọi SketchUp API)                 │
│   Menu: mở UI trong cửa sổ SketchUp / trình duyệt, cài đặt kết nối       │
└──────────────────────────────────────────────────────────────────────────┘
```

Trình duyệt chỉ nói chuyện với `web` (cổng 5173). Vite proxy chuyển `/api` sang `api`, nên không cần CORS. Cổng 4567 vẫn mở ra máy thật để gọi thử bằng curl.

## 5. Các phần

### 5.1. Lõi (`extension/ai_cabinet/core/`) — giữ nguyên vị trí
- Ruby thuần, không gem, tương thích Ruby 3.2.
- Là nguồn sự thật duy nhất cho: mặc định theo loại, kiểm tra ràng buộc, sinh tấm ván.
- Vẫn nằm trong extension để đóng gói `.rbz` không phải copy. Docker mount cả repo vào `/app`, nên `api` dùng lại bằng `require_relative`. *(Quyết định của tôi: tách thành thư viện riêng thì sạch hơn nhưng làm phức tạp việc link/đóng gói extension, chưa đáng ở giai đoạn này.)*
- Thêm `Core::Catalog`: danh sách loại nội thất, gồm nhãn tiếng Việt và spec mặc định. UI lấy danh sách loại từ đây, không hard-code.

### 5.2. Cầu nối trong SketchUp (`extension/ai_cabinet/bridge/`)
- **Giao thức:** mỗi kết nối TCP gửi đúng một yêu cầu, là một dòng JSON kết thúc bằng `\n`, nhận lại một dòng JSON rồi đóng.
  - Yêu cầu: `{"id": "...", "token": "...", "command": "build_furniture", "params": {...}}`
  - Trả lời: `{"id": "...", "ok": true, "result": {...}}` hoặc `{"id": "...", "ok": false, "error": {"code": "...", "message": "..."}}`
- **Server:** `TCPServer.new('127.0.0.1', port)`. `UI.start_timer(0.1, true)` gọi `accept_nonblock`, đọc dữ liệu không chặn, đủ một dòng thì xử lý ngay trong timer (luồng chính). Giới hạn kích thước yêu cầu 1 MB; kết nối không gửi đủ dòng trong 5 giây thì bị đóng.
- **Bảo mật:** chỉ nghe `127.0.0.1`. Mọi yêu cầu phải có `token` khớp, so sánh thời gian hằng. Sai token trả lỗi `unauthorized`.
- **Lệnh:** registry `CommandRouter`. Mỗi lệnh là một class có `name` và `call(params, context)`. Thêm lệnh mới = thêm file và đăng ký.
  - `ping` → `{version, sketchup_version}`
  - `model_info` → tên file đang mở, đơn vị, số món nội thất do AI tạo
  - `build_furniture(spec, origin_mm?)` → kết quả của `FurnitureBuilder`, kèm `persistent_id` của group
  - `list_furniture` → các group có attribute `ai_cabinet` (id, tên, loại, kích thước bao)
  - `delete_furniture(persistent_id)` → xóa một món (trong 1 operation)
  - `export_model(format, filename)` (US-8) → xuất **toàn bộ model** ra `skp` (`Model#save_copy`), `dae` (`Model#export`, tuỳ chọn COLLADA cố định) hoặc `png` (`View#write_image` 1920 × 1080, khung nhìn hiện tại). Chỉ ghi vào thư mục cố định `~/Documents/AI-Furniture/exports/`; `filename` là gốc tên do server sinh, phải khớp `\A[a-z0-9]+(-[a-z0-9]+)*\z` (≤ 80), đuôi do extension gắn, trùng thì thêm `-2`…, không ghi đè. Trả `{format, filename, bytes, saved_to, data_base64}`; file > 20 MiB → lỗi `too_large` (file vẫn ở thư mục xuất); model không có món AI → `empty_model`. Server (`SketchupClient`) từ chối phản hồi > 32 MiB.
  - `capture_view(filename)` (US-9) → ảnh PNG **1280 × 720** của khung nhìn hiện tại (`View#write_image`, không đổi camera) để gửi AI xem. Kế thừa `ExportModel` (cùng kiểm `filename`, thư mục cố định, symlink, `empty_model`); không nhận kích thước / định dạng từ mạng. Ghi tạm vào `~/Documents/AI-Furniture/exports/captures/` và **xoá ngay** sau khi đọc (kể cả khi lỗi). Trả `{format: "png", filename, bytes, data_base64}`; ảnh > 5 MiB → `too_large`. Server gọi với trần phản hồi 8 MiB, kiểm chữ ký PNG.
- **Cài đặt:** port (mặc định 9876) và token lưu bằng `Sketchup.write_default`. Menu `Extensions → AI Furniture → Cài đặt kết nối…` mở `UI.inputbox` để dán token. Bridge tự bật khi extension nạp nếu đã có token; menu có mục bật/tắt và hiển thị trạng thái.
- **Menu mở UI:** "Mở giao diện trong SketchUp" (HtmlDialog `set_url` tới URL web, mặc định `http://localhost:5173`) và "Mở trong trình duyệt" (`UI.openURL`).
- Bỏ phần callback JS↔Ruby cũ trong HtmlDialog: UI không còn gọi `window.sketchup`.

### 5.3. Backend (`server/`, Sinatra modular)
- Cấu trúc: `app.rb` ghép các route; `lib/ai_furniture/routes/{catalog,design,preview,sketchup}.rb`; `lib/ai_furniture/services/{design_service,sketchup_client}.rb`; `lib/ai_furniture/config.rb` đọc biến môi trường.
- API, tiền tố `/api/v1`, mọi lỗi theo dạng `{ok:false, errors:[...]}`:

| Method | Đường dẫn | Việc |
|---|---|---|
| GET | `/health` | Trạng thái api + đã kết nối được SketchUp chưa (`ping`) |
| GET | `/catalog` | Danh sách loại + spec mặc định |
| POST | `/design` | `{prompt, current_spec?}` → Claude → spec hợp lệ (như hiện tại) |
| POST | `/preview` | `{spec}` → lỗi hoặc danh sách tấm + kích thước bao (không cần SketchUp) |
| GET | `/sketchup/status` | `ping` + `model_info` |
| POST | `/sketchup/build` | `{spec}` → kiểm tra lại bằng lõi → `build_furniture` |
| GET | `/sketchup/furniture` | `list_furniture` |
| DELETE | `/sketchup/furniture/:id` | `delete_furniture` |
| POST | `/sketchup/capture` | `{}` → `capture_view` → `{format: "png", bytes, image_base64}` (US-10, cho tool `capture_view` của MCP server; không gọi AI, không lưu) |

- `SketchupClient`: mở TCP tới `SKETCHUP_HOST:SKETCHUP_PORT`, timeout kết nối 2 giây, timeout đọc 60 giây. Không kết nối được → HTTP 503, thông báo "SketchUp chưa mở hoặc cầu nối chưa bật". Token sai → 502 kèm hướng dẫn.
- AI: giữ `DesignService` hiện tại (structured outputs, `claude-opus-5-5`, effort medium, fallback khi bị từ chối, sửa lỗi 1 lần).

### 5.3b. MCP server (`mcp/`, US-10)
- MCP server **stdio** bằng TypeScript (Node ≥ 22.18 chạy thẳng `.ts`), SDK `@modelcontextprotocol/sdk` ghim `1.32.3`, `zod` ghim. Claude Desktop / Claude Code khởi chạy `node mcp/src/index.ts` trên máy thật.
- **Một đường an ninh:** mọi tool chỉ gọi HTTP tới API (`AI_FURNITURE_API_URL`, mặc định `http://127.0.0.1:4567`, chỉ nhận loopback). MCP không mở cổng, không gọi cầu nối, không đọc `SKETCHUP_BRIDGE_TOKEN`; spec đi qua cùng áp xưởng + SpecValidator như web.
- 10 tool có schema chặt (khoá lạ bị từ chối), id là số nguyên dương, không tham số đường dẫn / tên file tự do, không `eval` / shell / ghi file. `delete_sketchup_furniture` mang `destructiveHint: true`, xoá một món mỗi lần.
- Gửi request bằng `node:http` không kèm `Origin` (API trả 403 với Origin lạ), có timeout theo tool và trần thân phản hồi 32 MiB.

### 5.4. UI (`ui/`, React + Vite + TS)
- Chỉ gọi backend (`/api/v1`), không còn cầu nối `window.sketchup`.
- Thanh trạng thái: SketchUp đã kết nối / chưa (gọi `/sketchup/status` định kỳ 5 giây).
- Giữ: chat mô tả, form thông số, xem trước (hình chiếu + bảng chi tiết).
- Thêm: danh sách món đã dựng trong SketchUp, nút xóa từng món.
- Danh sách loại lấy từ `/catalog`.

### 5.5. Docker (theo cách tổ chức của dự án Laravel tham khảo)
```
docker-compose.yml
containers/api/Dockerfile        ruby:3.2-slim, build-essential, zip; bundle install
containers/web/Dockerfile        node:24-alpine
Makefile
.env.example
```
- Service `api`: mount `./` vào `/app`, `working_dir /app/server`, chạy `bundle exec rackup -o 0.0.0.0 -p 4567`, `extra_hosts: host.docker.internal:host-gateway`, gem cache trong volume có tên.
- Service `web`: mount `./ui` vào `/app/ui`, `node_modules` trong volume có tên (tránh lẫn bản macOS và Linux), chạy `npm install && npm run dev -- --host 0.0.0.0`. Vite proxy `/api` → `http://api:4567`.
- `container_name` có tiền tố `ai_furniture_`, chung một network `internal-network`.
- `.env.example`: `API_PORT=4567`, `WEB_PORT=5173`, `SKETCHUP_HOST=host.docker.internal`, `SKETCHUP_PORT=9876`, `SKETCHUP_BRIDGE_TOKEN=`, `ANTHROPIC_API_KEY=`, `CLAUDE_MODEL=claude-opus-5-5`, `CLAUDE_EFFORT=medium`.
- Đăng nhập Claude trong container: điền `ANTHROPIC_API_KEY` vào `.env`. Ai đã chạy `ant auth login` trên máy thì có thể bỏ comment một dòng mount `~/.config/anthropic` (chỉ đọc).
- **Makefile:**

| Lệnh | Việc |
|---|---|
| `make setup` | Tạo `.env` từ mẫu, sinh token ngẫu nhiên, build image, cài gem/npm, in token để dán vào SketchUp |
| `make up` / `down` / `restart` / `logs` | Như dự án Laravel |
| `make api-connect` / `web-connect` | Mở shell trong container |
| `make test` | Chạy test extension + server trong `api` (Ruby 3.2) và kiểm tra kiểu TypeScript trong `web` |
| `make package` | Build UI, đóng gói `dist/ai_cabinet-<version>.rbz` |
| `make link SKETCHUP_VERSION=2026` | Chạy trên máy thật (shell, không cần Ruby): symlink extension vào thư mục Plugins |
| `make bridge-fake` | Chạy cầu nối giả lập trên máy thật để thử luồng Docker → máy thật mà không cần SketchUp |

### 5.6. Lưu trữ (PostgreSQL)
- Service `db`: `postgres:16-alpine`, dữ liệu ở `./containers/postgres/data` (gitignore, giống cách dự án Laravel để `containers/mysql/data`), publish `127.0.0.1:${DB_PORT:-55432}` (55432 để tránh đụng Postgres khác đang chạy trên máy). Script khởi tạo tạo thêm database `ai_furniture_test` cho test.
- Backend dùng **Sequel** + gem `pg`. Migration ở `server/db/migrations/`, chạy bằng `make db-migrate`.
- Bảng:

| Bảng | Cột |
|---|---|
| `designs` | `id`, `name`, `furniture_type`, `spec` (jsonb, spec hiện tại), `is_template` (bool, mặc định false), `created_at`, `updated_at` |
| `design_revisions` | `id`, `design_id` (FK, xóa theo design), `source` (`ai` \| `manual`), `prompt` (text, có thể null), `spec` (jsonb), `model` (null nếu manual), `input_tokens`, `output_tokens`, `created_at` |

- Lịch sử = các revision của một design. Thư viện mẫu = các design có `is_template = true`. Token lưu ở revision để sau này xem chi phí AI.
- API thêm (cùng tiền tố `/api/v1`):

| Method | Đường dẫn | Việc |
|---|---|---|
| GET | `/designs?template=true\|false` | Danh sách (mới nhất trước), không kèm revision |
| POST | `/designs` | `{name, spec, is_template?}` → tạo design + revision `manual` |
| GET | `/designs/:id` | Design + danh sách revision |
| PATCH | `/designs/:id` | `{name?, spec?, is_template?}`; nếu đổi `spec` thì thêm revision `manual` |
| DELETE | `/designs/:id` | Xóa design và revision |
| POST | `/design` | Như trước, thêm `design_id?`: nếu có thì cập nhật spec của design đó và thêm revision `ai`; nếu không có thì tạo design mới |

- Spec lưu vào DB luôn phải qua `FurnitureFactory` (hợp lệ mới lưu).
- `config.rb` đọc `DATABASE_URL`; `db` là dịch vụ bắt buộc của `api` (`depends_on` với healthcheck).
- UI: cột "Thiết kế đã lưu" (lọc: tất cả / mẫu), mở một thiết kế để chỉnh tiếp, nút "Lưu", nút "Đánh dấu là mẫu", xem các revision và khôi phục một revision.
- Makefile thêm: `make db-migrate`, `make db-connect` (psql), `make db-reset` (xóa và tạo lại database dev).
- `.env.example` thêm: `DB_PORT=55432`, `DB_NAME=ai_furniture`, `DB_USER=ai_furniture`, `DB_PASSWORD=secret`.
- Redis để sau, khi có job chạy nền thật sự.

## 6. Kiểm thử
- Lõi: giữ 16 test hiện có, thêm test cho `Catalog`.
- Cầu nối: test giao thức (đọc dòng, token, lỗi JSON, lệnh lạ, yêu cầu quá lớn) và các lệnh, dùng SketchUp giả lập.
- Backend: rack-test cho từng route (bao gồm `/designs`, chạy trên database test, mỗi test trong một transaction rollback), `SketchupClient` thử với một TCP server giả trong cùng tiến trình, `DesignService` với Claude giả.
- UI: `tsc` + build.
- Kiểm tra cuối: `make up`, chạy cầu nối giả lập trên máy thật, gọi `/api/v1/health` và `/api/v1/sketchup/build` từ máy thật, mở UI trên trình duyệt.
- Chưa kiểm tra được: dựng trong SketchUp thật (máy chưa cài).

## 7. Các quyết định đã chốt khi review thiết kế

| Câu hỏi | Quyết định | Nguồn |
|---|---|---|
| Gói `.rbz` chứa gì? | Chỉ cầu nối + lõi + menu. **Không** còn UI build sẵn trong extension; HtmlDialog luôn mở URL web (mặc định `http://localhost:5173`, đổi được trong "Cài đặt kết nối"). Bỏ `viteSingleFile`, `.dev_url`, `rake dev_on/dev_off`, CORS cho origin `null`. | Bạn: Docker chỉ dùng trên máy mình, UI chạy bằng web |
| Dùng UI từ máy khác trong LAN? | Không. Compose publish cổng ở `127.0.0.1:5173` và `127.0.0.1:4567`. | Bạn: chỉ chạy trên máy mình |
| Container có tới được cầu nối chỉ nghe `127.0.0.1` không? | **Được**, khi khai báo `extra_hosts: host.docker.internal:host-gateway`. Đã thử trên máy này: một TCP server nghe `127.0.0.1:9877` nhận được dữ liệu từ container. Giữ cầu nối chỉ nghe `127.0.0.1`. | Kiểm tra thực tế |
| Nguồn sự thật của danh sách loại nội thất | `Core::Catalog` quyết định loại, nhãn, mặc định. Schema JSON vẫn mô tả cấu trúc spec; **có test bắt buộc** enum `type` trong schema trùng với `Catalog`, để quên sửa một chỗ là test đỏ. | Quyết định của tôi |
| Giữ API cũ (`/api/design`, `/api/validate`, `/api/defaults`) và callback HtmlDialog cũ? | Bỏ hẳn, thay bằng `/api/v1/*`. Chưa có gì khác dùng chúng. | Quyết định của tôi |
| `make setup` chạy lại có đổi token không? | Không. Chỉ sinh token khi `.env` chưa có. | Quyết định của tôi |

## 8. Để lại cho người làm
- Chi tiết code cầu nối giả lập (`make bridge-fake`): có thể dùng chính `CommandRouter` với SketchUp giả lập.
- Cách đặt tên file và class bên trong các thư mục đã nêu.
- Giao diện cụ thể của thanh trạng thái và danh sách món đã dựng.
