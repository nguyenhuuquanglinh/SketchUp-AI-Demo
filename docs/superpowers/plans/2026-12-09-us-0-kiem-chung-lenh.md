# US-0 – Kiểm chứng lệnh gửi SketchUp: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ghi lại mọi lời gọi SketchUp API mà extension thực hiện khi dựng (trên SketchUp giả lập), rồi tự động đối chiếu với danh sách tấm của `FurnitureFactory`. Chưa có SketchUp Pro vẫn chứng minh được lệnh dựng khớp đầu vào.

**Architecture:**
- `fake_sketchup.rb` có thêm `Sketchup::CallLog`, gắn vào từng `Model`; mọi entity tạo từ model đó ghi vào cùng một log.
- `BuildVerifier` dựng lại danh sách tấm từ log (định nghĩa component → kích thước, instance → vị trí và vật liệu), rồi so với `FurnitureFactory.build(spec).panels`.
- `bin/fake_bridge.rb` bọc router để ghi log mỗi lần `build_furniture` ra file.
- `bin/verify_build_log.rb` đối chiếu một file log đã lưu.
- **Không đổi code extension phát hành** (`extension/ai_cabinet/**`). Chỉ đổi phần giả lập, test và `bin/`.

**Tech Stack:** Ruby (minitest), Make, Docker (`make test`), Ruby hệ thống 2.6.10 (`/usr/bin/ruby`, có trên máy).

**Spec:** `docs-AI/specs/giai-doan-2/spec.md` (US-0, FR-01..04, AS-0.1..0.6) · `docs-AI/specs/giai-doan-2/plan.md` (mục Extension và giả lập) · `docs-AI/specs/giai-doan-2/tasks.md` (T001–T008)

## Global Constraints

- Code trong `extension/test/support/` và `bin/` **chạy được trên Ruby 2.6** (fake_bridge chạy bằng Ruby hệ thống). Không dùng `it`, endless method, pattern matching, `Hash#except`, `filter_map`, `Array#sum` với block trên Hash của Ruby < 2.4 (2.6 có `sum`, được dùng).
- Mọi số đo trong log là **mm**, làm tròn 3 chữ số thập phân. Dung sai đối chiếu **≤ 0,5 mm**.
- Mỗi lần dựng có **đúng một** cặp `start_operation` / `commit_operation`. Lỗi giữa chừng thì `abort_operation` và không có `commit`.
- Log **không chứa token** cầu nối.
- Thư mục log `tmp/bridge-logs/` ở gốc repo, được git bỏ qua.
- Thông báo cho người dùng bằng tiếng Việt.
- Test chạy trong `make test` (Ruby 3.2 trong container: `server/Rakefile` gom cả `extension/test/**/*_test.rb`).

## Review Focus

1. **Hai tấm cùng tên trong một món** → verifier ghép nhầm. Kỳ vọng: báo lỗi "tên tấm trùng". Test ở Task 2 (`test_duplicate_names_reported`) và Task 3 (assert tên duy nhất cho mọi loại).
2. **Log có token** → lộ token khi gửi file nhật ký cho người khác. Kỳ vọng: file `.json` không có khoá `token`. Test ở Task 4 (`test_token_is_not_written`).
3. **Dựng nhiều món trong một phiên fake_bridge** → log món 2 lẫn lời gọi của món 1. Kỳ vọng: mỗi file chỉ chứa lời gọi của đúng lần dựng đó. Test ở Task 4 (`test_each_build_gets_only_its_own_calls`).
4. **Lệnh dựng bị từ chối** (spec sai, `no_model`) → không mở operation. Kỳ vọng: file log vẫn ghi lệnh + lỗi, verifier báo "không có lần dựng". Test ở Task 4 (`test_failed_build_is_logged_with_error`).
5. **Tấm có kích thước 0 hoặc bị generator bỏ qua** (`add` bỏ tấm `sx <= 0`) → số tấm trong log ít hơn danh sách. Đối chiếu đúng với `panels` thực tế, không với số tấm "kỳ vọng". Test ở Task 3 dùng spec biên cho mỗi loại.

---

## Rủi ro (theo vai trò PM)

