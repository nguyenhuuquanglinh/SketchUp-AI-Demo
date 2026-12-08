# Docker + SketchUp Bridge + Storage Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Chạy toàn bộ (UI web, backend, DB) bằng Docker; backend điều khiển SketchUp trên máy thật qua cầu nối TCP; lưu lịch sử thiết kế và thư viện mẫu vào PostgreSQL.

**Architecture:** `web` (Vite, React) proxy `/api` → `api` (Sinatra modular, Ruby 3.2) → `db` (Postgres 16) và → `host.docker.internal:9876` (TCPServer trong extension SketchUp, poll bằng `UI.start_timer`). Lõi Ruby thuần (`extension/ai_cabinet/core`) dùng chung cho extension và api.

**Tech Stack:** Ruby 3.2, Sinatra 4, Sequel 5 + pg, anthropic gem, Minitest + rack-test; React 19 + Vite + TypeScript; Docker Compose v2; PostgreSQL 16.

**Spec:** [`docs-AI/03-thiet-ke-docker-bridge.md`](03-thiet-ke-docker-bridge.md)

## Global Constraints

- Ruby trong container: `ruby:3.2-slim` (khớp Ruby nhúng của SketchUp 2024–2026).
- `extension/ai_cabinet/core/**` và `extension/ai_cabinet/bridge/**`: Ruby thuần, không gem, chạy được trên Ruby 2.6 (cầu nối giả lập chạy bằng Ruby hệ thống của máy) và 3.2. Không dùng endless method, hash shorthand `{x:}`, pattern matching, `it`.
- Cầu nối chỉ nghe `127.0.0.1`, cổng mặc định `9876`, mọi yêu cầu phải có token khớp (so sánh thời gian hằng).
- Giao thức cầu nối: mỗi kết nối một dòng JSON + `\n` vào, một dòng JSON ra, rồi đóng. Yêu cầu tối đa 1 MB; chưa đủ dòng sau 5 giây thì đóng.
- Compose publish cổng ở `127.0.0.1` (`WEB_PORT` 5173, `API_PORT` 4567, `DB_PORT` 5432). `api` có `extra_hosts: host.docker.internal:host-gateway`.
- `container_name` tiền tố `ai_furniture_`; network `internal-network`.
- API tiền tố `/api/v1`, lỗi luôn dạng `{"ok": false, "errors": [..]}`. Bỏ hẳn `/api/design`, `/api/validate`, `/api/defaults` cũ.
- Claude: `claude-opus-5-5`, effort `medium`, structured outputs, `fallbacks: :default` (giữ như `DesignService` hiện tại).
- Spec chỉ được lưu DB hoặc gửi sang SketchUp sau khi qua `Core::FurnitureFactory.build` thành công.
- Chữ hiển thị cho người dùng (UI, lỗi API, menu SketchUp) bằng tiếng Việt.

## Review Focus

1. **SketchUp chưa mở / cầu nối tắt** → `/api/v1/sketchup/*` trả 503 với thông báo "SketchUp chưa mở hoặc cầu nối chưa bật", UI hiện trạng thái "chưa kết nối", không treo. → test ở Task 4.
2. **Client gửi nửa chừng rồi im lặng** (hoặc gửi > 1 MB) → cầu nối đóng kết nối đó, các yêu cầu khác vẫn được phục vụ, SketchUp không bị chặn. → test ở Task 3.
3. **Token trong `.env` trống hoặc khác SketchUp** → bridge trả `unauthorized`; api trả 502 với hướng dẫn "dán token trong Extensions → AI Furniture → Cài đặt kết nối". → test ở Task 3 và Task 4.
4. **Body không phải JSON / thiếu trường** ở mọi route POST/PATCH → 400 với `errors`, không 500. → test ở Task 4 và Task 5.
5. **Spec không hợp lệ** gửi tới `/designs` hoặc `/sketchup/build` → 422 kèm danh sách lỗi của validator, không ghi DB, không gửi sang SketchUp. → test ở Task 4 và Task 5.

---

## File Structure

