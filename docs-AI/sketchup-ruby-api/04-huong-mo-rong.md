# 04 – Phần API sẽ cần khi mở rộng

Chưa dùng trong code. Ghi lại để tra khi làm tính năng tương ứng.

| Tính năng | API | Ghi chú |
|---|---|---|
| **Bảng cắt ván, bảng kê vật tư** | Duyệt `group.entities` → `ComponentInstance`; `instance.definition.bounds`, `instance.material`, `get_attribute('ai_cabinet', 'role')` | Mỗi tấm ván đã là một component có vai trò và vật liệu, nên chỉ cần đọc ra. Nên tính từ spec trong `core/` trước, đọc model chỉ để đối chiếu |
| **Chụp viewport gửi lại AI** | **Đã dùng từ US-9** (`bridge/commands.rb` → `CaptureView < ExportModel`): `model.active_view.write_image(filename:, width: 1280, height: 720, antialias: true, transparent: false)`, khung nhìn hiện tại, ảnh xoá ngay sau khi đọc. Chưa dùng: `view.camera` / `Sketchup::Camera.new` (chụp nhiều góc) | Người dùng bấm "Chụp và hỏi AI" trên web; **chưa kiểm trên SketchUp thật** — xem `../kiem-tra-tay-sketchup-pro.md` |
| **Xuất file** | **Đã dùng từ US-8** (`bridge/commands.rb` → `ExportModel`): `model.save_copy(path)` cho `.skp` (không dùng `model.save(path)` vì nó đổi đường dẫn file đang mở), `model.export(path, options_hash)` cho `.dae`, `model.active_view.write_image(filename:, width:, height:, antialias:, transparent:)` cho PNG. Cả ba trả `true`/`false`; extension kiểm thêm file có trên đĩa. Còn chưa dùng: obj, stl… | Chữ ký theo tài liệu Ruby API 2024; **chưa kiểm trên SketchUp thật** — xem checklist trong `../kiem-tra-tay-sketchup-pro.md` |
| **Bản vẽ 2D** | Module `Layout` (LayOut API): `Layout::Document`, `Layout::SketchUpModel`, `Layout::Table` | Tạo trang bản vẽ có hình chiếu, kích thước và bảng vật tư |
| **Chỉnh tủ ngay trong SketchUp** | Attribute dictionary `dynamic_attributes` của Dynamic Components | Phức tạp, chưa ưu tiên. Hướng đơn giản hơn: sửa spec ở web rồi dựng lại |
| **Đường cạnh, kích thước trên hình** | `entities.add_dimension_linear`, `add_text` | Phục vụ bản vẽ trong SketchUp |
| **Theo dõi người dùng sửa tay** | `Sketchup::EntityObserver`, `ModelObserver` | Phát hiện tủ bị sửa lệch so với spec |

## Tài liệu

- Ruby API: https://ruby.sketchup.com/
- LayOut API (Ruby): https://ruby.sketchup.com/Layout.html
- Ví dụ chính thức: https://github.com/SketchUp/sketchup-ruby-api-tutorials