| # | Rủi ro | Cách giảm | Làm sớm ở |
|---|---|---|---|
| R1 | **Kỹ thuật:** cách dựng lại kích thước từ `add_face` + `pushpull` sai (thứ tự điểm, đơn vị inch ↔ mm) thì verifier xanh giả hoặc đỏ giả | Task 2 có test "làm hỏng có chủ đích" (lệch 1 mm, thiếu tấm, sai vật liệu) phải đỏ; Task 1 test đổi đơn vị chính xác | Task 1–2 (đầu tiên) |
| R2 | **Phạm vi:** dễ trôi sang sửa extension thật (`furniture_builder.rb`) hoặc thêm lệnh cầu nối | Ràng buộc trên: chỉ sửa giả lập, test, `bin/`. Nếu verifier phát hiện lỗi thật trong builder → ghi "Việc sau" trong PR, hỏi trước khi sửa | Mọi task |
| R3 | **Phụ thuộc môi trường:** `make test` cần Docker; `check-core-syntax` cần `/usr/bin/ruby` | Đã kiểm: Docker chạy, Ruby 2.6.10 có. Task 8 bỏ qua có cảnh báo nếu thiếu Ruby | Task 8 |

## Ước lượng và thứ tự (lát cắt dọc)

Thứ tự đi theo một đường xuyên suốt: ghi log (1) → đối chiếu (2) → chạy cho mọi loại (3) → ra file thật từ cầu nối giả lập (4) → đối chiếu file (5). Sau đó làm các phần bổ trợ (6–8).

| Task | Việc (tasks.md) | Cỡ | AS kiểm chứng |
|---|---|---|---|
| 1 | T001 CallLog | M | AS-0.2 |
| 2 | T002 BuildVerifier | M | AS-0.3, AS-0.4 |
| 3 | T003 test mọi loại | M | AS-0.4, AS-0.5 |
| 4 | T004 log của fake_bridge | M | AS-0.1, AS-0.2 |
| 5 | T005 `make verify-log` | S | AS-0.1, AS-0.3 |
| 6 | T006 lỗi tiếng Việt + spec server gửi đi = spec xem trước | S | AS-0.1, AS-0.6 |
| 7 | T007 tài liệu giới hạn + kiểm tra tay | S | FR-04 |
| 8 | T008 `make check-core-syntax` | S | R5 của plan |

Tổng khoảng 6–10 giờ.

**Cách kiểm chứng từng AS:**

| AS | Cách kiểm |
|---|---|
| AS-0.1 | Task 6 (test route: spec gửi cho `SketchupClient` = spec `/preview` trả về). Task 4–5 (log chứa params; `verify-log` dựng lại từ đó). Bằng tay ở B4: `make up` + `make bridge-fake` → dựng từ web → `make verify-log` |
| AS-0.2 | Task 1 (log theo thứ tự, mm). Task 4 (`.txt` dễ đọc: tên, vai trò, vị trí, kích thước, vật liệu) |
| AS-0.3 | Task 2 + Task 3 |
| AS-0.4 | Task 2 (đếm cặp start/commit) + Task 3 (ca lỗi giữa chừng → abort) |
| AS-0.5 | Task 3: 5 loại hiện có × (mặc định + biên). 4 loại mới tự vào khi US-5 đăng ký trong `Catalog` |
| AS-0.6 | Task 6: 3 ca lỗi của `/sketchup/build` → 503 / 502 / 409 kèm câu tiếng Việt; UI đã hiện `r.errors` và `run()` luôn tắt `busy` trong `finally` |

---

### Task 1: `CallLog` trong SketchUp giả lập (T001)

**Files:**
- Modify: `extension/test/support/fake_sketchup.rb`
- Test: `extension/test/call_log_test.rb` (mới)

**Interfaces:**
- Produces:
  - `Sketchup::CallLog` với `#record(op, data = {}) -> Hash`, `#entries -> Array<Hash>`, `#mark -> Integer` (vị trí hiện tại), `#since(mark) -> Array<Hash>`.
  - `Sketchup::Model#call_log -> Sketchup::CallLog`.
  - Mỗi entry dạng `{'op' => String, ...}` (khoá String để ghi JSON trực tiếp):