```
docker-compose.yml                         (new)  3 service: db, api, web
containers/api/Dockerfile                  (new)
containers/web/Dockerfile                  (new)
containers/postgres/init/01-test-db.sql    (new)  tạo database ai_furniture_test
Makefile                                   (new)
.env.example                               (new, root)  thay server/.env.example
bin/fake_bridge.rb                         (new)  cầu nối giả lập chạy trên máy thật

extension/ai_cabinet/core/catalog.rb       (new)  loại, nhãn, mặc định
extension/ai_cabinet/bridge/protocol.rb    (new)  parse/serialize, token
extension/ai_cabinet/bridge/command_router.rb (new)
extension/ai_cabinet/bridge/commands.rb    (new)  ping, model_info, build/list/delete_furniture
extension/ai_cabinet/bridge/server.rb      (new)  TCPServer + poll
extension/ai_cabinet/settings.rb           (new)  port, token, web_url (Sketchup defaults)
extension/ai_cabinet/main.rb               (modify) menu mới, tự bật bridge
extension/ai_cabinet/ui/dialog.rb          (rewrite) chỉ set_url tới web
extension/Rakefile                         (modify) bỏ ui/dev_on/dev_off; package không build UI

server/Gemfile                             (modify) + sequel, pg, rake
server/app.rb, config.ru                   (rewrite) ghép route
server/lib/ai_furniture/config.rb          (new)
server/lib/ai_furniture/helpers.rb         (new)  json_body, halt_json
server/lib/ai_furniture/routes/{health,catalog,preview,design,sketchup,designs}.rb (new)
server/lib/ai_furniture/services/design_service.rb (move từ server/lib/design_service.rb)
server/lib/ai_furniture/services/prompt.rb (move từ server/lib/prompt.rb)
server/lib/ai_furniture/services/sketchup_client.rb (new)
server/lib/ai_furniture/db.rb              (new)  kết nối Sequel
server/lib/ai_furniture/repositories/design_repository.rb (new)
server/db/migrations/001_create_designs.rb (new)
server/Rakefile                            (new)  test, db:migrate
server/test/**                             (new/move)

ui/vite.config.ts                          (modify) bỏ singlefile, thêm proxy
ui/src/api/client.ts                       (new)  thay api/design.ts + bridge/sketchup.ts
ui/src/hooks/useSketchupStatus.ts          (new)
ui/src/components/{StatusBar,SavedDesigns,BuiltFurniture}.tsx (new)
ui/src/App.tsx, types/index.ts             (modify)
```

---

### Task 1: Docker, Makefile và test chạy trong container

**Files:**
- Create: `docker-compose.yml`, `containers/api/Dockerfile`, `containers/web/Dockerfile`, `containers/postgres/init/01-test-db.sql`, `Makefile`, `.env.example`, `server/Rakefile`
- Modify: `server/Gemfile`, `.gitignore`
- Delete: `server/.env.example`

**Interfaces:**
- Produces: `make setup`, `make up`, `make down`, `make restart`, `make logs`, `make api-connect`, `make web-connect`, `make db-connect`, `make test`; biến môi trường trong `api`: `DATABASE_URL`, `TEST_DATABASE_URL`, `SKETCHUP_HOST`, `SKETCHUP_PORT`, `SKETCHUP_BRIDGE_TOKEN`, `ANTHROPIC_API_KEY`, `CLAUDE_MODEL`, `CLAUDE_EFFORT`.

