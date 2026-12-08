# 02 – Dựng mô hình

Phần cốt lõi: biến danh sách tấm ván (`Core::Panel`, sinh bởi generator trong `core/`) thành hình trong SketchUp. Code ở `extension/ai_cabinet/sketchup/furniture_builder.rb` và `materials.rb`.

## Cấu trúc kết quả

```
Group (một món nội thất)            ← attribute ai_cabinet/spec_json
 ├─ ComponentInstance "Hông trái"   ← attribute ai_cabinet/role
 ├─ ComponentInstance "Nóc"
 └─ ...
```

Mỗi tấm ván là **một component riêng**, nên sau này đọc lại được kích thước và vai trò để làm bảng cắt ván.

## API theo bước

| Bước | API | Dòng |
|---|---|---|
| Lấy model đang mở | `Sketchup.active_model` (trên Mac có thể là `nil` khi không có cửa sổ model) | `bridge/command_router.rb:11`, `bridge/commands.rb:28-32` |
| Mở một bước Undo | `model.start_operation(tên, true)`; thành công `commit_operation`, lỗi `abort_operation` | `furniture_builder.rb:28-33` |
| Tạo group cho món đồ | `model.active_entities.add_group` | `furniture_builder.rb:56` |
| Lưu spec vào group | `group.set_attribute('ai_cabinet', 'spec_json', json)` | `furniture_builder.rb:58` |
| Tạo định nghĩa tấm ván | `model.definitions.add(tên)` | `furniture_builder.rb:67` |
| Vẽ hộp | `entities.add_face(4 điểm)`, `face.reverse!` nếu pháp tuyến hướng xuống, `face.pushpull(dày)` | `furniture_builder.rb:80-86` |
| Đặt tấm ván | `Geom::Transformation.translation([x, y, z])`, `entities.add_instance(definition, transform)` | `furniture_builder.rb:70-71` |
| Gán vật liệu, vai trò | `instance.material = ...`, `instance.set_attribute('ai_cabinet', 'role', ...)` | `furniture_builder.rb:73-74` |
| Dời cả món đồ | `group.transform!(Geom::Transformation.translation(...))` | `furniture_builder.rb:62` |
| Tránh chồng lên đồ cũ | `entity.bounds`, `bounds.max.x.to_mm` | `furniture_builder.rb:89-97` |
| Lấy ID ổn định | `group.persistent_id` (giữ nguyên khi lưu và mở lại file) | `furniture_builder.rb:41`, `bridge/commands.rb` |

## Vật liệu

`materials.rb:36-38`: `model.materials[tên] || model.materials.add(tên)`, rồi `material.color = Sketchup::Color.new(hex)`. Tìm trước khi tạo để không sinh vật liệu trùng tên.

## Đọc lại và xoá

`bridge/commands.rb`:

- `furniture_groups` (dòng 35-39): lọc `active_entities` theo `get_attribute('ai_cabinet', 'spec_json')`.
- `describe` (dòng 42-52): đọc spec và `group.bounds` (`width`, `depth`, `height` → `.to_mm`).
- `DeleteFurniture` (dòng 131-133): `group.erase!` trong một operation riêng.

## Bẫy cần nhớ

- **Đơn vị:** SketchUp lưu bằng inch. Quên `.mm` thì tủ 600 mm thành 600 inch.
- **Pháp tuyến:** mặt nằm trên z = 0 thường hướng xuống, `pushpull` sẽ đùn ngược nếu không `reverse!`.
- **Undo:** thao tác ngoài `start_operation` sinh nhiều bước Undo lẻ, người dùng phải bấm nhiều lần.
- **Luồng:** chỉ gọi API từ luồng chính, xem [03](03-cau-noi-va-luong-chinh.md).