| op | khoá thêm (mm, làm tròn 3 số) |
|---|---|
| `start_operation` | `name` |
| `commit_operation`, `abort_operation` | – |
| `add_group` | `group_id` (= `persistent_id`) |
| `group.name=` | `group_id`, `name` |
| `set_attribute` | `target` (`group:<id>` hoặc `instance:<n>`), `dict`, `key`, `value` |
| `definitions.add` | `definition` (tên) |
| `add_face` | `definition`, `points_mm` (mảng `[x,y,z]`) |
| `face.reverse!` | `definition` |
| `pushpull` | `definition`, `distance_mm` |
| `add_instance` | `instance` (số thứ tự trong model, từ 1), `definition`, `group_id`, `origin_mm` |
| `instance.name=` | `instance`, `name` |
| `instance.material=` | `instance`, `material` (tên vật liệu) |
| `group.transform!` | `group_id`, `origin_mm` |

- Cách nối log: `Model` tạo `CallLog` và truyền xuống `Entities.new(log, owner)`, `Definitions.new(log)`, `Group.new(log)`, `ComponentDefinition.new(name, log)`, `Face.new(log, definition_name)`, `ComponentInstance.new(definition, transformation, log, index, group_id)`. Tham số mới đều có mặc định `nil`, để test cũ tạo đối tượng trực tiếp vẫn chạy. `nil` thì không ghi.
- Đổi đơn vị: `v.to_f * 25.4` rồi `round(3)`. Builder truyền inch (`.mm`).

- [ ] **Step 1: Viết test đỏ** `extension/test/call_log_test.rb`:
  - `test_records_build_in_order_with_mm`: dựng `'type' => 'bookshelf'` bằng `FurnitureBuilder` trên `Sketchup::Model.new`. `ops = model.call_log.entries.map { |e| e['op'] }`:
    - `ops.first == 'start_operation'`, `ops.last == 'commit_operation'`;
    - có `add_group` trước mọi `add_instance`;
    - mỗi `definitions.add` có đúng một `add_face` và một `pushpull` theo sau.
  - `test_units_are_mm` (cùng kệ sách mặc định, rộng 800, ván 18): `size_x` dựng lại từ `points_mm` của `add_face` cho `'Hông trái'` = `18.0`, sai số 0.001. Entry `add_instance` của `'Hông phải'` có `origin_mm[0]` = `800 - 18 = 782.0`. Lấy 800 và 18 từ `Defaults.apply('type' => 'bookshelf')`, không viết cứng, vì US-1 sẽ đổi ván mặc định thành 17.
  - `test_material_and_role_recorded`: có entry `instance.material=` với `material` bắt đầu bằng `'AI - '`; có `set_attribute` với `key == 'role'`.
  - `test_mark_and_since`: `m = log.mark`, dựng thêm một món → `log.since(m).first['op'] == 'start_operation'`, không chứa entry trước `m`.
  - `test_existing_objects_without_log_still_work`: `Sketchup::Entities.new.add_face([0,0,0],[1,0,0],[1,1,0])` không lỗi.
- [ ] **Step 2:** Chạy `cd extension && ruby -Itest test/call_log_test.rb`. Kỳ vọng: FAIL (`undefined method call_log`).
- [ ] **Step 3:** Hiện thực trong `fake_sketchup.rb` theo Interfaces. `Face` nhớ `definition_name`; `Entities` biết owner (`:definition` + tên, hoặc `:group` + id) để ghi đúng khoá.
- [ ] **Step 4:** Chạy lại Step 2 → PASS. Chạy cả `cd extension && rake test` → toàn bộ PASS (test cũ không vỡ).
- [ ] **Step 5:** `/usr/bin/ruby -c extension/test/support/fake_sketchup.rb` → `Syntax OK`.
- [ ] **Step 6:** Đánh `[x]` T001 trong `docs-AI/specs/giai-doan-2/tasks.md`; commit `test(fake): record SketchUp API calls in mm [US-0]`.

### Task 2: `BuildVerifier` (T002)

**Files:**
- Create: `extension/test/support/build_verifier.rb`
- Test: `extension/test/build_verifier_test.rb`