- [ ] **Step 1:** `containers/api/Dockerfile`: `FROM ruby:3.2-slim`, `apt-get install build-essential libpq-dev zip git`, `WORKDIR /app/server`, `ENV BUNDLE_PATH=/bundle`. Không COPY code (mount lúc chạy).
- [ ] **Step 2:** `containers/web/Dockerfile`: `FROM node:24-alpine`, `WORKDIR /app/ui`.
- [ ] **Step 3:** `docker-compose.yml`:
  - `db`: `postgres:16-alpine`, env `POSTGRES_DB/USER/PASSWORD` từ `DB_NAME/DB_USER/DB_PASSWORD`, volume `./containers/postgres/data:/var/lib/postgresql/data` và `./containers/postgres/init:/docker-entrypoint-initdb.d:ro`, healthcheck `pg_isready`, ports `127.0.0.1:${DB_PORT:-5432}:5432`.
  - `api`: build `./containers/api`, volume `./:/app` + named `bundle:/bundle`, `env_file: .env`, environment `DATABASE_URL=postgres://${DB_USER}:${DB_PASSWORD}@db:5432/${DB_NAME}` và `TEST_DATABASE_URL=.../ai_furniture_test`, `extra_hosts`, `depends_on: db: condition: service_healthy`, command `sh -c "bundle install && bundle exec rake db:migrate && bundle exec rackup -o 0.0.0.0 -p 4567"`, ports `127.0.0.1:${API_PORT:-4567}:4567`. Một dòng comment mount `~/.config/anthropic:/root/.config/anthropic:ro`.
  - `web`: build `./containers/web`, volume `./ui:/app/ui` + named `node_modules:/app/ui/node_modules` + `./shared:/app/shared:ro`, command `sh -c "npm install && npm run dev -- --host 0.0.0.0"`, env `API_PROXY_TARGET=http://api:4567`, ports `127.0.0.1:${WEB_PORT:-5173}:5173`.
- [ ] **Step 4:** `.env.example` đúng các khóa trong spec mục 5.5 + 5.6. `01-test-db.sql`: `CREATE DATABASE ai_furniture_test OWNER ai_furniture;`. `.gitignore` thêm `.env`, `containers/postgres/data/`.
- [ ] **Step 5:** `Makefile` với các lệnh ở spec mục 5.5/5.6. `setup`: copy `.env` nếu chưa có, nếu `SKETCHUP_BRIDGE_TOKEN=` trống thì điền `openssl rand -hex 24`, `docker compose build`, in token. `test`: `docker compose run --rm api bundle exec rake test` rồi `docker compose run --rm web sh -c "npm install && npx tsc -b"`.
- [ ] **Step 6:** `server/Gemfile` thêm `sequel ~> 5.86`, `pg ~> 1.5`, `rake ~> 13.2`. `server/Rakefile`: task `test` chạy `../extension/test/**/*_test.rb` và `test/**/*_test.rb`; `db:migrate` chạy `Sequel::Migrator` trên `DATABASE_URL` (và `TEST_DATABASE_URL` khi `RACK_ENV=test`).
- [ ] **Step 7: Verify** `make setup && make test`. Expected: 22 test cũ của extension PASS trên Ruby 3.2 (in ra `ruby 3.2`), `tsc` không lỗi.
- [ ] **Step 8: Commit** `chore: docker compose for api, web, db`

### Task 2: Core::Catalog + đồng bộ schema

**Files:**
- Create: `extension/ai_cabinet/core/catalog.rb`, `extension/test/catalog_test.rb`
- Modify: `extension/ai_cabinet/core/furniture_factory.rb` (bỏ hàm `defaults`, dùng Catalog)

**Interfaces:**
- Produces: `AICabinet::Core::Catalog.types -> Array<String>`, `Catalog.entries -> Array<{ 'type' => String, 'label' => String, 'default_spec' => Hash }>`, `Catalog.label(type) -> String`. Nhãn: wardrobe "Tủ quần áo", kitchen_base "Tủ bếp dưới", kitchen_wall "Tủ bếp trên", bookshelf "Kệ sách", bed "Giường".

- [ ] **Step 1: Test** `catalog_test.rb`:
  - `test_types_match_registry`: `assert_equal FurnitureFactory::REGISTRY.keys.sort, Catalog.types.sort`
  - `test_types_match_json_schema`: đọc `shared/schema/furniture_spec.schema.json`, `assert_equal schema['properties']['type']['enum'].sort, Catalog.types.sort`
  - `test_every_default_spec_is_valid`: mọi `entry['default_spec']` qua `FurnitureFactory.build(...).ok?`
  - `test_labels_are_vietnamese`: `assert_equal 'Giường', Catalog.label('bed')`
