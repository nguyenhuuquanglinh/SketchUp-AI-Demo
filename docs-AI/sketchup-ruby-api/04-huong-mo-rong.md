# 04 – Phần API sẽ cần khi mở rộng

Chưa dùng trong code. Ghi lại để tra khi làm tính năng tương ứng.

| Tính năng | API | Ghi chú |
|---|---|---|
| **Bảng cắt ván, bảng kê vật tư** | Duyệt `group.entities` → `ComponentInstance`; `instance.definition.bounds`, `instance.material`, `get_attribute('ai_cabinet', 'role')` | Mỗi tấm ván đã là một component có vai trò và vật liệu, nên chỉ cần đọc ra. Nên tính từ spec trong `core/` trước, đọc model chỉ để đối chiếu |
| **Chụp viewport gửi lại AI** | `model.active_view.write_image(options)`, `view.camera`, `Sketchup::Camera.new` | Để AI tự kiểm tra hình vừa dựng. sketchup-mcp2 có sẵn tool tương tự cho bản 2026+ |
| **Xuất file** | `model.save(path)`, `model.export(path, options)` (dae, obj, stl…) | Xuất .skp cần model đã có đường dẫn |
| **Bản vẽ 2D** | Module `Layout` (LayOut API): `Layout::Document`, `Layout::SketchUpModel`, `Layout::Table` | Tạo trang bản vẽ có hình chiếu, kích thước và bảng vật tư |
| **Chỉnh tủ ngay trong SketchUp** | Attribute dictionary `dynamic_attributes` của Dynamic Components | Phức tạp, chưa ưu tiên. Hướng đơn giản hơn: sửa spec ở web rồi dựng lại |
| **Đường cạnh, kích thước trên hình** | `entities.add_dimension_linear`, `add_text` | Phục vụ bản vẽ trong SketchUp |
| **Theo dõi người dùng sửa tay** | `Sketchup::EntityObserver`, `ModelObserver` | Phát hiện tủ bị sửa lệch so với spec |

## Tài liệu

- Ruby API: https://ruby.sketchup.com/
- LayOut API (Ruby): https://ruby.sketchup.com/Layout.html
- Ví dụ chính thức: https://github.com/SketchUp/sketchup-ruby-api-tutorials