**Interfaces:**
- Consumes: entry của Task 1.
- Produces: `AICabinet::Testing::BuildVerifier.verify(entries, spec, tolerance_mm: 0.5) -> Result`.
  - `Result = Struct.new(:ok, :errors, :panels)`:
    - `ok` là Boolean;
    - `errors` là `Array<String>` tiếng Việt;
    - `panels` là `Array<Hash>` các tấm dựng lại, mỗi tấm `{'name','role','x','y','z','size_x','size_y','size_z','material'}` (mm, tương đối so với gốc group).
  - Hằng `TOLERANCE_MM = 0.5`.
- Dựng lại tấm:
  - Kích thước: lấy từ `add_face` của definition (khoảng chênh lớn nhất của x và y trong `points_mm`) và `distance_mm` của `pushpull`.
  - Vị trí: `origin_mm` của `add_instance`.
  - Vật liệu và vai trò: từ entry `instance.material=` và `set_attribute(key: 'role')` của instance đó.
- Vật liệu kỳ vọng của một `Panel`: `AICabinet::SketchupBridge::Materials.new(Sketchup::Model.new, spec['material'])[panel.material].name`. Dùng một model riêng nên không ghi vào log đang kiểm.
- Spec kỳ vọng: `AICabinet::Core::FurnitureFactory.build(spec)`. Spec không hợp lệ thì `ok: false`, `errors` là lỗi của factory.
- Các lỗi phải báo (mỗi loại một câu, có tên tấm):
  - `"Thiếu tấm: <tên>"`;
  - `"Thừa tấm: <tên>"`;
  - `"Tên tấm trùng: <tên>"`;
  - `"<tên>: lệch <trường> <giá trị log> ≠ <giá trị kỳ vọng>"`;
  - `"<tên>: vật liệu <log> ≠ <kỳ vọng>"`;
  - `"<tên>: vai trò …"`;
  - `"Cần đúng 1 lần start/commit, có <n> start, <m> commit"`;
  - `"Có abort_operation"`;
  - `"Không có lần dựng nào trong nhật ký"`.

- [ ] **Step 1: Test đỏ** `build_verifier_test.rb`. Helper `built_entries(spec)` dựng bằng `FurnitureBuilder` trên model mới và trả `model.call_log.entries`.
  - `test_matching_build_passes`: wardrobe mặc định → `ok`, `errors == []`, `panels.size == FurnitureFactory.build(spec).panels.size`.
  - `test_shifted_panel_fails`: sửa `origin_mm[0] += 1.0` ở `add_instance` của `'Hông phải'` → không ok, `errors` có `"Hông phải"` và `"x"`.
  - `test_within_tolerance_passes`: lệch `0.4` → ok.
  - `test_missing_panel_fails`: xoá entry `add_instance` của `'Nóc'` → errors có `"Thiếu tấm: Nóc"`.
  - `test_wrong_material_fails`: đổi `material` của `'Hậu'` thành `'AI - X'` → errors có `"Hậu: vật liệu"`.
  - `test_duplicate_names_reported`: nhân đôi entry `add_instance` của `'Đáy'` → errors có `"Tên tấm trùng: Đáy"`.
  - `test_requires_single_start_commit`: bỏ `commit_operation` → errors có `"start/commit"`; thêm `abort_operation` → errors có `"abort"`.
  - `test_empty_log`: `verify([], spec)` → errors `["Không có lần dựng nào trong nhật ký"]`.
- [ ] **Step 2:** `cd extension && ruby -Itest test/build_verifier_test.rb` → FAIL (uninitialized constant).
- [ ] **Step 3:** Hiện thực `build_verifier.rb`. File tự `require_relative` `fake_sketchup` và `../../ai_cabinet/sketchup/furniture_builder`.
- [ ] **Step 4:** Chạy lại → PASS; `cd extension && rake test` → PASS; `/usr/bin/ruby -c` → OK.
- [ ] **Step 5:** `[x]` T002; commit `test: BuildVerifier compares build log with FurnitureFactory [US-0]`.

### Task 3: Đối chiếu cho mọi loại nội thất (T003)

**Files:**
- Test: `extension/test/build_verification_test.rb`