- [ ] **Step 2:** Run `make test` → FAIL (`uninitialized constant Catalog`).
- [ ] **Step 3:** Implement `catalog.rb`; xóa `FurnitureFactory.defaults`.
- [ ] **Step 4:** Run `make test` → PASS.
- [ ] **Step 5: Commit** `feat(core): catalog of furniture types`

### Task 3: Cầu nối TCP trong extension

**Files:**
- Create: `extension/ai_cabinet/bridge/{protocol,command_router,commands,server}.rb`, `extension/ai_cabinet/settings.rb`, `bin/fake_bridge.rb`
- Rewrite: `extension/ai_cabinet/ui/dialog.rb`, `extension/ai_cabinet/main.rb`
- Modify: `extension/Rakefile` (bỏ task `ui`, `dev_on`, `dev_off`; `package` chỉ zip, loại `ai_cabinet/html`), `extension/test/support/fake_sketchup.rb` (thêm `persistent_id`, `erase!`, `deleted?`, `Model#path`, `Model#title`, `Entities#erase_entities`)
- Delete: `extension/ai_cabinet/html/` khỏi luồng build (Vite không còn ghi vào đây)
- Test: `extension/test/bridge_protocol_test.rb`, `extension/test/bridge_commands_test.rb`, `extension/test/bridge_server_test.rb`

**Interfaces:**
- Produces:
  - `Bridge::Protocol.parse_request(line) -> Hash` (raise `Bridge::Protocol::Error` với `code` ∈ `invalid_json`, `invalid_request`), `Protocol.ok(id, result) -> String`, `Protocol.error(id, code, message) -> String` (cả hai kết thúc `\n`), `Protocol.authorized?(expected_token, given) -> Boolean` (false nếu expected rỗng).
  - `Bridge::CommandRouter.new(model_provider: -> { Sketchup::Model }, token:)`, `#handle(line) -> String`; mã lỗi: `unauthorized`, `unknown_command`, `invalid_params`, `invalid_spec`, `not_found`, `internal_error`.
  - Lệnh và kết quả:
    - `ping` → `{ "version", "sketchup_version" }`
    - `model_info` → `{ "title", "path", "furniture_count" }`
    - `build_furniture { spec, origin_mm? }` → kết quả `FurnitureBuilder#build` + `"persistent_id"`; spec sai → lỗi `invalid_spec` kèm `errors`
    - `list_furniture` → `{ "items": [{ "persistent_id", "name", "type", "size_mm": [w,d,h] }] }` (group có attribute `ai_cabinet/spec_json`)
    - `delete_furniture { persistent_id }` → `{ "deleted": true }` hoặc lỗi `not_found`
  - `Bridge::Server.new(router:, host: '127.0.0.1', port:, max_bytes: 1_048_576, idle_timeout: 5.0, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })`, `#start`, `#poll` (một vòng: accept_nonblock tất cả, đọc không chặn, xử lý dòng đủ, đóng kết nối quá hạn/quá cỡ), `#stop`, `#running?`. Không tự tạo timer: `main.rb` gọi `UI.start_timer(0.1, true) { server.poll }`.
  - `AICabinet::Settings.port -> Integer` (mặc định 9876), `.token -> String`, `.web_url -> String` (mặc định `http://localhost:5173`), `.update(port:, token:, web_url:)`.
  - Menu `Extensions → AI Furniture`: "Mở giao diện trong SketchUp", "Mở trong trình duyệt", "Cài đặt kết nối…", "Bật/Tắt cầu nối", "Trạng thái cầu nối". Bridge tự bật khi có token.
  - `bin/fake_bridge.rb`: `ruby bin/fake_bridge.rb` (Ruby 2.6 trên máy thật) → nạp `fake_sketchup.rb` + router + server, token đọc từ `.env`, poll mỗi 0.05 s.

