# SketchUp Ruby API trong dự án

Ghi chú về phần nền móng mà extension `ai_cabinet` dựa vào.

## Đây là gì

[SketchUp Ruby API](https://ruby.sketchup.com/top-level-namespace.html) là bộ API **có sẵn bên trong SketchUp**, không phải thư viện cài thêm. Trang "top-level namespace" là danh sách gốc: các module `Sketchup`, `Geom`, `UI`, `Layout`, class `SketchupExtension`, `Length`, phần mở rộng của `Numeric` (`.mm`, `.to_mm`), và hàm toàn cục như `file_loaded?`.

Code chỉ gọi được API này khi chạy **trong SketchUp**. Vì vậy:

| Phần | Dùng API? | Ghi chú |
|---|---|---|
| `extension/ai_cabinet.rb`, `main.rb`, `settings.rb`, `ui/`, `sketchup/`, `bridge/` | Có | Chạy trong SketchUp |
| `extension/ai_cabinet/core/` | **Không** | Ruby thuần, server dùng lại được |
| `server/`, `ui/` (web) | **Không** | Chạy trong Docker, nói chuyện với SketchUp qua cầu nối TCP |
| `extension/test/` | Giả lập | `test/support/fake_sketchup.rb` mô phỏng phần API đang dùng |

## Các file

| File | Nội dung |
|---|---|
| [01-khoi-dong-va-giao-dien.md](01-khoi-dong-va-giao-dien.md) | Đăng ký extension, menu, toolbar, hộp thoại, lưu cài đặt |
| [02-dung-mo-hinh.md](02-dung-mo-hinh.md) | Dựng tấm ván: group, component, face, pushpull, vật liệu, attribute, undo |
| [03-cau-noi-va-luong-chinh.md](03-cau-noi-va-luong-chinh.md) | Vì sao cầu nối TCP chạy bằng `UI.start_timer` |
| [04-huong-mo-rong.md](04-huong-mo-rong.md) | Phần API sẽ cần cho bảng cắt ván, chụp viewport, xuất file, LayOut |
| [../kiem-tra-tay-sketchup-pro.md](../kiem-tra-tay-sketchup-pro.md) | Giả lập chứng minh được gì, và checklist kiểm tra tay trên SketchUp Pro |

## Quy ước khi viết code dùng API

- Logic tính toán (kích thước, tấm ván, ràng buộc) để trong `core/`, không gọi API SketchUp.
- Mỗi thao tác sửa model gói trong `start_operation` / `commit_operation` để Undo một lần.
- Dùng thêm hàm API mới thì bổ sung vào `fake_sketchup.rb` để test vẫn chạy không cần SketchUp.
- Đơn vị nội bộ của SketchUp là **inch**: luôn đổi bằng `.mm` khi đưa vào, `.to_mm` khi đọc ra.