**Interfaces:**
- Consumes: `BuildVerifier.verify`, `AICabinet::Core::Catalog.types`.
- Spec biên (một hằng `EDGE_SPECS` trong test, khoá theo loại). Loại nào không có trong `EDGE_SPECS` thì **test fail** với thông báo "thêm spec biên cho <loại>", để loại mới của US-5 không lọt.
  - `wardrobe`: `cabinet.width 6000`, `sections` = 3 khoang `{drawers: 2, doors: 2, shelves: 1}`.
  - `kitchen_base`: `width 150` (nhỏ nhất), `sections: [{doors: 1}]`.
  - `kitchen_wall`: `height 150`, `depth 150`.
  - `bookshelf`: `plinth_height 0`, `sections` 4 khoang `shelves: 6`.
  - `bed`: `mattress_width 2400`, `mattress_length 2400`, `slat_count 0`.

- [ ] **Step 1: Test đỏ.**
  - Mỗi `type × [mặc định, biên]` sinh một test bằng `define_method`, tên `test_<type>_<default|edge>`: dựng trên model mới rồi `assert result.ok, result.errors.join("\n")`.
  - `test_every_type_has_edge_spec`.
  - `test_panel_names_unique_per_type`: với mỗi loại × 2 spec, `names.uniq.size == names.size`.
  - `test_failure_midway_aborts`: dựng wardrobe với `Sketchup::Face#pushpull` bị stub ném `RuntimeError` từ lần gọi thứ 3 (dùng `Minitest::Mock`/`stub`). Kiểm:
    - `ops` chứa `abort_operation`, không chứa `commit_operation`;
    - `builder.build(...)[:ok] == false`;
    - `BuildVerifier.verify(...)` có lỗi `"abort"`.
- [ ] **Step 2:** `cd extension && ruby -Itest test/build_verification_test.rb` → kỳ vọng FAIL trước khi có `EDGE_SPECS` (test_every_type_has_edge_spec).
- [ ] **Step 3:** Thêm `EDGE_SPECS`. Nếu ca biên lộ **lỗi thật** của generator hoặc builder thì **dừng**: ghi tên ca và lỗi, báo người dùng (rủi ro R2), không sửa `extension/ai_cabinet/**` trong story này nếu chưa được đồng ý.
- [ ] **Step 4:** PASS; `make test` → PASS toàn bộ.
- [ ] **Step 5:** `[x]` T003; commit `test: verify build log for every furniture type, default + edge [US-0]`.

### Task 4: Cầu nối giả lập ghi nhật ký (T004)

**Files:**
- Create: `extension/test/support/build_log_writer.rb`
- Modify: `bin/fake_bridge.rb`, `.gitignore` (thêm `tmp/`)
- Test: `extension/test/build_log_writer_test.rb`

**Interfaces:**
- Produces:
  - `AICabinet::Testing::LoggingRouter.new(router, model:, writer:)`: có `#handle(line) -> String` giống `CommandRouter#handle`. Trước khi gọi router thì `mark`. Nếu request là `build_furniture` thì sau khi gọi, `writer.write(request_without_token, response_hash, model.call_log.since(mark))`. Các lệnh khác (ping, status) không ghi.
  - `AICabinet::Testing::BuildLogWriter.new(dir)`: `#write(request, response, entries) -> [json_path, txt_path]`.
    - Tên file: `YYYYMMDD-HHMMSS-<slug tên món>` (slug: bỏ dấu tiếng Việt, chữ thường, `-`; trùng giây thì thêm `-2`, `-3`).
    - JSON: `{'version' => 1, 'logged_at', 'command', 'params', 'response', 'calls' => entries}`. Không có khoá `token`.
    - TXT: tiêu đề (tên món, thời gian, ok/lỗi), rồi bảng mỗi tấm một dòng `tên | vai trò | x,y,z | dài×rộng×dày | vật liệu` (lấy từ `BuildVerifier`), cuối cùng là danh sách lời gọi API theo thứ tự.