- [ ] **Step 1: Test protocol** `bridge_protocol_test.rb`: JSON hỏng → `invalid_json`; thiếu `command` → `invalid_request`; `ok`/`error` kết thúc `\n` và parse lại được; `authorized?('', '')` là false; `authorized?('abc','abc')` true; `authorized?('abc','abd')` false.
- [ ] **Step 2: Test commands** `bridge_commands_test.rb` (model giả): sai token → `unauthorized`; lệnh lạ → `unknown_command`; `ping` có `version`; `build_furniture` với spec tủ áo mặc định → `ok`, `persistent_id` có giá trị, `list_furniture` thấy 1 món đúng `type`; `delete_furniture` món đó → `deleted: true`, gọi lại → `not_found`; `build_furniture` với `cabinet.width: 50` → `invalid_spec` và model không có operation nào.
- [ ] **Step 3: Test server** `bridge_server_test.rb` (socket thật, port 0 để OS chọn, gọi `#poll` thủ công trong vòng lặp ngắn):
  - `test_roundtrip_ping`: client gửi một dòng → nhận dòng `ok`.
  - `test_idle_client_is_dropped_and_others_served`: client A kết nối không gửi gì; tăng `clock` thêm 6 s; client B `ping` vẫn được trả lời; A bị đóng (đọc ra EOF).
  - `test_oversized_request_rejected`: `max_bytes: 100`, gửi 200 byte không xuống dòng → nhận lỗi `invalid_request` rồi đóng.
  - `test_binds_loopback_only`: `server.local_address.ip_address == '127.0.0.1'`.
- [ ] **Step 4:** Run `make test` → các test mới FAIL.
- [ ] **Step 5:** Implement protocol, router, commands, server, settings; viết lại `dialog.rb` (HtmlDialog `set_url(Settings.web_url)`, không callback) và `main.rb` (menu, tự bật bridge, `AICabinet.reload` dừng bridge cũ trước khi nạp lại).
- [ ] **Step 6:** Run `make test` → PASS. Chạy thêm trên máy thật: `ruby -Iextension/test extension/test/bridge_server_test.rb` (Ruby 2.6) → PASS.
- [ ] **Step 7: Commit** `feat(extension): TCP bridge with command router`

### Task 4: Backend modular + SketchupClient

**Files:**
- Create: `server/lib/ai_furniture/{config,helpers}.rb`, `server/lib/ai_furniture/routes/{health,catalog,preview,design,sketchup}.rb`, `server/lib/ai_furniture/services/sketchup_client.rb`
- Move: `server/lib/design_service.rb` → `server/lib/ai_furniture/services/design_service.rb`, `server/lib/prompt.rb` → `server/lib/ai_furniture/services/prompt.rb` (namespace `AIFurniture::Services`)
- Rewrite: `server/app.rb`, `server/config.ru`
- Test: `server/test/test_helper.rb`, `server/test/sketchup_client_test.rb`, `server/test/routes/{catalog,preview,sketchup,design}_test.rb`, move `design_service_test.rb`

**Interfaces:**
- Consumes: `Core::Catalog`, `Core::FurnitureFactory`, giao thức Task 3.
- Produces:
  - `AIFurniture::Config` (`.sketchup_host`, `.sketchup_port`, `.bridge_token`, `.database_url`, `.claude_model`, `.claude_effort`).
  - `Services::SketchupClient.new(host:, port:, token:, connect_timeout: 2, read_timeout: 60)`, `#call(command, params = {}) -> Hash(result)`; raise `SketchupClient::Unavailable` (không kết nối được / timeout), `SketchupClient::Unauthorized`, `SketchupClient::CommandError` (có `#code`, `#details`).
  - `AIFurniture::App` (Sinatra::Base) với `set :sketchup_client`, `set :design_service` để test thay bằng đồ giả.
  - Mapping lỗi: `Unavailable` → 503 "SketchUp chưa mở hoặc cầu nối chưa bật"; `Unauthorized` → 502 "Token không khớp: dán SKETCHUP_BRIDGE_TOKEN trong Extensions → AI Furniture → Cài đặt kết nối"; `CommandError invalid_spec` → 422; khác → 502.
  - Route (spec mục 5.3): `GET /api/v1/health` → `{ok, sketchup: {connected, version?}, db: {connected}}`; `GET /catalog` → `{types: Catalog.entries}`; `POST /preview {spec}` → 200 `{ok, spec, panels, bounds_mm}` hoặc 422 `{ok:false, errors}`; `POST /design` (Task 5 thêm `design_id`); `GET /sketchup/status`; `POST /sketchup/build {spec}` (validate bằng lõi trước, sai → 422 không gọi client); `GET /sketchup/furniture`; `DELETE /sketchup/furniture/:id`.
  - Body JSON hỏng hoặc không phải object → 400 `{ok:false, errors:["Body không phải JSON hợp lệ"]}`.

