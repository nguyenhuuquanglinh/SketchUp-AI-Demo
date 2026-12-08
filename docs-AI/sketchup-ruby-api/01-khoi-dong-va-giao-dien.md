# 01 – Khởi động extension và giao diện

## Đăng ký extension

`extension/ai_cabinet.rb:12-19`

| API | Việc |
|---|---|
| `SketchupExtension.new(tên, đường_dẫn)` | Khai báo extension, trỏ tới file nạp chính `ai_cabinet/main` |
| `Sketchup.register_extension(ex, true)` | Đăng ký với Extension Manager, `true` = bật sẵn |
| `file_loaded?(__FILE__)` / `file_loaded(__FILE__)` | Đánh dấu file đã nạp, tránh tạo menu hai lần khi nạp lại |

`AICabinet.reload` trong `main.rb` nạp lại code mà không phải khởi động lại SketchUp (gõ trong Ruby Console).

## Menu và toolbar

`extension/ai_cabinet/main.rb:46-66`

| API | Việc |
|---|---|
| `UI.menu('Extensions').add_submenu('AI Furniture')` | Menu con trong Extensions |
| `menu.add_item(nhãn) { ... }`, `add_separator` | Các mục: mở giao diện, mở trình duyệt, cài đặt kết nối, bật/tắt cầu nối, trạng thái |
| `UI::Toolbar.new`, `UI::Command.new` | Nút trên toolbar mở giao diện |
| `UI.openURL(url)` | Mở giao diện web bằng trình duyệt mặc định |

## Hộp thoại

| API | Dùng ở | Việc |
|---|---|---|
| `UI.inputbox(prompts, values, tiêu_đề)` | `main.rb:27` | Nhập cổng, token, URL web |
| `UI.messagebox(text)` | `main.rb` | Báo lỗi, trạng thái |
| `UI::HtmlDialog.new(...)` | `ui/dialog.rb:24-33` | Cửa sổ web bên trong SketchUp, nạp `http://localhost:5173`. Không dùng callback JS↔Ruby: giao diện chỉ gọi backend |

## Lưu cài đặt

`extension/ai_cabinet/settings.rb:12-38`

| API | Việc |
|---|---|
| `Sketchup.read_default(section, key, mặc_định)` | Đọc cổng cầu nối, token, URL web |
| `Sketchup.write_default(section, key, giá_trị)` | Lưu lại; giá trị giữ qua các lần mở SketchUp |

Token nằm trong cài đặt của SketchUp trên máy người dùng, không nằm trong repo.