- [ ] **Step 1: Test đỏ** `build_log_writer_test.rb` (thư mục tạm bằng `Dir.mktmpdir`):
  - `test_build_writes_json_and_txt`: router thật (`CommandRouter` với token `'t'`) bọc trong `LoggingRouter`; gửi một dòng `build_furniture` wardrobe → có 2 file. JSON có `params.spec.type == 'wardrobe'`. `BuildVerifier.verify(json['calls'], json['params']['spec']).ok`.
  - `test_token_is_not_written`: chuỗi `'t'` dạng giá trị token không xuất hiện ở khoá `token`; JSON không có khoá `token`.
  - `test_each_build_gets_only_its_own_calls`: dựng 2 món liên tiếp → file thứ 2 có đúng 1 `start_operation`.
  - `test_failed_build_is_logged_with_error`: spec `{'type' => 'wardrobe', 'cabinet' => {'width' => 50}}` → vẫn ghi file; `response.ok == false`; `calls` rỗng.
  - `test_non_build_commands_not_logged`: `ping` → không có file.
  - `test_txt_lists_panels_in_mm`: `.txt` có dòng chứa `Hông trái` và `18`.
- [ ] **Step 2:** FAIL.
- [ ] **Step 3:** Hiện thực. `bin/fake_bridge.rb`: tạo `BuildLogWriter.new(File.join(root, 'tmp', 'bridge-logs'))`, bọc router, mỗi lần ghi in `Nhật ký: <đường dẫn .txt>`. Thêm `tmp/` vào `.gitignore`.
- [ ] **Step 4:** PASS. Thử tay: `ruby bin/fake_bridge.rb` khởi động không lỗi (Ctrl+C). `/usr/bin/ruby -c bin/fake_bridge.rb` → OK.
- [ ] **Step 5:** `[x]` T004; commit `feat(fake-bridge): write a build log per build_furniture [US-0]`.

### Task 5: `make verify-log` (T005)

**Files:**
- Create: `bin/verify_build_log.rb`
- Modify: `Makefile` (target `verify-log`, thêm vào `.PHONY` và `help`)
- Test: `extension/test/verify_build_log_test.rb`

**Interfaces:**
- Produces: `bin/verify_build_log.rb <file.json>`.
  - Exit 0 và in `ĐẠT: <n> tấm khớp (sai lệch ≤ 0,5 mm), 1 bước Undo`.
  - Exit 1 và in từng lỗi của verifier.
  - Exit 2 nếu thiếu file hoặc file không đúng định dạng (`version != 1`).
  - `make verify-log FILE=…`. Không có `FILE` thì dùng file `.json` mới nhất trong `tmp/bridge-logs/`.

- [ ] **Step 1: Test đỏ.** Chạy script bằng `Open3.capture2e(RbConfig.ruby, script, path)`:
  - file đúng → exit 0, có `ĐẠT`;
  - file bị sửa `origin_mm` → exit 1, có `Hông phải`;
  - file không tồn tại → exit 2.
- [ ] **Step 2:** FAIL. **Step 3:** Hiện thực + Makefile.
- [ ] **Step 4:** PASS; `make verify-log FILE=<file thật từ Task 4>` → ĐẠT.
- [ ] **Step 5:** `[x]` T005; commit `feat: make verify-log checks a saved build log [US-0]`.

### Task 6: Lỗi tiếng Việt và spec gửi đi = spec xem trước (T006)

**Files:**
- Test: `server/test/routes/sketchup_routes_test.rb`
- Modify (chỉ khi test đỏ vì thiếu): `server/lib/ai_furniture/helpers.rb`, `ui/src/components/BuiltFurniture.tsx`

**Interfaces:**
- Consumes: `TestDoubles::FakeSketchupClient` (đã có); các hằng `SKETCHUP_UNAVAILABLE`, `SKETCHUP_UNAUTHORIZED` trong `helpers.rb`.

- [ ] **Step 1: Test** (thêm vào `SketchupRoutesTest`):
  - `test_build_when_bridge_off_is_503_vietnamese`: `Client::Unavailable` → 503, `errors == ['SketchUp chưa mở hoặc cầu nối chưa bật']`.
  - `test_build_wrong_token_is_502_vietnamese`: → 502, khớp `/Cài đặt kết nối/`.
  - `test_build_no_model_is_409_vietnamese`: `CommandError.new('no_model', 'Chưa mở model nào trong SketchUp: mở hoặc tạo một file trước')` → 409, `errors.first` khớp `/Chưa mở model/`.
  - `test_build_sends_exactly_the_previewed_spec` (AS-0.1): `post_json '/api/v1/preview', 'spec' => s` lấy `json['spec']`, rồi `post_json '/api/v1/sketchup/build', 'spec' => s` → `@client.calls.last[1]['spec'] == previewed_spec`. Làm với `s` thiếu nhiều trường (`{'type' => 'wardrobe', 'cabinet' => {'width' => 1500}}`).