- [ ] **Step 1: Test client** `sketchup_client_test.rb` dùng `TCPServer` thật trong thread: trả `ok` → `#call` trả `result`; trả `unauthorized` → raise `Unauthorized`; port không ai nghe → `Unavailable`; server nhận rồi im lặng với `read_timeout: 0.2` → `Unavailable`.
- [ ] **Step 2: Test routes** (rack-test, client giả): `/sketchup/status` khi client raise `Unavailable` → 503 và message tiếng Việt ở trên; `/sketchup/build` spec sai → 422 và client giả không được gọi; build ok → 200 có `persistent_id`; `/preview` body `"abc"` → 400; `/catalog` có 5 loại; `/health` khi SketchUp tắt vẫn 200 với `sketchup.connected == false`.
- [ ] **Step 3:** Run `make test` → FAIL.
- [ ] **Step 4:** Implement; xóa route cũ.
- [ ] **Step 5:** Run `make test` → PASS.
- [ ] **Step 6: Commit** `feat(server): modular /api/v1 and sketchup client`

### Task 5: Lưu trữ PostgreSQL

**Files:**
- Create: `server/db/migrations/001_create_designs.rb`, `server/lib/ai_furniture/db.rb`, `server/lib/ai_furniture/repositories/design_repository.rb`, `server/lib/ai_furniture/routes/designs.rb`
- Modify: `server/lib/ai_furniture/routes/design.rb`, `server/lib/ai_furniture/services/design_service.rb` (trả thêm `usage: {model, input_tokens, output_tokens}`), root `Makefile` (`db-migrate`, `db-reset`)
- Test: `server/test/design_repository_test.rb`, `server/test/routes/designs_test.rb`

**Interfaces:**
- Consumes: `Config.database_url`, `FurnitureFactory`, `DesignService#call -> {ok, spec, errors, usage}`.
- Produces:
  - Bảng đúng spec mục 5.6; `design_revisions.design_id` FK `ON DELETE CASCADE`; index `designs(updated_at)`.
  - `Repositories::DesignRepository.new(db)`:
    - `#list(template: nil) -> Array<Hash>` (không có revisions, `updated_at` giảm dần)
    - `#find(id) -> Hash | nil` (có `revisions`, mới nhất trước)
    - `#create(name:, spec:, is_template: false, revision: {source:, prompt: nil, model: nil, input_tokens: nil, output_tokens: nil}) -> Hash`
    - `#update(id, name: nil, spec: nil, is_template: nil, revision: nil) -> Hash | nil` (chỉ thêm revision khi `spec` đổi)
    - `#delete(id) -> Boolean`
    - Mọi `spec` truyền vào đã hợp lệ (route chịu trách nhiệm validate).
  - Route `/api/v1/designs*` đúng bảng spec mục 5.6; `POST /design` có `design_id` không tồn tại → 404.
  - Test chạy trên `TEST_DATABASE_URL`, mỗi test bọc `DB.transaction(rollback: :always)`.

- [ ] **Step 1: Test repository**: create → find có 1 revision `manual`; update cùng spec → vẫn 1 revision; update spec khác → 2 revision, mới nhất trước; `list(template: true)` chỉ trả mẫu; delete → find nil và revision mất.
- [ ] **Step 2: Test routes**: POST `/designs` spec sai → 422 không ghi DB; GET `/designs/999` → 404; PATCH đổi `is_template` → 200; DELETE → 204 rồi GET → 404; POST `/design` (DesignService giả trả spec + usage) không có `design_id` → tạo design mới, revision `ai` có `prompt`, `model`, token; có `design_id` → cùng id, thêm revision.
- [ ] **Step 3:** Run `make test` → FAIL.
- [ ] **Step 4:** Implement migration, db, repository, routes; `Makefile`: `db-migrate` (`docker compose run --rm api bundle exec rake db:migrate`), `db-reset` (drop/create DB dev rồi migrate).
- [ ] **Step 5:** Run `make db-migrate && make test` → PASS.
- [ ] **Step 6: Commit** `feat(server): store designs and revisions in postgres`

### Task 6: UI chỉ gọi backend

**Files:**
- Create: `ui/src/api/client.ts`, `ui/src/hooks/useSketchupStatus.ts`, `ui/src/components/{StatusBar,SavedDesigns,BuiltFurniture}.tsx`
- Modify: `ui/vite.config.ts`, `ui/package.json` (bỏ `vite-plugin-singlefile`; `gen:types` đọc `../shared/...`), `ui/src/App.tsx`, `ui/src/types/index.ts`, `ui/src/components/SpecForm.tsx` (danh sách loại từ catalog), `ui/src/styles.css`
- Delete: `ui/src/api/design.ts`, `ui/src/bridge/sketchup.ts`

**Interfaces:**
- Consumes: các route Task 4 + Task 5.
- Produces: `api` object trong `client.ts` với `catalog()`, `preview(spec)`, `design(prompt, currentSpec, designId?)`, `sketchupStatus()`, `build(spec)`, `listBuilt()`, `deleteBuilt(id)`, `listDesigns(template?)`, `getDesign(id)`, `createDesign(...)`, `updateDesign(id, patch)`, `deleteDesign(id)`; mọi hàm trả `Promise<{ ok: true, data } | { ok: false, status, errors }>`, không throw khi mạng lỗi. `useSketchupStatus()` poll 5 s → `{connected, version?, message?}`.
- Vite: `base: '/'`, `server.proxy['/api'] = process.env.API_PROXY_TARGET ?? 'http://localhost:4567'`.

- [ ] **Step 1:** Implement client + hook; App: StatusBar trên cùng, cột trái SavedDesigns (lọc tất cả/mẫu, mở, xóa, khôi phục revision), giữa Chat + SpecForm + Preview, nút "Lưu" / "Đánh dấu là mẫu" / "Dựng trong SketchUp" (disabled khi chưa kết nối, tooltip lý do), BuiltFurniture (danh sách + xóa).
- [ ] **Step 2: Verify** `make test` → `tsc -b` không lỗi; `make up`, mở http://localhost:5173 → thấy catalog 5 loại, preview chạy, StatusBar "SketchUp chưa kết nối".
- [ ] **Step 3: Commit** `feat(ui): browser UI talks to backend only`

### Task 7: Kiểm thử đầu-cuối, đóng gói, tài liệu

**Files:**
- Modify: `Makefile` (`package`, `link`, `bridge-fake`), `README.md`, `docs-AI/02-plan-base-code-ai-tu.md` (ghi chú đã được thay bởi 03/04)

- [ ] **Step 1:** `make package` → `dist/ai_cabinet-0.2.0.rbz` (bump `VERSION` và loader lên `0.2.0`); `unzip -l` có `ai_cabinet/bridge/server.rb`, không có `ai_cabinet/html`.
- [ ] **Step 2:** `make link SKETCHUP_VERSION=2026` khi thư mục Plugins chưa có → thông báo lỗi rõ ràng, exit ≠ 0.
- [ ] **Step 3: E2E** `make up`; `make bridge-fake` (nền); `curl -s localhost:4567/api/v1/health` → `sketchup.connected: true`, `db.connected: true`; `curl -X POST localhost:4567/api/v1/sketchup/build -d '{"spec":{"type":"bed"}}'` → 200 có `persistent_id`; `GET /api/v1/sketchup/furniture` → 1 món; dừng fake bridge → `/sketchup/status` 503.
- [ ] **Step 4:** README: yêu cầu, `make setup`, dán token vào SketchUp, `make up`, `make link`, bảng lệnh Makefile, cách thêm loại nội thất / lệnh cầu nối / bảng DB.
- [ ] **Step 5: Commit** `docs: docker workflow and e2e check`