- [ ] **Step 2:** `make test`. Kỳ vọng: các test này **có thể xanh ngay** (code đã có). Nếu xanh thì đây là test khoá hành vi, ghi rõ trong commit. Nếu đỏ thì sửa tối thiểu.
- [ ] **Step 3:** UI: xác nhận `App.tsx` `run()` tắt `busy` trong `finally` và hiện `r.errors`; `client.ts` bắt lỗi `fetch` trả câu tiếng Việt. Nếu `BuiltFurniture` hiện lỗi tiếng Anh ở ca mạng thì sửa. Kiểm bằng playwright ở B4 (dừng `make bridge-fake` rồi bấm dựng).
- [ ] **Step 4:** `make test` PASS. `[x]` T006; commit `test: lock Vietnamese bridge errors and previewed spec == built spec [US-0]`.

### Task 7: Tài liệu giới hạn và kiểm tra tay (T007)

**Files:**
- Create: `docs-AI/kiem-tra-tay-sketchup-pro.md`
- Modify: `README.md` (mục "Kiểm chứng lệnh dựng"), `docs-AI/sketchup-ruby-api/README.md` (thêm link)

- [ ] **Step 1:** Viết `kiem-tra-tay-sketchup-pro.md`:
  - **Giả lập chứng minh được:** đúng tên hàm, thứ tự, số đo mm, một bước Undo, vật liệu và vai trò từng tấm.
  - **Giả lập không chứng minh được** (FR-04): hướng mặt và pháp tuyến thật, đơn vị nội bộ khi làm tròn, khác biệt phiên bản SketchUp, hiệu năng với món lớn, hiển thị vật liệu.
  - **Checklist khi có SketchUp Pro:** cài `.rbz`, token, dựng đủ 9 loại, Undo một lần, so kích thước bằng Tape Measure với bảng xem trước, Entity Info đúng tên và vật liệu, xoá món qua UI.
- [ ] **Step 2:** README thêm mục ngắn: `make bridge-fake` → dựng từ web → xem `tmp/bridge-logs/*.txt` → `make verify-log`.
- [ ] **Step 3:** `[x]` T007; commit `docs: simulator limits and manual SketchUp Pro checklist [US-0]`.

### Task 8: `make check-core-syntax` (T008)

**Files:**
- Modify: `Makefile`

**Interfaces:**
- Produces: target `check-core-syntax`.
  - Không có `/usr/bin/ruby` → in `Bỏ qua: không có Ruby hệ thống` và exit 0.
  - Có thì chạy `/usr/bin/ruby -c` trên `extension/ai_cabinet/core/**/*.rb`, `extension/test/support/*.rb`, `bin/*.rb`; file nào lỗi thì in tên và exit 1.
  - **Không** gọi trong `make test`, vì `make test` chạy trong container. Có thể gọi riêng và ở B4.

- [ ] **Step 1:** Thử đỏ: tạo tạm một file có `it` trong `extension/ai_cabinet/core/` → target exit 1. Xoá file tạm.
- [ ] **Step 2:** Hiện thực target; chạy trên repo → exit 0.
- [ ] **Step 3:** `[x]` T008; commit `chore: make check-core-syntax guards Ruby 2.6 compatibility [US-0]`.

---

## Self-review

- Spec coverage:
  - FR-01: Task 1 + Task 4.
  - FR-02: Task 2 + Task 3.
  - FR-03: Task 6.
  - FR-04: Task 7.
  - AS-0.1..0.6: bảng "Cách kiểm chứng".
  - AS-0.5: mới có 5 loại; 4 loại mới do US-5 thêm, và Task 3 tự fail nếu loại mới thiếu spec biên.
- Tên thống nhất: `Sketchup::CallLog`, `Model#call_log`, `AICabinet::Testing::BuildVerifier.verify`, `AICabinet::Testing::BuildLogWriter`, `AICabinet::Testing::LoggingRouter`.
- Ngoài phạm vi (ghi "Việc sau" nếu gặp): sửa `furniture_builder.rb`, thêm lệnh cầu nối, timeout phía UI.
